"""Moderated environmental reports; evidence and reporter identity stay private."""
import base64
import hashlib
import json
import secrets
import time
from urllib.parse import unquote

CATEGORIES = {'security', 'flooding', 'sanitation', 'noise', 'infrastructure', 'costs'}
SEVERITIES = {'minor': 1, 'noticeable': 2, 'serious': 3}
SCHEMA = '''
CREATE TABLE IF NOT EXISTS environment_reports (
    id TEXT PRIMARY KEY, reporter_id TEXT NOT NULL, room_id TEXT NOT NULL,
    client_id TEXT NOT NULL, fingerprint TEXT NOT NULL, room TEXT NOT NULL,
    payload TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending',
    feedback TEXT NOT NULL DEFAULT '', revision INTEGER NOT NULL DEFAULT 1,
    created REAL NOT NULL, moderated REAL NOT NULL DEFAULT 0,
    last_update_id TEXT NOT NULL DEFAULT '', last_update_fingerprint TEXT NOT NULL DEFAULT '',
    UNIQUE(reporter_id,client_id)
);
CREATE INDEX IF NOT EXISTS environment_public ON environment_reports(room_id,status);
CREATE TABLE IF NOT EXISTS environment_reviews (
    report_id TEXT NOT NULL, admin_id TEXT NOT NULL, action TEXT NOT NULL,
    feedback TEXT NOT NULL, revision INTEGER NOT NULL, created REAL NOT NULL
);
'''


class Evidence:
    def __init__(self, data, mime):
        self.data, self.mime = data, mime


