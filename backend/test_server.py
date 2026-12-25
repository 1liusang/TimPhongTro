import copy
import tempfile
import unittest
from pathlib import Path
import json
import threading
from http.server import ThreadingHTTPServer
from urllib.request import Request, urlopen
from urllib.error import HTTPError

from server import ApiError, Database, Handler


class BackendTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'test.sqlite3'
        self.api = Database(self.path)

    def tearDown(self):
        self.temp.cleanup()

    def code(self, phone='0912345678', purpose='register'):
        return self.api.handle('POST', '/auth/code', {'phone': phone, 'purpose': purpose})

    def register(self, phone='0912345678'):
        challenge = self.code(phone)
        return self.api.handle('POST', '/auth/register', {
            'name': 'Sinh viên', 'phone': phone, 'password': 'password123',
            'challenge': challenge['challenge'], 'code': challenge['developmentCode'],
        })

    def test_registration_requires_valid_otp_and_stores_only_password_hash(self):
        challenge = self.code()
        body = {'name': 'Sinh viên', 'phone': '0912345678', 'password': 'password123',
                'challenge': challenge['challenge'], 'code': 'wrong'}
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/auth/register', body)
        body['code'] = challenge['developmentCode']
        session = self.api.handle('POST', '/auth/register', body)
        self.assertEqual(session['user']['phone'], body['phone'])
        with self.api.connect() as db:
            user = db.execute('SELECT * FROM users').fetchone()
            self.assertNotEqual(user['password'], body['password'])
            stored = db.execute('SELECT digest FROM sessions').fetchone()[0]
            self.assertNotEqual(stored, session['token'])
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/auth/register', body)

    def test_listing_data_is_persistent_and_isolated_by_account(self):
        first, second = self.register(), self.register('0987654321')
        draft = {'id': 'draft', 'fields': {'title': 'Bản nháp'}, 'status': 'draft',
                 'shared': False, 'publicPhone': False, 'photos': [], 'amenities': [], 'latitude': None, 'longitude': None}
        self.api.handle('PUT', '/listings', {'listings': [draft]}, first['token'])
        draft.update(revision=1, reviewReason='')
        reopened = Database(self.path)
        self.assertEqual(reopened.handle('GET', '/listings', {}, first['token'])['listings'], [draft])
        self.assertEqual(reopened.handle('GET', '/listings', {}, second['token'])['listings'], [])
        with self.assertRaises(ApiError) as error:
            reopened.handle('GET', '/listings', {})
        self.assertEqual(error.exception.status, 401)
        malformed = copy.deepcopy(draft)
        malformed['status'] = 'pending'
        with self.assertRaises(ApiError):
            reopened.handle('PUT', '/listings', {'listings': [malformed]}, first['token'])
        self.assertEqual(reopened.handle('GET', '/listings', {}, first['token'])['listings'], [draft])
        malformed['status'] = 'approved'
        with self.assertRaises(ApiError):
            reopened.handle('PUT', '/listings', {'listings': [malformed]}, first['token'])

    def test_expired_and_wrong_otp_are_rejected_and_attempts_are_persisted(self):
        challenge = self.code()
        body = {'name': 'Sinh viên', 'phone': '0912345678', 'password': 'password123',
                'challenge': challenge['challenge'], 'code': '999999' if challenge['developmentCode'] != '999999' else '888888'}
        for _ in range(5):
            with self.assertRaises(ApiError):
                self.api.handle('POST', '/auth/register', body)
        body['code'] = challenge['developmentCode']
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/auth/register', body)
        with self.api.connect() as db:
            db.execute('UPDATE challenges SET attempts=0, expires=0')
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/auth/register', body)

    def test_reset_revokes_sessions_and_changes_password(self):
        session = self.register()
        with self.api.connect() as db:
            db.execute('DELETE FROM challenges')
        challenge = self.code(purpose='reset')
        self.api.handle('POST', '/auth/reset', {'phone': '0912345678', 'password': 'newpassword123', 'challenge': challenge['challenge'], 'code': challenge['developmentCode']})
        with self.assertRaises(ApiError):
            self.api.handle('GET', '/auth/me', {}, session['token'])
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/auth/login', {'phone': '0912345678', 'password': 'password123'})
        new_session = self.api.handle('POST', '/auth/login', {'phone': '0912345678', 'password': 'newpassword123'})
        self.api.handle('POST', '/auth/logout', {}, new_session['token'])
        with self.assertRaises(ApiError):
            self.api.handle('GET', '/auth/me', {}, new_session['token'])

    def test_login_and_code_rate_limits(self):
        self.register()
        self.code()
        with self.assertRaises(ApiError) as error:
            self.code()
        self.assertEqual(error.exception.status, 429)
        for _ in range(5):
            with self.assertRaises(ApiError):
                self.api.handle('POST', '/auth/login', {'phone': '0912345678', 'password': 'wrongpassword'})
        with self.assertRaises(ApiError) as error:
            self.api.handle('POST', '/auth/login', {'phone': '0912345678', 'password': 'password123'})
        self.assertEqual(error.exception.status, 429)

    def test_single_listing_update_does_not_overwrite_other_listings(self):
        session = self.register()
        draft = {'id': 'a', 'fields': {}, 'status': 'draft', 'shared': False,
                 'publicPhone': False, 'photos': [], 'amenities': []}
        self.api.handle('PUT', '/listings/a', {'listing': draft}, session['token'])
        other = copy.deepcopy(draft)
        other['id'] = 'b'
        self.api.handle('PUT', '/listings/b', {'listing': other}, session['token'])
        draft['fields']['title'] = 'Đã sửa'
        draft['revision'] = 1
        self.api.handle('PUT', '/listings/a', {'listing': draft}, session['token'])
        listings = self.api.handle('GET', '/listings', {}, session['token'])['listings']
        self.assertEqual(len(listings), 2)
        self.assertEqual(next(item for item in listings if item['id'] == 'a')['fields']['title'], 'Đã sửa')

    def test_http_registration_login_and_draft_round_trip(self):
        server = ThreadingHTTPServer(('127.0.0.1', 0), Handler)
        server.database = self.api
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        base = f'http://127.0.0.1:{server.server_port}'
        def request(method, path, data=None, token=None):
            headers = {'Content-Type': 'application/json'}
            if token:
                headers['Authorization'] = 'Bearer ' + token
            body = json.dumps(data, ensure_ascii=False).encode() if data is not None else None
            with urlopen(Request(base + path, data=body, method=method, headers=headers), timeout=10) as result:
                return json.loads(result.read())
        try:
            self.assertTrue(request('GET', '/health')['ok'])
            challenge = request('POST', '/auth/code', {'phone': '0912345678', 'purpose': 'register'})
            session = request('POST', '/auth/register', {'name': 'Sinh viên kiểm thử', 'phone': '0912345678', 'password': 'password123', 'challenge': challenge['challenge'], 'code': challenge['developmentCode']})
            token = session['token']
            draft = {'id': 'http-draft', 'fields': {'title': 'Phòng thử nghiệm'}, 'status': 'draft', 'shared': False, 'publicPhone': False, 'photos': [], 'amenities': []}
            request('PUT', '/listings/http-draft', {'listing': draft}, token)
            draft.update(latitude=None, longitude=None, revision=1, reviewReason='')
            request('POST', '/auth/logout', token=token)
            with self.assertRaises(HTTPError) as error:
                request('GET', '/listings', token=token)
            self.assertEqual(error.exception.code, 401)
            session = request('POST', '/auth/login', {'phone': '0912345678', 'password': 'password123'})
            self.assertEqual(request('GET', '/listings', token=session['token'])['listings'], [draft])
        finally:
            server.shutdown()
            server.server_close()
            thread.join()


if __name__ == '__main__':
    unittest.main()
