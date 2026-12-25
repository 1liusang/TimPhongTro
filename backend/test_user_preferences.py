import copy
import tempfile
import unittest
from datetime import date, timedelta
from pathlib import Path

from server import ApiError, Database
from user_preferences import NOTIFICATION_KEYS


class PreferencesTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'preferences.sqlite3'
        self.api = Database(self.path)
        # Sessions created directly keep these tests independent of SMS/password setup.
        with self.api.connect() as db:
            for uid in ('one', 'two'):
                db.execute('INSERT INTO users (id,name,phone,salt,password) VALUES (?,?,?,?,?)',
                           (uid, uid, uid, '', ''))
            self.tokens = [self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']
                           for uid in ('one', 'two')]
        self.search = {'name': 'Trường thử nghiệm', 'address': 'Bình Thạnh',
                       'latitude': 10.8, 'longitude': 106.7, 'radiusKm': 3,
                       'maxPriceMillions': 2.5, 'need': 'shared',
                       'moveDate': (date.today() + timedelta(days=20)).isoformat(), 'skipped': False}

    def tearDown(self):
        self.temp.cleanup()

    def request(self, method, path, data=None, index=0):
        return self.api.handle(method, path, data or {}, self.tokens[index])

    def test_search_survives_reopen_is_private_and_rejects_stale_update(self):
        path = '/search-preferences'
        self.assertIsNone(self.request('GET', path)['preferences'])
        self.request('PUT', path, {'preferences': self.search, 'revision': 0})
        reopened = Database(self.path)
        self.assertEqual(reopened.handle('GET', path, {}, self.tokens[0])['preferences'], self.search)
        self.assertIsNone(self.request('GET', path, index=1)['preferences'])
        with self.assertRaises(ApiError) as error:
            self.request('PUT', path, {'preferences': {'skipped': True}, 'revision': 0})
        self.assertEqual(error.exception.status, 409)
        with self.assertRaises(ApiError) as error:
            self.api.handle('GET', path, {})
        self.assertEqual(error.exception.status, 401)
        self.request('PUT', path, {'preferences': {'skipped': True}, 'revision': 1})
        self.assertEqual(self.request('GET', path)['preferences'], {'skipped': True})

    def test_search_rejects_invalid_dates_numbers_and_unknown_fields(self):
        for key, value in [('latitude', 91), ('longitude', float('nan')),
                           ('radiusKm', 0), ('maxPriceMillions', True),
                           ('moveDate', (date.today() - timedelta(days=1)).isoformat()),
                           ('need', 'unknown'), ('name', ''), ('user_id', 'two')]:
            with self.subTest(key=key):
                item = copy.deepcopy(self.search)
                item[key] = value
                with self.assertRaises(ApiError):
                    self.request('PUT', '/search-preferences', {'preferences': item, 'revision': 0})
        self.assertIsNone(self.request('GET', '/search-preferences')['preferences'])

    def test_notification_switches_gate_new_events_preserve_history_and_isolate_accounts(self):
        path = '/notification-preferences'
        defaults = {key: True for key in NOTIFICATION_KEYS}
        self.assertEqual(self.request('GET', path)['preferences'], defaults)
        with self.api.connect() as db:
            self.api.notify(db, 'one', 'before', 'listing', 'room', 'old')
        disabled = {key: False for key in NOTIFICATION_KEYS}
        self.request('PUT', path, {'preferences': disabled, 'revision': 0})
        with self.api.connect() as db:
            for kind in NOTIFICATION_KEYS:
                event = 'reminder:off' if kind == 'reminder' else kind + ':off'
                self.api.notify(db, 'one', event, 'appointment' if kind == 'reminder' else kind, 'id', 'off')
            self.api.notify(db, 'two', 'other', 'listing', 'id', 'other')
        self.assertEqual([n['title'] for n in self.request('GET', '/notifications')['notifications']], ['old'])
        self.assertEqual(self.request('GET', path, index=1)['preferences'], defaults)
        self.assertEqual(len(self.request('GET', '/notifications', index=1)['notifications']), 1)
        disabled['reminder'] = True
        self.request('PUT', path, {'preferences': disabled, 'revision': 1})
        with self.api.connect() as db:
            self.api.notify(db, 'one', 'reminder:on', 'appointment', 'id', 'reminder')
            self.api.notify(db, 'one', 'appointment:off', 'appointment', 'id', 'appointment')
        self.assertEqual(len(self.request('GET', '/notifications')['notifications']), 2)
        reopened = Database(self.path)
        self.assertEqual(reopened.handle('GET', path, {}, self.tokens[0])['preferences'], disabled)

    def test_notification_preferences_validate_types_and_revision(self):
        path = '/notification-preferences'
        for value in ({}, {'listing': False}, {key: 1 for key in NOTIFICATION_KEYS}):
            with self.assertRaises(ApiError):
                self.request('PUT', path, {'preferences': value, 'revision': 0})
        self.request('PUT', path, {'preferences': {key: False for key in NOTIFICATION_KEYS}, 'revision': 0})
        with self.assertRaises(ApiError) as error:
            self.request('PUT', path, {'preferences': {key: True for key in NOTIFICATION_KEYS}, 'revision': 0})
        self.assertEqual(error.exception.status, 409)
