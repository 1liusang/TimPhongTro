"""Stable catalog values preserve old listings when labels change or retire."""
import hashlib
import json
import math
import secrets
import time
from urllib.parse import urlsplit, unquote

KINDS = ('roomTypes', 'amenities', 'environment', 'schools')
DEFAULTS = {
    'roomTypes': [('Phòng trọ', 'Phòng trọ'), ('Căn hộ mini', 'Căn hộ mini'), ('Ký túc xá tư nhân', 'Ký túc xá tư nhân')],
    'amenities': [(v, v) for v in ('Gác', 'Máy lạnh', 'Nội thất', 'Bếp', 'Chỗ để xe', 'Nhà vệ sinh riêng', 'Giờ giấc tự do', 'Không chung chủ', 'Cho nuôi thú cưng')],
    'environment': [('security', 'An ninh - trật tự'), ('flooding', 'Ngập úng - triều cường'), ('sanitation', 'Vệ sinh - môi trường'),
                    ('noise', 'Tiếng ồn - cư dân'), ('infrastructure', 'Hạ tầng - tiện ích'), ('costs', 'Minh bạch chi phí - chủ trọ')],
    'schools': [],
}
ALIASES = {'WC riêng': 'Nhà vệ sinh riêng', 'Bãi xe': 'Chỗ để xe', 'Giờ tự do': 'Giờ giấc tự do'}
SCHEMA = '''
CREATE TABLE IF NOT EXISTS catalog_entries (
    id TEXT PRIMARY KEY, kind TEXT NOT NULL, value TEXT NOT NULL,
    label TEXT NOT NULL, description TEXT NOT NULL DEFAULT '',
    address TEXT NOT NULL DEFAULT '', latitude REAL, longitude REAL,
    active INTEGER NOT NULL DEFAULT 1, position INTEGER NOT NULL,
    revision INTEGER NOT NULL DEFAULT 1, UNIQUE(kind,value)
);
CREATE TABLE IF NOT EXISTS catalog_events (
    admin_id TEXT NOT NULL, client_id TEXT NOT NULL, fingerprint TEXT NOT NULL,
    entry_id TEXT NOT NULL, revision INTEGER NOT NULL, created REAL NOT NULL,
    PRIMARY KEY(admin_id,client_id)
);
CREATE TABLE IF NOT EXISTS catalog_retained_values (
    entry_id TEXT NOT NULL, content_type TEXT NOT NULL, content_id TEXT NOT NULL,
    PRIMARY KEY(entry_id,content_type,content_id)
);'''


def seed(db):
    for kind, entries in DEFAULTS.items():
        for position, (value, label) in enumerate(entries):
            entry_id = hashlib.sha256((kind + ':' + value).encode()).hexdigest()[:24]
            db.execute('INSERT OR IGNORE INTO catalog_entries (id,kind,value,label,position) VALUES (?,?,?,?,?)',
                       (entry_id, kind, value, label, position))


