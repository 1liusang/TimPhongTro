import base64
import tempfile
import unittest
from pathlib import Path

from profiles import DEFAULT_PRIVACY
from server import ApiError, Database
from test_moderation import valid_listing, PHOTO


class ProfileTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'profiles.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        with self.api.connect() as db:
            for uid in ('owner', 'other', 'admin'):
                db.execute('INSERT INTO users (id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                           (uid, uid, uid, '', '', 'admin' if uid == 'admin' else 'user'))
                self.tokens[uid] = self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']
        self.listing = valid_listing()
        self.listing['publicPhone'] = True
        self.call('PUT', '/listings/room-1', {'listing': self.listing})
        self.call('POST', '/admin/review', {'ownerId': 'owner', 'listingId': 'room-1', 'revision': 1, 'action': 'approve'}, 'admin')

    def tearDown(self):
        self.temp.cleanup()

    def call(self, method, path, data=None, who='owner'):
        return self.api.handle(method, path, data or {}, self.tokens[who])

    def profile(self, **changes):
        return {'name': 'Người đăng kiểm thử', 'school': 'Trường thử nghiệm',
                'introduction': 'Mình là sinh viên, thích sống gọn gàng.', 'avatar': PHOTO, 'revision': 0, **changes}

    def test_avatar_private_profile_persists_and_optimistic_revision_prevents_overwrite(self):
        saved = self.call('PUT', '/profile', self.profile())['profile']
        self.assertEqual(saved['revision'], 1)
        self.api = Database(self.path)
        self.assertEqual(self.call('GET', '/profile')['profile']['avatar'], PHOTO)
        self.assertEqual(self.call('GET', '/auth/me')['user']['avatar'], PHOTO)
        self.assertEqual(self.call('GET', '/profile', who='other')['profile']['avatar'], '')
        with self.assertRaises(ApiError) as error:
            self.call('PUT', '/profile', self.profile(name='Màn hình cũ'))
        self.assertEqual(error.exception.status, 409)
        self.call('PUT', '/profile', self.profile(avatar='', revision=1))
        self.assertEqual(self.call('GET', '/profile')['profile']['avatar'], '')

    def test_privacy_is_enforced_in_public_profile_rooms_saved_rooms_and_keeps_private_values(self):
        self.call('PUT', '/profile', self.profile())
        public = self.api.handle('GET', '/public-profiles/owner', {})
        self.assertEqual(public['profile']['avatar'], PHOTO)
        self.assertEqual(public['rooms'][0]['fields']['phone'], self.listing['fields']['phone'])
        self.assertEqual(public['rooms'][0]['ownerId'], 'owner')
        self.call('PUT', '/saved-rooms', {'roomId': 'owner:room-1', 'saved': True}, 'other')
        disabled = {key: False for key in DEFAULT_PRIVACY}
        self.call('PUT', '/profile-privacy', {'revision': 0, 'preferences': disabled})
        public = self.api.handle('GET', '/public-profiles/owner', {})
        self.assertEqual(public['profile']['avatar'], '')
        self.assertEqual(public['profile']['school'], '')
        self.assertEqual(public['profile']['introduction'], '')
        for item in (public['rooms'][0], self.api.handle('GET', '/rooms', {})['rooms'][0],
                     self.call('GET', '/saved-rooms', who='other')['savedRooms'][0]['room']):
            self.assertNotIn('phone', item['fields'])
        own = self.call('GET', '/profile')['profile']
        self.assertEqual(own['avatar'], PHOTO)
        self.assertEqual(own['school'], 'Trường thử nghiệm')
        self.assertEqual(set(public['profile']), {'id', 'name', 'school', 'introduction', 'avatar', 'joinedAt'})
        self.api = Database(self.path)
        self.assertEqual(self.call('GET', '/profile-privacy')['preferences'], disabled)

    def test_account_phone_permission_does_not_override_per_listing_opt_out(self):
        self.listing.update(revision=2, status='pending', publicPhone=False)
        self.call('PUT', '/listings/room-1', {'listing': self.listing})
        self.call('POST', '/admin/review', {'ownerId': 'owner', 'listingId': 'room-1', 'revision': 3, 'action': 'approve'}, 'admin')
        self.assertNotIn('phone', self.api.handle('GET', '/public-profiles/owner', {})['rooms'][0]['fields'])

    def test_public_profile_only_contains_active_approved_listings_and_no_fake_join_date(self):
        private = valid_listing()
        private.update(id='private', status='draft', photos=[])
        self.call('PUT', '/listings/private', {'listing': private})
        public = self.api.handle('GET', '/public-profiles/owner', {})
        self.assertEqual(len(public['rooms']), 1)
        self.assertIsNone(public['profile']['joinedAt'])
        self.call('POST', '/listings/room-1/state', {'action': 'close', 'revision': 2})
        with self.assertRaises(ApiError) as error:
            self.api.handle('GET', '/public-profiles/owner', {})
        self.assertEqual(error.exception.status, 404)

    def test_avatar_validation_and_privacy_types_reject_invalid_updates(self):
        large_dimension = bytearray(base64.b64decode(PHOTO))
        large_dimension[16:20] = (100000).to_bytes(4, 'big')
        for avatar in ('not_base64', base64.b64encode(b'not an image').decode(),
                       base64.b64encode(large_dimension).decode(), 'A' * 350001):
            with self.subTest(avatar=avatar[:15]), self.assertRaises(ApiError):
                self.call('PUT', '/profile', self.profile(avatar=avatar))
        for preferences in ({}, {**DEFAULT_PRIVACY, 'showAvatar': 1}):
            with self.assertRaises(ApiError):
                self.call('PUT', '/profile-privacy', {'revision': 0, 'preferences': preferences})
        self.call('PUT', '/profile-privacy', {'revision': 0, 'preferences': DEFAULT_PRIVACY})
        with self.assertRaises(ApiError):
            self.call('PUT', '/profile-privacy', {'revision': 0, 'preferences': DEFAULT_PRIVACY})
        with self.assertRaises(ApiError):
            self.api.handle('GET', '/profile', {})
