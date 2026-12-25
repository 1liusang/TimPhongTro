"""Aggregate-only administrator metrics; no chat contents or account contacts."""
from datetime import datetime, timedelta, timezone
from urllib.parse import urlsplit, parse_qs


def statistics(api, db, raw_path, user, error):
    if user['role'] != 'admin':
        raise error('Chỉ quản trị viên được xem thống kê.', 403)
    try:
        days = int(parse_qs(urlsplit(raw_path).query).get('days', ['30'])[0])
    except ValueError:
        raise error('Khoảng thời gian thống kê không hợp lệ.')
    if days not in (7, 30, 90):
        raise error('Chọn thống kê 7, 30 hoặc 90 ngày.')
    # Keep the existing UTC API for the app. The dashboard groups by local calendar day.
    local = parse_qs(urlsplit(raw_path).query).get('tz', ['utc'])[0] == 'vn'
    now = datetime.now(timezone(timedelta(hours=7)) if local else timezone.utc)
    start = now.replace(hour=0, minute=0, second=0, microsecond=0) - timedelta(days=days - 1)
    def count(query, params=()):
        return db.execute(query, params).fetchone()[0]
    totals = {
        'users': count('SELECT COUNT(*) FROM users'),
        'activeUsers': count("SELECT COUNT(*) FROM users WHERE account_status='active'"),
        'lockedUsers': count("SELECT COUNT(*) FROM users WHERE account_status='locked'"),
        'administrators': count("SELECT COUNT(*) FROM users WHERE role='admin'"),
        'listings': count('SELECT COUNT(*) FROM listings'),
        'publicListings': count("""SELECT COUNT(*) FROM listings l LEFT JOIN users u ON u.id=l.user_id
            WHERE json_extract(l.payload,'$.status')='approved' AND (l.user_id='nhatot' OR u.account_status='active')"""),
        'conversations': count('SELECT COUNT(*) FROM conversations'),
        'messages': count('SELECT COUNT(*) FROM messages'),
        'appointments': count('SELECT COUNT(*) FROM appointments'),
        'roommateRequests': count('SELECT COUNT(*) FROM roommate_requests'),
        'environmentReports': count('SELECT COUNT(*) FROM environment_reports'),
        'chatReports': count('SELECT COUNT(*) FROM chat_reports'),
        'savedRooms': count('SELECT COUNT(*) FROM saved_rooms'),
    }
    def breakdown(table, column):
        return {row[0]: row[1] for row in db.execute(f'SELECT {column},COUNT(*) FROM {table} GROUP BY {column}')}
    daily = {(start + timedelta(days=i)).date().isoformat(): {'date': (start + timedelta(days=i)).date().isoformat(),
             'users': 0, 'messages': 0, 'appointments': 0, 'environmentReports': 0,
             'roommateRequests': 0, 'chatReports': 0, 'publications': 0} for i in range(days)}
    activity = {}
    for key, table, column in (('users', 'users', 'created_at'), ('messages', 'messages', 'created'),
                                ('appointments', 'appointments', 'created'), ('environmentReports', 'environment_reports', 'created'),
                                ('roommateRequests', 'roommate_requests', 'created'),
                                ('chatReports', 'chat_reports', 'created'),
                                ('publications', 'listings', 'published_at')):
        rows = db.execute(f"""SELECT date({column},'unixepoch',?),COUNT(*) FROM {table}
                              WHERE {column}>=? AND {column}<=? GROUP BY 1""",
                          ('+7 hours' if local else '+0 hours', start.timestamp(), now.timestamp())).fetchall()
        activity[key] = sum(row[1] for row in rows)
        for day, total in rows:
            if day in daily:
                daily[day][key] = total
    return {'generatedAt': now.isoformat(), 'timezone': 'UTC+7' if local else 'UTC', 'days': days,
            'totals': totals, 'activity': activity, 'daily': list(daily.values()),
            'listingStatuses': breakdown('listings', "json_extract(payload,'$.status')"),
            'appointmentStatuses': breakdown('appointments', 'status'),
            'environmentStatuses': breakdown('environment_reports', 'status'),
            'usersWithoutJoinDate': count('SELECT COUNT(*) FROM users WHERE created_at IS NULL')}
