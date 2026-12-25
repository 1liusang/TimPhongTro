"""Participant-scoped messaging and viewing appointments for the local API."""
import base64
import json
import secrets
import time
from datetime import datetime, timezone


SCHEMA = '''
CREATE TABLE IF NOT EXISTS conversations (
    id TEXT PRIMARY KEY, owner_id TEXT NOT NULL, seeker_id TEXT NOT NULL,
    listing_id TEXT NOT NULL, room TEXT NOT NULL, owner_read INTEGER NOT NULL DEFAULT 0,
    seeker_read INTEGER NOT NULL DEFAULT 0, updated REAL NOT NULL,
    UNIQUE(owner_id,seeker_id,listing_id)
);
CREATE TABLE IF NOT EXISTS messages (
    id INTEGER PRIMARY KEY AUTOINCREMENT, conversation_id TEXT NOT NULL,
    sender_id TEXT NOT NULL, client_id TEXT NOT NULL, text TEXT NOT NULL,
    image TEXT NOT NULL DEFAULT '', created REAL NOT NULL,
    UNIQUE(conversation_id,sender_id,client_id)
);
CREATE TABLE IF NOT EXISTS appointments (
    id TEXT PRIMARY KEY, owner_id TEXT NOT NULL, seeker_id TEXT NOT NULL,
    listing_id TEXT NOT NULL, client_id TEXT NOT NULL, room TEXT NOT NULL,
    starts REAL NOT NULL, phone TEXT NOT NULL, note TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending', revision INTEGER NOT NULL DEFAULT 1,
    proposed REAL, proposed_by TEXT, created REAL NOT NULL,
    UNIQUE(seeker_id,client_id)
);
CREATE INDEX IF NOT EXISTS messages_thread ON messages(conversation_id,id);
CREATE INDEX IF NOT EXISTS appointments_owner_time ON appointments(owner_id,starts,status);
'''


