"""Account-pair blocking and explicitly submitted chat evidence for review."""
import hashlib
import json
import secrets
import time

SCHEMA = '''
CREATE TABLE IF NOT EXISTS user_blocks (
    blocker_id TEXT NOT NULL, blocked_id TEXT NOT NULL, created REAL NOT NULL,
    PRIMARY KEY(blocker_id,blocked_id)
);
CREATE TABLE IF NOT EXISTS chat_reports (
    id TEXT PRIMARY KEY, reporter_id TEXT NOT NULL, target_id TEXT NOT NULL,
    conversation_id TEXT NOT NULL, client_id TEXT NOT NULL, fingerprint TEXT NOT NULL,
    category TEXT NOT NULL, description TEXT NOT NULL, evidence TEXT NOT NULL,
    room_title TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending',
    feedback TEXT NOT NULL DEFAULT '', revision INTEGER NOT NULL DEFAULT 1,
    created REAL NOT NULL, reviewed REAL, UNIQUE(reporter_id,client_id)
);
CREATE TABLE IF NOT EXISTS chat_report_reviews (
    report_id TEXT NOT NULL, admin_id TEXT NOT NULL, action TEXT NOT NULL,
    feedback TEXT NOT NULL, revision INTEGER NOT NULL, created REAL NOT NULL
);
'''
CATEGORIES = ('spam', 'harassment', 'scam', 'other')


