"""Nhà Tốt room references and duplicate detection for the Trọ Tốt server."""
import hashlib
import json
import math
import re
import unicodedata
from datetime import datetime, timezone


OWNER = 'nhatot'
NAME = 'Nhà Tốt'


def listing_time_ms(ad):
    """Chợ Tốt uses Unix milliseconds. Also accept exported Unix seconds."""
    value = ad.get('list_time') if isinstance(ad, dict) else None
    if isinstance(value, str) and value.isascii() and value.isdigit() and len(value) in (10, 13):
        value = int(value)
    if type(value) is not int:
        return None
    if 10**9 <= value < 10**10:
        return value * 1000
    if 10**12 <= value < 10**13:
        return value
    return None


def utc_time(ms):
    return datetime.fromtimestamp(ms / 1000, timezone.utc).isoformat(timespec='milliseconds')


SCHEMA = """
CREATE TABLE IF NOT EXISTS listing_keys (
    fingerprint TEXT NOT NULL, owner_id TEXT NOT NULL, listing_id TEXT NOT NULL,
    PRIMARY KEY (fingerprint, owner_id, listing_id)
);
CREATE INDEX IF NOT EXISTS listing_key_owner ON listing_keys(owner_id, listing_id);
CREATE UNIQUE INDEX IF NOT EXISTS unique_import_key ON listing_keys(fingerprint)
    WHERE owner_id='nhatot';
"""


def normalize(value):
    raw = unicodedata.normalize('NFKD', value.casefold().replace('đ', 'd'))
    return ' '.join(re.findall(r'[a-z0-9]+', ''.join(c for c in raw if not unicodedata.combining(c))))


def key(kind, *values):
    encoded = json.dumps(values, ensure_ascii=False, separators=(',', ':')).encode()
    return kind + ':' + hashlib.sha256(encoded).hexdigest()


def room_keys(item):
    """Do not merge on a map pin alone. A street can share one approximate pin."""
    if item.get('status') == 'draft':
        return set()
    f = item.get('fields') or {}
    try:
        area, price = float(f['area']), float(f['price'])
        address, title = normalize(f['address']), normalize(f['title'])
    except (KeyError, ValueError, TypeError, AttributeError):
        return set()
    if not address or not title:
        return set()
    keys = {key('content', address, title, area, price, bool(item.get('shared')))}
    # Only a numbered address identifies a building. Ward and district numbers
    # alone are too weak a match for two rooms of the same size and price.
    if re.match(r'^\d', address):
        keys.add(key('unit', address, area, price, bool(item.get('shared'))))
    for photo in item.get('photos', []):
        if photo:
            keys.add(key('photo', photo, area))
    return keys


def identity_keys(item):
    """Source IDs are stable even when a listing gets a new title or price."""
    source = item.get('source', {})
    result = {key('id', str(item['id']))}
    if source.get('adId'):
        result.add(key('ad', source['adId']))
    return result


def index_keys(db, owner, listing_id, keys):
    db.executemany('INSERT INTO listing_keys VALUES (?,?,?) ON CONFLICT(fingerprint,owner_id,listing_id) DO NOTHING',
                   [(k, owner, listing_id) for k in keys])


def install(db):
    """Backfill once, including the rooms that existed before imports."""
    exists = db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='listing_keys'").fetchone()
    if not exists:
        db.execute('BEGIN IMMEDIATE')
        if not db.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='listing_keys'").fetchone():
            for sql in SCHEMA.split(';'):
                if sql.strip():
                    db.execute(sql)
            for row in db.execute('SELECT user_id,id,payload FROM listings'):
                item = json.loads(row['payload'])
                keys = room_keys(item)
                if row['user_id'] == OWNER:
                    keys.update(identity_keys(item))
                index_keys(db, row['user_id'], row['id'], keys)
        db.commit()


def match(db, keys, *, owner=None):
    if not keys:
        return None
    query = ('SELECT k.owner_id,k.listing_id,k.fingerprint,l.revision,'
             "json_extract(l.payload,'$.status') AS status "
             'FROM listing_keys k JOIN listings l ON l.user_id=k.owner_id AND l.id=k.listing_id '
             'WHERE k.fingerprint IN (' + ','.join('?' for _ in keys) + ')')
    args = list(keys)
    if owner is not None:
        query += ' AND k.owner_id IN (?,?)'
        args.extend((owner, OWNER))
    # Always prefer a known source ID, even if a repost has since copied
    # a different room's title, price or photo.
    return db.execute(query + """ ORDER BY (k.fingerprint LIKE 'id:%') DESC,
                       (k.fingerprint LIKE 'ad:%') DESC, k.fingerprint LIMIT 1""", args).fetchone()


def source_id(value):
    if isinstance(value, (str, int)) and re.fullmatch('[1-9][0-9]{0,17}', str(value)):
        return str(value)
    raise ValueError('Mã tin Nhà Tốt không hợp lệ.')


def number(value, name):
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not 0 < value <= 10**12 or not math.isfinite(value):
        raise ValueError('Giá trị không hợp lệ: ' + name)
    return value


def clean(value, limit=120):
    if not isinstance(value, str):
        return ''
    value = unicodedata.normalize('NFC', ' '.join(value.split()))
    value = re.sub(r'https?://\S+|\S+@\S+|(?:\+?84|0)(?:[ .()-]*\d){9,10}\b', '', value, flags=re.I)
    return ' '.join(value.split())[:limit].strip(' ,.-')


