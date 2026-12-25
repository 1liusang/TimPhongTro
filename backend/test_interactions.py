import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

from server import ApiError, Database
from test_moderation import valid_listing, PHOTO


class InteractionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'test.sqlite3'
        self.api = Database(self.path)
        self.owner = self.register('0912345678')
        self.seeker = self.register('0987654321')
        self.other = self.register('0900000000')
        with self.api.connect() as db:
            db.execute("UPDATE users SET role='admin' WHERE id=?", (self.other['user']['id'],))
        self.api.handle('PUT', '/listings/room-1', {'listing': valid_listing()}, self.owner['token'])
        self.api.handle('POST', '/admin/review', {'ownerId': self.owner['user']['id'], 'listingId': 'room-1', 'revision': 1, 'action': 'approve'}, self.other['token'])
        self.room_id = self.owner['user']['id'] + ':room-1'
        self.starts = datetime.now(timezone.utc).replace(microsecond=0) + timedelta(hours=3)

    def tearDown(self):
        self.temp.cleanup()

    def register(self, phone):
        code = self.api.handle('POST', '/auth/code', {'phone': phone, 'purpose': 'register'})
        return self.api.handle('POST', '/auth/register', {'name': phone, 'phone': phone,
            'password': 'password123', 'challenge': code['challenge'], 'code': code['developmentCode']})

    def call(self, method, path, data=None, who=None):
        return self.api.handle(method, path, data or {}, (who or self.seeker)['token'])

    def conversation(self):
        return self.call('POST', '/conversations', {'roomId': self.room_id})['conversation']

    def test_notifications_are_private_persistent_idempotent_and_read_per_account(self):
        item = self.book()
        self.book()
        notifications = self.call('GET', '/notifications', who=self.owner)['notifications']
        requests = [entry for entry in notifications if entry['kind'] == 'appointment']
        self.assertEqual(len(requests), 1)
        self.assertEqual(requests[0]['targetId'], item['id'])
        self.assertFalse(requests[0]['read'])
        self.assertEqual(self.call('GET', '/notifications', who=self.other)['notifications'], [])
        with self.assertRaises(ApiError) as error:
            self.call('POST', '/notifications', {'id': requests[0]['id']})
        self.assertEqual(error.exception.status, 404)
        self.act(item, 'confirm', self.owner)
        received = self.call('GET', '/notifications')['notifications']
        self.assertEqual({entry['targetId'] for entry in received}, {item['id']})
        self.assertEqual(len(received), 2)  # confirmation and one reminder
        self.assertEqual(len(self.call('GET', '/notifications')['notifications']), 2)
        self.call('POST', '/notifications', {'all': True, 'throughId': received[0]['id']})
        self.api = Database(self.path)
        self.assertTrue(all(entry['read'] for entry in self.call('GET', '/notifications')['notifications']))
        self.assertFalse(self.call('GET', '/notifications', who=self.owner)['notifications'][0]['read'])

    def book(self, who=None, client_id='request-1', starts=None):
        return self.call('POST', '/appointments', {'roomId': self.room_id, 'clientId': client_id,
            'startsAt': (starts or self.starts).isoformat(), 'phone': '0987654321', 'note': 'Sau giờ học'}, who)['appointment']

    def act(self, item, action, who=None, starts=None):
        return self.call('POST', '/appointments/' + item['id'], {'revision': item['revision'], 'action': action,
            'startsAt': (starts or self.starts).isoformat()}, who)['appointment']

    def test_conversation_is_unique_messages_persist_and_unread_is_per_participant(self):
        conversation = self.conversation()
        self.assertEqual(self.conversation()['id'], conversation['id'])
        path = '/conversations/' + conversation['id']
        self.assertEqual(self.call('GET', path + '/messages')['messages'], [])
        sent = self.call('POST', path + '/messages', {'clientId': 'm1', 'text': 'Phòng còn không?'})['message']
        self.assertTrue(sent['isMe'])
        self.assertEqual(self.call('GET', '/conversations', who=self.owner)['conversations'][0]['unread'], 1)
        reopened = Database(self.path)
        received = reopened.handle('GET', path + '/messages', {}, self.owner['token'])['messages']
        self.assertFalse(received[0]['isMe'])
        self.assertEqual(received[0]['text'], 'Phòng còn không?')
        self.call('POST', path + '/read', {'lastId': sent['id']}, self.owner)
        self.assertEqual(self.call('GET', '/conversations', who=self.owner)['conversations'][0]['unread'], 0)

    def test_nonparticipants_including_admin_cannot_read_or_send_messages(self):
        conversation = self.conversation()
        path = '/conversations/' + conversation['id']
        self.assertEqual(self.call('GET', '/conversations', who=self.other)['conversations'], [])
        for method, suffix, body in [('GET', '/messages', {}), ('POST', '/messages', {'clientId': 'x', 'text': 'x'}), ('POST', '/read', {'lastId': 10})]:
            with self.assertRaises(ApiError) as error:
                self.call(method, path + suffix, body, self.other)
            self.assertEqual(error.exception.status, 403)

    def test_retries_do_not_duplicate_text_or_images(self):
        path = '/conversations/' + self.conversation()['id'] + '/messages'
        body = {'clientId': 'retry', 'text': 'Ảnh phòng', 'image': PHOTO}
        first = self.call('POST', path, body)['message']
        self.assertEqual(self.call('POST', path, body)['message']['id'], first['id'])
        self.assertEqual(len(self.call('GET', path)['messages']), 1)
        with self.assertRaises(ApiError):
            self.call('POST', path, {**body, 'text': 'Nội dung khác'})
        for invalid in [{'clientId': 'bad', 'text': ''}, {'clientId': 'bad', 'text': 'x' * 2001}, {'clientId': 'bad', 'image': 'bm90IGFuIGltYWdl'}]:
            with self.assertRaises(ApiError):
                self.call('POST', path, invalid)

    def test_booking_is_idempotent_private_and_only_owner_can_confirm(self):
        appointment = self.book()
        self.assertEqual(self.book()['id'], appointment['id'])
        self.assertEqual(appointment['status'], 'pending')
        self.assertEqual(len(self.call('GET', '/appointments', who=self.owner)['appointments']), 1)
        self.assertEqual(self.call('GET', '/appointments', who=self.other)['appointments'], [])
        with self.assertRaises(ApiError):
            self.act(appointment, 'confirm')
        with self.assertRaises(ApiError) as error:
            self.act(appointment, 'cancel', self.other)
        self.assertEqual(error.exception.status, 403)
        confirmed = self.act(appointment, 'confirm', self.owner)
        self.assertEqual(confirmed['status'], 'confirmed')
        with self.assertRaises(ApiError):
            self.act(appointment, 'cancel')
        cancelled = self.act(confirmed, 'cancel')
        self.assertEqual(cancelled['status'], 'cancelled')

    def test_reschedule_preserves_current_time_until_the_other_person_accepts(self):
        appointment = self.act(self.book(), 'confirm', self.owner)
        proposed_time = self.starts + timedelta(hours=2)
        proposed = self.act(appointment, 'propose', starts=proposed_time)
        self.assertEqual(proposed['startsAt'], appointment['startsAt'])
        self.assertIsNotNone(proposed['proposedAt'])
        with self.assertRaises(ApiError):
            self.act(proposed, 'acceptProposal')
        accepted = self.act(proposed, 'acceptProposal', self.owner)
        self.assertEqual(datetime.fromisoformat(accepted['startsAt']), proposed_time)
        self.assertIsNone(accepted['proposedAt'])
        again = self.act(accepted, 'propose', self.owner, self.starts + timedelta(hours=4))
        declined = self.act(again, 'rejectProposal')
        self.assertEqual(declined['startsAt'], accepted['startsAt'])

    def test_conflicting_appointments_cannot_both_be_confirmed(self):
        first = self.book()
        second = self.book(self.other, 'request-2')
        self.act(first, 'confirm', self.owner)
        with self.assertRaises(ApiError) as error:
            self.act(second, 'confirm', self.owner)
        self.assertEqual(error.exception.status, 409)
        with self.assertRaises(ApiError):
            self.book(client_id='another')

    def test_closing_listing_blocks_new_requests_but_preserves_existing_chat_and_confirmed_appointments(self):
        appointment = self.act(self.book(), 'confirm', self.owner)
        conversation = self.conversation()
        self.call('POST', '/listings/room-1/state', {'revision': 2, 'action': 'close'}, self.owner)
        with self.assertRaises(ApiError):
            self.book(self.other)
        with self.assertRaises(ApiError):
            self.call('POST', '/conversations', {'roomId': self.room_id}, self.other)
        self.call('POST', '/conversations/' + conversation['id'] + '/messages', {'clientId': 'after', 'text': 'Trao đổi lịch hẹn cũ'})
        self.assertEqual(self.call('GET', '/appointments')['appointments'][0]['status'], 'confirmed')
        thread = self.call('POST', '/appointments/' + appointment['id'] + '/conversation', who=self.owner)['conversation']
        self.assertEqual(thread['id'], conversation['id'])
        self.assertFalse(thread['available'])
        self.assertNotIn('phone', thread['room']['fields'])

    def test_past_times_self_booking_and_early_completion_are_rejected(self):
        with self.assertRaises(ApiError):
            self.book(starts=self.starts - timedelta(days=2))
        with self.assertRaises(ApiError):
            self.book(self.owner)
        appointment = self.act(self.book(), 'confirm', self.owner)
        with self.assertRaises(ApiError):
            self.act(appointment, 'complete', self.owner)
        with patch('interactions.time.time', return_value=self.starts.timestamp() + 60):
            completed = self.act(appointment, 'complete', self.owner)
        self.assertEqual(completed['status'], 'completed')


if __name__ == '__main__':
    unittest.main()
