"""Local development API. SMS is simulated; do not deploy publicly."""
import argparse
import hashlib
import hmac
import json
import math
import os
import secrets
import sqlite3
import threading
import time
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import re
from contextlib import contextmanager
from urllib.parse import unquote
from api_error import ApiError
from interactions import Interactions, SCHEMA as INTERACTION_SCHEMA
from roommate_requests import RoommateRequests, SCHEMA as ROOMMATE_SCHEMA
from environment_reports import EnvironmentReports, Evidence, SCHEMA as ENVIRONMENT_SCHEMA
from user_preferences import UserPreferences, SCHEMA as PREFERENCES_SCHEMA
from chat_safety import ChatSafety, SCHEMA as CHAT_SAFETY_SCHEMA
from viewing_slots import ViewingSlots, SCHEMA as VIEWING_SLOTS_SCHEMA
from profiles import Profiles
from accounts import Accounts, SCHEMA as ACCOUNTS_SCHEMA
from catalog import Catalog, SCHEMA as CATALOG_SCHEMA, seed as seed_catalog
from admin_statistics import statistics
import admin_listings
import admin_imports
import nhatot


DEFAULT_DB = os.environ.get('TROTOT_DB', str(Path(__file__).with_name('trotot.sqlite3')))


class Database:
    def __init__(self, path):
        self.path = str(path)
        with self.connect() as db:
            db.executescript('''
                CREATE TABLE IF NOT EXISTS users (
                    id TEXT PRIMARY KEY, name TEXT NOT NULL,
                    phone TEXT UNIQUE NOT NULL, salt TEXT NOT NULL, password TEXT NOT NULL
                );
                CREATE TABLE IF NOT EXISTS sessions (
                    digest TEXT PRIMARY KEY, user_id TEXT NOT NULL, expires REAL NOT NULL
                );
                CREATE TABLE IF NOT EXISTS challenges (
                    id TEXT PRIMARY KEY, phone TEXT NOT NULL, purpose TEXT NOT NULL,
                    digest TEXT NOT NULL, created REAL NOT NULL, expires REAL NOT NULL,
                    attempts INTEGER NOT NULL DEFAULT 0
                );
                CREATE TABLE IF NOT EXISTS listings (
                    user_id TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL,
                    PRIMARY KEY(user_id, id)
                );
                CREATE TABLE IF NOT EXISTS login_limits (
                    phone TEXT PRIMARY KEY, attempts INTEGER NOT NULL, until REAL NOT NULL
                );
                CREATE TABLE IF NOT EXISTS moderation_events (
                    admin_id TEXT NOT NULL, owner_id TEXT NOT NULL, listing_id TEXT NOT NULL,
                    action TEXT NOT NULL, reason TEXT NOT NULL, revision INTEGER NOT NULL, created REAL NOT NULL
                );
                CREATE TABLE IF NOT EXISTS saved_rooms (
                    user_id TEXT NOT NULL, owner_id TEXT NOT NULL, listing_id TEXT NOT NULL,
                    title TEXT NOT NULL, shared INTEGER NOT NULL, created REAL NOT NULL,
                    PRIMARY KEY(user_id, owner_id, listing_id)
                );
                CREATE TABLE IF NOT EXISTS notifications (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    user_id TEXT NOT NULL, event_key TEXT NOT NULL,
                    kind TEXT NOT NULL, target_id TEXT NOT NULL,
                    title TEXT NOT NULL, body TEXT NOT NULL,
                    created REAL NOT NULL, is_read INTEGER NOT NULL DEFAULT 0,
                    UNIQUE(user_id, event_key)
                );
            ''')
            self.add_column(db, 'users', 'role', "TEXT NOT NULL DEFAULT 'user'")
            self.add_column(db, 'listings', 'revision', 'INTEGER NOT NULL DEFAULT 0')
            self.add_column(db, 'listings', 'review_reason', "TEXT NOT NULL DEFAULT ''")
            self.add_column(db, 'listings', 'published_at', 'REAL NOT NULL DEFAULT 0')
            db.executescript(INTERACTION_SCHEMA)
            self.add_column(db, 'appointments', 'requested_starts', 'REAL')
            db.execute('UPDATE appointments SET requested_starts=starts WHERE requested_starts IS NULL')
            db.executescript(ROOMMATE_SCHEMA)
            self.add_column(db, 'users', 'school', "TEXT NOT NULL DEFAULT ''")
            self.add_column(db, 'users', 'introduction', "TEXT NOT NULL DEFAULT ''")
            self.add_column(db, 'users', 'avatar', "TEXT NOT NULL DEFAULT ''")
            self.add_column(db, 'users', 'profile_privacy', "TEXT NOT NULL DEFAULT '{}'")
            self.add_column(db, 'users', 'profile_revision', 'INTEGER NOT NULL DEFAULT 0')
            self.add_column(db, 'users', 'privacy_revision', 'INTEGER NOT NULL DEFAULT 0')
            self.add_column(db, 'users', 'created_at', 'REAL')
            self.add_column(db, 'users', 'account_status', "TEXT NOT NULL DEFAULT 'active'")
            self.add_column(db, 'users', 'lock_reason', "TEXT NOT NULL DEFAULT ''")
            self.add_column(db, 'users', 'account_revision', 'INTEGER NOT NULL DEFAULT 0')
            db.executescript(ACCOUNTS_SCHEMA)
            db.executescript(CATALOG_SCHEMA)
            seed_catalog(db)
            db.executescript(ENVIRONMENT_SCHEMA)
            db.executescript(PREFERENCES_SCHEMA)
            db.executescript(CHAT_SAFETY_SCHEMA)
            db.executescript(VIEWING_SLOTS_SCHEMA)
            self.add_column(db, 'appointments', 'slot_id', 'TEXT')
            self.add_column(db, 'appointments', 'requested_slot_revision', 'INTEGER')
            self.add_column(db, 'environment_reports', 'last_update_id', "TEXT NOT NULL DEFAULT ''")
            self.add_column(db, 'environment_reports', 'last_update_fingerprint', "TEXT NOT NULL DEFAULT ''")
            nhatot.install(db)
            db.executescript(admin_imports.SCHEMA)
        self.interactions = Interactions(self, ApiError)
        self.roommates = RoommateRequests(self, ApiError)
        self.environment = EnvironmentReports(self, ApiError)
        self.preferences = UserPreferences(ApiError)
        self.chat_safety = ChatSafety(self, ApiError)
        self.viewing_slots = ViewingSlots(self, ApiError)
        self.profiles = Profiles(self, ApiError)
        self.accounts = Accounts(self, ApiError)
        self.catalog = Catalog(self, ApiError)
        self.imports = nhatot.Imports(self, ApiError)

    @staticmethod
    def add_column(db, table, name, declaration):
        if name not in {row['name'] for row in db.execute(f'PRAGMA table_info({table})')}:
            db.execute(f'ALTER TABLE {table} ADD COLUMN {name} {declaration}')

    @contextmanager
    def connect(self):
        db = sqlite3.connect(self.path, timeout=10)
        db.row_factory = sqlite3.Row
        try:
            with db:
                yield db
        finally:
            db.close()

    @staticmethod
    def digest(value):
        return hashlib.sha256(value.encode()).hexdigest()

    @staticmethod
    def password(value, salt):
        return hashlib.pbkdf2_hmac('sha256', value.encode(), bytes.fromhex(salt), 600000).hex()

    @staticmethod
    def text(data, key, maximum=200):
        value = data.get(key)
        if not isinstance(value, str) or not value.strip() or len(value) > maximum:
            raise ApiError('Thông tin không hợp lệ: ' + key)
        return value.strip()

    def phone(self, data):
        phone = self.text(data, 'phone', 10)
        if not re.fullmatch(r'0[0-9]{9}', phone):
            raise ApiError('Số điện thoại cần 10 chữ số, bắt đầu bằng 0.')
        return phone

    def password_input(self, data):
        value = data.get('password')
        if not isinstance(value, str) or not 8 <= len(value) <= 128:
            raise ApiError('Mật khẩu cần từ 8 đến 128 ký tự.')
        return value

    def user(self, db, token):
        row = db.execute('SELECT u.* FROM users u JOIN sessions s ON s.user_id=u.id WHERE s.digest=? AND s.expires>?', (self.digest(token), time.time())).fetchone()
        if row is None:
            locked = db.execute("SELECT u.lock_reason FROM users u JOIN sessions s ON s.user_id=u.id WHERE s.digest=? AND u.account_status='locked'", (self.digest(token),)).fetchone()
            if locked:
                raise ApiError('Tài khoản đang bị khóa. Lý do: ' + locked['lock_reason'], 401)
            raise ApiError('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.', 401)
        if row['account_status'] != 'active':
            raise ApiError('Tài khoản đang bị khóa. Lý do: ' + row['lock_reason'], 401)
        return row

    def session(self, db, user):
        token = secrets.token_urlsafe(32)
        db.execute('INSERT INTO sessions VALUES (?,?,?)', (self.digest(token), user['id'], time.time() + 86400))
        return {'token': token, 'user': {key: user[key] for key in ('id', 'name', 'phone', 'role', 'avatar')}}

    @staticmethod
    def private_listing(row):
        return {**json.loads(row['payload']), 'revision': row['revision'], 'reviewReason': row['review_reason']}

    def create_listing(self, db, user, data):
        """Authenticated POST /listings. Accept the same fields as a normal PUT."""
        raw = data.get('listing')
        if not isinstance(raw, dict) or 'source' in raw:
            raise ApiError('Nội dung đăng tin không hợp lệ.')
        item = {'id': secrets.token_hex(16), 'shared': False, 'publicPhone': False,
                'amenities': [], 'status': 'pending', **raw}
        self.validate_listing(item)
        if item['status'] != 'pending' or not re.fullmatch(r'[A-Za-z0-9_-]{1,100}', item['id']):
            raise ApiError('Chỉ đăng tin chờ duyệt với mã hợp lệ.')
        if item.get('revision', 0) != 0:
            raise ApiError('Đăng tin mới không chấp nhận bản sửa đổi.')
        row = db.execute('SELECT * FROM listings WHERE user_id=? AND id=?', (user['id'], item['id'])).fetchone()
        if row:
            payload = json.loads(row['payload'])
            if any(payload.get(k) != item.get(k) for k in ('fields', 'photos', 'amenities', 'shared', 'publicPhone', 'latitude', 'longitude')):
                raise ApiError('Mã tin đã được sử dụng cho nội dung khác.', 409)
            return {'ok': True, 'created': False, 'id': row['id'], 'revision': row['revision'], 'status': payload['status']}
        duplicate = nhatot.match(db, nhatot.room_keys(item))
        if duplicate:
            if duplicate['owner_id'] != user['id']:
                raise ApiError('Đã có tin trùng thông tin phòng.', 409)
            return {'ok': True, 'created': False, 'id': duplicate['listing_id'],
                    'revision': duplicate['revision'], 'status': duplicate['status']}
        result = self.save_listing(db, user, item)
        return {**result, 'created': True, 'id': item['id'], 'status': 'pending'}

    def save_listing(self, db, user, listing):
        self.validate_listing(listing)
        existing = db.execute('SELECT * FROM listings WHERE user_id=? AND id=?', (user['id'], listing['id'])).fetchone()
        self.catalog.validate_listing(db, listing, existing)
        revision = existing['revision'] if existing else 0
        if listing.get('revision', 0) != revision:
            raise ApiError('Tin đã thay đổi. Hãy tải lại trước khi lưu.', 409)
        payload = {key: listing[key] for key in ('id', 'fields', 'status', 'shared', 'publicPhone', 'photos', 'amenities')}
        payload.update(latitude=listing.get('latitude'), longitude=listing.get('longitude'))
        keys = nhatot.room_keys(payload)
        if keys and nhatot.match(db, keys, owner=nhatot.OWNER):
            raise ApiError('Phòng này đã có tin từ Nhà Tốt.', 409)
        db.execute('''INSERT INTO listings (user_id,id,payload,revision,review_reason) VALUES (?,?,?,?,'')
            ON CONFLICT(user_id,id) DO UPDATE SET payload=excluded.payload, revision=excluded.revision, review_reason='' ''',
            (user['id'], listing['id'], json.dumps(payload, ensure_ascii=False), revision + 1))
        db.execute('DELETE FROM listing_keys WHERE owner_id=? AND listing_id=?', (user['id'], listing['id']))
        nhatot.index_keys(db, user['id'], listing['id'], keys)
        return {'ok': True, 'revision': revision + 1, 'reviewReason': ''}

    def public_listing(self, db, row):
        item = json.loads(row['payload'])
        # Only explicitly public fields leave the private listing repository.
        public_fields = ('title', 'address', 'area', 'price', 'roomType', 'description',
                         'deposit', 'electricity', 'water', 'internet', 'parking', 'service',
                         'rules', 'availableDate', 'slots', 'roommates', 'preferences', 'sharingCosts', 'contactName')
        fields = {key: value for key, value in item['fields'].items() if key in public_fields}
        owner = db.execute('SELECT * FROM users WHERE id=?', (row['user_id'],)).fetchone() if item['publicPhone'] else None
        if item['publicPhone'] and owner is not None and self.profiles.privacy(owner)['allowListingPhone']:
            fields['phone'] = item['fields'].get('phone', '')
        source = {'source': item['source']} if row['user_id'] == nhatot.OWNER else {}
        return {**source, 'id': row['user_id'] + ':' + row['id'], 'ownerId': row['user_id'], 'fields': fields,
                'shared': item['shared'], 'publicPhone': item['publicPhone'],
                'latitude': item['latitude'], 'longitude': item['longitude'],
                'photos': item['photos'], 'amenities': item['amenities']}

    def verify_code(self, db, data, phone, purpose):
        challenge = self.text(data, 'challenge', 100)
        code = self.text(data, 'code', 6)
        row = db.execute('SELECT * FROM challenges WHERE id=? AND phone=? AND purpose=?', (challenge, phone, purpose)).fetchone()
        if row is None or row['expires'] < time.time() or row['attempts'] >= 5:
            raise ApiError('Mã đã hết hạn hoặc bị khóa. Vui lòng lấy mã mới.')
        if not hmac.compare_digest(row['digest'], self.digest(challenge + code)):
            db.execute('UPDATE challenges SET attempts=attempts+1 WHERE id=?', (challenge,))
            # Failed attempts must persist even though the request fails.
            db.commit()
            raise ApiError('Mã xác minh không đúng.')
        db.execute('DELETE FROM challenges WHERE id=?', (challenge,))

    def saved_room(self, db, entry):
        room_id = entry['owner_id'] + ':' + entry['listing_id']
        status = entry['status']
        if entry['owner_id'] != nhatot.OWNER and not self.accounts.is_active(db, entry['owner_id']):
            status = 'unavailable'
        room = (
            {**self.public_listing(db, entry), 'environment': self.environment.summary(db, room_id)}
            if status == 'approved' else None
        )
        return {'id': room_id, 'title': entry['title'], 'shared': bool(entry['shared']),
                'status': status if status in ('approved', 'closed') else 'unavailable',
                'room': room}

    def notify(self, db, user_id, event_key, kind, target_id, title, body=''):
        if not self.preferences.notification_enabled(db, user_id, event_key, kind):
            return
        db.execute('''INSERT OR IGNORE INTO notifications
            (user_id,event_key,kind,target_id,title,body,created) VALUES (?,?,?,?,?,?,?)''',
            (user_id, event_key, kind, target_id, title, body, time.time()))

    def notifications(self, db, user, method, data):
        uid = user['id']
        if method == 'GET':
            now = time.time()
            rows = db.execute("""SELECT * FROM appointments WHERE status='confirmed'
                AND starts>? AND starts<=? AND (owner_id=? OR seeker_id=?)""",
                (now, now + 86400, uid, uid)).fetchall()
            for row in rows:
                self.notify(db, uid, f"reminder:{row['id']}:{row['starts']}",
                            'appointment', row['id'], 'Bạn có lịch xem phòng trong 24 giờ tới')
            rows = db.execute('SELECT * FROM notifications WHERE user_id=? ORDER BY id DESC', (uid,))
            return {'notifications': [
                {'id': row['id'], 'kind': row['kind'], 'targetId': row['target_id'],
                 'title': row['title'], 'body': row['body'], 'created': row['created'],
                 'read': bool(row['is_read'])} for row in rows]}
        if data.get('all') is True:
            through = data.get('throughId')
            if type(through) is not int or through < 0:
                raise ApiError('Mốc thông báo không hợp lệ.')
            db.execute('UPDATE notifications SET is_read=1 WHERE user_id=? AND id<=?', (uid, through))
        else:
            notification_id = data.get('id')
            if type(notification_id) is not int:
                raise ApiError('Thông báo không hợp lệ.')
            row = db.execute('SELECT id FROM notifications WHERE id=? AND user_id=?',
                             (notification_id, uid)).fetchone()
            if row is None:
                raise ApiError('Không tìm thấy thông báo.', 404)
            db.execute('UPDATE notifications SET is_read=1 WHERE id=? AND user_id=?', (notification_id, uid))
        return {'ok': True}

    def saved_rooms(self, db, user, method, data):
        query = '''SELECT s.owner_id, s.listing_id, s.title, s.shared,
                          s.listing_id AS id, s.owner_id AS user_id, l.payload,
                          json_extract(l.payload, '$.status') AS status
                   FROM saved_rooms s LEFT JOIN listings l
                     ON l.user_id=s.owner_id AND l.id=s.listing_id
                   WHERE s.user_id=?'''
        if method == 'GET':
            rows = db.execute(query + ' ORDER BY s.created DESC, s.rowid DESC', (user['id'],))
            return {'savedRooms': [self.saved_room(db, row) for row in rows]}
        room_id = self.text(data, 'roomId', 300)
        owner_id, separator, listing_id = room_id.partition(':')
        saved = data.get('saved')
        if not separator or not owner_id or not listing_id or type(saved) is not bool:
            raise ApiError('Thông tin lưu tin không hợp lệ.')
        keys = (user['id'], owner_id, listing_id)
        if not saved:
            db.execute('DELETE FROM saved_rooms WHERE user_id=? AND owner_id=? AND listing_id=?', keys)
            return {'savedRoom': None}
        match = query + ' AND s.owner_id=? AND s.listing_id=?'
        entry = db.execute(match, keys).fetchone()
        if entry is None:
            listing = db.execute('SELECT payload FROM listings WHERE user_id=? AND id=?',
                                 (owner_id, listing_id)).fetchone()
            item = json.loads(listing['payload']) if listing else None
            if item is None or item['status'] != 'approved' or (owner_id != nhatot.OWNER and not self.accounts.is_active(db, owner_id)):
                raise ApiError('Tin hiện không còn khả dụng.', 404)
            db.execute('INSERT INTO saved_rooms VALUES (?,?,?,?,?,?)',
                       (*keys, item['fields']['title'], item['shared'], time.time()))
            entry = db.execute(match, keys).fetchone()
        return {'savedRoom': self.saved_room(db, entry)}

    def handle(self, method, path, data, token=''):
        with self.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            if method == 'GET' and path == '/health':
                return {'ok': True, 'mode': 'local-development', 'schemaVersion': 6}
            if method == 'GET' and path == '/catalog':
                return self.catalog.read(db)
            if method == 'GET' and path.startswith('/public-profiles/'):
                return self.profiles.public(db, path)
            if method == 'GET' and path.startswith('/environment/public/'):
                return self.environment.handle(db, method, path, data)
            if method == 'GET' and path == '/rooms':
                rows = db.execute("""SELECT * FROM listings WHERE json_extract(payload, '$.status')='approved'
                    AND (user_id=? OR user_id IN (SELECT id FROM users WHERE account_status='active'))
                    ORDER BY published_at DESC, rowid DESC""", (nhatot.OWNER,))
                return {'rooms': [{**self.public_listing(db, row), 'environment': self.environment.summary(db, row['user_id'] + ':' + row['id'])} for row in rows]}
            if method == 'POST' and path == '/auth/code':
                phone = self.phone(data)
                purpose = data.get('purpose')
                if purpose not in ('register', 'reset'):
                    raise ApiError('Loại mã không hợp lệ.')
                last = db.execute('SELECT created FROM challenges WHERE phone=? ORDER BY created DESC LIMIT 1', (phone,)).fetchone()
                now = time.time()
                if last and now - last['created'] < 60:
                    raise ApiError('Vui lòng chờ 60 giây trước khi lấy mã mới.', 429)
                challenge = secrets.token_urlsafe(24)
                code = f'{secrets.randbelow(1000000):06d}'
                db.execute('DELETE FROM challenges WHERE phone=?', (phone,))
                db.execute('INSERT INTO challenges VALUES (?,?,?,?,?,?,0)', (challenge, phone, purpose, self.digest(challenge + code), now, now + 300))
                return {'challenge': challenge, 'developmentCode': code, 'retryAfter': 60}
            if method == 'POST' and path == '/auth/register':
                phone = self.phone(data)
                name = self.text(data, 'name', 100)
                if len(name) < 2:
                    raise ApiError('Họ tên cần ít nhất 2 ký tự.')
                password = self.password_input(data)
                self.verify_code(db, data, phone, 'register')
                if db.execute('SELECT id FROM users WHERE phone=?', (phone,)).fetchone():
                    raise ApiError('Số điện thoại đã đăng ký.')
                salt, uid = secrets.token_hex(16), secrets.token_hex(16)
                db.execute('INSERT INTO users (id,name,phone,salt,password) VALUES (?,?,?,?,?)', (uid, name, phone, salt, self.password(password, salt)))
                db.execute('UPDATE users SET created_at=? WHERE id=?', (time.time(), uid))
                return self.session(db, db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone())
            if method == 'POST' and path == '/auth/login':
                phone = self.phone(data)
                password = self.password_input(data)
                limit = db.execute('SELECT * FROM login_limits WHERE phone=?', (phone,)).fetchone()
                now = time.time()
                if limit and limit['attempts'] >= 5 and limit['until'] > now:
                    raise ApiError('Đăng nhập sai nhiều lần. Thử lại sau 5 phút.', 429)
                row = db.execute('SELECT * FROM users WHERE phone=?', (phone,)).fetchone()
                # Also hash unknown accounts to avoid a fast account-existence check.
                salt = row['salt'] if row else '00' * 16
                valid = hmac.compare_digest(self.password(password, salt), row['password'] if row else '0' * 64)
                if row is None or not valid:
                    count = limit['attempts'] + 1 if limit and limit['until'] > now else 1
                    db.execute('INSERT OR REPLACE INTO login_limits VALUES (?,?,?)', (phone, count, now + 300))
                    db.commit()
                    raise ApiError('Số điện thoại hoặc mật khẩu không đúng.', 401)
                db.execute('DELETE FROM login_limits WHERE phone=?', (phone,))
                if row['account_status'] != 'active':
                    raise ApiError('Tài khoản đang bị khóa. Lý do: ' + row['lock_reason'], 403)
                return self.session(db, row)
            if method == 'POST' and path == '/auth/reset':
                phone = self.phone(data)
                password = self.password_input(data)
                self.verify_code(db, data, phone, 'reset')
                user = db.execute('SELECT id FROM users WHERE phone=?', (phone,)).fetchone()
                if user is None:
                    raise ApiError('Không tìm thấy tài khoản.')
                salt = secrets.token_hex(16)
                db.execute('UPDATE users SET salt=?, password=? WHERE id=?', (salt, self.password(password, salt), user['id']))
                db.execute('DELETE FROM sessions WHERE user_id=?', (user['id'],))
                db.execute('DELETE FROM login_limits WHERE phone=?', (phone,))
                return {'ok': True}
            user = self.user(db, token)
            if path == '/admin/catalog' or path.startswith('/admin/catalog/'):
                return self.catalog.handle(db, method, path, data, user)
            if method == 'GET' and (path == '/admin/statistics' or path.startswith('/admin/statistics?')):
                return statistics(self, db, path, user, ApiError)
            if path == '/account-status' or path == '/admin/accounts' or path.startswith(('/admin/accounts?', '/admin/accounts/')):
                return self.accounts.handle(db, method, path, data, user)
            if path in ('/profile', '/profile-privacy'):
                return self.profiles.handle(db, method, path, data, user)
            if path.startswith(('/viewing-slots/', '/listing-slots/')):
                return self.viewing_slots.handle(db, method, path, data, user)
            if path in ('/chat-reports', '/admin/chat-reports') or path.startswith(('/chat-reports/', '/admin/chat-reports/')):
                return self.chat_safety.handle(db, method, path, data, user)
            if path.startswith('/conversations/') and path.endswith('/block') and method == 'POST':
                parts = path.split('/')
                if len(parts) != 4:
                    raise ApiError('Không tìm thấy API.', 404)
                return self.chat_safety.block(db, user, parts[2], data)
            if path in ('/search-preferences', '/notification-preferences') and method in ('GET', 'PUT'):
                kind = 'search' if path == '/search-preferences' else 'notifications'
                return self.preferences.handle(db, user['id'], kind, method, data)
            if path == '/notifications' and method in ('GET', 'POST'):
                return self.notifications(db, user, method, data)
            if path in ('/environment-reports', '/admin/environment-reports', '/admin/environment-review') or path.startswith('/environment-reports/'):
                return self.environment.handle(db, method, path, data, user)
            if path in ('/profile', '/roommate-requests') or path.startswith('/roommate-requests/'):
                return self.roommates.handle(db, method, path, data, user)
            if path in ('/conversations', '/appointments') or path.startswith(('/conversations/', '/appointments/')):
                return self.interactions.handle(db, method, path, data, user)
            if path.startswith('/admin/'):
                if user['role'] != 'admin':
                    raise ApiError('Chỉ quản trị viên được thực hiện thao tác này.', 403)
                endpoint = path.partition('?')[0]
                if method == 'GET' and endpoint == '/admin/inventory':
                    return admin_listings.inventory(db, path, ApiError)
                if method == 'POST' and path == '/admin/inventory':
                    return self.create_listing(db, user, data)
                if method == 'GET' and endpoint == '/admin/inventory/detail':
                    return admin_listings.details(self, db, path, ApiError)
                if method == 'POST' and path == '/admin/inventory/state':
                    return admin_listings.moderate(self, db, user, data, ApiError)
                if method == 'POST' and path == '/admin/inventory/batch':
                    return admin_listings.review_batch(self, db, user, data, ApiError)
                if method == 'GET' and path == '/admin/activity':
                    return admin_listings.activity(db, user['id'])
                if method == 'GET' and path == '/admin/imports':
                    return {'config': admin_imports.config(db), 'jobs': admin_imports.jobs(db, user['id'])}
                if method == 'PUT' and path == '/admin/imports/config':
                    return {'config': admin_imports.save_config(db, user['id'], data, ApiError)}
                if method == 'POST' and path == '/admin/imports/cancel':
                    return admin_imports.cancel_job(self, db, data, ApiError)
                if method == 'POST' and path == '/admin/imports/run':
                    job, created = admin_imports.create_job(self, db, user['id'], data, ApiError)
                    if created:
                        db.commit()
                        threading.Thread(target=admin_imports.execute, args=(self, job['id']), daemon=True).start()
                    return {'job': job}
                if method == 'POST' and path == '/admin/imports/nhatot':
                    return self.imports.submit(db, data, user['id'])
                if method == 'GET' and path == '/admin/listings':
                    rows = db.execute("""SELECT l.*, COALESCE(u.name, ?) AS owner_name FROM listings l
                        LEFT JOIN users u ON u.id=l.user_id WHERE (u.id IS NOT NULL OR l.user_id=?)
                        AND json_extract(l.payload, '$.status')='pending' ORDER BY l.rowid""", (nhatot.NAME, nhatot.OWNER))
                    return {'listings': [{'ownerId': row['user_id'], 'ownerName': row['owner_name'], 'listing': self.private_listing(row)} for row in rows]}
                if method == 'POST' and path == '/admin/review':
                    return self.review_listing(db, user['id'], data)
            if method == 'POST' and path == '/auth/logout':
                db.execute('DELETE FROM sessions WHERE digest=?', (self.digest(token),))
                return {'ok': True}
            if method == 'GET' and path == '/auth/me':
                return {'user': {key: user[key] for key in ('id', 'name', 'phone', 'role', 'avatar')}}
            if path == '/saved-rooms' and method in ('GET', 'PUT'):
                return self.saved_rooms(db, user, method, data)
            if method == 'POST' and path == '/listings':
                return self.create_listing(db, user, data)
            if method == 'GET' and path == '/listings':
                return {'listings': [self.private_listing(row) for row in db.execute('SELECT * FROM listings WHERE user_id=? ORDER BY rowid DESC', (user['id'],))]}
            if method == 'POST' and path.endswith('/state') and path.startswith('/listings/'):
                listing_id = unquote(path[len('/listings/'):-len('/state')])
                row = db.execute('SELECT * FROM listings WHERE user_id=? AND id=?', (user['id'], listing_id)).fetchone()
                if row is None:
                    raise ApiError('Không tìm thấy tin của bạn.', 404)
                item = json.loads(row['payload'])
                if data.get('revision') != row['revision']:
                    raise ApiError('Tin đã thay đổi. Hãy tải lại.', 409)
                if item['status'] == 'hidden' and data.get('action') == 'show' and row['review_reason']:
                    raise ApiError('Tin bị quản trị viên ẩn. Hãy chỉnh sửa và gửi duyệt lại.', 409)
                transitions = {('approved', 'hide'): 'hidden', ('hidden', 'show'): 'approved', ('approved', 'close'): 'closed', ('hidden', 'close'): 'closed'}
                new_status = transitions.get((item['status'], data.get('action')))
                if new_status is None:
                    raise ApiError('Không thể đổi trạng thái tin này.', 409)
                item['status'] = new_status
                db.execute('UPDATE listings SET payload=?,revision=revision+1 WHERE user_id=? AND id=?', (json.dumps(item, ensure_ascii=False), user['id'], listing_id))
                return {'ok': True}
            if method == 'PUT' and path.startswith('/listings/'):
                listing = data.get('listing')
                self.validate_listing(listing)
                if listing['id'] != unquote(path[len('/listings/'):]):
                    raise ApiError('Mã tin không khớp.')
                return self.save_listing(db, user, listing)
            if method == 'PUT' and path == '/listings':
                listings = data.get('listings')
                if not isinstance(listings, list) or len(listings) > 100:
                    raise ApiError('Danh sách tin không hợp lệ.')
                seen = set()
                for listing in listings:
                    self.validate_listing(listing)
                    if listing['id'] in seen:
                        raise ApiError('Trùng mã tin.')
                    seen.add(listing['id'])
                for item in listings:
                    self.save_listing(db, user, item)
                return {'ok': True}
            raise ApiError('Không tìm thấy API.', 404)

    def review_listing(self, db, actor, data):
        owner_id = self.text(data, 'ownerId', 100)
        listing_id = self.text(data, 'listingId', 100)
        row = db.execute('SELECT * FROM listings WHERE user_id=? AND id=?', (owner_id, listing_id)).fetchone()
        if row is None:
            raise ApiError('Tin không còn tồn tại.', 404)
        item = json.loads(row['payload'])
        if item['status'] != 'pending' or data.get('revision') != row['revision']:
            raise ApiError('Tin đã thay đổi hoặc đã được xử lý. Hãy tải lại.', 409)
        action = data.get('action')
        reason = ''
        if action == 'approve':
            self.validate_listing(item, external=owner_id == nhatot.OWNER)
            item['status'] = 'approved'
        elif action == 'requestChanges':
            reason = self.text(data, 'reason', 500)
            item['status'] = 'changesRequested'
        else:
            raise ApiError('Thao tác duyệt không hợp lệ.')
        db.execute('UPDATE listings SET payload=?,revision=revision+1,review_reason=? WHERE user_id=? AND id=?', (json.dumps(item, ensure_ascii=False), reason, owner_id, listing_id))
        if action == 'approve':
            db.execute('UPDATE listings SET published_at=? WHERE user_id=? AND id=?', (time.time(), owner_id, listing_id))
        db.execute('INSERT INTO moderation_events VALUES (?,?,?,?,?,?,?)', (actor, owner_id, listing_id, action, reason, row['revision'], time.time()))
        if owner_id != nhatot.OWNER:
            self.notify(db, owner_id, f"listing:{listing_id}:{row['revision']}",
                        'listing', listing_id,
                        'Tin đăng đã được duyệt' if action == 'approve' else 'Tin đăng cần chỉnh sửa',
                        reason)
        return {'ok': True}

    def validate_listing(self, item, *, external=False):
        if not isinstance(item, dict):
            raise ApiError('Tin không hợp lệ.')
        self.text(item, 'id', 100)
        fields = item.get('fields')
        if not isinstance(fields, dict) or any(not isinstance(k, str) or not isinstance(v, str) or len(v) > 10000 for k, v in fields.items()):
            raise ApiError('Nội dung tin không hợp lệ.')
        if item.get('status') not in ('draft', 'pending'):
            raise ApiError('Không thể tự duyệt tin.')
        for key in ('shared', 'publicPhone'):
            if not isinstance(item.get(key), bool):
                raise ApiError('Loại tin không hợp lệ.')
        for key in ('photos', 'amenities'):
            if not isinstance(item.get(key), list) or any(not isinstance(v, str) for v in item[key]):
                raise ApiError('Ảnh hoặc tiện nghi không hợp lệ.')
        if len(item['photos']) > 5 or sum(map(len, item['photos'])) > 4 * 1024 * 1024:
            raise ApiError('Ảnh vượt giới hạn dung lượng.')
        if item['status'] == 'draft':
            return
        def positive(key):
            try:
                value = float(fields.get(key, ''))
                return math.isfinite(value) and value > 0
            except (ValueError, TypeError):
                return False
        if len(fields.get('title', '').strip()) < 10 or not fields.get('address', '').strip() or not positive('area') or not positive('price'):
            raise ApiError('Tin thiếu tiêu đề, địa chỉ, diện tích hoặc giá hợp lệ.')
        for key, bound in (('latitude', 90), ('longitude', 180)):
            value = item.get(key)
            if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or abs(value) > bound:
                raise ApiError('Tin cần vị trí hợp lệ.')
        for key in ('deposit', 'electricity', 'water', 'internet', 'parking', 'service'):
            if fields.get(key):
                try:
                    value = float(fields[key])
                    if not math.isfinite(value) or value < 0:
                        raise ValueError()
                except ValueError:
                    raise ApiError('Chi phí không hợp lệ.')
        if external:
            if not item['photos'] or not fields.get('description') or not item.get('source'):
                raise ApiError('Tin nhập thiếu ảnh, mô tả hoặc nguồn.')
            return
        try:
            date.fromisoformat(fields.get('availableDate', ''))
        except ValueError:
            raise ApiError('Ngày chuyển vào không hợp lệ.')
        if not item['photos'] or len(fields.get('description', '').strip()) < 20 or not fields.get('contactName', '').strip() or not re.fullmatch(r'0[0-9]{9}', fields.get('phone', '').replace(' ', '')):
            raise ApiError('Tin thiếu ảnh, mô tả hoặc liên hệ hợp lệ.')
        if item['shared'] and (not fields.get('slots', '').isdigit() or int(fields['slots']) < 1 or not fields.get('roommates', '').strip() or not fields.get('sharingCosts', '').strip()):
            raise ApiError('Tin ở ghép thiếu số chỗ hoặc cách chia chi phí.')


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *_args):
        pass  # Do not log request bodies, passwords, OTPs or session tokens.

    def respond(self):
        try:
            size = int(self.headers.get('Content-Length', '0'))
            if not 0 <= size <= 6 * 1024 * 1024:
                raise ApiError('Dữ liệu quá lớn.', 413)
            data = json.loads(self.rfile.read(size)) if size else {}
            if not isinstance(data, dict):
                raise ApiError('Dữ liệu JSON không hợp lệ.')
            auth = self.headers.get('Authorization', '')
            token = auth[7:] if auth.startswith('Bearer ') else ''
            result = self.server.database.handle(self.command, self.path, data, token)
            status = 200
        except ApiError as error:
            status, result = error.status, {'error': error.message}
        except (ValueError, UnicodeError):
            status, result = 400, {'error': 'Dữ liệu JSON không hợp lệ.'}
        except Exception:
            status, result = 500, {'error': 'Lỗi máy chủ. Vui lòng thử lại.'}
        content_type, content_range = 'application/json; charset=utf-8', None
        if isinstance(result, Evidence):
            payload, content_type = result.data, result.mime
            requested_range = self.headers.get('Range')
            if requested_range:
                match = re.fullmatch(r'bytes=(\d+)-(\d*)', requested_range)
                start = int(match.group(1)) if match else len(payload)
                end = min(int(match.group(2)) if match and match.group(2) else len(payload) - 1, len(payload) - 1)
                if start >= len(payload) or start > end:
                    status, content_type, payload = 416, 'application/json', b'{"error":"Invalid range"}'
                else:
                    content_range = f'bytes {start}-{end}/{len(payload)}'
                    payload, status = payload[start:end + 1], 206
        else:
            payload = json.dumps(result, ensure_ascii=False).encode('utf-8')
        self.send_response(status)
        self.send_header('Content-Type', content_type)
        self.send_header('X-Content-Type-Options', 'nosniff')
        if isinstance(result, Evidence):
            self.send_header('Accept-Ranges', 'bytes')
        if content_range:
            self.send_header('Content-Range', content_range)
        self.send_header('Content-Length', str(len(payload)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(payload)

    do_GET = respond
    do_POST = respond
    do_PUT = respond


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--host', default='127.0.0.1')
    parser.add_argument('--port', type=int, default=8765)
    parser.add_argument('--db', default=DEFAULT_DB)
    args = parser.parse_args()
    server = ThreadingHTTPServer((args.host, args.port), Handler)
    server.database = Database(args.db)
    admin_imports.recover_on_startup(server.database)
    print(f'TroTot development API on {args.host}:{args.port}; simulated SMS only.', flush=True)
    server.serve_forever()
