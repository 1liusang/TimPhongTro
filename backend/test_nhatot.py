import contextlib
import io
import json
import os
from concurrent.futures import ThreadPoolExecutor
from http.server import ThreadingHTTPServer
from pathlib import Path
import tempfile
import threading
import unittest
from argparse import Namespace
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

import import_nhatot as tool
from nhatot import OWNER
from server import ApiError, Database, Handler
from test_moderation import PHOTO, valid_listing


def ad(**changes):
    return {
        'list_id': 12345, 'account_id': 7331, 'category': 1050, 'type': 'u',
        'state': 'accepted', 'status': 'active', 'subject': 'Phòng thoáng gần trường',
        'street_name': 'Đường Ngô Quyền', 'ward_name': 'Phường 6',
        'area_name': 'Thành phố Đà Lạt', 'region_name': 'Lâm Đồng', 'area_v2': 905701,
        'price': 1800000, 'size': 16, 'deposit': 900000, 'latitude': 11.95, 'longitude': 108.43,
        'image': 'https://cdn.chotot.com/preset:listing/plain/cover.jpg',
        'body': 'Không công khai liên hệ riêng 0912345678', **changes,
    }


class ImportTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / 'test.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        with self.api.connect() as db:
            for uid in ('member', 'admin', 'second'):
                db.execute('INSERT INTO users(id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                           (uid, uid, uid, '', '', 'user' if uid == 'member' else 'admin'))
                self.tokens[uid] = self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']

    def call(self, path, data, who='admin', method='POST'):
        return self.api.handle(method, path, data, self.tokens.get(who, ''))

    def submit(self, raw=None, who='admin', **opts):
        return self.call('/admin/imports/nhatot', {'ad': raw or ad(), 'photo': PHOTO, **opts}, who)

    def rooms(self):
        return self.api.handle('GET', '/rooms', {})['rooms']

    def test_post_new_normal_listing_uses_session_and_moderation(self):
        item = valid_listing()
        item.pop('id')
        item.pop('status')
        body = {'listing': item, 'ownerId': 'admin'}
        with self.assertRaises(ApiError) as err:
            self.call('/listings', body, '')
        self.assertEqual(err.exception.status, 401)
        result = self.call('/listings', body, 'member')
        self.assertTrue(result['created'])
        self.assertEqual(result['status'], 'pending')
        self.assertFalse(self.call('/listings', body, 'member')['created'])
        self.assertEqual(self.rooms(), [])
        queue, = self.call('/admin/listings', {}, method='GET')['listings']
        self.assertEqual(queue['ownerId'], 'member')
        self.assertEqual(queue['listing']['id'], result['id'])
        for extra in ({'status': 'approved'}, {'source': {'url': 'fake'}}, {'id': '../a'}, {'revision': 1}):
            with self.assertRaises(ApiError):
                self.call('/listings', {'listing': {**item, **extra}}, 'member')

    def test_retry_id_never_edits_existing_listing(self):
        item = valid_listing()
        new = self.call('/listings', {'listing': item}, 'member')
        self.assertFalse(self.call('/listings', {'listing': item}, 'member')['created'])
        self.assertEqual(new['id'], item['id'])
        item['fields']['price'] = '4300000'
        with self.assertRaises(ApiError) as e:
            self.call('/listings', {'listing': item}, 'member')
        self.assertEqual(e.exception.status, 409)

    def test_normal_post_does_not_duplicate_across_accounts(self):
        self.call('/listings', {'listing': valid_listing()}, 'member')
        with self.assertRaises(ApiError) as err:
            self.call('/listings', {'listing': valid_listing()}, 'admin')
        self.assertEqual(err.exception.status, 409)
        self.assertNotIn('member', str(err.exception))

    def test_admin_only_and_dry_run(self):
        for uid, status in [('', 401), ('member', 403)]:
            with self.assertRaises(ApiError) as err:
                self.submit(who=uid, publish=True)
            self.assertEqual(err.exception.status, status)
        self.assertEqual(self.submit(photo=None, dryRun=True)['status'], 'preview')
        with self.api.connect() as db:
            for table in ['listings', 'listing_keys', 'moderation_events']:
                self.assertEqual(db.execute('SELECT count(*) FROM ' + table).fetchone()[0], 0)

    def test_queue_then_approval_public_saved_and_contact(self):
        first = self.submit()
        self.assertEqual(first['status'], 'pending')
        self.assertEqual(self.rooms(), [])
        queue, = self.call('/admin/listings', {}, method='GET')['listings']
        self.assertEqual(queue['ownerName'], 'Nhà Tốt')
        self.call('/admin/review', {'listingId': first['id'], 'ownerId': OWNER, 'action': 'approve', 'revision': 1})
        room, = self.rooms()
        self.assertEqual(room['source']['url'], 'https://www.nhatot.com/thue-phong-tro-thanh-pho-da-lat-lam-dong/12345.htm')
        self.assertEqual(room['fields']['price'], '1800000')
        self.assertEqual(room['fields']['deposit'], '900000')
        self.assertNotIn('phone', room['fields'])
        self.assertNotIn('availableDate', room['fields'])
        self.assertNotIn('0912345678', json.dumps(room))
        self.assertNotIn('account_id', json.dumps(room))
        self.assertEqual(self.call('/saved-rooms', {'roomId': room['id'], 'saved': True},
                                   'member', 'PUT')['savedRoom']['room'], room)
        for path in ['/conversations', '/appointments']:
            with self.assertRaises(ApiError):
                self.call(path, {'roomId': room['id'], 'clientId': 'x'}, 'member')
        stats = self.call('/admin/statistics', {}, method='GET')['totals']
        self.assertEqual(stats['users'], 3)
        self.assertEqual(stats['publicListings'], 1)

    def test_same_source_different_admin_or_updated_content_is_still_one(self):
        self.submit(publish=True)
        self.api = Database(self.path)
        changed = ad(price=3100000, size=21, subject='Tiêu đề đã đổi hoàn toàn')
        result = self.submit(changed, 'second')
        self.assertTrue(result['duplicate'])
        self.assertEqual(self.rooms()[0]['fields']['price'], '1800000')
        with self.api.connect() as db:
            self.assertEqual(db.execute('SELECT COUNT(*) FROM moderation_events').fetchone()[0], 1)
            self.assertEqual(db.execute('SELECT COUNT(*) FROM notifications').fetchone()[0], 0)

    def test_alternate_ids_and_normalized_duplicate(self):
        self.submit(publish=True)
        candidate = ad(list_id=456, account_id=42, subject='  PHONG thoang   GAN truong! ',
                       street_name='Duong Ngo Quyen')
        result = self.submit(candidate, photo=None, dryRun=True)
        self.assertEqual(result['duplicateBy'], 'content')
        changed = ad(list_id=567, subject='Phòng đã thay đổi giá', price=2200000)
        self.assertEqual(self.submit(changed, photo=None, dryRun=True)['duplicateBy'], 'repost')
        self.assertTrue(self.submit(changed)['duplicate'])
        self.assertEqual(self.submit(ad(list_id=567, size=50, account_id=1010), dryRun=True, photo=None)['duplicateBy'], 'id')
        self.assertFalse(self.submit(ad(list_id=568, size=30), photo=None, dryRun=True)['duplicate'])
        self.assertFalse(self.submit(ad(list_id=569, account_id=333, subject='Phòng khác cùng khu vực'),
                                     photo=None, dryRun=True)['duplicate'])

    def test_rejected_pending_import_cannot_be_republished_by_rerun(self):
        self.submit()
        self.call('/admin/review', {'listingId': '12345', 'ownerId': OWNER,
                                    'action': 'requestChanges', 'reason': 'Thiếu thông tin', 'revision': 1})
        self.assertEqual(self.submit(publish=True)['status'], 'changesRequested')
        self.assertEqual(self.rooms(), [])

    def test_simultaneous_submissions_have_one_winner(self):
        with ThreadPoolExecutor(max_workers=8) as pool:
            results = list(pool.map(lambda i: self.submit(ad(list_id=1000+i%3), publish=True), range(16)))
        self.assertEqual(sum(r['created'] for r in results), 1)
        self.assertEqual(len({r['id'] for r in results}), 1)
        self.assertEqual(len(self.rooms()), 1)

    def test_invalid_ads_never_create_a_room(self):
        for bad in [dict(category=1020),dict(type='s'),dict(status='expired'),dict(state='unreviewed'),
                    dict(price=0),dict(price=float('nan')),dict(size='unknown'),dict(size=True),
                    dict(latitude=0),dict(longitude=999),dict(list_id='../abc'),dict(region_name=None)]:
            with self.subTest(bad=bad), self.assertRaises(ApiError):
                self.submit(ad(**bad))
        for bad in [{'publish':1}, {'photo': 'not-a-photo'}, {'photo': []}]:
            with self.subTest(bad=bad), self.assertRaises(ApiError):
                self.submit(**bad)
        self.assertEqual(self.rooms(), [])

    def test_existing_database_backfill_without_migration_damage(self):
        old = valid_listing()
        self.call('/listings/room-1', {'listing': old}, 'member', 'PUT')
        with self.api.connect() as db:
            db.execute('DROP TABLE listing_keys')
        self.api = Database(self.path)
        # Same cover and area as an existing member's listing.
        result = self.submit(ad(size=25), publish=True)
        self.assertTrue(result['duplicate'])
        self.assertEqual(self.rooms(), [])
        self.assertEqual(self.call('/listings', {}, 'member', 'GET')['listings'][0]['revision'], 1)

    def test_tracker_does_not_keep_outdated_keys_after_put(self):
        old = valid_listing()
        self.call('/listings/room-1', {'listing': old}, 'member', 'PUT')
        old['status'], old['revision'] = 'draft', 1
        self.call('/listings/room-1', {'listing': old}, 'member', 'PUT')
        self.assertTrue(self.submit(ad(size=25), publish=True)['created'])
        old['status'], old['revision'] = 'pending', 2
        with self.assertRaises(ApiError) as e:
            self.call('/listings/room-1', {'listing': old}, 'member', 'PUT')
        self.assertEqual(e.exception.status, 409)

    def test_http_tool_and_retry_from_saved_input(self):
        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        server.database = self.api
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        url = f'http://127.0.0.1:{server.server_port}'
        fixture = Path(self.temp.name) / 'ads.json'
        fixture.write_text(json.dumps({'ads': [ad(), ad(), ad(size=0), ad(list_id=999, size=32)]}), encoding='utf8')
        args = ['--api', url, '--input', str(fixture), '--publish']
        try:
            with patch.dict(os.environ, {'TROTOT_ADMIN_TOKEN': self.tokens['admin']}), \
                    patch.object(tool, 'fetch_photo', return_value=PHOTO) as photo, \
                    contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(tool.main(args), 0)
                self.assertEqual(tool.main(args), 0)
                self.assertEqual(photo.call_count, 2)
            with urlopen(url + '/rooms', timeout=5) as response:
                rooms = json.load(response)['rooms']
            self.assertEqual(len(rooms), 2)
            self.assertTrue(all(r['source']['name'] == 'Nhà Tốt' for r in rooms))
            body = json.dumps({'listing': valid_listing()}).encode()
            req = Request(url + '/listings', data=body, headers={
                'Authorization': 'Bearer ' + self.tokens['member'], 'Content-Type': 'application/json'})
            for created in [True, False]:
                with urlopen(req, timeout=5) as response:
                    self.assertEqual(json.load(response)['created'], created)
        finally:
            server.shutdown()
            server.server_close()
            thread.join()

    def test_offline_page_and_constrained_image_source(self):
        fixture = Path(self.temp.name) / 'source.html'
        fixture.write_text('<script type="application/json">' + json.dumps({'props': {'ads': [ad()]}}) +
                           '</script>', encoding='utf8')
        self.assertEqual(tool.saved_ads(fixture), [ad()])
        with patch.object(tool, 'read_url') as request:
            for bad in ['http://cdn.chotot.com/x.jpg', 'https://example.com/x.jpg',
                        'https://cdn.chotot.com.example.org/test.jpg']:
                with self.assertRaises(ValueError):
                    tool.fetch_photo({'image': bad})
            request.assert_not_called()

    def test_repost_alias_survives_price_and_address_changes(self):
        first = ad()
        again = ad(list_id=456, price=2300000, subject='Phòng đăng lại đã giảm giá')
        args = Namespace(limit=20, dalat=False, dry_run=False, publish=True, api=None)
        with patch.object(tool, 'source_rows', return_value=[first, again]), \
                patch.object(tool, 'fetch_photo', return_value=PHOTO) as photo, \
                contextlib.redirect_stdout(io.StringIO()):
            result = tool.run(args, tool.local_submit(self.path))
            self.assertEqual(result['created'], 1)
            self.assertEqual(result['duplicate'], 1)
            self.assertEqual(photo.call_count, 1)
        self.assertEqual(self.submit(ad(list_id=456, size=30, price=9000000), photo=None, dryRun=True)['duplicateBy'], 'id')

    def test_partial_pages_keep_offset_and_stop_on_repeated_page(self):
        args = Namespace(input=None, dalat=False, limit=4)
        with patch.object(tool, 'fetch_ads', side_effect=[([ad()], 4), ([ad(list_id=5)], 4),
                                                         ([ad(list_id=5)], 4)]) as fetch, \
                patch.object(tool.time, 'sleep'), contextlib.redirect_stdout(io.StringIO()):
            rows = list(tool.source_rows(args))
        self.assertEqual([x['list_id'] for x in rows], [12345, 5])
        self.assertEqual([c.args[1] for c in fetch.call_args_list], [0, 1, 2])

    def test_provider_throttle_is_reported_and_no_new_request(self):
        limited = HTTPError(tool.SOURCE, 500, 'Error', {}, io.BytesIO(b'{"message":"status: 429"}'))
        with patch.object(tool, 'read_url', side_effect=limited) as read:
            with self.assertRaisesRegex(ValueError, 'giới hạn'):
                tool.fetch_ads(False, 0, 20)
            read.assert_called_once()
