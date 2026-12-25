"""Roommate applications and explicitly public profile fields."""
import json
import secrets
import time
from datetime import date


SCHEMA = '''
CREATE TABLE IF NOT EXISTS roommate_requests (
    id TEXT PRIMARY KEY, owner_id TEXT NOT NULL, seeker_id TEXT NOT NULL,
    listing_id TEXT NOT NULL, client_id TEXT NOT NULL, room TEXT NOT NULL,
    introduction TEXT NOT NULL, move_date TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending', revision INTEGER NOT NULL DEFAULT 1,
    created REAL NOT NULL, UNIQUE(seeker_id,client_id)
);
CREATE INDEX IF NOT EXISTS roommate_participants ON roommate_requests(owner_id,seeker_id,status);
'''


class RoommateRequests:
    def __init__(self, api, error_type):
        self.api, self.Error = api, error_type

    def available(self, db, owner_id, listing_id):
        row = db.execute('SELECT payload FROM listings WHERE user_id=? AND id=?', (owner_id, listing_id)).fetchone()
        if row is None:
            return False
        if not self.api.accounts.is_active(db, owner_id):
            return False
        item = json.loads(row['payload'])
        return item['status'] == 'approved' and item['shared'] and int(item['fields'].get('slots', '0')) > 0

    def serialize(self, db, row, user):
        other = row['seeker_id'] if row['owner_id'] == user['id'] else row['owner_id']
        name = db.execute('SELECT name FROM users WHERE id=?', (other,)).fetchone()['name']
        return {'id': row['id'], 'room': json.loads(row['room']), 'otherName': name,
                'applicantId': row['seeker_id'], 'isOwner': row['owner_id'] == user['id'],
                'introduction': row['introduction'], 'moveDate': row['move_date'],
                'status': row['status'], 'revision': row['revision'],
                'available': self.available(db, row['owner_id'], row['listing_id'])}

    def conversation(self, db, row, user):
        db.execute('INSERT OR IGNORE INTO conversations (id,owner_id,seeker_id,listing_id,room,updated) VALUES (?,?,?,?,?,?)',
                   (secrets.token_hex(16), row['owner_id'], row['seeker_id'], row['listing_id'], row['room'], time.time()))
        conversation = db.execute('SELECT * FROM conversations WHERE owner_id=? AND seeker_id=? AND listing_id=?', (row['owner_id'], row['seeker_id'], row['listing_id'])).fetchone()
        return self.api.interactions.conversation_json(db, conversation, user)

    def handle(self, db, method, path, data, user):
        if path == '/roommate-requests':
            if method == 'GET':
                rows = db.execute('SELECT * FROM roommate_requests WHERE owner_id=? OR seeker_id=? ORDER BY created DESC', (user['id'], user['id'])).fetchall()
                return {'requests': [self.serialize(db, row, user) for row in rows]}
            if method == 'POST':
                client_id = self.api.text(data, 'clientId', 100)
                introduction = self.api.text(data, 'introduction', 500)
                move_date = self.api.text(data, 'moveDate', 10)
                if len(introduction) < 20:
                    raise self.Error('Lời giới thiệu cần ít nhất 20 ký tự.')
                old = db.execute('SELECT * FROM roommate_requests WHERE seeker_id=? AND client_id=?', (user['id'], client_id)).fetchone()
                if old:
                    if old['introduction'] != introduction or old['move_date'] != move_date or data.get('roomId') != old['owner_id'] + ':' + old['listing_id']:
                        raise self.Error('Mã thử lại không khớp yêu cầu ban đầu.', 409)
                    return {'request': self.serialize(db, old, user)}
                listing, room = self.api.interactions.listing(db, data.get('roomId'))
                self.api.chat_safety.require_contact(db, user['id'], listing['user_id'])
                if listing['user_id'] == user['id']:
                    raise self.Error('Không thể gửi yêu cầu cho tin của chính bạn.')
                if not self.available(db, listing['user_id'], listing['id']):
                    raise self.Error('Chỉ tin ở ghép đã duyệt và còn chỗ mới nhận yêu cầu.', 409)
                try:
                    parsed = date.fromisoformat(move_date)
                    earliest = max(date.today(), date.fromisoformat(room['fields']['availableDate']))
                    if parsed < earliest:
                        raise ValueError()
                except (ValueError, KeyError):
                    raise self.Error('Ngày chuyển vào phải từ ngày còn trống của phòng và không ở quá khứ.')
                duplicate = db.execute("SELECT id FROM roommate_requests WHERE owner_id=? AND seeker_id=? AND listing_id=? AND status IN ('pending','accepted')", (listing['user_id'], user['id'], listing['id'])).fetchone()
                if duplicate:
                    raise self.Error('Bạn đã có yêu cầu đang chờ hoặc đang trao đổi cho tin này.', 409)
                rid = secrets.token_hex(16)
                db.execute('INSERT INTO roommate_requests (id,owner_id,seeker_id,listing_id,client_id,room,introduction,move_date,created) VALUES (?,?,?,?,?,?,?,?,?)',
                           (rid, listing['user_id'], user['id'], listing['id'], client_id, json.dumps(room, ensure_ascii=False), introduction, move_date, time.time()))
                self.api.notify(db, listing['user_id'], 'roommate:new:' + rid,
                                'roommate', rid, 'Có yêu cầu ở ghép mới')
                return {'request': self.serialize(db, db.execute('SELECT * FROM roommate_requests WHERE id=?', (rid,)).fetchone(), user)}
        if path.startswith('/roommate-requests/'):
            parts = path.split('/')
            if len(parts) not in (3, 4):
                raise self.Error('Không tìm thấy API.', 404)
            row = self.api.interactions.participant(db, 'roommate_requests', parts[2], user)
            if len(parts) == 4 and parts[3] == 'profile' and method == 'GET':
                applicant = db.execute('SELECT * FROM users WHERE id=?', (row['seeker_id'],)).fetchone()
                return {'profile': self.api.profiles.serialize(applicant)}
            if len(parts) == 4 and parts[3] == 'conversation' and method == 'POST':
                if row['status'] != 'accepted':
                    raise self.Error('Yêu cầu chưa được đồng ý trao đổi.', 409)
                return {'conversation': self.conversation(db, row, user)}
            if len(parts) == 3 and method == 'POST':
                if data.get('revision') != row['revision']:
                    raise self.Error('Yêu cầu đã thay đổi. Hãy tải lại trước khi thao tác.', 409)
                action, owner = data.get('action'), user['id'] == row['owner_id']
                if action == 'accept' and owner and row['status'] == 'pending':
                    self.api.chat_safety.require_contact(db, row['owner_id'], row['seeker_id'])
                    if not self.available(db, row['owner_id'], row['listing_id']):
                        raise self.Error('Tin hiện không còn nhận người ở ghép. Không thể đồng ý yêu cầu mới.', 409)
                    current = db.execute('SELECT payload FROM listings WHERE user_id=? AND id=?', (row['owner_id'], row['listing_id'])).fetchone()
                    earliest = max(date.today(), date.fromisoformat(json.loads(current['payload'])['fields']['availableDate']))
                    if date.fromisoformat(row['move_date']) < earliest:
                        raise self.Error('Ngày chuyển vào trong yêu cầu không còn phù hợp. Hãy trao đổi và gửi yêu cầu mới với ngày phù hợp.', 409)
                    status = 'accepted'
                elif action == 'reject' and owner and row['status'] == 'pending':
                    status = 'rejected'
                elif action == 'withdraw' and not owner and row['status'] in ('pending', 'accepted'):
                    status = 'withdrawn'
                else:
                    raise self.Error('Không có quyền thực hiện thao tác ở trạng thái này.', 409)
                db.execute('UPDATE roommate_requests SET status=?,revision=revision+1 WHERE id=?', (status, row['id']))
                self.api.notify(db, row['seeker_id'] if owner else row['owner_id'],
                                f"roommate:{row['id']}:{row['revision']}", 'roommate', row['id'],
                                {'accepted': 'Yêu cầu ở ghép được đồng ý trao đổi',
                                 'rejected': 'Yêu cầu ở ghép bị từ chối',
                                 'withdrawn': 'Yêu cầu ở ghép đã được rút'}[status])
                updated = db.execute('SELECT * FROM roommate_requests WHERE id=?', (row['id'],)).fetchone()
                result = {'request': self.serialize(db, updated, user)}
                if status == 'accepted':
                    result['conversation'] = self.conversation(db, updated, user)
                return result
        raise self.Error('Không tìm thấy API.', 404)
