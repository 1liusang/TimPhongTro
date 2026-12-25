import copy
import sqlite3
import tempfile
import unittest
from pathlib import Path

from server import ApiError, Database


PHOTO = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII='


def valid_listing():
    return {'id': 'room-1', 'fields': {
        'title': 'Phòng sáng gần trường đại học', 'address': '12 Nguyễn Văn Bảo',
        'area': '25', 'price': '2500000', 'availableDate': '2026-12-01',
        'description': 'Phòng thoáng có cửa sổ và nhà vệ sinh riêng.',
        'contactName': 'Sinh viên', 'phone': '0912345678', 'viewingTimes': 'Ghi chú riêng',
        'privateNote': 'Không được công khai'},
        'shared': False, 'publicPhone': False, 'latitude': 10.8, 'longitude': 106.7,
        'photos': [PHOTO], 'amenities': ['Máy lạnh'], 'status': 'pending'}


class ModerationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'test.sqlite3'
        self.api = Database(self.path)
        self.owner = self.register('0912345678')
        self.admin = self.register('0987654321')
        with self.api.connect() as db:
            db.execute("UPDATE users SET role='admin' WHERE id=?", (self.admin['user']['id'],))

    def tearDown(self):
        self.temp.cleanup()

    def register(self, phone):
        code = self.api.handle('POST', '/auth/code', {'phone': phone, 'purpose': 'register'})
        return self.api.handle('POST', '/auth/register', {'name': 'Sinh viên', 'phone': phone,
            'password': 'password123', 'role': 'admin', 'challenge': code['challenge'], 'code': code['developmentCode']})

    def save(self, item=None):
        return self.api.handle('PUT', '/listings/room-1', {'listing': item or valid_listing()}, self.owner['token'])

    def current(self):
        return self.api.handle('GET', '/listings', {}, self.owner['token'])['listings'][0]

    def queue(self):
        return self.api.handle('GET', '/admin/listings', {}, self.admin['token'])['listings']

    def review(self, action='approve', reason='', revision=None):
        return self.api.handle('POST', '/admin/review', {
            'ownerId': self.owner['user']['id'], 'listingId': 'room-1',
            'revision': self.current()['revision'] if revision is None else revision,
            'action': action, 'reason': reason}, self.admin['token'])

    def rooms(self):
        return self.api.handle('GET', '/rooms', {})['rooms']

    def test_only_admin_can_review_and_only_approved_rooms_are_public(self):
        self.assertEqual(self.owner['user']['role'], 'user')
        self.save()
        self.assertEqual(self.rooms(), [])
        with self.assertRaises(ApiError) as error:
            self.api.handle('GET', '/admin/listings', {}, self.owner['token'])
        self.assertEqual(error.exception.status, 403)
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/admin/review', {'ownerId': self.owner['user']['id'], 'listingId': 'room-1', 'revision': 1, 'action': 'approve'}, self.owner['token'])
        self.assertEqual(len(self.queue()), 1)
        self.review()
        notice, = self.api.handle('GET', '/notifications', {}, self.owner['token'])['notifications']
        self.assertEqual((notice['kind'], notice['targetId']), ('listing', 'room-1'))
        public = self.rooms()[0]
        self.assertEqual(public['fields']['title'], valid_listing()['fields']['title'])
        self.assertEqual(public['photos'], [PHOTO])
        self.assertNotIn('phone', public['fields'])
        self.assertNotIn('privateNote', public['fields'])
        self.assertNotIn('viewingTimes', public['fields'])
        self.assertNotIn('reviewReason', public)
        self.assertEqual(self.queue(), [])
        with self.api.connect() as db:
            self.assertEqual(db.execute('SELECT COUNT(*) FROM moderation_events').fetchone()[0], 1)

    def test_change_request_reason_survives_reload_and_resubmit_requires_reapproval(self):
        self.save()
        with self.assertRaises(ApiError):
            self.review('requestChanges', ' ')
        self.review('requestChanges', 'Bổ sung ảnh cửa sổ và thông tin chi phí.')
        item = self.current()
        self.assertEqual(item['status'], 'changesRequested')
        self.assertIn('cửa sổ', item['reviewReason'])
        self.assertEqual(self.rooms(), [])
        item['status'] = 'pending'
        item['publicPhone'] = True
        self.save(item)
        self.assertEqual(self.current()['reviewReason'], '')
        self.review()
        self.assertEqual(self.rooms()[0]['fields']['phone'], '0912345678')
        item = self.current()
        item['status'] = 'draft'
        self.save(item)
        self.assertEqual(self.rooms(), [])

    def test_stale_review_and_stale_owner_save_cannot_overwrite_new_content(self):
        self.save()
        old_revision = self.current()['revision']
        item = self.current()
        item['fields']['title'] = 'Phòng đã chỉnh sửa gần trường đại học'
        self.save(item)
        with self.assertRaises(ApiError) as error:
            self.review(revision=old_revision)
        self.assertEqual(error.exception.status, 409)
        with self.assertRaises(ApiError):
            self.save(item)
        self.assertEqual(self.rooms(), [])

    def test_hidden_and_closed_rooms_are_removed_from_public_feed(self):
        self.save()
        self.review()
        for action, expected in [('hide', 0), ('show', 1), ('close', 0)]:
            self.api.handle('POST', '/listings/room-1/state', {'action': action, 'revision': self.current()['revision']}, self.owner['token'])
            self.assertEqual(len(self.rooms()), expected)
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/listings/room-1/state', {'action': 'show', 'revision': self.current()['revision']}, self.owner['token'])
        self.assertEqual(self.current()['status'], 'closed')

    def test_saved_rooms_are_private_and_keep_status_after_publication_ends(self):
        self.save()
        room_id = self.owner['user']['id'] + ':room-1'
        route = '/saved-rooms'
        save = {'roomId': room_id, 'saved': True}
        token = self.admin['token']
        with self.assertRaises(ApiError) as error:
            self.api.handle('GET', route, {})
        self.assertEqual(error.exception.status, 401)
        with self.assertRaises(ApiError) as error:
            self.api.handle('PUT', route, save, token)
        self.assertEqual(error.exception.status, 404)

        self.review()
        first = self.api.handle('PUT', route, save, token)['savedRoom']
        self.assertEqual(first['room']['id'], room_id)
        self.assertNotIn('phone', first['room']['fields'])
        self.api.handle('PUT', route, save, token)
        self.api = Database(self.path)
        self.assertEqual(self.api.handle('GET', route, {}, token)['savedRooms'], [first])
        self.assertEqual(self.api.handle('GET', route, {}, self.owner['token'])['savedRooms'], [])

        for action, expected in [('hide', 'unavailable'), ('show', 'approved'), ('close', 'closed')]:
            self.api.handle('POST', '/listings/room-1/state',
                            {'action': action, 'revision': self.current()['revision']},
                            self.owner['token'])
            entry, = self.api.handle('GET', route, {}, token)['savedRooms']
            self.assertEqual(entry['status'], expected)
            if expected != 'approved':
                self.assertIsNone(entry['room'])

        self.api.handle('PUT', route, {'roomId': room_id, 'saved': False}, token)
        self.assertEqual(self.api.handle('GET', route, {}, token)['savedRooms'], [])

    def test_owner_cannot_forge_public_status_or_moderation_reason(self):
        for status in ['approved', 'hidden', 'closed', 'changesRequested']:
            item = valid_listing()
            item['status'] = status
            with self.assertRaises(ApiError):
                self.save(item)
        item = valid_listing()
        item['reviewReason'] = 'Tự phê duyệt'
        self.save(item)
        self.assertEqual(self.current()['reviewReason'], '')
        with self.assertRaises(ApiError):
            self.api.handle('POST', '/listings/room-1/state', {'action': 'show', 'revision': self.current()['revision']}, self.admin['token'])
        self.assertEqual(self.rooms(), [])


class MigrationTests(unittest.TestCase):
    def test_existing_database_is_migrated_without_losing_account_or_draft(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'old.sqlite3'
            with sqlite3.connect(path) as db:
                db.executescript('CREATE TABLE users (id TEXT PRIMARY KEY,name TEXT,phone TEXT UNIQUE,salt TEXT,password TEXT); CREATE TABLE listings (user_id TEXT,id TEXT,payload TEXT,PRIMARY KEY(user_id,id));')
                db.execute('INSERT INTO users VALUES (?,?,?,?,?)', ('u1', 'SV', '0912345678', 'salt', 'hash'))
                db.execute('INSERT INTO listings VALUES (?,?,?)', ('u1', 'draft', '{"status":"draft"}'))
            db.close()
            migrated = Database(path)
            with migrated.connect() as db:
                self.assertEqual(db.execute('SELECT role FROM users').fetchone()[0], 'user')
                self.assertEqual(db.execute('SELECT revision FROM listings').fetchone()[0], 0)
                self.assertEqual(db.execute('SELECT COUNT(*) FROM listings').fetchone()[0], 1)
