"""Published one-hour viewing windows; requests still need owner confirmation."""
import secrets
import time
import json

SCHEMA = '''
CREATE TABLE IF NOT EXISTS viewing_slots (
    id TEXT PRIMARY KEY, owner_id TEXT NOT NULL, listing_id TEXT NOT NULL,
    starts REAL NOT NULL, status TEXT NOT NULL DEFAULT 'active',
    revision INTEGER NOT NULL DEFAULT 1, client_id TEXT NOT NULL,
    created REAL NOT NULL, UNIQUE(owner_id,client_id)
);
CREATE INDEX IF NOT EXISTS viewing_slots_owner_time ON viewing_slots(owner_id,starts,status);
'''


class ViewingSlots:
    def __init__(self, api, error):
        self.api, self.Error = api, error

    def serialize(self, db, row):
        listing = db.execute('SELECT payload FROM listings WHERE user_id=? AND id=?',
                             (row['owner_id'], row['listing_id'])).fetchone()
        visible = listing is not None and json.loads(listing['payload'])['status'] == 'approved' and self.api.accounts.is_active(db, row['owner_id'])
        occupied = db.execute("SELECT 1 FROM appointments WHERE owner_id=? AND status='confirmed' AND abs(starts-?)<3600",
                              (row['owner_id'], row['starts'])).fetchone() is not None
        return {'id': row['id'], 'startsAt': self.api.interactions.iso(row['starts']),
                'endsAt': self.api.interactions.iso(row['starts'] + 3600),
                'status': row['status'], 'revision': row['revision'],
                'listingVisible': visible,
                'available': visible and row['status'] == 'active' and row['starts'] > time.time() and not occupied}

    def validate_booking(self, db, listing, data, starts):
        slot_id = data.get('slotId')
        if slot_id is None:
            if data.get('slotRevision') is not None:
                raise self.Error('Khung giờ không hợp lệ.')
            return None
        if not isinstance(slot_id, str) or not slot_id:
            raise self.Error('Khung giờ không hợp lệ.')
        row = db.execute('SELECT * FROM viewing_slots WHERE id=? AND owner_id=? AND listing_id=?',
                         (slot_id, listing['user_id'], listing['id'])).fetchone()
        if (row is None or row['status'] != 'active' or row['starts'] != starts
                or type(data.get('slotRevision')) is not int or data['slotRevision'] != row['revision']
                or not self.serialize(db, row)['available']):
            raise self.Error('Khung giờ đã thay đổi hoặc không còn trống. Hãy tải lại và chọn giờ khác.', 409)
        return row['id']

    def handle(self, db, method, path, data, user):
        from urllib.parse import unquote
        if path.startswith('/viewing-slots/') and method == 'GET':
            room_id = unquote(path[len('/viewing-slots/'):])
            listing, _ = self.api.interactions.listing(db, room_id)
            if user['id'] != listing['user_id']:
                self.api.chat_safety.require_contact(db, user['id'], listing['user_id'])
            rows = db.execute("SELECT * FROM viewing_slots WHERE owner_id=? AND listing_id=? AND status='active' AND starts>? ORDER BY starts",
                              (listing['user_id'], listing['id'], time.time())).fetchall()
            return {'slots': [item for row in rows if (item := self.serialize(db, row))['available']]}
        if path.startswith('/listing-slots/'):
            parts = path.split('/')
            if len(parts) not in (3, 4):
                raise self.Error('Không tìm thấy API.', 404)
            listing_id = unquote(parts[2])
            listing = db.execute('SELECT * FROM listings WHERE user_id=? AND id=?', (user['id'], listing_id)).fetchone()
            if listing is None:
                raise self.Error('Không tìm thấy tin của bạn.', 404)
            if len(parts) == 3 and method == 'GET':
                rows = db.execute('SELECT * FROM viewing_slots WHERE owner_id=? AND listing_id=? ORDER BY starts DESC',
                                  (user['id'], listing_id)).fetchall()
                return {'slots': [self.serialize(db, row) for row in rows]}
            if len(parts) == 3 and method == 'POST':
                client_id = self.api.text(data, 'clientId', 100)
                old = db.execute('SELECT * FROM viewing_slots WHERE owner_id=? AND client_id=?', (user['id'], client_id)).fetchone()
                if old:
                    from datetime import datetime
                    try:
                        parsed = datetime.fromisoformat(data.get('startsAt', '').replace('Z', '+00:00'))
                        if parsed.tzinfo is None or parsed.timestamp() != old['starts'] or old['listing_id'] != listing_id:
                            raise ValueError()
                    except (ValueError, TypeError, AttributeError, OverflowError):
                        raise self.Error('Mã gửi lại không khớp khung giờ ban đầu.', 409)
                    return {'slot': self.serialize(db, old)}
                starts = self.api.interactions.future(data)
                self.api.interactions.collision(db, user['id'], starts)
                if db.execute("SELECT 1 FROM viewing_slots WHERE owner_id=? AND status='active' AND abs(starts-?)<3600", (user['id'], starts)).fetchone():
                    raise self.Error('Khung giờ của bạn bị trùng. Các giờ bắt đầu phải cách nhau ít nhất một giờ, kể cả ở tin khác.', 409)
                count = db.execute("SELECT COUNT(*) FROM viewing_slots WHERE owner_id=? AND listing_id=? AND status='active' AND starts>?", (user['id'], listing_id, time.time())).fetchone()[0]
                if count >= 100:
                    raise self.Error('Mỗi tin được công bố tối đa 100 khung giờ sắp tới.')
                sid = secrets.token_hex(16)
                db.execute('INSERT INTO viewing_slots (id,owner_id,listing_id,starts,client_id,created) VALUES (?,?,?,?,?,?)',
                           (sid, user['id'], listing_id, starts, client_id, time.time()))
                return {'slot': self.serialize(db, db.execute('SELECT * FROM viewing_slots WHERE id=?', (sid,)).fetchone())}
            if len(parts) == 4 and method == 'POST':
                row = db.execute('SELECT * FROM viewing_slots WHERE id=? AND owner_id=? AND listing_id=?',
                                 (unquote(parts[3]), user['id'], listing_id)).fetchone()
                if row is None:
                    raise self.Error('Không tìm thấy khung giờ.', 404)
                if data.get('action') != 'withdraw' or type(data.get('revision')) is not int:
                    raise self.Error('Thao tác không hợp lệ.')
                # Repeating a successful withdrawal after a network error is harmless.
                if row['status'] == 'withdrawn' and data['revision'] == row['revision'] - 1:
                    return {'slot': self.serialize(db, row)}
                if row['revision'] != data['revision'] or row['status'] != 'active':
                    raise self.Error('Khung giờ đã thay đổi. Hãy tải lại.', 409)
                db.execute("UPDATE viewing_slots SET status='withdrawn',revision=revision+1 WHERE id=?", (row['id'],))
                return {'slot': self.serialize(db, db.execute('SELECT * FROM viewing_slots WHERE id=?', (row['id'],)).fetchone())}
        raise self.Error('Không tìm thấy API.', 404)
