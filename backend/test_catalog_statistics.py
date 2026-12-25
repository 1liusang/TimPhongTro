import json
import tempfile
import time
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

from server import ApiError, Database
from test_moderation import valid_listing


class CatalogStatisticsTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'catalog.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        with self.api.connect() as db:
            for uid in ('owner', 'viewer', 'admin'):
                db.execute('INSERT INTO users (id,name,phone,salt,password,role,created_at) VALUES (?,?,?,?,?,?,?)',
                           (uid, uid, uid, '', '', 'admin' if uid == 'admin' else 'user', time.time() if uid == 'owner' else None))
                self.tokens[uid] = self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']
        self.call('PUT', '/listings/room-1', {'listing': valid_listing()}, 'owner')
        self.call('POST', '/admin/review', {'ownerId': 'owner', 'listingId': 'room-1', 'revision': 1, 'action': 'approve'})
        self.serial = 0

    def tearDown(self):
        self.temp.cleanup()

    def call(self, method, path, data=None, who='admin'):
        return self.api.handle(method, path, data or {}, self.tokens[who])

    def create(self, kind, label, **extra):
        self.serial += 1
        return self.call('POST', '/admin/catalog', {'kind': kind, 'label': label, 'description': '',
            'position': 20, 'active': True, 'revision': 0, 'clientId': str(self.serial), **extra})['entry']

    def update(self, entry, **changes):
        self.serial += 1
        body = {key: entry[key] for key in ('kind', 'label', 'description', 'address', 'latitude', 'longitude', 'active', 'position', 'revision')}
        return self.call('PUT', '/admin/catalog/' + entry['id'], {**body, 'clientId': str(self.serial), **changes})['entry']

    def entry(self, kind, value):
        return next(e for e in self.api.handle('GET', '/catalog', {})['groups'][kind] if e['value'] == value)

    def test_catalog_is_public_but_management_and_statistics_require_admin(self):
        groups = self.api.handle('GET', '/catalog', {})['groups']
        self.assertEqual(len(groups['roomTypes']), 3)
        self.assertEqual(len(groups['environment']), 6)
        self.assertEqual(groups['schools'], [])
        for path in ('/admin/catalog', '/admin/statistics?days=7'):
            with self.assertRaises(ApiError) as error:
                self.call('GET', path, who='viewer')
            self.assertEqual(error.exception.status, 403)
        with self.assertRaises(ApiError):
            self.call('POST', '/admin/catalog', {}, 'owner')

    def test_renaming_preserves_stable_value_old_payload_and_survives_restart(self):
        old = self.entry('roomTypes', 'Phòng trọ')
        updated = self.update(old, label='Phòng sinh viên', value='cannot change')
        self.assertEqual(updated['value'], 'Phòng trọ')
        self.assertEqual(updated['revision'], 2)
        self.api = Database(self.path)
        self.assertEqual(self.entry('roomTypes', 'Phòng trọ')['label'], 'Phòng sinh viên')
        room = self.api.handle('GET', '/rooms', {})['rooms'][0]
        self.assertNotEqual(room['fields'].get('roomType'), 'Phòng sinh viên')
        with self.assertRaises(ApiError):
            self.update(old, label='Màn hình cũ')

    def test_archived_value_retains_existing_listing_but_cannot_be_smuggled_through_new_draft(self):
        entry = self.entry('roomTypes', 'Phòng trọ')
        self.update(entry, active=False)
        old = self.call('GET', '/listings', who='owner')['listings'][0]
        old['status'] = 'pending'
        self.call('PUT', '/listings/room-1', {'listing': old}, 'owner')
        new = valid_listing()
        new.update(id='new', status='draft')
        self.call('PUT', '/listings/new', {'listing': new}, 'owner')
        new.update(status='pending', revision=1)
        with self.assertRaises(ApiError):
            self.call('PUT', '/listings/new', {'listing': new}, 'owner')
        self.api = Database(self.path)
        self.assertFalse(self.entry('roomTypes', 'Phòng trọ')['active'])

    def test_custom_categories_amenities_and_schools_validate_and_work_in_real_content(self):
        room_type = self.create('roomTypes', 'Studio sinh viên')
        amenity = self.create('amenities', 'Thang máy')
        school = self.create('schools', 'Trường thử nghiệm', address='Địa chỉ thử nghiệm', latitude=10.8, longitude=106.7)
        self.assertEqual(school['latitude'], 10.8)
        listing = valid_listing()
        listing.update(id='custom', amenities=[amenity['value']])
        listing['fields']['roomType'] = room_type['value']
        self.call('PUT', '/listings/custom', {'listing': listing}, 'owner')
        criterion = self.create('environment', 'Ánh sáng khu vực')
        report = self.call('POST', '/environment-reports', {'roomId': 'owner:room-1', 'clientId': 'report',
            'categories': [criterion['value']], 'severity': 'minor', 'description': 'Khu vực này thiếu đèn chiếu sáng vào ban đêm.', 'anonymous': True, 'evidence': []}, 'viewer')['report']
        self.call('POST', '/admin/environment-review', {'reportId': report['id'], 'revision': 1, 'action': 'reject', 'feedback': 'Bổ sung thông tin.'})
        self.update(criterion, active=False)
        updated = self.call('PUT', '/environment-reports/' + report['id'], {'clientId': 'resubmit', 'revision': 2,
            'categories': [criterion['value']], 'severity': 'minor', 'description': 'Khu vực này thiếu đèn chiếu sáng vào ban đêm.', 'anonymous': True, 'evidence': []}, 'viewer')
        self.assertEqual(updated['report']['status'], 'pending')
        with self.assertRaises(ApiError):
            self.call('POST', '/environment-reports', {'roomId': 'owner:room-1', 'clientId': 'another',
                'categories': [criterion['value']], 'severity': 'minor', 'description': 'Khu vực này thiếu đèn chiếu sáng vào ban đêm.', 'anonymous': True, 'evidence': []}, 'viewer')

    def test_catalog_idempotency_duplicates_coordinates_and_last_required_entry(self):
        body = {'kind': 'amenities', 'label': 'Tủ lạnh', 'description': '', 'active': True, 'position': 1, 'revision': 0, 'clientId': 'retry'}
        a = self.call('POST', '/admin/catalog', body)['entry']
        b = self.call('POST', '/admin/catalog', body)['entry']
        self.assertEqual(a['id'], b['id'])
        with self.assertRaises(ApiError):
            self.create('amenities', 'tủ lạnh')
        for latitude in (91, True, float('nan')):
            with self.assertRaises(ApiError):
                self.create('schools', 'Trường sai', address='Địa chỉ', latitude=latitude, longitude=106)
        types = self.api.handle('GET', '/catalog', {})['groups']['roomTypes']
        for entry in types[:-1]:
            self.update(entry, active=False)
        with self.assertRaises(ApiError):
            self.update(types[-1], active=False)

    def test_statistics_are_aggregate_utc_consistent_and_distinguish_public_from_approved(self):
        cid = self.call('POST', '/conversations', {'roomId': 'owner:room-1'}, 'viewer')['conversation']['id']
        for i in range(2):
            self.call('POST', '/conversations/' + cid + '/messages', {'clientId': str(i), 'text': 'Nội dung riêng tuyệt đối không đưa vào thống kê'}, 'viewer')
        with self.api.connect() as db:
            db.execute('UPDATE messages SET created=? WHERE id=(SELECT MIN(id) FROM messages)', (time.time() - 40 * 86400,))
        self.call('POST', '/appointments', {'clientId': 'a', 'roomId': 'owner:room-1', 'phone': '0912345678',
            'startsAt': (datetime.now(timezone.utc) + timedelta(days=1)).isoformat()}, 'viewer')
        self.call('POST', '/admin/accounts/owner', {'clientId': 'lock', 'revision': 0, 'action': 'lock', 'reason': 'Kiểm thử khóa tài khoản.'})
        data = self.call('GET', '/admin/statistics?days=7')
        self.assertEqual(data['totals']['users'], 3)
        self.assertEqual(data['totals']['lockedUsers'], 1)
        self.assertEqual(data['totals']['publicListings'], 0)
        self.assertEqual(data['listingStatuses']['approved'], 1)
        self.assertEqual(data['totals']['messages'], 2)
        self.assertEqual(data['activity']['messages'], 1)
        self.assertEqual(data['activity']['appointments'], 1)
        self.assertEqual(data['usersWithoutJoinDate'], 2)
        self.assertEqual(data['activity']['users'], 1)
        self.assertEqual(data['timezone'], 'UTC')
        self.assertEqual(len(data['daily']), 7)
        self.assertEqual(sum(day['messages'] for day in data['daily']), 1)
        rendered = json.dumps(data, ensure_ascii=False)
        self.assertNotIn('Nội dung riêng', rendered)
        self.assertNotIn('0912345678', rendered)
        with self.assertRaises(ApiError):
            self.call('GET', '/admin/statistics?days=8')
