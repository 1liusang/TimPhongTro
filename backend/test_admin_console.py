"""Exercise dashboard workflows on disposable data. No external HTTP or real accounts."""
import contextlib
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer
import io
import json
from pathlib import Path
import secrets
import tempfile
import threading
import time
import unittest
from unittest.mock import patch
from urllib.error import HTTPError

import admin_imports
import chotot_cron
import import_nhatot
from server import ApiError, Database, Handler
from test_dashboard import dashboard
from test_moderation import PHOTO, valid_listing
from test_nhatot import ad


class AdminConsoleTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / 'test.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        with self.api.connect() as db:
            for i, uid in enumerate(('admin', 'member', 'second')):
                db.execute('INSERT INTO users(id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                           (uid, 'Đặng Văn An' if i == 1 else uid, f'090100000{i}', '', '',
                            'user' if i == 1 else 'admin'))
                row = db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone()
                self.tokens[uid] = self.api.session(db, row)['token']

    def call(self, path, data=None, who='admin', method=None):
        return self.api.handle(method or ('GET' if data is None else 'POST'), path, data or {},
                               self.tokens.get(who, ''))

    def denied(self, status, *args, **kwargs):
        with self.assertRaises(ApiError) as err:
            self.call(*args, **kwargs)
        self.assertEqual(err.exception.status, status)

    def listing(self, uid='r1', status='pending'):
        item = valid_listing() | {'id': uid, 'status': status}
        self.call('/listings/' + uid, {'listing': item}, 'member', 'PUT')
        return {'ownerId': 'member', 'listingId': uid, 'revision': 1}

    def test_requires_admin_and_keeps_drafts_and_private_notes_out(self):
        for method, path in [('GET', 'inventory'), ('POST', 'inventory'), ('GET', 'inventory/detail'),
                             ('POST', 'inventory/state'), ('POST', 'inventory/batch'), ('GET', 'activity'),
                             ('GET', 'imports'), ('POST', 'imports/run'), ('POST', 'imports/cancel'),
                             ('PUT', 'imports/config')]:
            self.denied(401, '/admin/' + path, {}, 'guest', method)
            self.denied(403, '/admin/' + path, {}, 'member', method)
        self.listing('d', 'draft')
        self.listing()
        self.denied(404, '/admin/inventory/detail?ownerId=member&listingId=d')
        for url in ('/admin/inventory', '/admin/inventory/detail?ownerId=member&listingId=r1'):
            data = self.call(url)
            for text in ('privateNote', 'viewingTimes', '0912345678'):
                self.assertNotIn(text, json.dumps(data))
        self.assertEqual(self.call('/admin/inventory')['total'], 1)
        self.assertEqual(self.call('/admin/inventory?ownerId=admin')['total'], 0)
        self.assertEqual(self.call('/admin/accounts?q=DANG+van+an')['total'], 1)
        filtered = self.call('/admin/inventory?q=nguyen+van+bao&source=member&status=pending&lean=1')
        self.assertIsNone(filtered['items'][0]['cover'])
        for q in ('limit=0', 'limit=51', 'offset=-1', 'source=file', 'status=draft', 'sort=x'):
            self.denied(400, '/admin/inventory?' + q)

    def test_new_listing_uses_admin_as_owner_and_checks_duplicates(self):
        payload = {'listing': valid_listing(), 'ownerId': 'member'}
        self.assertTrue(self.call('/admin/inventory', payload)['created'])
        self.assertFalse(self.call('/admin/inventory', payload)['created'])
        payload['listing']['id'] = 'a-new-id'
        self.assertFalse(self.call('/admin/inventory', payload)['created'])
        result = self.call('/admin/inventory')
        self.assertEqual(result['total'], 1)
        self.assertEqual(result['items'][0]['ownerId'], 'admin')
        self.assertEqual(result['items'][0]['status'], 'pending')

    def test_moderation_and_restore_audit_and_visibility(self):
        item = self.listing()
        endpoint = '/admin/inventory/state'
        self.call(endpoint, item | {'action': 'approve'})
        self.assertEqual(self.call('/admin/inventory?status=public')['total'], 1)
        self.denied(409, endpoint, item | {'action': 'hide', 'reason': 'Outdated'})
        self.denied(400, endpoint, item | {'action': 'hide', 'revision': 2})
        self.call(endpoint, item | {'action': 'hide', 'reason': 'Verify', 'revision': 2})
        self.assertEqual(self.call('/rooms')['rooms'], [])
        self.denied(409, '/listings/r1/state', {'action': 'show', 'revision': 3}, 'member')
        self.call(endpoint, item | {'action': 'show', 'revision': 3})
        self.call('/admin/accounts/member', {'action': 'lock', 'reason': 'Test', 'revision': 0, 'clientId': '1'})
        self.assertEqual(self.call('/admin/inventory?status=approved')['total'], 1)
        self.assertEqual(self.call('/admin/inventory?status=public')['total'], 0)
        self.call(endpoint, item | {'action': 'close', 'reason': 'Closed', 'revision': 4})
        history = self.call('/admin/inventory/detail?ownerId=member&listingId=r1')['item']['history']
        self.assertCountEqual([e['action'] for e in history], ['close','show','hide','approve'])
        events = self.call('/admin/activity')['events']
        self.assertEqual(len(events), 5)
        self.assertNotIn('reason', json.dumps(events))

    def test_batch_is_atomic_on_conflict(self):
        a, b = self.listing(), self.listing('r2')
        endpoint = '/admin/inventory/batch'
        self.denied(409, endpoint, {'items': [a, b | {'revision': 2}], 'action': 'approve'})
        self.assertEqual(self.call('/admin/activity')['events'], [])
        self.assertEqual(self.call('/admin/inventory?status=pending')['total'], 2)
        self.denied(400, endpoint, {'items': [a], 'action': 'close'})
        self.denied(400, endpoint, {'items': [a], 'action': 'requestChanges'})
        self.assertEqual(self.call(endpoint, {'items': [a, b], 'action': 'approve'})['count'], 2)
        self.assertEqual(len(self.call('/rooms')['rooms']), 2)

    def enqueue(self, client, who='admin', **opts):
        body = {'clientId': client, 'mode': 'preview', 'area': 'all', 'limit': 10, **opts}
        with patch('server.threading.Thread') as thread:
            job = self.call('/admin/imports/run', body, who)['job']
        return job['id'], thread.return_value.start.called

    def execute(self, job_id):
        with contextlib.redirect_stdout(io.StringIO()), patch.object(import_nhatot, 'fetch_photo', return_value=PHOTO):
            admin_imports.execute(self.api, job_id)
        return next(r for r in self.call('/admin/imports')['jobs'] if r['id'] == job_id)

    def test_preview_window_retry_and_duplicate_checks_on_commit(self):
        now = int(time.time()*1000)
        raw = ad(list_time=now-1000)
        ads = [raw, raw, ad(list_time=now-5*3600*1000), ad(list_time=now+60000), ad(), ad(category=1, list_time=now)]
        preview, started = self.enqueue('preview', ads=ads)
        self.assertTrue(started)
        self.assertEqual(self.enqueue('preview', ads=ads), (preview, False))
        with self.assertRaises(ApiError):
            self.enqueue('other')
        with self.assertRaises(ApiError):
            self.enqueue('preview', ads=[raw])
        result = self.execute(preview)
        self.assertEqual(result['counts'], {'read': 6, 'created': 0, 'preview': 1, 'duplicate': 1,
                        'skipped': 1, 'outsideWindow': 2, 'invalidTime': 1, 'failed': 0})
        self.assertNotIn('account_id', json.dumps(result))
        self.assertNotIn('records', result)
        self.assertFalse(self.call('/admin/imports', who='second')['jobs'][0]['mine'])
        self.assertEqual(self.call('/admin/inventory')['total'], 0)
        opts = {'previewId': preview, 'mode': 'publish', 'ids': ['12345','12345']}
        with self.assertRaises(ApiError):
            self.enqueue('unauthorized', who='second', **opts)
        with self.assertRaises(ApiError):
            self.enqueue('unknown', **(opts | {'ids': ['999']}))
        first = self.execute(self.enqueue('job', **opts)[0])
        self.assertEqual(first['counts']['created'], 1)
        self.assertEqual(first['limit'], 1)
        self.assertEqual(len(self.call('/rooms')['rooms']), 1)
        second = self.execute(self.enqueue('job2', **opts)[0])
        self.assertEqual(second['counts']['duplicate'], 1)
        self.assertEqual(self.call('/admin/inventory')['total'], 1)
        with self.api.connect() as db:
            db.execute('UPDATE dashboard_jobs SET requested=requested-1801 WHERE id=?', (preview,))
        with self.assertRaises(ApiError):
            self.enqueue('expired', **opts)

    def test_cancel_and_refresh_expired_time_before_commit(self):
        pending = self.enqueue('cancel')[0]
        self.call('/admin/imports/cancel', {'id': pending})
        self.assertEqual(self.execute(pending)['status'], 'cancelled')
        expired = ad(list_time=int(time.time()*1000)-5*3600000+60000)
        preview = self.enqueue('preview', ads=[expired])[0]
        self.execute(preview)
        job_id = self.enqueue('pending', mode='pending', previewId=preview, ids=['12345'])[0]
        future = time.time()+120
        with patch.object(admin_imports.time, 'time', return_value=future):
            result = self.execute(job_id)
        self.assertEqual(result['counts']['outsideWindow'], 1)
        self.assertEqual(self.call('/admin/inventory')['total'], 0)

    def test_manual_and_scheduled_commit_of_same_listing_only_create_one_row(self):
        raw = ad(list_time=int(time.time()*1000)-1000)
        preview = self.enqueue('preview', ads=[raw])[0]
        self.execute(preview)
        job = self.enqueue('commit', mode='publish', previewId=preview, ids=['12345'])[0]
        scheduled = import_nhatot.local_submit(self.path, actor='cron:chotot')
        barrier = threading.Barrier(2, timeout=10)

        def cron_commit():
            barrier.wait()
            return scheduled({'ad': raw, 'photo': PHOTO, 'publish': True})

        def manual_photo(_):
            barrier.wait()
            return PHOTO

        with ThreadPoolExecutor(max_workers=2) as pool, contextlib.redirect_stdout(io.StringIO()), \
                patch.object(import_nhatot, 'fetch_photo', side_effect=manual_photo):
            cron = pool.submit(cron_commit)
            manual = pool.submit(admin_imports.execute, self.api, job)
            manual.result(timeout=20)
            created = cron.result(timeout=20)['created']
        result = self.call('/admin/imports')['jobs'][0]
        self.assertEqual(result['status'], 'ok')
        self.assertEqual(result['counts']['created'] + int(created), 1)
        self.assertEqual(len(self.call('/rooms')['rooms']), 1)
        with self.api.connect() as db:
            self.assertEqual(db.execute('SELECT count(*) FROM moderation_events').fetchone()[0], 1)

    def test_restart_releases_manual_queue_without_changing_listings_or_cron(self):
        job_id = self.enqueue('test', ads=[ad()])[0]
        self.listing()
        # Creating another Database (e.g. from cron) must not claim a live worker.
        Database(self.path)
        self.assertEqual(self.call('/admin/imports')['jobs'][0]['status'], 'queued')
        admin_imports.recover_on_startup(self.api)
        job = self.call('/admin/imports')['jobs'][0]
        self.assertEqual((job['id'], job['status']), (job_id, 'interrupted'))
        self.assertTrue(self.enqueue('new')[1])
        self.assertEqual(self.call('/admin/inventory')['total'], 1)

    def test_individual_photo_errors_report_only_the_code(self):
        now = int(time.time())
        error = HTTPError('https://cdn.chotot.com/test.jpg', 502, 'Test', {}, io.BytesIO())
        with contextlib.redirect_stdout(io.StringIO()), patch.object(dashboard, 'api_online', return_value=True), \
                patch.object(import_nhatot, 'fetch_photo', side_effect=error), \
                patch.object(import_nhatot, 'source_rows', return_value=[ad(list_time=now-120)]):
            self.assertEqual(chotot_cron.tick(self.path, now), 1)
            run = dashboard.snapshot(self.path)['runs'][0]
        self.assertEqual(run['failed'], 1)
        self.assertEqual(run['error'], 'HTTP 502')
        self.assertNotIn('test.jpg', str(run))

    def test_statistics_local_and_utc_days(self):
        self.call('/admin/inventory/state', self.listing() | {'action': 'approve'})
        for zone, expected in [('vn','UTC+7'), ('utc','UTC')]:
            data = self.call('/admin/statistics?tz=' + zone + '&days=30')
            self.assertEqual(data['timezone'], expected)
            self.assertEqual(data['activity']['publications'], 1)
            self.assertEqual(len(data['daily']), 30)
            self.assertEqual(data['generatedAt'][:10], data['daily'][-1]['date'])
            for key, value in data['activity'].items():
                self.assertEqual(value, sum(day[key] for day in data['daily']))

    def test_config_persists_and_pausing_does_not_advance_schedule(self):
        endpoint = '/admin/imports/config'
        config = dict(area='dalat', limit=3, publish=False, enabled=False, revision=0)
        self.denied(400, endpoint, config | {'limit': 0}, method='PUT')
        self.assertEqual(self.call(endpoint, config, method='PUT')['config']['revision'], 1)
        with patch.object(dashboard, 'api_online', return_value=True):
            cron = dashboard.snapshot(self.path)['cron']
            self.assertEqual((cron['enabled'], cron['limit']), (False, 3))
        self.denied(409, endpoint, config, method='PUT')
        with patch.object(chotot_cron, 'claim') as claim:
            self.assertEqual(chotot_cron.tick(self.path), 0)
            claim.assert_not_called()
        self.call(endpoint, config | {'enabled': True, 'revision': 1}, method='PUT')
        args = chotot_cron.options(self.path)
        self.assertEqual((args.enabled, args.dalat, args.limit, args.publish, args.hours), (True, True, 3, False, 5))
        events = self.call('/admin/activity')['events']
        self.assertCountEqual([r['action'] for r in events], ['pause', 'resume'])

    def start_http(self, handler):
        server = ThreadingHTTPServer(('127.0.0.1', 0), handler)
        server.database = self.api
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        threading.Thread(target=server.serve_forever, kwargs={'poll_interval': 0.02}, daemon=True).start()
        return server.server_port

    def dashboard_client(self):
        backend = self.start_http(Handler)
        self.enterContext(patch.object(dashboard, 'BACKEND', f'http://127.0.0.1:{backend}'))
        port = self.start_http(dashboard.Dashboard)

        def request(path, data=None, cookie='', site='same-origin'):
            conn = HTTPConnection('127.0.0.1', port, timeout=5)
            with contextlib.closing(conn):
                conn.request('POST' if data else 'GET', '/api/' + path,
                             body=json.dumps(data) if data else None,
                             headers={'X-TroTot': 'dashboard', 'Content-Type': 'application/json',
                                      'Sec-Fetch-Site': site, 'Cookie': cookie})
                response = conn.getresponse()
                return response.status, json.loads(response.read()), response.getheader('Set-Cookie')
        return request

    def test_dashboard_no_guest_console_or_summary(self):
        request = self.dashboard_client()
        with patch.object(dashboard, 'snapshot') as snapshot:
            for path in ('console', 'summary', 'summary?days=7', 'admin/imports'):
                self.assertEqual(request(path)[0], 401)
            snapshot.assert_not_called()
        self.assertEqual(request('auth/me')[1], {'user': None})
        self.assertEqual(request('health')[0], 404)

    def test_dashboard_live_role_required_before_access_to_local_data(self):
        request = self.dashboard_client()
        with patch.object(dashboard, 'snapshot', return_value={'totals': {}}) as snapshot:
            for path in ('console','summary'):
                self.assertEqual(request(path, cookie='trotot_admin=' + self.tokens['member'])[0], 403)
            snapshot.assert_not_called()
            session = 'trotot_admin=' + self.tokens['admin']
            self.assertEqual(request('summary', cookie=session)[0], 200)
            self.assertIn('id="rail"', request('console', cookie=session)[1]['html'])
            snapshot.assert_called_once_with()
            with self.api.connect() as db:
                db.execute("UPDATE users SET role='user' WHERE id='admin'")
            for path in ('summary', 'console', 'auth/me'):
                status, result, reset = request(path, cookie=session)
                self.assertEqual(status, 403)
                self.assertEqual(set(result), {'error'})
                self.assertIn('Max-Age=0', reset)
            snapshot.assert_called_once_with()

    def test_dashboard_origin_signin_and_signout(self):
        password = secrets.token_hex(12)
        with self.api.connect() as db:
            db.execute('UPDATE users SET password=?', (self.api.password(password, ''),))
        request = self.dashboard_client()

        self.assertEqual(request('auth/me')[1], {'user': None})
        self.assertEqual(request('admin/inventory')[0], 401)
        credentials = {'phone': '0901000000', 'password': password}
        self.assertEqual(request('auth/login', credentials | {'phone': '0901000001'})[0], 403)
        status, data, cookie = request('auth/login', credentials)
        self.assertEqual(status, 200)
        self.assertEqual(set(data), {'user'})
        self.assertNotIn('phone', data['user'])
        self.assertIn('HttpOnly', cookie)
        self.assertIn('SameSite=Strict', cookie)
        cookie = cookie.split(';')[0]
        self.assertEqual(request('admin/inventory', cookie=cookie)[0], 200)
        self.assertEqual(request('admin/imports', cookie=cookie, site='cross-site')[0], 403)
        self.assertEqual(request('profile', cookie=cookie)[0], 404)
        self.assertIn('Max-Age=0', request('auth/logout', {'logout': True}, cookie)[2])
        self.assertEqual(request('admin/inventory', cookie=cookie)[0], 401)
        self.assertEqual(request('console', cookie=cookie)[0], 401)
        self.assertEqual(request('summary', cookie=cookie)[0], 401)
