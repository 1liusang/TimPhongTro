"""Collect new Chợ Tốt rooms once per five-hour interval, with a persistent UTC clock."""
import argparse
from contextlib import closing
import json
import os
from pathlib import Path
import sqlite3
import sys
from tempfile import NamedTemporaryFile
import time

import admin_imports
from import_nhatot import local_submit, run
from nhatot import utc_time
from server import DEFAULT_DB

HOURS = 5
INTERVAL = HOURS * 3600
HEARTBEAT = Path(DEFAULT_DB).with_name('chotot-cron-alive')
SCHEMA = """
CREATE TABLE IF NOT EXISTS chotot_runs (
    cutoff INTEGER PRIMARY KEY,
    started INTEGER NOT NULL,
    finished INTEGER,
    status TEXT NOT NULL,
    summary TEXT
)
"""


def claim(path, now):
    """Cron ticks every minute. Reserve one window under the same lock across workers."""
    with closing(sqlite3.connect(path, timeout=10)) as db, db:
        db.execute('BEGIN IMMEDIATE')
        db.execute(SCHEMA)
        last = db.execute('SELECT MAX(cutoff) FROM chotot_runs').fetchone()[0]
        cutoff = now - now % 60
        if last is not None and cutoff < last + INTERVAL:
            return None
        # After downtime, fetch only the latest five hours, never stale catch-up jobs.
        db.execute("UPDATE chotot_runs SET status='interrupted', finished=? WHERE status='running'", (now,))
        db.execute("INSERT INTO chotot_runs (cutoff,started,status) VALUES (?,?,'running')", (cutoff, now))
        return cutoff


def finish(path, cutoff, status, summary):
    with closing(sqlite3.connect(path, timeout=10)) as db, db:
        db.execute("""UPDATE chotot_runs SET finished=?,status=?,summary=?
                      WHERE cutoff=? AND status='running'""",
                   (int(time.time()), status, json.dumps(summary, ensure_ascii=False), cutoff))


def options(path=None):
    if path is not None and Path(path).exists():
        with closing(sqlite3.connect(path, timeout=10)) as db:
            db.row_factory = sqlite3.Row
            if db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='import_config_events'").fetchone():
                config = admin_imports.config(db)
                if config['revision'] > 0:
                    return argparse.Namespace(dalat=config['area'] == 'dalat', limit=config['limit'],
                                              publish=config['publish'], enabled=config['enabled'],
                                              dry_run=False, hours=HOURS, api=None, input=None)
    area = os.getenv('CHOTOT_AREA', 'all').strip().lower()
    publish = os.getenv('CHOTOT_PUBLISH', 'true').strip().lower()
    limit = int(os.getenv('CHOTOT_LIMIT', '200'))
    if area not in ('all', 'dalat') or publish not in ('true', 'false') or not 1 <= limit <= 200:
        raise ValueError('CHOTOT_AREA=all|dalat, CHOTOT_PUBLISH=true|false, CHOTOT_LIMIT=1..200')
    return argparse.Namespace(dalat=area == 'dalat', limit=limit, publish=publish == 'true',
                              dry_run=False, hours=HOURS, api=None, input=None)


def tick(path=DEFAULT_DB, now=None, args=None):
    if args is None:
        args = options(path)
    if not getattr(args, 'enabled', True):
        return 0
    cutoff = claim(path, int(time.time()) if now is None else now)
    if cutoff is None:
        return 0
    print(f"Chợ Tốt: {'Đà Lạt' if args.dalat else 'toàn quốc'}, tối đa {args.limit} tin. "
          f"Lượt tiếp theo: {utc_time((cutoff + INTERVAL) * 1000)}")
    try:
        counts = run(args, local_submit(path, actor='cron:chotot'), end_ms=cutoff * 1000)
    except Exception as exc:
        finish(path, cutoff, 'failed', {'error': type(exc).__name__})
        raise
    invalid = counts['invalidTime'] + counts['skipped']
    failed = counts['failed'] > 0 or (counts['read'] > 0 and invalid == counts['read'])
    if failed and counts['created']:
        status = 'partial'
    else:
        status = 'failed' if failed else 'ok'
    finish(path, cutoff, status, counts)
    return int(failed)


if __name__ == '__main__':
    if sys.argv[1:] == ['--health']:
        sys.exit(0 if HEARTBEAT.exists() and time.time() - HEARTBEAT.stat().st_mtime < 180 else 1)
    args = options(DEFAULT_DB)
    # Replace atomically so the dashboard never sees a partially written file.
    with NamedTemporaryFile('w', dir=HEARTBEAT.parent, delete=False, encoding='utf8') as stream:
        json.dump({'area': 'dalat' if args.dalat else 'all', 'enabled': getattr(args, 'enabled', True),
                   'limit': args.limit, 'publish': args.publish}, stream)
    os.replace(stream.name, HEARTBEAT)
    sys.exit(tick(args=args))
