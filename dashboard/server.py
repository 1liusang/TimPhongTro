"""Small read-only operations dashboard for Trọ Tốt. No application sessions."""
import argparse
from contextlib import closing
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import sqlite3
import time
from urllib.parse import urlsplit
from urllib.request import urlopen

BASE = Path(__file__).resolve().parent
DB = Path(os.environ.get('TROTOT_DB', BASE.parent / 'backend' / 'trotot.sqlite3'))
HEALTH = os.environ.get('TROTOT_HEALTH', 'http://127.0.0.1:8765/health')
INTERVAL = 5 * 3600
FILES = {
    '/': ('index.html', 'text/html; charset=utf-8'),
    '/dashboard.css': ('dashboard.css', 'text/css; charset=utf-8'),
    '/dashboard.js': ('dashboard.js', 'text/javascript; charset=utf-8'),
}
for weight in ('Regular', 'SemiBold', 'Bold'):
    name = f'fonts/BeVietnamPro-{weight}.ttf'
    FILES['/' + name] = (name, 'font/ttf')


def api_online():
    try:
        with urlopen(HEALTH, timeout=2) as r:
            return r.status == 200 and json.load(r).get('ok') is True
    except (OSError, ValueError):
        return False


def cron_info(path, now):
    heartbeat = path.with_name('chotot-cron-alive')
    try:
        config = json.loads(heartbeat.read_text(encoding='utf8'))
        return {'alive': now - heartbeat.stat().st_mtime < 180,
                'area': 'dalat' if config.get('area') == 'dalat' else 'all',
                'limit': int(config['limit']), 'publish': config.get('publish') is True}
    except (OSError, ValueError, KeyError, AttributeError, TypeError):
        return {'alive': False}


def read_run(row):
    counts = json.loads(row['summary'] or '{}')
    status = row['status']
    if status == 'failed' and counts.get('created', 0):
        status = 'partial'
    result = {k: row[k] for k in ('cutoff', 'started', 'finished')}
    result['status'] = status
    for k in ('read', 'created', 'duplicate', 'invalidTime', 'outsideWindow', 'skipped', 'failed'):
        result[k] = counts.get(k, 0)
    if counts.get('error') in ['HTTP 500', 'HTTP 502', 'HTTP 503', 'HTTP 504', 'HTTP 429', 'HTTP 403']:
        result['error'] = counts['error']
    return result


def snapshot(path=DB):
    now = int(time.time())
    with closing(sqlite3.connect(path.resolve().as_uri() + '?mode=ro', uri=True, timeout=3)) as db:
        db.row_factory = sqlite3.Row
        db.execute('PRAGMA query_only=1')
        db.execute('BEGIN')
        totals = db.execute("""
            SELECT count(*) total,
                count(*) FILTER (WHERE json_extract(l.payload,'$.status') = 'approved'
                   AND (l.user_id='nhatot' OR u.account_status='active')) public,
                count(*) FILTER (WHERE l.user_id='nhatot') imported,
                count(*) FILTER (WHERE json_extract(l.payload,'$.status') = 'pending') pending
            FROM listings l LEFT JOIN users u ON l.user_id=u.id
        """).fetchone()
        regions = {}
        for row in db.execute("""SELECT json_extract(payload,'$.fields.address') address
                                FROM listings WHERE user_id='nhatot'"""):
            region = (row['address'] or '').rsplit(',', 1)[-1].strip() or 'Chưa có khu vực'
            regions[region] = regions.get(region, 0) + 1
        runs = []
        if db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='chotot_runs'").fetchone():
            runs = [read_run(r) for r in db.execute('SELECT * FROM chotot_runs ORDER BY cutoff DESC LIMIT 100')]
        collisions = db.execute("""SELECT COUNT(*) FROM (
             SELECT fingerprint FROM listing_keys WHERE owner_id='nhatot'
             GROUP BY fingerprint HAVING COUNT(*) > 1)""").fetchone()[0]
    return {'time': now, 'totals': dict(totals), 'collisions': collisions, 'runs': runs,
            'cron': cron_info(path, now), 'next': runs[0]['cutoff'] + INTERVAL if runs else None,
            'regions': sorted(regions.items(), key=lambda item: (-item[1], item[0])),
            'interval': INTERVAL, 'online': api_online()}


class Dashboard(BaseHTTPRequestHandler):
    def send(self, data, mime='application/json; charset=utf-8', status=200):
        body = data if isinstance(data, bytes) else json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header('Content-Type', mime)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Content-Security-Policy', "default-src 'self'; object-src 'none'; frame-ancestors 'none'")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        route = urlsplit(self.path).path
        if route == '/health':
            return self.send({'ok': True})
        if route == '/api/summary':
            try:
                result = snapshot()
            except (sqlite3.Error, ValueError, OSError):
                return self.send({'error': 'Không đọc được dữ liệu.'}, status=503)
            return self.send(result)
        if route not in FILES:
            return self.send({'error': 'Không tìm thấy tài nguyên.'}, status=404)
        name, mime = FILES[route]
        file = BASE / name
        if name.startswith('fonts/') and not file.exists():
            file = BASE.parent / 'assets' / name
        return self.send(file.read_bytes(), mime)

    def log_message(self, *args):
        pass


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--port', type=int, default=8080)
    args = parser.parse_args()
    print(f'Trọ Tốt dashboard on {args.host}:{args.port}', flush=True)
    ThreadingHTTPServer((args.host, args.port), Dashboard).serve_forever()
