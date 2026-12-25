"""Check the read-only administrator summary against a separate Trọ Tốt database."""
import importlib.util
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import chotot_cron
from server import Database
from test_moderation import PHOTO
from test_nhatot import ad

spec = importlib.util.spec_from_file_location(
    'trotot_dashboard', Path(__file__).resolve().parents[1] / 'dashboard' / 'server.py')
dashboard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(dashboard)


class DashboardTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / 'trotot.sqlite3'
        self.api = Database(self.path)
        self.enterContext(patch.object(dashboard, 'api_online', return_value=True))

    def test_startup_without_import_history_is_read_only(self):
        before = self.path.read_bytes()
        view = dashboard.snapshot(self.path)
        self.assertFalse(view['cron']['alive'])
        self.assertIsNone(view['next'])
        self.assertEqual(view['runs'], [])
        self.assertEqual(view['totals']['total'], 0)
        self.assertEqual(self.path.read_bytes(), before)

    def test_heartbeat_has_three_minute_expiry(self):
        marker = self.path.with_name('chotot-cron-alive')
        marker.write_text(json.dumps({'area': 'dalat', 'publish': False, 'limit': 20}), encoding='utf8')
        os.utime(marker, (1700000000, 1700000000))
        self.assertTrue(dashboard.cron_info(self.path, 1700000179)['alive'])
        self.assertFalse(dashboard.cron_info(self.path, 1700000180)['alive'])
        marker.write_text('invalid', encoding='utf8')
        self.assertFalse(dashboard.cron_info(self.path, 1700000181)['alive'])

    def test_partial_import_counts_match_backend_without_leaking_private_data(self):
        cutoff = chotot_cron.claim(self.path, 1798170780)
        with self.api.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            self.api.imports.submit(db, {'ad': ad(), 'photo': PHOTO, 'publish': True}, 'cron:chotot')
        chotot_cron.finish(self.path, cutoff, 'failed',
                           {'read': 2, 'created': 1, 'duplicate': 1, 'failed': 1,
                            'error': 'HTTP 500', 'internal': 'private-data'})
        result = dashboard.snapshot(self.path)
        self.assertEqual(result['runs'][0]['status'], 'partial')
        self.assertEqual(result['runs'][0]['error'], 'HTTP 500')
        self.assertEqual(result['next'], cutoff + chotot_cron.INTERVAL)
        self.assertEqual(result['totals'], {'public': 1, 'pending': 0, 'total': 1, 'imported': 1})
        self.assertEqual(result['regions'], [('Lâm Đồng', 1)])
        self.assertEqual(result['collisions'], 0)
        for private in ('private-data', PHOTO, '0912345678', 'account_id', 'subject'):
            self.assertNotIn(private, json.dumps(result))