class Catalog:
    def __init__(self, api, error):
        self.api, self.Error = api, error

    @staticmethod
    def serialize(row):
        return {key: row[key] for key in ('id', 'kind', 'value', 'label', 'description', 'address', 'latitude', 'longitude', 'position', 'revision')} | {'active': bool(row['active'])}

    def read(self, db):
        groups = {key: [] for key in KINDS}
        for row in db.execute('SELECT * FROM catalog_entries ORDER BY position,label,id'):
            groups[row['kind']].append(self.serialize(row))
        return {'groups': groups}

    @staticmethod
    def allowed(db, kind, value, previous=(), content=None):
        normalized = ALIASES.get(value, value) if kind == 'amenities' else value
        row = db.execute('SELECT id,active FROM catalog_entries WHERE kind=? AND value=?', (kind, normalized)).fetchone()
        if row is None:
            return False
        if row['active']:
            return True
        return value in previous and content is not None and db.execute(
            'SELECT 1 FROM catalog_retained_values WHERE entry_id=? AND content_type=? AND content_id=?',
            (row['id'], *content)).fetchone() is not None

    def validate_listing(self, db, listing, old):
        if listing['status'] != 'pending':
            return
        previous = json.loads(old['payload']) if old else None
        room_type = listing['fields'].get('roomType', 'Phòng trọ')
        old_type = [previous['fields'].get('roomType', 'Phòng trọ')] if previous else []
        content = ('listing', old['user_id'] + ':' + old['id']) if old else None
        if not room_type.strip() or not self.allowed(db, 'roomTypes', room_type, old_type, content):
            raise self.Error('Loại phòng không còn dùng cho tin mới. Hãy tải lại danh mục và chọn loại khác.')
        old_amenities = previous['amenities'] if previous else []
        if any(not self.allowed(db, 'amenities', value, old_amenities, content) for value in listing['amenities']):
            raise self.Error('Có tiện nghi không còn dùng cho tin mới. Hãy tải lại danh mục và chọn lại.')

    def handle(self, db, method, raw_path, data, user=None):
        path = urlsplit(raw_path).path
        if path == '/catalog' and method == 'GET':
            return self.read(db)
        if user is None or user['role'] != 'admin':
            raise self.Error('Chỉ quản trị viên được thay đổi danh mục.', 403)
        if path == '/admin/catalog' and method == 'GET':
            return self.read(db)
        if method not in ('POST', 'PUT'):
            raise self.Error('Không tìm thấy API.', 404)
        existing = None
        if path.startswith('/admin/catalog/') and method == 'PUT':
            existing = db.execute('SELECT * FROM catalog_entries WHERE id=?', (unquote(path[len('/admin/catalog/'):]),)).fetchone()
            if existing is None:
                raise self.Error('Không tìm thấy danh mục.', 404)
        elif path != '/admin/catalog' or method != 'POST':
            raise self.Error('Không tìm thấy API.', 404)
        kind = data.get('kind')
        if kind not in KINDS or (existing and kind != existing['kind']):
            raise self.Error('Nhóm danh mục không hợp lệ hoặc không được thay đổi.')
        client = self.api.text(data, 'clientId', 100)
        label = self.api.text(data, 'label', 100)
        description, address = data.get('description', ''), data.get('address', '')
        active, position = data.get('active'), data.get('position')
        if not isinstance(description, str) or len(description) > 500 or not isinstance(address, str) or len(address) > 500 or type(active) is not bool or type(position) is not int or not 0 <= position <= 9999:
            raise self.Error('Nội dung danh mục không hợp lệ.')
        if kind == 'roomTypes' and label in ('Tất cả', 'Cho thuê', 'Ở ghép'):
            raise self.Error('Tên này được dành cho bộ lọc nhu cầu tìm phòng.')
        if kind == 'amenities' and label in ALIASES and (not existing or existing['value'] != ALIASES[label]):
            raise self.Error('Tên này đã tương ứng với một tiện nghi có sẵn. Hãy sửa tên hiển thị của mục đó.')
        latitude, longitude = data.get('latitude'), data.get('longitude')
        if kind == 'schools':
            if (not address.strip() or type(latitude) not in (int, float) or type(longitude) not in (int, float)
                    or not math.isfinite(latitude) or not math.isfinite(longitude) or abs(latitude) > 90 or abs(longitude) > 180):
                raise self.Error('Trường học cần địa chỉ và tọa độ hợp lệ.')
        else:
            address, latitude, longitude = '', None, None
        revision = data.get('revision', 0)
        normalized = [existing['id'] if existing else None, kind, label, description.strip(), address.strip(), latitude, longitude, active, position, revision]
        fingerprint = hashlib.sha256(json.dumps(normalized, ensure_ascii=False).encode()).hexdigest()
        old = db.execute('SELECT * FROM catalog_events WHERE admin_id=? AND client_id=?', (user['id'], client)).fetchone()
        if old:
            if old['fingerprint'] != fingerprint:
                raise self.Error('Mã gửi lại không khớp thay đổi danh mục ban đầu.', 409)
            row = db.execute('SELECT * FROM catalog_entries WHERE id=?', (old['entry_id'],)).fetchone()
            return {'entry': self.serialize(row)}
        if type(revision) is not int or revision != (existing['revision'] if existing else 0):
            raise self.Error('Danh mục đã thay đổi. Hãy tải lại trước khi lưu.', 409)
        for row in db.execute('SELECT id,label,value FROM catalog_entries WHERE kind=?', (kind,)):
            if (not existing or row['id'] != existing['id']) and (row['label'].casefold() == label.casefold() or (not existing and kind in ('roomTypes', 'amenities') and row['value'] == label)):
                raise self.Error('Tên danh mục đã tồn tại. Hãy sửa hoặc dùng lại mục có sẵn.', 409)
        if existing and existing['active'] and not active and kind in ('roomTypes', 'environment'):
            if db.execute('SELECT COUNT(*) FROM catalog_entries WHERE kind=? AND active=1', (kind,)).fetchone()[0] <= 1:
                raise self.Error('Cần giữ ít nhất một mục đang dùng trong nhóm này.', 409)
        if existing and existing['active'] and not active:
            if kind == 'roomTypes':
                db.execute("""INSERT OR IGNORE INTO catalog_retained_values SELECT ?,'listing',user_id||':'||id FROM listings
                    WHERE COALESCE(json_extract(payload,'$.fields.roomType'),'Phòng trọ')=?""", (existing['id'], existing['value']))
            elif kind == 'amenities':
                values = [existing['value'], *[a for a, canonical in ALIASES.items() if canonical == existing['value']]]
                placeholders = ','.join('?' for _ in values)
                db.execute(f"INSERT OR IGNORE INTO catalog_retained_values SELECT ?,'listing',l.user_id||':'||l.id FROM listings l,json_each(l.payload,'$.amenities') a WHERE a.value IN ({placeholders})", (existing['id'], *values))
            elif kind == 'environment':
                db.execute("INSERT OR IGNORE INTO catalog_retained_values SELECT ?,'environment',r.id FROM environment_reports r,json_each(r.payload,'$.categories') c WHERE c.value=?", (existing['id'], existing['value']))
        eid = existing['id'] if existing else secrets.token_hex(12)
        value = existing['value'] if existing else label if kind in ('roomTypes', 'amenities') else kind + '_' + eid
        db.execute('''INSERT INTO catalog_entries (id,kind,value,label,description,address,latitude,longitude,active,position,revision)
            VALUES (?,?,?,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET
            label=excluded.label,description=excluded.description,address=excluded.address,latitude=excluded.latitude,
            longitude=excluded.longitude,active=excluded.active,position=excluded.position,revision=excluded.revision''',
                   (eid, kind, value, label, description.strip(), address.strip(), latitude, longitude, active, position, revision + 1))
        db.execute('INSERT INTO catalog_events VALUES (?,?,?,?,?,?)', (user['id'], client, fingerprint, eid, revision + 1, time.time()))
        return {'entry': self.serialize(db.execute('SELECT * FROM catalog_entries WHERE id=?', (eid,)).fetchone())}
