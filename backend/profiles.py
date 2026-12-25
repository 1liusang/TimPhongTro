"""Own profile editing and whitelisted public views with account privacy controls."""
import base64
import json
import struct
from urllib.parse import unquote

DEFAULT_PRIVACY = {'showAvatar': True, 'showSchool': True, 'showIntroduction': True, 'allowListingPhone': True}


class Profiles:
    def __init__(self, api, error):
        self.api, self.Error = api, error

    @staticmethod
    def privacy(user):
        return {**DEFAULT_PRIVACY, **json.loads(user['profile_privacy'])}

    def serialize(self, user, private=False):
        settings = self.privacy(user)
        result = {key: user[key] for key in ('id', 'name', 'school', 'introduction', 'avatar')}
        if not private:
            for field, key in (('school', 'showSchool'), ('introduction', 'showIntroduction'), ('avatar', 'showAvatar')):
                if not settings[key]:
                    result[field] = ''
        result['joinedAt'] = self.api.interactions.iso(user['created_at']) if user['created_at'] else None
        if private:
            result['revision'] = user['profile_revision']
        return result

    def validate_avatar(self, value):
        if not isinstance(value, str) or len(value) > 350000:
            raise self.Error('Ảnh đại diện cần là JPEG/PNG dưới 250 KB.')
        if not value:
            return
        try:
            raw = base64.b64decode(value, validate=True)
            if len(raw) > 250 * 1024:
                raise ValueError()
            width = height = 0
            if raw.startswith(b'\x89PNG\r\n\x1a\n') and len(raw) >= 33 and raw[12:16] == b'IHDR':
                width, height = struct.unpack('>II', raw[16:24])
                if not raw.endswith(b'IEND\xaeB`\x82'):
                    raise ValueError()
            elif raw.startswith(b'\xff\xd8') and raw.endswith(b'\xff\xd9'):
                offset = 2
                while offset + 4 <= len(raw):
                    if raw[offset] != 255:
                        raise ValueError()
                    marker = raw[offset + 1]
                    if marker == 255:
                        offset += 1
                        continue
                    length = int.from_bytes(raw[offset + 2:offset + 4], 'big')
                    if length < 2 or offset + 2 + length > len(raw):
                        raise ValueError()
                    if marker in (0xC0, 0xC1, 0xC2):
                        height, width = struct.unpack('>HH', raw[offset + 5:offset + 9])
                        break
                    offset += length + 2
            if not (0 < width <= 1024 and 0 < height <= 1024):
                raise ValueError()
        except (ValueError, TypeError, struct.error):
            raise self.Error('Ảnh đại diện cần là JPEG/PNG hợp lệ, tối đa 1024 × 1024 và 250 KB.')

    def public(self, db, path):
        uid = unquote(path[len('/public-profiles/'):])
        user = db.execute('SELECT * FROM users WHERE id=?', (uid,)).fetchone()
        rows = db.execute("SELECT * FROM listings WHERE user_id=? AND json_extract(payload,'$.status')='approved' ORDER BY published_at DESC", (uid,)).fetchall()
        if user is None or not rows or user['account_status'] != 'active':
            raise self.Error('Hồ sơ không còn tin công khai để hiển thị.', 404)
        rooms = [{**self.api.public_listing(db, row), 'environment': self.api.environment.summary(db, uid + ':' + row['id'])} for row in rows]
        return {'profile': self.serialize(user), 'rooms': rooms}

    def handle(self, db, method, path, data, user):
        if path == '/profile':
            if method == 'GET':
                return {'profile': self.serialize(user, True)}
            if method == 'PUT':
                if type(data.get('revision')) is not int or data['revision'] != user['profile_revision']:
                    raise self.Error('Hồ sơ đã thay đổi. Hãy tải lại trước khi lưu.', 409)
                name = self.api.text(data, 'name', 100)
                school, intro = data.get('school', ''), data.get('introduction', '')
                avatar = data.get('avatar', user['avatar'])
                if len(name) < 2 or not isinstance(school, str) or len(school) > 120 or not isinstance(intro, str) or len(intro) > 500:
                    raise self.Error('Tên cần từ 2 ký tự, trường tối đa 120 và giới thiệu tối đa 500 ký tự.')
                self.validate_avatar(avatar)
                db.execute('UPDATE users SET name=?,school=?,introduction=?,avatar=?,profile_revision=profile_revision+1 WHERE id=?',
                           (name, school.strip(), intro.strip(), avatar, user['id']))
                updated = db.execute('SELECT * FROM users WHERE id=?', (user['id'],)).fetchone()
                return {'profile': self.serialize(updated, True)}
        if path == '/profile-privacy':
            if method == 'GET':
                return {'preferences': self.privacy(user), 'revision': user['privacy_revision']}
            if method == 'PUT':
                if type(data.get('revision')) is not int or data['revision'] != user['privacy_revision']:
                    raise self.Error('Quyền riêng tư đã thay đổi. Hãy tải lại trước khi lưu.', 409)
                value = data.get('preferences')
                if not isinstance(value, dict) or set(value) != set(DEFAULT_PRIVACY) or any(type(v) is not bool for v in value.values()):
                    raise self.Error('Lựa chọn quyền riêng tư không hợp lệ.')
                db.execute('UPDATE users SET profile_privacy=?,privacy_revision=privacy_revision+1 WHERE id=?', (json.dumps(value), user['id']))
                return {'preferences': value, 'revision': user['privacy_revision'] + 1}
        raise self.Error('Không tìm thấy API.', 404)
