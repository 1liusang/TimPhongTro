import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path

from server import ApiError, Database
from test_moderation import valid_listing


class ViewingSlotTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = Path(self.temp.name) / 'slots.sqlite3'
        self.api = Database(self.path)
        self.tokens = {}
        with self.api.connect() as db:
            for uid in ('owner', 'seeker', 'other', 'admin'):
                db.execute('INSERT INTO users (id,name,phone,salt,password,role) VALUES (?,?,?,?,?,?)',
                           (uid, uid, uid, '', '', 'admin' if uid == 'admin' else 'user'))
                self.tokens[uid] = self.api.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())['token']
        for listing_id in ('room-1', 'room-2'):
            item = valid_listing()
            item['id'] = listing_id
            self.call('PUT', '/listings/' + listing_id, {'listing': item}, 'owner')
            self.call('POST', '/admin/review', {'ownerId': 'owner', 'listingId': listing_id, 'revision': 1, 'action': 'approve'}, 'admin')
        self.start = (datetime.now(timezone.utc) + timedelta(days=2)).replace(second=0, microsecond=0)

    def tearDown(self):
        self.temp.cleanup()

    def call(self, method, path, data=None, who='seeker'):
        return self.api.handle(method, path, data or {}, self.tokens[who])

    def add(self, client='slot', starts=None, listing='room-1'):
        return self.call('POST', '/listing-slots/' + listing,
                         {'clientId': client, 'startsAt': (starts or self.start).isoformat()}, 'owner')['slot']

    def book_body(self, slot, client='book'):
        return {'clientId': client, 'roomId': 'owner:room-1', 'startsAt': slot['startsAt'],
                'phone': '0912345678', 'note': 'Sau giờ học', 'slotId': slot['id'], 'slotRevision': slot['revision']}

    def test_slots_are_private_to_owner_until_listing_public_and_survive_reopen(self):
        slot = self.add()
        self.api = Database(self.path)
        self.assertEqual(self.call('GET', '/listing-slots/room-1', who='owner')['slots'][0]['id'], slot['id'])
        for who in ('other', 'admin'):
            with self.assertRaises(ApiError):
                self.call('GET', '/listing-slots/room-1', who=who)
            with self.assertRaises(ApiError):
                self.call('POST', '/listing-slots/room-1', {'clientId': 'x', 'startsAt': self.start.isoformat()}, who)
        self.assertEqual(len(self.call('GET', '/viewing-slots/owner%3Aroom-1')['slots']), 1)
        self.call('POST', '/listings/room-1/state', {'revision': 2, 'action': 'hide'}, 'owner')
        with self.assertRaises(ApiError):
            self.call('GET', '/viewing-slots/owner%3Aroom-1')
        with self.assertRaises(ApiError):
            self.call('POST', '/appointments', self.book_body(slot))

    def test_slots_validate_time_overlap_owner_and_retry_fingerprint(self):
        first = self.add()
        self.assertEqual(self.add()['id'], first['id'])
        for value in (datetime.now(timezone.utc) - timedelta(hours=1), self.start.replace(tzinfo=None)):
            with self.assertRaises(ApiError):
                self.add(client='bad', starts=value)
        with self.assertRaises(ApiError):
            self.add(client='overlap', starts=self.start + timedelta(minutes=30), listing='room-2')
        with self.assertRaises(ApiError):
            self.add(client='slot', starts=self.start + timedelta(hours=2))
        self.add(client='next', starts=self.start + timedelta(hours=1), listing='room-2')

    def test_withdrawal_is_retryable_and_rejects_stale_selection_without_deleting_old_requests(self):
        slot = self.add()
        body = self.book_body(slot)
        appointment = self.call('POST', '/appointments', body)['appointment']
        self.assertEqual(appointment['status'], 'pending')
        self.assertEqual(appointment['slotId'], slot['id'])
        path = '/listing-slots/room-1/' + slot['id']
        withdraw = {'action': 'withdraw', 'revision': 1}
        self.call('POST', path, withdraw, 'owner')
        self.call('POST', path, withdraw, 'owner')
        self.assertEqual(self.call('GET', '/viewing-slots/owner%3Aroom-1')['slots'], [])
        with self.assertRaises(ApiError) as error:
            self.call('POST', '/appointments', {**body, 'clientId': 'new'}, 'other')
        self.assertEqual(error.exception.status, 409)
        self.assertEqual(self.call('POST', '/appointments', body)['appointment']['id'], appointment['id'])
        confirmed = self.call('POST', '/appointments/' + appointment['id'], {'action': 'confirm', 'revision': 1}, 'owner')['appointment']
        self.assertEqual(confirmed['status'], 'confirmed')
        self.assertEqual(self.add()['status'], 'withdrawn')  # old create retry does not reopen it

    def test_selected_slot_must_match_listing_timestamp_and_revision(self):
        slot = self.add()
        for changes in ({'startsAt': (self.start + timedelta(hours=2)).isoformat()}, {'slotRevision': 0},
                        {'slotRevision': True}, {'slotId': 'foreign'}, {'roomId': 'owner:room-2'}):
            with self.subTest(changes=changes), self.assertRaises(ApiError):
                self.call('POST', '/appointments', {**self.book_body(slot), **changes})
        body = self.book_body(slot)
        self.call('POST', '/appointments', body)
        with self.assertRaises(ApiError):
            self.call('POST', '/appointments', {**body, 'slotRevision': True})

    def test_competing_requests_only_one_confirmation_succeeds_and_cancellation_reopens_slot(self):
        slot = self.add()
        a = self.call('POST', '/appointments', self.book_body(slot))['appointment']
        b = self.call('POST', '/appointments', self.book_body(slot), 'other')['appointment']
        def confirm(item):
            try:
                self.call('POST', '/appointments/' + item['id'], {'action': 'confirm', 'revision': 1}, 'owner')
                return item['id'], 200
            except ApiError as error:
                return item['id'], error.status
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(confirm, (a, b)))
        self.assertEqual(sorted(status for _, status in results), [200, 409])
        self.assertEqual(self.call('GET', '/viewing-slots/owner%3Aroom-1')['slots'], [])
        winner = next(aid for aid, status in results if status == 200)
        self.call('POST', '/appointments/' + winner, {'action': 'cancel', 'revision': 2}, 'owner')
        self.assertEqual(len(self.call('GET', '/viewing-slots/owner%3Aroom-1')['slots']), 1)

    def test_blocked_account_cannot_query_or_book_slots_but_another_account_can(self):
        slot = self.add()
        conversation = self.call('POST', '/conversations', {'roomId': 'owner:room-1'})['conversation']
        self.call('POST', '/conversations/' + conversation['id'] + '/block', {'blocked': True}, 'owner')
        with self.assertRaises(ApiError):
            self.call('GET', '/viewing-slots/owner%3Aroom-1')
        with self.assertRaises(ApiError):
            self.call('POST', '/appointments', self.book_body(slot))
        self.assertEqual(len(self.call('GET', '/viewing-slots/owner%3Aroom-1', who='other')['slots']), 1)
