"""Private, persistent search needs and notification delivery preferences."""
import json
import math
from datetime import date

SCHEMA = '''CREATE TABLE IF NOT EXISTS user_preferences (
    user_id TEXT NOT NULL, kind TEXT NOT NULL, payload TEXT NOT NULL,
    revision INTEGER NOT NULL, PRIMARY KEY(user_id, kind)
);'''
NOTIFICATION_KEYS = ('listing', 'appointment', 'reminder', 'roommate', 'environment')


class UserPreferences:
    def __init__(self, error):
        self.error = error

    def read(self, db, uid, kind):
        row = db.execute('SELECT payload,revision FROM user_preferences WHERE user_id=? AND kind=?',
                         (uid, kind)).fetchone()
        default = {key: True for key in NOTIFICATION_KEYS} if kind == 'notifications' else None
        return {'preferences': json.loads(row['payload']) if row else default,
                'revision': row['revision'] if row else 0}

    def handle(self, db, uid, kind, method, data):
        current = self.read(db, uid, kind)
        if method == 'GET':
            return current
        if type(data.get('revision')) is not int or data['revision'] != current['revision']:
            raise self.error('Cài đặt đã thay đổi. Hãy tải lại trước khi lưu.', 409)
        value = data.get('preferences')
        if not isinstance(value, dict):
            raise self.error('Cài đặt không hợp lệ.')
        if kind == 'notifications':
            if set(value) != set(NOTIFICATION_KEYS) or any(type(v) is not bool for v in value.values()):
                raise self.error('Lựa chọn thông báo không hợp lệ.')
        else:
            self.validate_search(value)
        revision = current['revision'] + 1
        db.execute('''INSERT INTO user_preferences VALUES (?,?,?,?)
            ON CONFLICT(user_id,kind) DO UPDATE SET payload=excluded.payload,revision=excluded.revision''',
                   (uid, kind, json.dumps(value, ensure_ascii=False), revision))
        return {'preferences': value, 'revision': revision}

    def validate_search(self, value):
        if value == {'skipped': True}:
            return
        keys = {'name', 'address', 'latitude', 'longitude', 'radiusKm',
                'maxPriceMillions', 'need', 'moveDate', 'skipped'}
        if set(value) != keys or value['skipped'] is not False:
            raise self.error('Nhu cầu tìm phòng không hợp lệ.')
        for key, limit in (('name', 200), ('address', 500)):
            if not isinstance(value[key], str) or not value[key].strip() or len(value[key]) > limit:
                raise self.error('Chọn trường hoặc khu vực hợp lệ.')
        def number(key, low, high):
            v = value[key]
            return type(v) in (int, float) and math.isfinite(v) and low <= v <= high
        if not (number('latitude', -90, 90) and number('longitude', -180, 180)
                and number('radiusKm', 0.1, 100) and number('maxPriceMillions', 0.1, 1000)):
            raise self.error('Vị trí, bán kính hoặc ngân sách không hợp lệ.')
        if value['need'] not in ('rent', 'shared'):
            raise self.error('Chọn thuê phòng hoặc ở ghép.')
        try:
            move = date.fromisoformat(value['moveDate'])
        except (TypeError, ValueError):
            raise self.error('Ngày chuyển vào không hợp lệ.')
        if move < date.today():
            raise self.error('Ngày chuyển vào không được ở quá khứ.')

    def notification_enabled(self, db, uid, event_key, kind):
        category = 'reminder' if event_key.startswith('reminder:') else kind
        return self.read(db, uid, 'notifications')['preferences'].get(category, True)
