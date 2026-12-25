import tempfile
import unittest
from datetime import datetime, timedelta, timezone, date
from pathlib import Path

from server import ApiError, Database
from test_moderation import valid_listing, PHOTO


class ChatSafetyTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'safety.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        with self.api.connect() as db:
            for uid in ('owner', 'seeker', 'admin', 'outsider'):
                db.execute('INSERT INTO users (id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                           (uid, uid, uid, '', '', 'admin' if uid == 'admin' else 'user'))
                self.tokens[uid] = self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']
        for listing_id in ('room-1', 'room-2'):
            listing = valid_listing()
            listing.update(id=listing_id, shared=True)
            listing['fields'].update(availableDate=date.today().isoformat(), slots='2', roommates='Sinh viên', sharingCosts='Chia đều')
            self.call('PUT', '/listings/' + listing_id, {'listing': listing}, 'owner')
            self.call('POST', '/admin/review', {'ownerId': 'owner', 'listingId': listing_id, 'revision': 1, 'action': 'approve'}, 'admin')
        self.conversation = self.call('POST', '/conversations', {'roomId': 'owner:room-1'})['conversation']
        self.cid = self.conversation['id']
        self.base = '/conversations/' + self.cid
        self.sent = self.call('POST', self.base + '/messages', {'clientId': 'evidence', 'text': 'Nội dung cần báo cáo', 'image': PHOTO}, 'owner')['message']

    def tearDown(self):
        self.temp.cleanup()

    def call(self, method, path, data=None, who='seeker'):
        return self.api.handle(method, path, data or {}, self.tokens[who])

    def report_body(self, **changes):
        return {'conversationId': self.cid, 'clientId': 'report-1', 'category': 'harassment',
                'description': 'Người này liên tục gửi nội dung quấy rối tôi.',
                'messageIds': [self.sent['id']], **changes}

    def test_block_is_persistent_pair_wide_and_bilateral_but_preserves_history(self):
        second = self.call('POST', '/conversations', {'roomId': 'owner:room-2'})['conversation']
        self.call('POST', self.base + '/block', {'blocked': True})
        self.api = Database(self.path)
        self.assertTrue(self.call('GET', self.base + '/messages')['conversation']['blockedByMe'])
        self.assertFalse(self.call('GET', self.base + '/messages', who='owner')['conversation']['canMessage'])
        for cid in (self.cid, second['id']):
            for who in ('owner', 'seeker'):
                with self.assertRaises(ApiError) as error:
                    self.call('POST', '/conversations/' + cid + '/messages', {'clientId': who, 'text': 'new'}, who)
                self.assertEqual(error.exception.status, 403)
        self.assertEqual(len(self.call('GET', self.base + '/messages')['messages']), 1)
        # A retry of an acknowledged message is harmless and stays idempotent.
        retry = self.call('POST', self.base + '/messages', {'clientId': 'evidence', 'text': 'Nội dung cần báo cáo', 'image': PHOTO}, 'owner')
        self.assertEqual(retry['message']['id'], self.sent['id'])
        self.call('POST', self.base + '/block', {'blocked': True}, 'owner')
        self.call('POST', self.base + '/block', {'blocked': False})
        self.assertFalse(self.call('GET', self.base + '/messages')['conversation']['canMessage'])
        self.call('POST', self.base + '/block', {'blocked': False}, 'owner')
        self.call('POST', self.base + '/messages', {'clientId': 'unblocked', 'text': 'new'})

    def test_block_rejects_new_requests_and_keeps_existing_appointment_cancellable(self):
        body = {'roomId': 'owner:room-1', 'clientId': 'appointment', 'phone': '0912345678',
                'startsAt': (datetime.now(timezone.utc) + timedelta(days=1)).isoformat()}
        appointment = self.call('POST', '/appointments', body)['appointment']
        self.call('POST', self.base + '/block', {'blocked': True}, 'owner')
        with self.assertRaises(ApiError):
            self.call('POST', '/appointments', {**body, 'clientId': 'new'})
        with self.assertRaises(ApiError):
            self.call('POST', '/roommate-requests', {'roomId': 'owner:room-1', 'clientId': 'new',
                'introduction': 'Tôi muốn ở ghép cùng các bạn sinh viên.', 'moveDate': date.today().isoformat()})
        cancelled = self.call('POST', '/appointments/' + appointment['id'], {'action': 'cancel', 'revision': appointment['revision']})
        self.assertEqual(cancelled['appointment']['status'], 'cancelled')
        # Opening an existing thread remains possible to read or unblock.
        self.assertEqual(self.call('POST', '/conversations', {'roomId': 'owner:room-1'})['conversation']['id'], self.cid)

    def test_only_participants_can_block_and_other_accounts_are_unaffected(self):
        for who in ('outsider', 'admin'):
            with self.assertRaises(ApiError) as error:
                self.call('POST', self.base + '/block', {'blocked': True}, who)
            self.assertEqual(error.exception.status, 403)
        with self.assertRaises(ApiError):
            self.call('POST', self.base + '/block', {'blocked': 1})
        self.call('POST', self.base + '/block', {'blocked': True})
        # No existing thread for a second listing: pair block also prevents creating it.
        with self.assertRaises(ApiError):
            self.call('POST', '/conversations', {'roomId': 'owner:room-2'})
        self.call('POST', '/conversations', {'roomId': 'owner:room-2'}, 'outsider')

    def test_reports_share_only_selected_snapshot_and_are_private_idempotent(self):
        self.call('POST', self.base + '/messages', {'clientId': 'private', 'text': 'Tin riêng không được chọn'}, 'owner')
        self.call('POST', self.base + '/block', {'blocked': True})
        report = self.call('POST', '/chat-reports', self.report_body())['report']
        retry = self.call('POST', '/chat-reports', self.report_body())['report']
        self.assertEqual(report['id'], retry['id'])
        self.assertEqual(len(self.call('GET', '/chat-reports')['reports']), 1)
        self.assertEqual(self.call('GET', '/chat-reports', who='owner')['reports'], [])
        self.assertEqual(len(self.call('GET', '/admin/chat-reports', who='admin')['reports']), 1)
        detail = self.call('GET', '/admin/chat-reports/' + report['id'], who='admin')['report']
        self.assertEqual([m['id'] for m in detail['evidence']], [self.sent['id']])
        self.assertEqual(detail['evidence'][0]['image'], PHOTO)
        self.assertNotIn('Tin riêng không được chọn', str(detail))
        self.assertNotIn('evidence', self.call('GET', '/admin/chat-reports', who='admin')['reports'][0])
        for who in ('owner', 'outsider'):
            with self.assertRaises(ApiError):
                self.call('GET', '/chat-reports/' + report['id'], who=who)
        with self.api.connect() as db:
            db.execute("UPDATE users SET role='admin' WHERE id='owner'")
        self.assertEqual(self.call('GET', '/admin/chat-reports', who='owner')['reports'], [])
        with self.assertRaises(ApiError):
            self.call('GET', '/admin/chat-reports/' + report['id'], who='owner')
        with self.assertRaises(ApiError):
            self.call('GET', self.base + '/messages', who='admin')
        with self.assertRaises(ApiError):
            self.call('POST', '/chat-reports', self.report_body(clientId='another'))
        with self.assertRaises(ApiError):
            self.call('POST', '/chat-reports', self.report_body(category='scam'))
        self.api = Database(self.path)
        self.assertEqual(len(self.call('GET', '/chat-reports/' + report['id'])['report']['evidence']), 1)

    def test_invalid_or_foreign_evidence_and_unauthorized_report_are_rejected(self):
        mine = self.call('POST', self.base + '/messages', {'clientId': 'mine', 'text': 'own message'})['message']
        second = self.call('POST', '/conversations', {'roomId': 'owner:room-2'})['conversation']
        foreign = self.call('POST', '/conversations/' + second['id'] + '/messages', {'clientId': 'foreign', 'text': 'elsewhere'}, 'owner')['message']
        for ids in ([], [mine['id']], [foreign['id']], [True], [self.sent['id']] * 2, [9999]):
            with self.subTest(ids=ids), self.assertRaises(ApiError):
                self.call('POST', '/chat-reports', self.report_body(messageIds=ids))
        with self.assertRaises(ApiError):
            self.call('POST', '/chat-reports', self.report_body(), 'outsider')
        with self.assertRaises(ApiError):
            self.call('POST', '/chat-reports', self.report_body(description='short'))
        self.assertEqual(self.call('GET', '/chat-reports')['reports'], [])

    def test_only_unrelated_admin_can_review_once_with_reason_and_revision(self):
        report = self.call('POST', '/chat-reports', self.report_body())['report']
        path = '/admin/chat-reports/' + report['id']
        body = {'revision': report['revision'], 'action': 'resolved', 'feedback': 'Đã xem bằng chứng và ghi nhận vi phạm.'}
        with self.assertRaises(ApiError):
            self.call('POST', path, body)
        with self.assertRaises(ApiError):
            self.call('POST', path, {**body, 'feedback': ''}, 'admin')
        with self.assertRaises(ApiError):
            self.call('POST', path, {**body, 'revision': 0}, 'admin')
        with self.api.connect() as db:
            db.execute("UPDATE users SET role='admin' WHERE id='seeker'")
        with self.assertRaises(ApiError):
            self.call('POST', path, body)
        result = self.call('POST', path, body, 'admin')['report']
        self.assertEqual(result['status'], 'resolved')
        self.assertEqual(self.call('GET', '/chat-reports/' + report['id'])['report']['feedback'], body['feedback'])
        with self.assertRaises(ApiError):
            self.call('POST', path, body, 'admin')
        with self.api.connect() as db:
            self.assertEqual(db.execute('SELECT COUNT(*) FROM chat_report_reviews').fetchone()[0], 1)
