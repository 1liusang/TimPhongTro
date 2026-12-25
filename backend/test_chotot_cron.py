import contextlib
import io
import json
import os
import sqlite3
import tempfile
import unittest
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import patch
from urllib.error import HTTPError

import chotot_cron as cron
import import_nhatot as tool
from nhatot import listing_time_ms, utc_time
from server import Database
from test_moderation import PHOTO
from test_nhatot import ad

NOW = int(datetime(2026, 12, 24, 22, 15, tzinfo=timezone.utc).timestamp())
END = NOW * 1000
START = END - 5 * 3600 * 1000


class CronTests(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.path = Path(self.dir.name) / 'rooms.db'
        self.api = Database(self.path)
        self.enterContext(patch.dict(os.environ, CHOTOT_AREA='all', CHOTOT_LIMIT='20', CHOTOT_PUBLISH='true'))
        self.enterContext(contextlib.redirect_stdout(io.StringIO()))
        self.enterContext(contextlib.redirect_stderr(io.StringIO()))

    def rows(self):
        with self.api.connect() as db:
            return db.execute('SELECT * FROM chotot_runs ORDER BY cutoff').fetchall()

    def rooms(self):
        return self.api.handle('GET', '/rooms', {})['rooms']

    def test_filter_window_end_inclusive_start_exclusive(self):
        values = [START-1, START, START+1, END-1, END, END+1,
                  None, '', 'hai giờ trước', True, [], '1234', 1.1, 0]
        events = [ad(list_id=100+i, size=20+i, list_time=t) for i, t in enumerate(values)]
        with patch.object(tool, 'fetch_ads', return_value=(events, len(events))), \
                patch.object(tool, 'fetch_photo', return_value=PHOTO) as fetch:
            self.assertEqual(cron.tick(self.path, NOW), 0)
        self.assertEqual(fetch.call_count, 3)
        self.assertEqual({r['source']['listedAt'] for r in self.rooms()},
                         {utc_time(t) for t in [START+1, END-1, END]})
        counts = json.loads(self.rows()[0]['summary'])
        self.assertEqual((counts['read'], counts['outsideWindow'], counts['invalidTime']), (14, 3, 8))

    def test_seconds_and_milliseconds_and_malformed_time(self):
        for raw in [NOW, str(NOW), END, str(END)]:
            self.assertEqual(listing_time_ms({'list_time': raw}), END)
        for raw in [None, '5 phút', '1e9', False, -1, [], {}, '9' * 20000]:
            self.assertIsNone(listing_time_ms({'list_time': raw}))

    def test_continuous_five_hours_across_midnight_and_restarts(self):
        with patch.object(tool, 'fetch_ads', return_value=([], 0)) as fetch:
            for i in range(8):
                at = NOW + i * 18000
                self.assertEqual(cron.tick(self.path, at), 0)
                self.assertEqual(cron.tick(self.path, at + 45), 0)
                self.assertEqual(cron.tick(self.path, at + 17999), 0)
                self.assertEqual(fetch.call_count, i+1)
        self.assertEqual([r['cutoff'] for r in self.rows()], [NOW + i*18000 for i in range(8)])

    def test_skips_windows_after_downtime(self):
        self.assertEqual(cron.claim(self.path, NOW), NOW)
        self.assertEqual(cron.claim(self.path, NOW + 24 * 3600), NOW + 24 * 3600)
        self.assertEqual([r['status'] for r in self.rows()], ['interrupted', 'running'])

    def test_multiple_workers_have_only_one_batch(self):
        with ThreadPoolExecutor(max_workers=8) as pool:
            results = list(pool.map(lambda _: cron.claim(self.path, NOW), range(20)))
        self.assertEqual(results.count(NOW), 1)
        self.assertEqual(results.count(None), 19)
        self.assertEqual(len(self.rows()), 1)

    def test_old_and_future_ads_never_result_in_requests_for_photos(self):
        events = [ad(list_time=START), ad(list_time=END+1)]
        with patch.object(tool, 'fetch_ads', return_value=(events, len(events))), \
                patch.object(tool, 'fetch_photo') as photo:
            self.assertEqual(cron.tick(self.path, NOW), 0)
            photo.assert_not_called()
        self.assertEqual(self.rooms(), [])

    def test_same_id_across_pages_and_windows_or_changed_id_is_not_republished(self):
        responses = [
            ([ad(list_time=END), ad(list_time=END-20)], 3),
            ([ad(list_id=23456, price=2300000, list_time=END-100)], 3),
            ([ad(list_time=END+100, subject='Phòng khác tiêu đề'), ad(list_id=23456,
              list_time=END+1000, size=30, street_name='Lê Đại Hành')], 2)]
        with patch.object(tool, 'fetch_ads', side_effect=responses), patch.object(tool.time, 'sleep'), \
                patch.object(tool, 'fetch_photo', return_value=PHOTO) as fetch:
            cron.tick(self.path, NOW)
            cron.tick(self.path, NOW + cron.INTERVAL)
            self.assertEqual(fetch.call_count, 1)
        self.assertEqual(len(self.rooms()), 1)
        self.assertEqual([json.loads(r['summary'])['duplicate'] for r in self.rows()], [2, 2])
        with self.api.connect() as db:
            self.assertEqual(db.execute("SELECT COUNT(*) FROM moderation_events WHERE admin_id='cron:chotot'").fetchone()[0], 1)

    def test_manual_and_cron_race_is_atomic(self):
        def ingest(i):
            with self.api.connect() as db:
                db.execute('BEGIN IMMEDIATE')
                payload = {'ad': ad(list_time=END, list_id=100+i%2), 'photo': PHOTO, 'publish': True}
                return self.api.imports.submit(db, payload, 'cron:chotot' if i%2 else 'local:import_nhatot')
        with ThreadPoolExecutor(max_workers=8) as pool:
            results = list(pool.map(ingest, range(16)))
        self.assertEqual(sum(r['created'] for r in results), 1)
        self.assertEqual(len(self.rooms()), 1)
        with self.api.connect() as db:
            with self.assertRaises(sqlite3.IntegrityError):
                db.execute("""INSERT INTO listing_keys SELECT fingerprint, owner_id, '999'
                              FROM listing_keys WHERE owner_id='nhatot' LIMIT 1""")

    def test_different_list_id_but_same_ad_id_across_refreshes(self):
        first = ad(list_time=END, ad_id=89720)
        second = ad(list_time=END+1, ad_id='89720', list_id=76543, size=23,
                    subject='Đã đổi tên và giá phòng', price=3200000)
        third = ad(list_time=END+18000001, list_id=76543, size=30)
        with patch.object(tool, 'fetch_ads', side_effect=[([r], 1) for r in [first, second, third]]), \
                patch.object(tool, 'fetch_photo', return_value=PHOTO) as fetch:
            for i in range(3):
                self.assertEqual(cron.tick(self.path, NOW + i * cron.INTERVAL), 0)
            fetch.assert_called_once()
        self.assertEqual(len(self.rooms()), 1)
        self.assertEqual(self.rooms()[0]['source']['id'], '12345')
        self.assertEqual([json.loads(r['summary'])['created'] for r in self.rows()], [1, 0, 0])

    def test_online_cli_defaults_to_five_hours(self):
        with patch.object(tool.time, 'time_ns', return_value=END * 1000000), \
                patch.object(tool, 'fetch_ads', return_value=([ad(list_time=START-1), ad(list_time=END)], 2)), \
                patch.object(tool, 'fetch_photo', return_value=PHOTO) as fetch:
            self.assertEqual(tool.main(['--db', str(self.path), '--publish']), 0)
        fetch.assert_called_once()
        self.assertEqual(self.rooms()[0]['source']['listedAt'], utc_time(END))

    def test_can_require_moderation_and_limit_to_dalat(self):
        with patch.dict(os.environ, CHOTOT_AREA='dalat', CHOTOT_PUBLISH='false'), \
                patch.object(tool, 'fetch_ads', return_value=([ad(list_time=NOW)], 1)) as fetch, \
                patch.object(tool, 'fetch_photo', return_value=PHOTO):
            cron.tick(self.path, NOW)
            fetch.assert_called_once_with(True, 0, 20)
        self.assertEqual(self.rooms(), [])
        self.assertEqual(json.loads(self.rows()[0]['summary'])['created'], 1)

    def test_no_immediate_retry_after_provider_failure(self):
        with patch.object(tool, 'fetch_ads', side_effect=TimeoutError()) as fetch:
            self.assertEqual(cron.tick(self.path, NOW), 1)
            self.assertEqual(cron.tick(self.path, NOW + 60), 0)
            self.assertEqual(fetch.call_count, 1)
        self.assertEqual(self.rows()[0]['status'], 'failed')

    def test_invalid_scope_does_not_reserve_a_run(self):
        with patch.dict(os.environ, CHOTOT_AREA='bad'):
            with self.assertRaises(ValueError):
                cron.tick(self.path, NOW)
        self.assertEqual(cron.claim(self.path, NOW), NOW)

    def test_transient_source_failure_retries_the_same_page(self):
        error = HTTPError(tool.SOURCE, 500, 'Server Error', {}, io.BytesIO(b'{}'))
        page = json.dumps({'ads': [ad(list_time=NOW)], 'total': 1}).encode()
        with patch.object(tool, 'read_url', side_effect=[error, TimeoutError(), page]) as read, \
                patch.object(tool.time, 'sleep') as sleep:
            rows, total = tool.fetch_ads(False, 20, 20)
        self.assertEqual((len(rows), total), (1, 1))
        self.assertEqual([c.args[0] for c in sleep.call_args_list], [5, 10])
        self.assertEqual(len({c.args[0].full_url for c in read.call_args_list}), 1)

    def test_partial_batch_keeps_rows_and_never_repeats_after_restart(self):
        error = HTTPError(tool.SOURCE, 503, 'Temporary Error', {}, io.BytesIO())
        with patch.object(tool, 'fetch_ads', side_effect=[([ad(list_time=NOW)], 2), error]) as fetch, \
                patch.object(tool, 'fetch_photo', return_value=PHOTO), patch.object(tool.time, 'sleep'):
            self.assertEqual(cron.tick(self.path, NOW), 1)
            self.assertEqual(cron.tick(self.path, NOW + 60), 0)
            self.assertEqual(fetch.call_count, 2)
        self.assertEqual(len(self.rooms()), 1)
        self.assertEqual(self.rows()[0]['status'], 'partial')
        self.assertEqual(json.loads(self.rows()[0]['summary'])['error'], 'HTTP 503')
