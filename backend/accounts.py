"""Audited administrator actions on normal accounts; no role mutation API."""
import hashlib
import json
import secrets
import time
from urllib.parse import urlsplit, parse_qs, unquote

from nhatot import normalize

SCHEMA = '''CREATE TABLE IF NOT EXISTS account_events (
    id TEXT PRIMARY KEY, user_id TEXT NOT NULL, admin_id TEXT NOT NULL,
    client_id TEXT NOT NULL, fingerprint TEXT NOT NULL,
    action TEXT NOT NULL, reason TEXT NOT NULL, created REAL NOT NULL,
    UNIQUE(admin_id,client_id)
);'''


class Accounts:
    def __init__(self, api, error):
        self.api, self.Error = api, error

    @staticmethod
    def is_active(db, uid):
        row = db.execute('SELECT account_status FROM users WHERE id=?', (uid,)).fetchone()
        return row is not None and row['account_status'] == 'active'

    def require_active_pair(self, db, first, second):
        if not self.is_active(db, first) or not self.is_active(db, second):
            raise self.Error('Một tài khoản đang bị khóa. Không thể tạo liên hệ hoặc xác nhận yêu cầu mới.', 403)

    def events(self, db, uid, admin=False):
        rows = db.execute('SELECT e.*,u.name AS admin_name FROM account_events e JOIN users u ON u.id=e.admin_id WHERE e.user_id=? ORDER BY e.created DESC,e.rowid DESC', (uid,)).fetchall()
        return [{'id': r['id'], 'action': r['action'], 'reason': r['reason'],
                 'createdAt': self.api.interactions.iso(r['created']),
                 'adminName': r['admin_name'] if admin else 'Ban quản trị'} for r in rows]

    def serialize(self, db, row, user, detail=False):
        counts = db.execute("SELECT COUNT(*),COALESCE(SUM(json_extract(payload,'$.status')='approved'),0) FROM listings WHERE user_id=?", (row['id'],)).fetchone()
        result = {key: row[key] for key in ('id', 'name', 'phone', 'role')}
        result.update(status=row['account_status'], lockReason=row['lock_reason'], revision=row['account_revision'],
                      joinedAt=self.api.interactions.iso(row['created_at']) if row['created_at'] else None,
                      canManage=row['id'] != user['id'] and row['role'] != 'admin',
                      totalListings=counts[0], publicListings=counts[1] if row['account_status'] == 'active' else 0)
        if detail:
            result['events'] = self.events(db, row['id'], True)
        return result

    def handle(self, db, method, raw_path, data, user):
        parsed = urlsplit(raw_path)
        path = parsed.path
        if path == '/account-status' and method == 'GET':
            return {'status': user['account_status'], 'events': self.events(db, user['id'])}
        if user['role'] != 'admin':
            raise self.Error('Chỉ quản trị viên được quản lý tài khoản.', 403)
        if path == '/admin/accounts' and method == 'GET':
            query = parse_qs(parsed.query)
            term = query.get('q', [''])[0].strip()
            status = query.get('status', ['all'])[0]
            try:
                offset = int(query.get('offset', ['0'])[0])
            except ValueError:
                raise self.Error('Vị trí tải danh sách không hợp lệ.')
            if len(term) > 100 or status not in ('all', 'active', 'locked') or not 0 <= offset <= 1000000:
                raise self.Error('Điều kiện tìm tài khoản không hợp lệ.')
            where, params = 'WHERE 1=1', []
            if term:
                db.create_function('search_name', 1, lambda name: normalize(name) or name.casefold())
                where += ' AND (instr(search_name(name),?)>0 OR instr(phone,?)>0)'
                params.extend([normalize(term) or term.casefold(), term])
            if status != 'all':
                where += ' AND account_status=?'
                params.append(status)
            total = db.execute('SELECT COUNT(*) FROM users ' + where, params).fetchone()[0]
            rows = db.execute('SELECT * FROM users ' + where + ' ORDER BY name,id LIMIT 30 OFFSET ?', [*params, offset]).fetchall()
            return {'accounts': [self.serialize(db, row, user) for row in rows], 'total': total,
                    'nextOffset': offset + len(rows) if offset + len(rows) < total else None}
        if path.startswith('/admin/accounts/'):
            uid = unquote(path[len('/admin/accounts/'):])
            target = db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone()
            if target is None:
                raise self.Error('Không tìm thấy tài khoản.', 404)
            if method == 'GET':
                return {'account': self.serialize(db, target, user, True)}
            if method == 'POST':
                client = self.api.text(data, 'clientId', 100)
                action = data.get('action')
                reason = self.api.text(data, 'reason', 1000)
                revision = data.get('revision')
                if action not in ('warn', 'lock', 'unlock') or type(revision) is not int:
                    raise self.Error('Thao tác quản trị tài khoản không hợp lệ.')
                fingerprint = hashlib.sha256(json.dumps([uid, action, reason, revision]).encode()).hexdigest()
                old = db.execute('SELECT fingerprint FROM account_events WHERE admin_id=? AND client_id=?', (user['id'], client)).fetchone()
                if old:
                    if old['fingerprint'] != fingerprint:
                        raise self.Error('Mã gửi lại không khớp quyết định ban đầu.', 409)
                    return {'account': self.serialize(db, target, user, True)}
                if uid == user['id'] or target['role'] == 'admin':
                    raise self.Error('Không thực hiện thao tác quản trị với chính mình hoặc tài khoản quản trị viên.', 403)
                if revision != target['account_revision']:
                    raise self.Error('Tài khoản đã được xử lý hoặc thay đổi. Hãy tải lại trước khi thao tác.', 409)
                if (action == 'lock' and target['account_status'] != 'active') or (action == 'unlock' and target['account_status'] != 'locked'):
                    raise self.Error('Thao tác không phù hợp với trạng thái hiện tại.', 409)
                status = 'locked' if action == 'lock' else 'active' if action == 'unlock' else target['account_status']
                lock_reason = reason if action == 'lock' else '' if action == 'unlock' else target['lock_reason']
                db.execute('UPDATE users SET account_status=?,lock_reason=?,account_revision=account_revision+1 WHERE id=?', (status, lock_reason, uid))
                if action == 'lock':
                    db.execute('UPDATE sessions SET expires=0 WHERE user_id=?', (uid,))
                eid = secrets.token_hex(16)
                db.execute('INSERT INTO account_events VALUES (?,?,?,?,?,?,?,?)', (eid, uid, user['id'], client, fingerprint, action, reason, time.time()))
                titles = {'warn': 'Cảnh báo từ ban quản trị', 'lock': 'Tài khoản đã bị khóa', 'unlock': 'Tài khoản đã được mở khóa'}
                self.api.notify(db, uid, 'account:' + eid, 'account', eid, titles[action], reason)
                updated = db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone()
                return {'account': self.serialize(db, updated, user, True)}
        raise self.Error('Không tìm thấy API.', 404)