class ChatSafety:
    def __init__(self, api, error):
        self.api, self.Error = api, error

    @staticmethod
    def blocked(db, first, second):
        return db.execute('''SELECT 1 FROM user_blocks WHERE
            (blocker_id=? AND blocked_id=?) OR (blocker_id=? AND blocked_id=?)''',
                          (first, second, second, first)).fetchone() is not None

    def require_contact(self, db, first, second):
        self.api.accounts.require_active_pair(db, first, second)
        if self.blocked(db, first, second):
            raise self.Error('Liên hệ đang bị chặn. Không thể gửi tin nhắn hoặc yêu cầu mới.', 403)

    def block(self, db, user, conversation_id, data):
        row = self.api.interactions.participant(db, 'conversations', conversation_id, user)
        other = row['seeker_id'] if user['id'] == row['owner_id'] else row['owner_id']
        if type(data.get('blocked')) is not bool:
            raise self.Error('Trạng thái chặn không hợp lệ.')
        if data['blocked']:
            db.execute('INSERT OR IGNORE INTO user_blocks VALUES (?,?,?)', (user['id'], other, time.time()))
        else:
            db.execute('DELETE FROM user_blocks WHERE blocker_id=? AND blocked_id=?', (user['id'], other))
        return {'conversation': self.api.interactions.conversation_json(db, row, user)}

    def serialize(self, db, row, detail=False, admin=False):
        def name(uid):
            return db.execute('SELECT name FROM users WHERE id=?', (uid,)).fetchone()['name']
        result = {key: row[key] for key in ('id', 'category', 'description', 'status', 'feedback', 'revision')}
        result.update(reporterName=name(row['reporter_id']), targetName=name(row['target_id']),
                      roomTitle=row['room_title'], createdAt=self.api.interactions.iso(row['created']))
        if detail:
            result['evidence'] = json.loads(row['evidence'])
            if admin:
                result['targetId'] = row['target_id']
        return result

    def handle(self, db, method, path, data, user):
        uid = user['id']
        admin = path.startswith('/admin/')
        if admin and user['role'] != 'admin':
            raise self.Error('Chỉ quản trị viên được xử lý báo cáo.', 403)
        if path in ('/chat-reports', '/admin/chat-reports') and method == 'GET':
            rows = db.execute('SELECT * FROM chat_reports WHERE target_id<>? ORDER BY created DESC' if admin else
                              'SELECT * FROM chat_reports WHERE reporter_id=? ORDER BY created DESC',
                              (uid,)).fetchall()
            return {'reports': [self.serialize(db, row) for row in rows]}
        if path == '/chat-reports' and method == 'POST':
            conversation_id = self.api.text(data, 'conversationId', 100)
            conversation = self.api.interactions.participant(db, 'conversations', conversation_id, user)
            client = self.api.text(data, 'clientId', 100)
            category = data.get('category')
            description = self.api.text(data, 'description', 1000)
            ids = data.get('messageIds')
            if category not in CATEGORIES or len(description) < 20:
                raise self.Error('Chọn lý do và mô tả từ 20 đến 1000 ký tự.')
            if not isinstance(ids, list) or not 1 <= len(ids) <= 5 or any(type(i) is not int or i <= 0 for i in ids) or len(set(ids)) != len(ids):
                raise self.Error('Chọn từ 1 đến 5 tin nhắn làm bằng chứng.')
            fingerprint = hashlib.sha256(json.dumps([conversation_id, category, description, sorted(ids)]).encode()).hexdigest()
            old = db.execute('SELECT * FROM chat_reports WHERE reporter_id=? AND client_id=?', (uid, client)).fetchone()
            if old:
                if old['fingerprint'] != fingerprint:
                    raise self.Error('Mã gửi lại không khớp báo cáo ban đầu.', 409)
                return {'report': self.serialize(db, old, True)}
            if db.execute("SELECT 1 FROM chat_reports WHERE reporter_id=? AND conversation_id=? AND status='pending'", (uid, conversation_id)).fetchone():
                raise self.Error('Bạn đã có báo cáo đang chờ xử lý cho hội thoại này. Xem tại Báo cáo hội thoại của tôi.', 409)
            target = conversation['seeker_id'] if uid == conversation['owner_id'] else conversation['owner_id']
            evidence = []
            for message_id in sorted(ids):
                row = db.execute('SELECT * FROM messages WHERE id=? AND conversation_id=?', (message_id, conversation_id)).fetchone()
                if row is None or row['sender_id'] != target:
                    raise self.Error('Chỉ chọn tin nhắn của người được báo cáo trong hội thoại này.')
                message = self.api.interactions.message_json(db, row, user)
                evidence.append({key: message[key] for key in ('id', 'senderName', 'text', 'image', 'createdAt')})
            if sum(len(message['image']) for message in evidence) > 3 * 1024 * 1024:
                raise self.Error('Ảnh bằng chứng quá lớn. Hãy chọn ít ảnh hơn.')
            rid = secrets.token_hex(16)
            room_title = json.loads(conversation['room'])['fields']['title']
            db.execute('''INSERT INTO chat_reports
                (id,reporter_id,target_id,conversation_id,client_id,fingerprint,category,description,evidence,room_title,created)
                VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
                       (rid, uid, target, conversation_id, client, fingerprint, category, description,
                        json.dumps(evidence, ensure_ascii=False), room_title, time.time()))
            return {'report': self.serialize(db, db.execute('SELECT * FROM chat_reports WHERE id=?', (rid,)).fetchone(), True)}
        prefix = '/admin/chat-reports/' if admin else '/chat-reports/'
        if path.startswith(prefix):
            rid = path[len(prefix):]
            row = db.execute('SELECT * FROM chat_reports WHERE id=?', (rid,)).fetchone()
            if row is None or (not admin and row['reporter_id'] != uid) or (admin and row['target_id'] == uid):
                raise self.Error('Không tìm thấy báo cáo.', 404)
            if method == 'GET':
                return {'report': self.serialize(db, row, True, admin)}
            if method == 'POST' and admin:
                if uid in (row['reporter_id'], row['target_id']):
                    raise self.Error('Không tự xử lý báo cáo liên quan tới tài khoản của mình.', 403)
                if type(data.get('revision')) is not int or data['revision'] != row['revision'] or row['status'] != 'pending':
                    raise self.Error('Báo cáo đã được xử lý hoặc thay đổi. Hãy tải lại.', 409)
                action = data.get('action')
                if action not in ('resolved', 'dismissed'):
                    raise self.Error('Thao tác không hợp lệ.')
                feedback = self.api.text(data, 'feedback', 1000)
                db.execute('UPDATE chat_reports SET status=?,feedback=?,revision=revision+1,reviewed=? WHERE id=?',
                           (action, feedback, time.time(), rid))
                db.execute('INSERT INTO chat_report_reviews VALUES (?,?,?,?,?,?)',
                           (rid, uid, action, feedback, row['revision'], time.time()))
                return {'report': self.serialize(db, db.execute('SELECT * FROM chat_reports WHERE id=?', (rid,)).fetchone(), True, True)}
        raise self.Error('Không tìm thấy API.', 404)
