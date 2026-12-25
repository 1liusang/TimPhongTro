"""Serve the local Trọ Tốt admin console and relay authorized API requests."""
import argparse
from contextlib import closing
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from http.client import HTTPConnection, HTTPException
from http.cookies import SimpleCookie, CookieError
import re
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
    '/login.js': ('login.js', 'text/javascript; charset=utf-8'),
    '/ui.js': ('ui.js', 'text/javascript; charset=utf-8'),
    '/manage.js': ('manage.js', 'text/javascript; charset=utf-8'),
    '/imports.js': ('imports.js', 'text/javascript; charset=utf-8'),
    '/listing.js': ('listing.js', 'text/javascript; charset=utf-8'),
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
        return {'alive': now - heartbeat.stat().st_mtime < 180, 'enabled': config.get('enabled', True),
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
    code = counts.get('error')
    if isinstance(code, str) and re.fullmatch(r'HTTP [45]\d{2}|TimeoutError|URLError|OSError', code):
        result['error'] = code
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
        by_day = db.execute("""SELECT date(published_at,'unixepoch','+7 hours') day,
                     COUNT(*) total, SUM(user_id='nhatot') imported
                     FROM listings WHERE published_at>0 AND published_at>=?
                     GROUP BY day ORDER BY day""", (now - 91*86400,)).fetchall()
        queues = {t: db.execute(f"SELECT COUNT(*) FROM {t} WHERE status='pending'").fetchone()[0]
                  for t in ('environment_reports','chat_reports')}
        cron = cron_info(path, now)
        if db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='import_config_events'").fetchone():
            saved = db.execute('SELECT config FROM import_config_events ORDER BY revision DESC LIMIT 1').fetchone()
            if saved:
                previous = json.loads(saved[0])
                cron.update({k: previous[k] for k in ('area', 'enabled', 'limit', 'publish')})
    return {'time': now, 'totals': dict(totals), 'collisions': collisions, 'runs': runs,
            'byDay': [dict(r) for r in by_day], 'queues': queues,
            'cron': cron, 'next': runs[0]['cutoff'] + INTERVAL if runs else None,
            'regions': sorted(regions.items(), key=lambda item: (-item[1], item[0])),
            'interval': INTERVAL, 'online': api_online()}


# Only documented administrative operations are available through this origin.
ROUTES = {
    'GET': r'(?:auth/me|console|summary|admin/(?:inventory(?:/detail)?|activity|statistics|imports|accounts(?:/[a-zA-Z0-9_-]+)?|catalog|environment-reports|chat-reports(?:/[a-zA-Z0-9_-]+)?)|environment-reports/[a-zA-Z0-9_-]+/evidence/[0-4])',
    'POST': r'(?:auth/(?:login|logout)|admin/(?:inventory(?:/(?:state|batch))?|review|accounts/[a-zA-Z0-9_-]+|catalog|environment-review|chat-reports/[a-zA-Z0-9_-]+|imports/(?:run|cancel)))',
    'PUT': r'admin/(?:catalog/[a-zA-Z0-9_-]+|imports/config)',
}
BACKEND = os.environ.get('TROTOT_API', HEALTH.rsplit('/', 1)[0])


def relay(method, path, body=None, token=''):
    connection = HTTPConnection(urlsplit(BACKEND).netloc, timeout=20)
    headers = {'Content-Type': 'application/json'}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    try:
        connection.request(method, '/' + path, body=body, headers=headers)
        result = connection.getresponse()
        return result.status, result.getheader('Content-Type', 'application/json'), result.read()
    finally:
        connection.close()


def user_info(data):
    user = data.get('user', {})
    return {k: user[k] for k in ('name','id','role')}


class Dashboard(BaseHTTPRequestHandler):
    def summary(self):
        try:
            result = snapshot()
        except (sqlite3.Error, ValueError, OSError):
            return self.send({'error': 'Không đọc được dữ liệu.'}, status=503)
        return self.send(result)

    def proxy(self):
        route = urlsplit(self.path).path.removeprefix('/api/')
        if not self.path.startswith('/api/') or not re.fullmatch(ROUTES[self.command], route):
            return self.send({'error': 'Không tìm thấy thao tác.'}, status=404)
        try:
            cookies = SimpleCookie(self.headers.get('Cookie', ''))
            token = cookies['trotot_admin'].value if 'trotot_admin' in cookies else ''
        except CookieError:
            token = ''
        if not token and route not in ('auth/login', 'auth/me'):
            return self.send({'error': 'Hãy đăng nhập quản trị.'}, status=401)
        if self.headers.get('X-TroTot') != 'dashboard':
            return self.send({'error': 'Yêu cầu không hợp lệ.'}, status=403)
        if self.headers.get('Sec-Fetch-Site') not in (None, 'same-origin'):
            return self.send({'error': 'Yêu cầu không hợp lệ.'}, status=403)
        body = None
        if self.command != 'GET':
            if self.headers.get_content_type() != 'application/json':
                return self.send({'error': 'Cần dữ liệu JSON.'}, status=415)
            size = self.headers.get('Content-Length', '0')
            if not size.isdigit() or len(size) > 8 or int(size) > 6 * 1024 * 1024:
                return self.send({'error': 'Dữ liệu quá lớn.'}, status=413)
            body = self.rfile.read(int(size))
        try:
            if route == 'auth/login':
                status, mime, raw = relay('POST', route, body)
                if status != 200:
                    return self.send(raw, mime, status)
                data = json.loads(raw)
                if data['user']['role'] != 'admin':
                    relay('POST', 'auth/logout', b'{}', data['token'])
                    return self.send({'error':'Tài khoản này không có quyền quản trị.'}, status=403)
                if token:
                    relay('POST', 'auth/logout', b'{}', token)
                return self.send({'user':user_info(data)}, cookie=data['token'])
            if not token and route == 'auth/me':
                return self.send({'user': None})
            if route == 'auth/logout':
                relay('POST', route, b'{}', token)
                return self.send({'ok': True}, cookie='')
            # The backend checks the role on every /admin/ request. For local
            # data and shared app endpoints, check the live session here first.
            if not route.startswith('admin/'):
                status, mime, raw = relay('GET', 'auth/me', token=token)
                if status != 200:
                    return self.send(raw, mime, status, cookie='' if status in (401, 403) else None)
                data = json.loads(raw)
                if data.get('user', {}).get('role') != 'admin':
                    return self.send({'error':'Cần quyền quản trị.'}, status=403, cookie='')
                if route == 'auth/me':
                    return self.send({'user':user_info(data)})
                if route == 'summary':
                    return self.summary()
                if route == 'console':
                    return self.send({'html': (BASE / 'console.html').read_text(encoding='utf8'),
                                      'user': user_info(data)})
            status, mime, raw = relay(self.command, self.path[len('/api/'):], body, token)
            return self.send(raw, mime, status, cookie='' if status == 401 else None)
        except (OSError, HTTPException, ValueError, CookieError):
            return self.send({'error':'Không kết nối được với API. Hãy thử lại.'}, status=502,
                             cookie='' if route == 'auth/logout' else None)

    do_POST = proxy
    do_PUT = proxy

    def send(self, data, mime='application/json; charset=utf-8', status=200, cookie=None):
        body = data if isinstance(data, bytes) else json.dumps(data, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header('Content-Type', mime)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.send_header('Content-Security-Policy', "default-src 'self'; img-src 'self' data: blob:; media-src blob:; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'")
        self.send_header('Referrer-Policy', 'no-referrer')
        if cookie is not None:
            self.send_header('Set-Cookie', f'trotot_admin={cookie}; Path=/api/; HttpOnly; SameSite=Strict' +
                             ('; Max-Age=0' if not cookie else ''))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        route = urlsplit(self.path).path
        if route == '/health':
            return self.send({'ok': True})
        if route.startswith('/api/'):
            return self.proxy()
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