def prepare(ad):
    """Allowlist public facts. No seller profile, phone, raw body or supplied link."""
    if not isinstance(ad, dict) or ad.get('category') != 1050 or ad.get('type') != 'u':
        raise ValueError('Chỉ nhận phòng trọ cho thuê của Nhà Tốt.')
    if ad.get('status') != 'active' or ad.get('state') != 'accepted' or ad.get('is_price_not_valid'):
        raise ValueError('Tin không còn hoạt động, chưa được duyệt hoặc giá không hợp lệ.')
    listing_id = source_id(ad.get('list_id'))
    street, ward, district, region = [clean(ad.get(k)) for k in
                                      ('street_name', 'ward_name', 'area_name', 'region_name')]
    if not all((normalize(region), normalize(district), normalize(street or ward))):
        raise ValueError('Thiếu thông tin địa chỉ.')
    address = ', '.join(part for part in (street, ward, district, region) if part)
    title = clean(ad.get('subject'), 180)
    if len(title) < 10 or not normalize(title):
        title = f'Phòng trọ tại {street or ward}, {district}'
    area = number(ad.get('size'), 'diện tích')
    price = number(ad.get('price'), 'giá')
    lat = number(ad.get('latitude'), 'vĩ độ')
    lon = number(ad.get('longitude'), 'kinh độ')
    if not (8 <= lat <= 24 and 102 <= lon <= 110):
        raise ValueError('Thiếu tọa độ hợp lệ tại Việt Nam.')
    if area > 10000 or int(price) != price:
        raise ValueError('Diện tích hoặc giá tiền không hợp lệ.')
    fields = {
        'title': title, 'address': address, 'area': f'{area:g}', 'price': str(int(price)),
        'roomType': 'Phòng trọ',
        'description': (f'Phòng cho thuê diện tích {area:g} m² tại {address}. '
                        'Xem tin gốc trên Nhà Tốt để kiểm tra phòng còn trống, chi phí và ngày vào ở.'),
    }
    deposit = ad.get('deposit')
    if type(deposit) in (float, int) and 0 < deposit <= 10**12 and int(deposit) == deposit:
        fields['deposit'] = str(int(deposit))
    slug = normalize(district + ' ' + region).replace(' ', '-')
    source = {'name': NAME, 'id': listing_id,
              'url': f'https://www.nhatot.com/thue-phong-tro-{slug}/{listing_id}.htm'}
    if ad.get('ad_id') is not None:
        source['adId'] = source_id(ad['ad_id'])
    if (published := listing_time_ms(ad)) is not None:
        source['listedAt'] = utc_time(published)
    item = {'id': listing_id, 'status': 'pending', 'fields': fields, 'source': source,
            'latitude': lat, 'longitude': lon, 'shared': False, 'publicPhone': False,
            'photos': [], 'amenities': []}
    keys = room_keys(item)
    keys.update(identity_keys(item))
    # Reposted ads may change titles, prices and images. The advertiser's ID
    # is included only in this digest, never in the listing or the API response.
    seller = ad.get('account_id')
    if street and type(seller) is int and seller > 0:
        keys.add(key('repost', seller, normalize(address), round(lat, 4), round(lon, 4), float(area)))
    return item, keys


class Imports:
    def __init__(self, api, error):
        self.api, self.error = api, error

    def submit(self, db, data, actor):
        preview = data.get('dryRun', False)
        publish = data.get('publish', False)
        if type(preview) is not bool or type(publish) is not bool:
            raise self.error('dryRun và publish phải là boolean.')
        try:
            item, keys = prepare(data.get('ad'))
        except ValueError as exc:
            raise self.error(str(exc)) from exc
        photo = data.get('photo')
        if photo is not None:
            if not photo:
                raise self.error('Tin nhập cần một ảnh phòng.')
            try:
                self.api.profiles.validate_avatar(photo)
            except self.error as exc:
                raise self.error('Ảnh phòng cần là JPEG/PNG tối đa 1024 × 1024 và 250 KB.') from exc
            item['photos'] = [photo]
            keys.update(room_keys(item))
        duplicate = match(db, keys)
        if duplicate:
            # Keep aliases for reposts, even when the new price/title no longer
            # matches on the next run. Never change a prior moderation decision.
            if not preview and duplicate['owner_id'] == OWNER:
                for fingerprint in identity_keys(item):
                    if not match(db, {fingerprint}):
                        index_keys(db, OWNER, duplicate['listing_id'], {fingerprint})
            return {'created': False, 'duplicate': True, 'id': duplicate['listing_id'],
                    'status': duplicate['status'], 'duplicateBy': duplicate['fingerprint'].split(':')[0]}
        self.api.catalog.validate_listing(db, item, None)
        if preview:
            return {'created': False, 'duplicate': False, 'id': item['id'], 'status': 'preview'}
        if not photo:
            raise self.error('Tin nhập cần một ảnh phòng.')
        self.api.validate_listing(item, external=True)
        db.execute('INSERT INTO listings (user_id,id,payload,revision) VALUES (?,?,?,1)',
                   (OWNER, item['id'], json.dumps(item, ensure_ascii=False)))
        index_keys(db, OWNER, item['id'], keys)
        if publish:
            self.api.review_listing(db, actor, {'ownerId': OWNER, 'listingId': item['id'],
                                                'action': 'approve', 'revision': 1})
        return {'created': True, 'duplicate': False, 'id': item['id'],
                'status': 'approved' if publish else 'pending', 'revision': 2 if publish else 1}
