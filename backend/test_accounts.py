import json
import subprocess
import sys
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path

from server import ApiError, Database
from test_moderation import valid_listing
from user_preferences import NOTIFICATION_KEYS


class AccountTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'accounts.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        self.phone = '0912345678'
        salt = '00' * 16
        password = self.api.password('password123', salt)
        with self.api.connect() as db:
            for uid, phone in (('owner', self.phone), ('viewer', '0987654321'), ('admin', '0900000000'), ('second', '0900000001')):
                db.execute('INSERT INTO users (id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                           (uid, uid, phone, salt, password, 'admin' if uid in ('admin', 'second') else 'user'))
                self.tokens[uid] = self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']
        self.listing = valid_listing()
        self.call('PUT', '/listings/room-1', {'listing': self.listing}, 'owner')
        self.call('POST', '/admin/review', {'ownerId': 'owner', 'listingId': 'room-1', 'revision': 1, 'action': 'approve'})

    def tearDown(self):
        self.temp.cleanup()

    def call(self, method, path, data=None, who='admin'):
        return self.api.handle(method, path, data or {}, self.tokens[who])

    def act(self, action, revision=0, client='decision', who='admin'):
        return self.call('POST', '/admin/accounts/owner', {'clientId': client, 'action': action,
                         'revision': revision, 'reason': 'Đã kiểm tra thông tin và xử lý theo quy định.'}, who)

    def test_management_requires_admin_and_protects_self_and_other_admins(self):
        for path in ('/admin/accounts', '/admin/accounts/owner'):
            with self.assertRaises(ApiError) as error:
                self.call('GET', path, who='viewer')
            self.assertEqual(error.exception.status, 403)
        with self.assertRaises(ApiError):
            self.act('lock', who='viewer')
        for uid in ('admin', 'second'):
            with self.assertRaises(ApiError) as error:
                self.call('POST', '/admin/accounts/' + uid, {'clientId': uid, 'action': 'lock', 'revision': 0, 'reason': 'not permitted'})
            self.assertEqual(error.exception.status, 403)
        account = self.call('GET', '/admin/accounts/admin')['account']
        self.assertFalse(account['canManage'])
        for secret in ('password', 'salt', 'token', 'digest', 'avatar', 'profile_privacy'):
            self.assertNotIn(secret, account)

    def test_warning_is_idempotent_private_audited_and_notifies_target_once(self):
        self.call('PUT', '/notification-preferences', {'revision': 0, 'preferences': {key: False for key in NOTIFICATION_KEYS}}, 'owner')
        first = self.act('warn')['account']
        repeated = self.act('warn')['account']
        self.assertEqual(first['revision'], repeated['revision'])
        self.assertEqual(len(repeated['events']), 1)
        self.assertTrue(self.call('GET', '/auth/me', who='owner'))
        own = self.call('GET', '/account-status', who='owner')
        self.assertEqual(len(own['events']), 1)
        self.assertEqual(own['events'][0]['adminName'], 'Ban quản trị')
        self.assertNotIn('admin_id', own['events'][0])
        self.assertEqual(self.call('GET', '/account-status', who='viewer')['events'], [])
        notifications = self.call('GET', '/notifications', who='owner')['notifications']
        self.assertEqual(len([n for n in notifications if n['kind'] == 'account']), 1)
        with self.assertRaises(ApiError):
            self.act('lock')  # same client, different decision
        with self.assertRaises(ApiError):
            self.act('warn', client='stale')
        self.api = Database(self.path)
        self.assertEqual(len(self.call('GET', '/admin/accounts/owner')['account']['events']), 1)

    def test_lock_hides_public_content_revokes_old_sessions_and_unlock_keeps_them_revoked(self):
        self.call('PUT', '/saved-rooms', {'roomId': 'owner:room-1', 'saved': True}, 'viewer')
        self.act('lock')
        self.assertEqual(self.api.handle('GET', '/rooms', {})['rooms'], [])
        with self.assertRaises(ApiError):
            self.api.handle('GET', '/public-profiles/owner', {})
        with self.assertRaises(ApiError) as error:
            self.call('GET', '/auth/me', who='owner')
        self.assertEqual(error.exception.status, 401)
        self.assertIn('đang bị khóa', error.exception.message)
        with self.assertRaises(ApiError) as error:
            self.api.handle('POST', '/auth/login', {'phone': self.phone, 'password': 'password123'})
        self.assertEqual(error.exception.status, 403)
        saved = self.call('GET', '/saved-rooms', who='viewer')['savedRooms'][0]
        self.assertIsNone(saved['room'])
        self.assertEqual(saved['status'], 'unavailable')
        self.act('unlock', revision=1, client='unlock')
        self.assertEqual(len(self.api.handle('GET', '/rooms', {})['rooms']), 1)
        with self.assertRaises(ApiError):
            self.call('GET', '/auth/me', who='owner')
        session = self.api.handle('POST', '/auth/login', {'phone': self.phone, 'password': 'password123'})
        self.assertTrue(self.api.handle('GET', '/auth/me', {}, session['token']))
        self.assertEqual(len(self.api.handle('GET', '/account-status', {}, session['token'])['events']), 2)

    def test_lock_preserves_listing_states_chat_and_appointments_and_prevents_new_contact(self):
        private = valid_listing()
        private.update(id='draft', status='draft', photos=[])
        self.call('PUT', '/listings/draft', {'listing': private}, 'owner')
        cid = self.call('POST', '/conversations', {'roomId': 'owner:room-1'}, 'viewer')['conversation']['id']
        self.call('POST', '/conversations/' + cid + '/messages', {'clientId': 'old', 'text': 'Lịch sử cũ'}, 'viewer')
        appointment = self.call('POST', '/appointments', {'clientId': 'old', 'roomId': 'owner:room-1',
            'startsAt': (datetime.now(timezone.utc) + timedelta(days=1)).isoformat(), 'phone': '0987654321'}, 'viewer')['appointment']
        self.act('lock')
        history = self.call('GET', '/conversations/' + cid + '/messages', who='viewer')
        self.assertEqual(len(history['messages']), 1)
        self.assertFalse(history['conversation']['canMessage'])
        with self.assertRaises(ApiError):
            self.call('POST', '/conversations/' + cid + '/messages', {'clientId': 'new', 'text': 'new'}, 'viewer')
        with self.assertRaises(ApiError):
            self.call('POST', '/conversations', {'roomId': 'owner:room-1'}, 'viewer')
        self.call('POST', '/appointments/' + appointment['id'], {'action': 'cancel', 'revision': 1}, 'viewer')
        with self.api.connect() as db:
            states = {r['id']: json.loads(r['payload'])['status'] for r in db.execute('SELECT * FROM listings WHERE user_id=?', ('owner',))}
            self.assertEqual(states, {'room-1': 'approved', 'draft': 'draft'})
        self.act('unlock', revision=1, client='unlock')
        self.assertEqual(len(self.api.handle('GET', '/rooms', {})['rooms']), 1)

    def test_reset_password_does_not_bypass_lock(self):
        self.act('lock')
        challenge = self.api.handle('POST', '/auth/code', {'phone': self.phone, 'purpose': 'reset'})
        self.api.handle('POST', '/auth/reset', {'phone': self.phone, 'password': 'newpassword123', 'challenge': challenge['challenge'], 'code': challenge['developmentCode']})
        with self.assertRaises(ApiError) as error:
            self.api.handle('POST', '/auth/login', {'phone': self.phone, 'password': 'newpassword123'})
        self.assertEqual(error.exception.status, 403)
        self.assertEqual(self.call('GET', '/admin/accounts/owner')['account']['status'], 'locked')

    def test_concurrent_decisions_and_filters_are_consistent(self):
        def lock(who):
            try:
                self.act('lock', who=who)
                return 200
            except ApiError as error:
                return error.status
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(lock, ('admin', 'second')))
        self.assertEqual(sorted(results), [200, 409])
        self.assertEqual(len(self.call('GET', '/admin/accounts/owner')['account']['events']), 1)
        filtered = self.call('GET', '/admin/accounts?status=locked&q=091234')
        self.assertEqual(filtered['total'], 1)
        self.assertEqual(filtered['accounts'][0]['id'], 'owner')
        self.assertEqual(self.call('GET', '/admin/accounts?q=%25')['total'], 0)
        for path in ('/admin/accounts?status=wrong', '/admin/accounts?offset=-1'):
            with self.assertRaises(ApiError):
                self.call('GET', path)

    def test_decision_requires_valid_reason_revision_and_supported_action(self):
        for data in ({'action': 'lock', 'reason': ''}, {'action': 'promote', 'reason': 'invalid'},
                     {'action': 'lock', 'reason': 'invalid', 'revision': True}):
            with self.assertRaises(ApiError):
                self.call('POST', '/admin/accounts/owner', {'clientId': 'x', 'revision': 0, **data})
        self.assertEqual(self.call('GET', '/admin/accounts/owner')['account']['events'], [])

    def test_cli_cannot_promote_a_locked_account_into_an_unmanageable_admin(self):
        self.act('lock')
        command = [sys.executable, str(Path(__file__).with_name('manage.py')), '--db', str(self.path), 'grant-admin', '--phone', self.phone]
        result = subprocess.run(command, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Unlock this account', result.stderr)
        self.assertEqual(self.call('GET', '/admin/accounts/owner')['account']['role'], 'user')
        self.act('unlock', revision=1, client='unlock')
        result = subprocess.run(command, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.call('GET', '/admin/accounts/owner')['account']['role'], 'admin')