class Interactions:
    def __init__(self, api, error_type):
        self.api, self.Error = api, error_type

    def listing(self, db, room_id, require_public=True):
        if not isinstance(room_id, str) or ':' not in room_id:
            raise self.Error('Mã phòng không hợp lệ.')
        owner_id, listing_id = room_id.split(':', 1)
        if require_public and owner_id == 'nhatot':
            raise self.Error('Vui lòng liên hệ người đăng qua tin gốc trên Nhà Tốt.', 409)
        row = db.execute('SELECT * FROM listings WHERE user_id=? AND id=?', (owner_id, listing_id)).fetchone()
        if row is None or (require_public and (json.loads(row['payload'])['status'] != 'approved' or not self.api.accounts.is_active(db, owner_id))):
            raise self.Error('Tin không còn nhận yêu cầu mới.', 409)
        room = self.api.public_listing(db, row)
        room['fields'].pop('phone', None)
        return row, room

    def participant(self, db, table, item_id, user):
        row = db.execute(f'SELECT * FROM {table} WHERE id=?', (item_id,)).fetchone()
        if row is None:
            raise self.Error('Không tìm thấy nội dung.', 404)
        if user['id'] not in (row['owner_id'], row['seeker_id']):
            raise self.Error('Bạn không tham gia nội dung này.', 403)
        return row

    @staticmethod
    def iso(value):
        return datetime.fromtimestamp(value, timezone.utc).isoformat()

    def future(self, data, key='startsAt'):
        value = self.api.text(data, key, 50)
        try:
            parsed = datetime.fromisoformat(value.replace('Z', '+00:00'))
            if parsed.tzinfo is None:
                raise ValueError()
            result = parsed.timestamp()
        except (ValueError, OverflowError):
            raise self.Error('Ngày giờ không hợp lệ, cần có múi giờ.')
        if result <= time.time() or result > time.time() + 366 * 86400:
            raise self.Error('Chọn thời gian trong tương lai, trong vòng một năm.')
        return result

    def collision(self, db, owner_id, starts, exclude=''):
        busy = db.execute("SELECT id FROM appointments WHERE owner_id=? AND status='confirmed' AND abs(starts-?)<3600 AND id<>?", (owner_id, starts, exclude)).fetchone()
        if busy:
            raise self.Error('Chủ tin đã có lịch trong khung giờ này. Hãy chọn giờ khác.', 409)

    def conversation_json(self, db, row, user):
        other = row['seeker_id'] if user['id'] == row['owner_id'] else row['owner_id']
        name = db.execute('SELECT name FROM users WHERE id=?', (other,)).fetchone()['name']
        read = row['owner_read'] if user['id'] == row['owner_id'] else row['seeker_read']
        unread = db.execute('SELECT COUNT(*) FROM messages WHERE conversation_id=? AND sender_id<>? AND id>?', (row['id'], user['id'], read)).fetchone()[0]
        latest = db.execute('SELECT text,image,created FROM messages WHERE conversation_id=? ORDER BY id DESC LIMIT 1', (row['id'],)).fetchone()
        current = db.execute('SELECT payload FROM listings WHERE user_id=? AND id=?', (row['owner_id'], row['listing_id'])).fetchone()
        return {'id': row['id'], 'room': json.loads(row['room']), 'otherName': name,
                'blockedByMe': db.execute('SELECT 1 FROM user_blocks WHERE blocker_id=? AND blocked_id=?', (user['id'], other)).fetchone() is not None,
                'canMessage': not self.api.chat_safety.blocked(db, user['id'], other) and self.api.accounts.is_active(db, other),
                'isOwner': user['id'] == row['owner_id'], 'unread': unread,
                'lastText': (latest['text'] or 'Hình ảnh') if latest else '',
                'updatedAt': self.iso(row['updated']),
                'available': current is not None and json.loads(current['payload'])['status'] == 'approved' and self.api.accounts.is_active(db, row['owner_id'])}

    def message_json(self, db, row, user):
        name = db.execute('SELECT name FROM users WHERE id=?', (row['sender_id'],)).fetchone()['name']
        return {'id': row['id'], 'senderName': name, 'isMe': row['sender_id'] == user['id'],
                'text': row['text'], 'image': row['image'], 'createdAt': self.iso(row['created'])}

    def appointment_json(self, db, row, user):
        other = row['seeker_id'] if user['id'] == row['owner_id'] else row['owner_id']
        name = db.execute('SELECT name FROM users WHERE id=?', (other,)).fetchone()['name']
        return {'id': row['id'], 'room': json.loads(row['room']), 'otherName': name,
                'isOwner': user['id'] == row['owner_id'], 'startsAt': self.iso(row['starts']),
                'slotId': row['slot_id'],
                'phone': row['phone'], 'note': row['note'], 'status': row['status'],
                'revision': row['revision'], 'proposedAt': self.iso(row['proposed']) if row['proposed'] else None,
                'proposalIsMine': row['proposed_by'] == user['id']}

    def handle(self, db, method, path, data, user):
        uid = user['id']
        if path == '/conversations':
            if method == 'GET':
                rows = db.execute('SELECT * FROM conversations WHERE owner_id=? OR seeker_id=? ORDER BY updated DESC', (uid, uid)).fetchall()
                return {'conversations': [self.conversation_json(db, row, user) for row in rows]}
            if method == 'POST':
                listing, room = self.listing(db, data.get('roomId'))
                if listing['user_id'] == uid:
                    raise self.Error('Hãy mở các cuộc trò chuyện nhận được trong tab Tin nhắn.')
                existing = db.execute('SELECT * FROM conversations WHERE owner_id=? AND seeker_id=? AND listing_id=?', (listing['user_id'], uid, listing['id'])).fetchone()
                if existing:
                    return {'conversation': self.conversation_json(db, existing, user)}
                self.api.chat_safety.require_contact(db, uid, listing['user_id'])
                db.execute('INSERT OR IGNORE INTO conversations (id,owner_id,seeker_id,listing_id,room,updated) VALUES (?,?,?,?,?,?)',
                           (secrets.token_hex(16), listing['user_id'], uid, listing['id'], json.dumps(room, ensure_ascii=False), time.time()))
                row = db.execute('SELECT * FROM conversations WHERE owner_id=? AND seeker_id=? AND listing_id=?', (listing['user_id'], uid, listing['id'])).fetchone()
                return {'conversation': self.conversation_json(db, row, user)}
        if path.startswith('/conversations/'):
            parts = path.split('/')
            if len(parts) != 4:
                raise self.Error('Không tìm thấy API.', 404)
            conversation = self.participant(db, 'conversations', parts[2], user)
            if parts[3] == 'messages':
                if method == 'POST':
                    client_id = self.api.text(data, 'clientId', 100)
                    old = db.execute('SELECT * FROM messages WHERE conversation_id=? AND sender_id=? AND client_id=?', (conversation['id'], uid, client_id)).fetchone()
                    text, image = data.get('text', ''), data.get('image', '')
                    if not isinstance(text, str) or len(text) > 2000 or not isinstance(image, str) or len(image) > 2 * 1024 * 1024 or (not text.strip() and not image):
                        raise self.Error('Tin nhắn cần nội dung tối đa 2000 ký tự hoặc một ảnh dưới 1,5 MB.')
                    if image:
                        try:
                            raw = base64.b64decode(image, validate=True)
                            if not (raw.startswith(b'\x89PNG\r\n\x1a\n') or raw.startswith(b'\xff\xd8\xff')):
                                raise ValueError()
                        except (ValueError, TypeError):
                            raise self.Error('Ảnh cần ở định dạng JPEG hoặc PNG.')
                    if old:
                        if old['text'] != text.strip() or old['image'] != image:
                            raise self.Error('Mã gửi lại không khớp nội dung ban đầu.', 409)
                        return {'message': self.message_json(db, old, user)}
                    now = time.time()
                    self.api.chat_safety.require_contact(db, conversation['owner_id'], conversation['seeker_id'])
                    cursor = db.execute('INSERT INTO messages (conversation_id,sender_id,client_id,text,image,created) VALUES (?,?,?,?,?,?)', (conversation['id'], uid, client_id, text.strip(), image, now))
                    db.execute('UPDATE conversations SET updated=? WHERE id=?', (now, conversation['id']))
                    row = db.execute('SELECT * FROM messages WHERE id=?', (cursor.lastrowid,)).fetchone()
                    return {'message': self.message_json(db, row, user)}
                if method == 'GET':
                    rows = db.execute('SELECT * FROM messages WHERE conversation_id=? ORDER BY id', (conversation['id'],)).fetchall()
                    return {'messages': [self.message_json(db, row, user) for row in rows], 'conversation': self.conversation_json(db, conversation, user)}
            if parts[3] == 'read' and method == 'POST':
                last = data.get('lastId')
                if isinstance(last, bool) or not isinstance(last, int) or last < 0:
                    raise self.Error('Mốc đọc không hợp lệ.')
                column = 'owner_read' if uid == conversation['owner_id'] else 'seeker_read'
                maximum = db.execute('SELECT COALESCE(MAX(id),0) FROM messages WHERE conversation_id=?', (conversation['id'],)).fetchone()[0]
                db.execute(f'UPDATE conversations SET {column}=max({column},?) WHERE id=?', (min(last, maximum), conversation['id']))
                return {'ok': True}
        if path == '/appointments':
            if method == 'GET':
                rows = db.execute('SELECT * FROM appointments WHERE owner_id=? OR seeker_id=? ORDER BY starts', (uid, uid)).fetchall()
                return {'appointments': [self.appointment_json(db, row, user) for row in rows]}
            if method == 'POST':
                client_id = self.api.text(data, 'clientId', 100)
                old = db.execute('SELECT * FROM appointments WHERE seeker_id=? AND client_id=?', (uid, client_id)).fetchone()
                if old:
                    if data.get('roomId') != old['owner_id'] + ':' + old['listing_id'] or data.get('phone') != old['phone'] or data.get('note', '') != old['note']:
                        raise self.Error('Mã gửi lại không khớp yêu cầu ban đầu.', 409)
                    if data.get('slotId') != old['slot_id'] or data.get('slotRevision') != old['requested_slot_revision'] or type(data.get('slotRevision')) is not type(old['requested_slot_revision']):
                        raise self.Error('Mã gửi lại không khớp khung giờ ban đầu.', 409)
                    try:
                        retried_time = datetime.fromisoformat(data.get('startsAt', '').replace('Z', '+00:00'))
                        if retried_time.tzinfo is None or retried_time.timestamp() != old['requested_starts']:
                            raise ValueError()
                    except (ValueError, TypeError, AttributeError, OverflowError):
                        raise self.Error('Mã gửi lại không khớp giờ hẹn ban đầu.', 409)
                    return {'appointment': self.appointment_json(db, old, user)}
                listing, room = self.listing(db, data.get('roomId'))
                self.api.chat_safety.require_contact(db, uid, listing['user_id'])
                if listing['user_id'] == uid:
                    raise self.Error('Không thể đặt hẹn xem phòng của chính bạn.')
                starts = self.future(data)
                slot_id = self.api.viewing_slots.validate_booking(db, listing, data, starts)
                phone = self.api.phone(data)
                note = data.get('note', '')
                if not isinstance(note, str) or len(note) > 500:
                    raise self.Error('Ghi chú tối đa 500 ký tự.')
                self.collision(db, listing['user_id'], starts)
                duplicate = db.execute("SELECT id FROM appointments WHERE seeker_id=? AND owner_id=? AND listing_id=? AND starts=? AND status IN ('pending','confirmed')", (uid, listing['user_id'], listing['id'], starts)).fetchone()
                if duplicate:
                    raise self.Error('Bạn đã gửi yêu cầu cho thời gian này.', 409)
                aid = secrets.token_hex(16)
                db.execute('INSERT INTO appointments (id,owner_id,seeker_id,listing_id,client_id,room,starts,phone,note,created,requested_starts) VALUES (?,?,?,?,?,?,?,?,?,?,?)',
                           (aid, listing['user_id'], uid, listing['id'], client_id, json.dumps(room, ensure_ascii=False), starts, phone, note, time.time(), starts))
                db.execute('UPDATE appointments SET slot_id=?,requested_slot_revision=? WHERE id=?', (slot_id, data.get('slotRevision'), aid))
                row = db.execute('SELECT * FROM appointments WHERE id=?', (aid,)).fetchone()
                self.api.notify(db, listing['user_id'], 'appointment:new:' + aid,
                                'appointment', aid, 'Có yêu cầu xem phòng mới')
                return {'appointment': self.appointment_json(db, row, user)}
        if path.startswith('/appointments/') and method == 'POST':
            if path.endswith('/conversation'):
                aid = path[len('/appointments/'):-len('/conversation')]
                row = self.participant(db, 'appointments', aid, user)
                db.execute('INSERT OR IGNORE INTO conversations (id,owner_id,seeker_id,listing_id,room,updated) VALUES (?,?,?,?,?,?)',
                           (secrets.token_hex(16), row['owner_id'], row['seeker_id'], row['listing_id'], row['room'], time.time()))
                conversation = db.execute('SELECT * FROM conversations WHERE owner_id=? AND seeker_id=? AND listing_id=?', (row['owner_id'], row['seeker_id'], row['listing_id'])).fetchone()
                return {'conversation': self.conversation_json(db, conversation, user)}
            aid = path[len('/appointments/'):]
            row = self.participant(db, 'appointments', aid, user)
            if data.get('revision') != row['revision']:
                raise self.Error('Lịch đã thay đổi. Hãy tải lại trước khi thao tác.', 409)
            action, status = data.get('action'), row['status']
            if action in ('confirm', 'propose', 'acceptProposal'):
                self.api.accounts.require_active_pair(db, row['owner_id'], row['seeker_id'])
            owner = uid == row['owner_id']
            new_status, starts, proposed, proposed_by = status, row['starts'], row['proposed'], row['proposed_by']
            if action == 'cancel' and status in ('pending', 'confirmed'):
                new_status, proposed, proposed_by = 'cancelled', None, None
            elif action == 'reject' and owner and status == 'pending':
                new_status, proposed, proposed_by = 'rejected', None, None
            elif action == 'confirm' and owner and status == 'pending' and proposed is None:
                if starts <= time.time():
                    raise self.Error('Thời gian hẹn đã qua. Hãy đề xuất giờ mới.', 409)
                self.collision(db, row['owner_id'], starts, aid)
                new_status = 'confirmed'
            elif action == 'complete' and owner and status == 'confirmed' and proposed is None:
                if starts > time.time():
                    raise self.Error('Chưa tới giờ hẹn để đánh dấu hoàn thành.', 409)
                new_status = 'completed'
            elif action == 'propose' and status in ('pending', 'confirmed') and proposed is None:
                proposed, proposed_by = self.future(data), uid
                self.collision(db, row['owner_id'], proposed, aid)
            elif action in ('acceptProposal', 'rejectProposal') and status in ('pending', 'confirmed') and proposed is not None and proposed_by != uid:
                if action == 'acceptProposal':
                    if proposed <= time.time():
                        raise self.Error('Giờ đề xuất đã qua. Hãy từ chối và đề xuất lại.', 409)
                    self.collision(db, row['owner_id'], proposed, aid)
                    starts, new_status = proposed, 'confirmed'
                proposed, proposed_by = None, None
            else:
                raise self.Error('Không có quyền thực hiện thao tác ở trạng thái này.', 409)
            db.execute('UPDATE appointments SET status=?,starts=?,proposed=?,proposed_by=?,revision=revision+1 WHERE id=?', (new_status, starts, proposed, proposed_by, aid))
            titles = {
                'cancel': 'Lịch xem phòng đã hủy', 'reject': 'Yêu cầu xem phòng bị từ chối',
                'confirm': 'Lịch xem phòng đã được xác nhận', 'complete': 'Buổi xem phòng đã hoàn thành',
                'propose': 'Có đề xuất đổi giờ xem phòng', 'acceptProposal': 'Giờ xem phòng mới đã được xác nhận',
                'rejectProposal': 'Đề xuất đổi giờ bị từ chối',
            }
            self.api.notify(db, row['seeker_id'] if owner else row['owner_id'],
                            f"appointment:{aid}:{row['revision']}", 'appointment', aid, titles[action])
            return {'appointment': self.appointment_json(db, db.execute('SELECT * FROM appointments WHERE id=?', (aid,)).fetchone(), user)}
        raise self.Error('Không tìm thấy API.', 404)