class EnvironmentReports:
    def __init__(self, api, error_type):
        self.api, self.Error = api, error_type

    def validate(self, db, data, existing=None, old_categories=(), report_id=None):
        categories = data.get('categories')
        if not isinstance(categories, list) or not categories or any(not isinstance(item, str) or not self.api.catalog.allowed(db, 'environment', item, old_categories, ('environment', report_id) if report_id else None) for item in categories):
            raise self.Error('Chọn ít nhất một nhóm vấn đề hợp lệ.')
        severity = data.get('severity')
        if not isinstance(severity, str) or severity not in SEVERITIES:
            raise self.Error('Chọn mức độ ảnh hưởng.')
        description = self.api.text(data, 'description', 500)
        if len(description) < 20:
            raise self.Error('Mô tả cần từ 20 đến 500 ký tự.')
        observed = data.get('observedAt', '')
        anonymous = data.get('anonymous', False)
        if not isinstance(observed, str) or len(observed) > 100 or not isinstance(anonymous, bool):
            raise self.Error('Thời gian ghi nhận hoặc lựa chọn danh tính không hợp lệ.')
        attachments = data.get('evidence', [])
        if not isinstance(attachments, list) or len(attachments) > 5:
            raise self.Error('Chỉ được đính kèm tối đa 5 tệp.')
        normalized, total = [], 0
        for attachment in attachments:
            if not isinstance(attachment, dict):
                raise self.Error('Tệp minh chứng không hợp lệ.')
            if 'existingIndex' in attachment:
                index = attachment['existingIndex']
                if isinstance(index, bool) or not isinstance(index, int) or existing is None or not 0 <= index < len(existing):
                    raise self.Error('Minh chứng cũ không còn hợp lệ. Hãy tải lại phản ánh.')
                attachment = existing[index]
            kind, encoded = attachment.get('kind'), attachment.get('data')
            if kind not in ('image', 'video') or not isinstance(encoded, str) or len(encoded) > 4 * 1024 * 1024:
                raise self.Error('Tệp minh chứng quá lớn hoặc không hợp lệ.')
            try:
                raw = base64.b64decode(encoded, validate=True)
            except (ValueError, TypeError):
                raise self.Error('Không đọc được tệp minh chứng.')
            total += len(raw)
            if not raw or total > 3 * 1024 * 1024:
                raise self.Error('Tổng minh chứng tối đa 3 MB.')
            if kind == 'image' and raw.startswith(b'\x89PNG\r\n\x1a\n'):
                mime = 'image/png'
            elif kind == 'image' and raw.startswith(b'\xff\xd8\xff'):
                mime = 'image/jpeg'
            elif kind == 'video' and len(raw) >= 12 and raw[4:8] == b'ftyp':
                mime = 'video/mp4'
            else:
                raise self.Error('Minh chứng cần là ảnh JPEG/PNG hoặc video MP4.')
            normalized.append({'kind': kind, 'data': encoded, 'mime': mime, 'size': len(raw)})
        return {'categories': sorted(set(categories)), 'severity': severity, 'description': description,
                'observedAt': observed.strip(), 'anonymous': anonymous, 'evidence': normalized}

    def private(self, db, row, admin=False):
        payload = json.loads(row['payload'])
        result = {**payload, 'id': row['id'], 'room': json.loads(row['room']), 'status': row['status'],
                  'feedback': row['feedback'], 'revision': row['revision'],
                  'evidence': [{'index': index, 'kind': item['kind'], 'mime': item['mime'], 'size': item['size']} for index, item in enumerate(payload['evidence'])]}
        if admin:
            reporter = db.execute('SELECT name FROM users WHERE id=?', (row['reporter_id'],)).fetchone()
            result.update(reporterId=row['reporter_id'], reporterName=reporter['name'],
                          createdAt=self.api.interactions.iso(row['created']))
        return result

    def public(self, db, row):
        payload = json.loads(row['payload'])
        name = 'Người gửi ẩn danh'
        if not payload['anonymous']:
            name = db.execute('SELECT name FROM users WHERE id=?', (row['reporter_id'],)).fetchone()['name']
        return {key: payload[key] for key in ('categories', 'severity', 'description', 'observedAt')} | {'id': row['id'], 'authorName': name}

    def summary(self, db, room_id):
        rows = db.execute("SELECT payload FROM environment_reports WHERE room_id=? AND status='approved'", (room_id,)).fetchall()
        payloads = [json.loads(row['payload']) for row in rows]
        return {'count': len(rows), 'severity': max((item['severity'] for item in payloads), key=lambda key: SEVERITIES[key], default=None),
                'categories': sorted({category for item in payloads for category in item['categories']})}

    def own_or_admin(self, db, report_id, user):
        row = db.execute('SELECT * FROM environment_reports WHERE id=?', (report_id,)).fetchone()
        if row is None:
            raise self.Error('Không tìm thấy phản ánh.', 404)
        if row['reporter_id'] != user['id'] and user['role'] != 'admin':
            raise self.Error('Bạn không có quyền xem phản ánh này.', 403)
        return row

    def handle(self, db, method, path, data, user=None):
        if method == 'GET' and path.startswith('/environment/public/'):
            room_id = unquote(path[len('/environment/public/'):])
            rows = db.execute("SELECT * FROM environment_reports WHERE room_id=? AND status='approved' ORDER BY moderated DESC", (room_id,)).fetchall()
            return {'reports': [self.public(db, row) for row in rows], 'summary': self.summary(db, room_id)}
        if path.startswith('/admin/environment'):
            if user['role'] != 'admin':
                raise self.Error('Chỉ quản trị viên được kiểm duyệt phản ánh.', 403)
            if method == 'GET' and path == '/admin/environment-reports':
                rows = db.execute('SELECT * FROM environment_reports ORDER BY created DESC').fetchall()
                return {'reports': [self.private(db, row, admin=True) for row in rows]}
            if method == 'POST' and path == '/admin/environment-review':
                report_id = self.api.text(data, 'reportId', 100)
                row = self.own_or_admin(db, report_id, user)
                if data.get('revision') != row['revision']:
                    raise self.Error('Phản ánh đã thay đổi. Hãy tải lại trước khi duyệt.', 409)
                action = data.get('action')
                feedback = ''
                if action == 'approve' and row['status'] == 'pending':
                    status = 'approved'
                elif action in ('needsEvidence', 'reject') and row['status'] in ('pending', 'approved', 'needsEvidence'):
                    feedback = self.api.text(data, 'feedback', 500)
                    status = 'needsEvidence' if action == 'needsEvidence' else 'rejected'
                else:
                    raise self.Error('Không thể duyệt ở trạng thái hiện tại.', 409)
                db.execute('UPDATE environment_reports SET status=?,feedback=?,revision=revision+1,moderated=? WHERE id=?', (status, feedback, time.time(), row['id']))
                db.execute('INSERT INTO environment_reviews VALUES (?,?,?,?,?,?)', (row['id'], user['id'], action, feedback, row['revision'], time.time()))
                self.api.notify(db, row['reporter_id'], f"environment:{row['id']}:{row['revision']}",
                                'environment', row['id'],
                                {'approved': 'Phản ánh đã được duyệt', 'needsEvidence': 'Phản ánh cần bổ sung bằng chứng',
                                 'rejected': 'Phản ánh bị từ chối hoặc gỡ công khai'}[status], feedback)
                return {'ok': True}
        if path == '/environment-reports':
            if method == 'GET':
                rows = db.execute('SELECT * FROM environment_reports WHERE reporter_id=? ORDER BY created DESC', (user['id'],)).fetchall()
                return {'reports': [self.private(db, row) for row in rows]}
            if method == 'POST':
                client_id = self.api.text(data, 'clientId', 100)
                payload = self.validate(db, data)
                room_id = self.api.text(data, 'roomId', 200)
                fingerprint = hashlib.sha256(json.dumps([room_id, payload], sort_keys=True).encode()).hexdigest()
                existing = db.execute('SELECT * FROM environment_reports WHERE reporter_id=? AND client_id=?', (user['id'], client_id)).fetchone()
                if existing:
                    if existing['fingerprint'] != fingerprint:
                        raise self.Error('Mã thử lại không khớp phản ánh ban đầu.', 409)
                    return {'report': self.private(db, existing)}
                listing, room = self.api.interactions.listing(db, room_id, require_public=False)
                if listing['published_at'] <= 0 or json.loads(listing['payload'])['status'] not in ('approved', 'hidden', 'closed'):
                    raise self.Error('Hãy chọn phòng đã được duyệt để gửi phản ánh.', 409)
                report_id = secrets.token_hex(16)
                db.execute('INSERT INTO environment_reports (id,reporter_id,room_id,client_id,fingerprint,room,payload,created) VALUES (?,?,?,?,?,?,?,?)',
                           (report_id, user['id'], room_id, client_id, fingerprint, json.dumps(room, ensure_ascii=False), json.dumps(payload, ensure_ascii=False), time.time()))
                return {'report': self.private(db, db.execute('SELECT * FROM environment_reports WHERE id=?', (report_id,)).fetchone())}
        if path.startswith('/environment-reports/'):
            parts = path.split('/')
            row = self.own_or_admin(db, parts[2], user)
            if len(parts) == 5 and parts[3] == 'evidence' and method == 'GET':
                try:
                    index = int(parts[4])
                    evidence = json.loads(row['payload'])['evidence']
                    if not 0 <= index < len(evidence):
                        raise ValueError()
                    item = evidence[index]
                except (ValueError, IndexError):
                    raise self.Error('Không tìm thấy tệp minh chứng.', 404)
                return Evidence(base64.b64decode(item['data']), item['mime'])
            if len(parts) == 3 and method == 'PUT':
                if row['reporter_id'] != user['id']:
                    raise self.Error('Chỉ người gửi được bổ sung nội dung phản ánh.', 403)
                update_id = self.api.text(data, 'clientId', 100)
                fingerprint = hashlib.sha256(json.dumps({key: data.get(key) for key in ('categories', 'severity', 'description', 'observedAt', 'anonymous', 'evidence')}, sort_keys=True).encode()).hexdigest()
                if row['last_update_id'] == update_id:
                    if row['last_update_fingerprint'] != fingerprint:
                        raise self.Error('Mã thử lại không khớp nội dung bổ sung.', 409)
                    return {'report': self.private(db, row)}
                if row['status'] not in ('needsEvidence', 'rejected') or data.get('revision') != row['revision']:
                    raise self.Error('Phản ánh đã thay đổi hoặc chưa cho phép sửa. Hãy tải lại.', 409)
                previous = json.loads(row['payload'])
                payload = self.validate(db, data, previous['evidence'], previous['categories'], row['id'])
                db.execute("UPDATE environment_reports SET payload=?,status='pending',feedback='',revision=revision+1,last_update_id=?,last_update_fingerprint=? WHERE id=?", (json.dumps(payload, ensure_ascii=False), update_id, fingerprint, row['id']))
                return {'report': self.private(db, db.execute('SELECT * FROM environment_reports WHERE id=?', (row['id'],)).fetchone())}
        raise self.Error('Không tìm thấy API.', 404)
