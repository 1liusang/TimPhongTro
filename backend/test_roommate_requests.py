import json
import tempfile
import unittest
from datetime import date, timedelta
from pathlib import Path

from server import ApiError, Database
from test_moderation import valid_listing


class RoommateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'test.sqlite3'
        self.api = Database(self.path)
        self.owner = self.register('0912345678')
        self.seeker = self.register('0987654321')
        self.other = self.register('0900000000')
        with self.api.connect() as db:
            db.execute("UPDATE users SET role='admin' WHERE id=?", (self.other['user']['id'],))
        listing = valid_listing()
        listing['shared'] = True
        listing['fields'].update(slots='1', roommates='Một sinh viên đang ở', sharingCosts='Chia đều theo người', availableDate=date.today().isoformat())
        self.api.handle('PUT', '/listings/room-1', {'listing': listing}, self.owner['token'])
        self.api.handle('POST', '/admin/review', {'ownerId': self.owner['user']['id'], 'listingId': 'room-1', 'action': 'approve', 'revision': 1}, self.other['token'])
        self.room_id = self.owner['user']['id'] + ':room-1'
        self.body = {'roomId': self.room_id, 'clientId': 'r1', 'introduction': 'Mình là sinh viên, gọn gàng và có giờ sinh hoạt phù hợp.', 'moveDate': (date.today() + timedelta(days=1)).isoformat()}

    def tearDown(self):
        self.temp.cleanup()

    def register(self, phone):
        code = self.api.handle('POST', '/auth/code', {'phone': phone, 'purpose': 'register'})
        return self.api.handle('POST', '/auth/register', {'name': phone, 'phone': phone, 'password': 'password123', 'challenge': code['challenge'], 'code': code['developmentCode']})

    def call(self, method, path, data=None, who=None):
        return self.api.handle(method, path, data or {}, (who or self.seeker)['token'])

    def send(self, body=None, who=None):
        return self.call('POST', '/roommate-requests', body or self.body, who)['request']

    def act(self, item, action, who=None):
        return self.call('POST', '/roommate-requests/' + item['id'], {'action': action, 'revision': item['revision']}, who)

    def test_request_is_persistent_idempotent_and_visible_only_to_two_participants(self):
        request = self.send()
        self.assertEqual(request['status'], 'pending')
        self.assertEqual(self.send()['id'], request['id'])
        notices = self.call('GET', '/notifications', who=self.owner)['notifications']
        self.assertEqual(len([item for item in notices if item['kind'] == 'roommate']), 1)
        reopened = Database(self.path)
        self.assertEqual(reopened.handle('GET', '/roommate-requests', {}, self.owner['token'])['requests'][0]['introduction'], self.body['introduction'])
        self.assertEqual(self.call('GET', '/roommate-requests', who=self.other)['requests'], [])
        self.assertNotIn('phone', request['room']['fields'])
        with self.assertRaises(ApiError):
            self.send({**self.body, 'clientId': 'duplicate'})
        with self.assertRaises(ApiError):
            self.send({**self.body, 'introduction': 'Giới thiệu thay đổi và không trùng yêu cầu ban đầu.'})

    def test_only_owner_can_accept_and_acceptance_opens_chat_without_reserving_slots(self):
        request = self.send()
        with self.assertRaises(ApiError):
            self.act(request, 'accept')
        with self.assertRaises(ApiError) as error:
            self.act(request, 'accept', self.other)
        self.assertEqual(error.exception.status, 403)
        result = self.act(request, 'accept', self.owner)
        self.assertEqual(result['request']['status'], 'accepted')
        conversation = result['conversation']
        self.assertEqual(self.call('GET', '/conversations/' + conversation['id'] + '/messages')['messages'], [])
        reopened_chat = self.call('POST', '/roommate-requests/' + request['id'] + '/conversation')['conversation']
        self.assertEqual(reopened_chat['id'], conversation['id'])
        listing = self.call('GET', '/listings', who=self.owner)['listings'][0]
        self.assertEqual(listing['fields']['slots'], '1')
        self.assertEqual(listing['status'], 'approved')
        with self.assertRaises(ApiError):
            self.act(request, 'reject', self.owner)

    def test_rejection_and_withdrawal_allow_a_new_request_with_a_new_send_id(self):
        first = self.send()
        self.assertEqual(self.act(first, 'reject', self.owner)['request']['status'], 'rejected')
        second = self.send({**self.body, 'clientId': 'r2'})
        with self.assertRaises(ApiError):
            self.act(second, 'withdraw', self.owner)
        self.assertEqual(self.act(second, 'withdraw')['request']['status'], 'withdrawn')
        third = self.send({**self.body, 'clientId': 'r3'})
        self.assertNotEqual(third['id'], second['id'])

    def test_withdrawing_after_acceptance_keeps_the_existing_chat(self):
        request = self.send()
        result = self.act(request, 'accept', self.owner)
        accepted = result['request']
        withdrawn = self.act(accepted, 'withdraw')['request']
        self.assertEqual(withdrawn['status'], 'withdrawn')
        conversations = self.call('GET', '/conversations')['conversations']
        self.assertEqual(conversations[0]['id'], result['conversation']['id'])
        with self.assertRaises(ApiError):
            self.act(accepted, 'withdraw')

    def test_closed_listing_stops_new_requests_and_pending_acceptance_but_keeps_history(self):
        first = self.send()
        second = self.send(who=self.other)
        accepted = self.act(first, 'accept', self.owner)
        self.call('POST', '/listings/room-1/state', {'revision': 2, 'action': 'close'}, self.owner)
        with self.assertRaises(ApiError):
            self.act(second, 'accept', self.owner)
        self.assertFalse(self.call('GET', '/roommate-requests')['requests'][0]['available'])
        self.assertEqual(self.call('POST', '/roommate-requests/' + first['id'] + '/conversation')['conversation']['id'], accepted['conversation']['id'])
        self.assertEqual(self.act(second, 'reject', self.owner)['request']['status'], 'rejected')
        with self.assertRaises(ApiError):
            self.send({**self.body, 'clientId': 'r2'}, self.other)

    def test_self_requests_bad_dates_and_short_introductions_are_rejected(self):
        with self.assertRaises(ApiError):
            self.send(who=self.owner)
        for body in [{**self.body, 'introduction': 'Quá ngắn'}, {**self.body, 'moveDate': 'not-a-date'}, {**self.body, 'moveDate': (date.today() - timedelta(days=1)).isoformat()}]:
            with self.assertRaises(ApiError):
                self.send(body)
        pending = self.send()
        with self.api.connect() as db:
            row = db.execute('SELECT payload FROM listings').fetchone()
            payload = json.loads(row['payload'])
            payload['fields']['availableDate'] = (date.today() + timedelta(days=10)).isoformat()
            db.execute('UPDATE listings SET payload=?', (json.dumps(payload),))
        with self.assertRaises(ApiError):
            self.send({**self.body, 'clientId': 'changed-date'})
        with self.assertRaises(ApiError):
            self.act(pending, 'accept', self.owner)

    def test_non_shared_rooms_do_not_accept_roommate_requests(self):
        with self.api.connect() as db:
            row = db.execute('SELECT payload FROM listings').fetchone()
            payload = json.loads(row['payload'])
            payload['shared'] = False
            db.execute('UPDATE listings SET payload=?', (json.dumps(payload),))
        with self.assertRaises(ApiError):
            self.send()

    def test_public_profile_whitelist_hides_phone_password_role_and_requires_participation(self):
        self.call('PUT', '/profile', {'name': 'Sinh viên kiểm thử', 'school': 'Đại học thử nghiệm', 'introduction': 'Mình thích đọc sách và sống gọn gàng.', 'role': 'admin', 'phone': '0999999999', 'revision': 0})
        request = self.send()
        profile = self.call('GET', '/roommate-requests/' + request['id'] + '/profile', who=self.owner)['profile']
        self.assertEqual(set(profile), {'id', 'name', 'school', 'introduction', 'avatar', 'joinedAt'})
        self.assertEqual(profile['school'], 'Đại học thử nghiệm')
        self.call('PUT', '/profile-privacy', {'revision': 0, 'preferences': {
            'showAvatar': False, 'showSchool': False, 'showIntroduction': False, 'allowListingPhone': True}})
        hidden = self.call('GET', '/roommate-requests/' + request['id'] + '/profile', who=self.owner)['profile']
        self.assertEqual(hidden['school'], '')
        self.assertEqual(hidden['introduction'], '')
        self.assertEqual(self.call('GET', '/profile')['profile']['school'], 'Đại học thử nghiệm')
        user = self.call('GET', '/auth/me')['user']
        self.assertEqual(user['phone'], '0987654321')
        self.assertEqual(user['role'], 'user')
        with self.assertRaises(ApiError) as error:
            self.call('GET', '/roommate-requests/' + request['id'] + '/profile', who=self.other)
        self.assertEqual(error.exception.status, 403)
        with self.assertRaises(ApiError):
            self.call('PUT', '/profile', {'name': 'x', 'school': 'Trường', 'introduction': ''})


if __name__ == '__main__':
    unittest.main()
