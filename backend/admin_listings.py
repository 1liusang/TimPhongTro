"""Admin views over submitted listings. Drafts and private notes stay private."""
import json
import time
from urllib.parse import parse_qs, urlsplit

import nhatot


BASE = """ FROM listings l LEFT JOIN users u ON l.user_id=u.id
           WHERE json_extract(l.payload,'$.status')<>'draft'
             AND (u.id IS NOT NULL OR l.user_id='nhatot')"""
FIELDS = """SELECT l.user_id,l.id,l.revision,l.published_at,l.review_reason,
                   COALESCE(u.name,'Chợ Tốt') AS owner_name,
                   COALESCE(u.account_status,'active') AS owner_status,"""


def metadata(row):
    return {'ownerId': row['user_id'], 'listingId': row['id'],
            'ownerName': row['owner_name'], 'ownerStatus': row['owner_status'],
            'revision': row['revision'], 'reason': row['review_reason'],
            'publishedAt': row['published_at'] or None}


def inventory(db, path, error):
    args = parse_qs(urlsplit(path).query)
    def param(k, default=''):
        return args.get(k, [default])[0].strip()
    term, status, source = param('q'), param('status', 'all'), param('source', 'all')
    try:
        offset = int(param('offset', '0'))
        limit = int(param('limit', '12'))
    except ValueError:
        raise error('Phân trang không hợp lệ.')
    if not 0 <= offset <= 1000000 or not 1 <= limit <= 50 or len(term) > 120:
        raise error('Bộ lọc tin không hợp lệ.')
    if status not in ('all', 'public', 'approved', 'pending', 'changesRequested', 'hidden', 'closed'):
        raise error('Trạng thái tin không hợp lệ.')
    if source not in ('all', 'member', 'nhatot'):
        raise error('Nguồn tin không hợp lệ.')
    clause, params = BASE, []
    owner = param('ownerId')
    if len(owner) > 100:
        raise error('Mã người đăng không hợp lệ.')
    if owner:
        clause += ' AND l.user_id=?'
        params.append(owner)
    if status == 'public':
        clause += """ AND json_extract(l.payload,'$.status')='approved'
                      AND (l.user_id='nhatot' OR u.account_status='active')"""
    elif status != 'all':
        clause += " AND json_extract(l.payload,'$.status')=?"
        params.append(status)
    if source != 'all':
        clause += " AND l.user_id" + ("=?" if source == 'nhatot' else "<>?")
        params.append(nhatot.OWNER)
    if term:
        db.create_function('search_key', 1, lambda s: nhatot.normalize(s or ''))
        clause += """ AND instr(search_key(l.id || ' ' || COALESCE(u.name,'') || ' ' ||
            json_extract(l.payload,'$.fields.title') || ' ' ||
            json_extract(l.payload,'$.fields.address')),?)>0"""
        params.append(nhatot.normalize(term) or term)
    order = {'newest': 'l.rowid DESC', 'priceLow': 'price ASC,l.rowid DESC',
             'priceHigh': 'price DESC,l.rowid DESC'}.get(param('sort', 'newest'))
    if not order:
        raise error('Kiểu sắp xếp không hợp lệ.')
    total = db.execute('SELECT COUNT(*)' + clause, params).fetchone()[0]
    cover = "NULL" if param('lean') == '1' else "json_extract(l.payload,'$.photos[0]')"
    rows = db.execute(FIELDS + """
        json_extract(l.payload,'$.status') status,
        json_extract(l.payload,'$.fields.title') title,
        json_extract(l.payload,'$.fields.address') address,
        json_extract(l.payload,'$.fields.area') area,
        CAST(json_extract(l.payload,'$.fields.price') AS REAL) price,
        json_extract(l.payload,'$.shared') shared,
        """ + cover + ' AS cover ' + clause + ' ORDER BY ' + order + ' LIMIT ? OFFSET ?', [*params, limit, offset])
    items = [metadata(row) | {k: row[k] for k in ('title','address','status','area','price','shared','cover')}
             for row in rows]
    return {'items': items, 'total': total, 'offset': offset, 'limit': limit}


def details(api, db, path, error):
    args = parse_qs(urlsplit(path).query)
    owner = args.get('ownerId', [''])[0]
    listing = args.get('listingId', [''])[0]
    row = db.execute(FIELDS + 'l.payload' + BASE + ' AND l.user_id=? AND l.id=?', (owner, listing)).fetchone()
    if not row:
        raise error('Không tìm thấy tin đã gửi duyệt.', 404)
    data = api.public_listing(db, row)
    history = db.execute("""SELECT m.action,m.reason,m.created,COALESCE(u.name,'Công cụ nhập tin') actor
                            FROM moderation_events m LEFT JOIN users u ON m.admin_id=u.id
                            WHERE m.owner_id=? AND m.listing_id=? ORDER BY m.created DESC""", (owner, listing))
    return {'item': metadata(row) | data | {'status': json.loads(row['payload'])['status'],
                                           'history': [dict(r) for r in history]}}


def moderate(api, db, user, data, error):
    owner, listing = (api.text(data, k, 100) for k in ('ownerId', 'listingId'))
    action = data.get('action')
    revision = data.get('revision')
    if type(revision) is not int:
        raise error('Thiếu phiên bản tin.')
    if action in ('approve', 'requestChanges'):
        return api.review_listing(db, user['id'], data)
    row = db.execute(FIELDS + 'l.payload' + BASE + ' AND l.user_id=? AND l.id=?', (owner, listing)).fetchone()
    if not row:
        raise error('Không tìm thấy tin.', 404)
    item = json.loads(row['payload'])
    target = {('approved', 'hide'): 'hidden', ('hidden', 'show'): 'approved',
              ('approved', 'close'): 'closed', ('hidden', 'close'): 'closed'}
    if not isinstance(action, str) or (item['status'], action) not in target or row['revision'] != revision:
        raise error('Trạng thái tin đã thay đổi hoặc không phù hợp. Hãy tải lại.', 409)
    if action == 'show' and row['owner_status'] != 'active':
        raise error('Chủ tin đang bị khóa.', 409)
    reason = api.text(data, 'reason', 500) if action != 'show' else ''
    item['status'] = target[item['status'], action]
    db.execute("""UPDATE listings SET payload=?, revision=revision+1, review_reason=?
                  WHERE user_id=? AND id=?""",
               (json.dumps(item, ensure_ascii=False), reason, owner, listing))
    db.execute('INSERT INTO moderation_events VALUES (?,?,?,?,?,?,?)',
               (user['id'], owner, listing, action, reason, revision, time.time()))
    if owner != nhatot.OWNER:
        title = {'hide': 'Quản trị viên đã ẩn tin', 'show': 'Tin đã hiển thị lại', 'close': 'Tin đã đóng'}
        api.notify(db, owner, f'listing:{listing}:{revision}', 'listing', listing, title[action], reason)
    return {'ok': True, 'revision': revision + 1, 'status': item['status']}


def review_batch(api, db, user, data, error):
    """Review one page atomically. A stale revision rolls back the entire selection."""
    items = data.get('items')
    action = data.get('action')
    if (action not in ('approve', 'requestChanges') or not isinstance(items, list)
            or not 1 <= len(items) <= 50 or any(not isinstance(item, dict) for item in items)):
        raise error('Chọn từ 1 đến 50 tin chờ duyệt và thao tác phù hợp.')
    reason = api.text(data, 'reason', 500) if action == 'requestChanges' else ''
    for item in items:
        moderate(api, db, user, {**item, 'action': action, 'reason': reason}, error)
    return {'ok': True, 'count': len(items)}


def activity(db, actor):
    # No conversation body, contact info, user notes or report evidence.
    rows = db.execute("""
        SELECT a.*,COALESCE(u.name,'Công cụ nhập tin') actor FROM (
          SELECT m.created,m.admin_id,'listing' kind,m.action,m.listing_id target,
            COALESCE(json_extract(l.payload,'$.fields.title'),'Tin đã thay đổi') label
            FROM moderation_events m LEFT JOIN listings l ON l.id=m.listing_id AND l.user_id=m.owner_id
            AND json_extract(l.payload,'$.status')<>'draft'
          UNION ALL SELECT a.created,a.admin_id,'account',a.action,a.user_id,users.name
            FROM account_events a JOIN users ON a.user_id=users.id
          UNION ALL SELECT c.created,c.admin_id,'catalog',CASE WHEN c.revision=1 THEN 'create' ELSE 'update' END,
            c.entry_id,e.label FROM catalog_events c JOIN catalog_entries e ON c.entry_id=e.id
          UNION ALL SELECT e.created,e.admin_id,'environment',e.action,e.report_id,
            json_extract(r.room,'$.fields.title') FROM environment_reviews e
            JOIN environment_reports r ON r.id=e.report_id
          UNION ALL SELECT c.created,c.admin_id,'chat',c.action,c.report_id,r.room_title
            FROM chat_report_reviews c JOIN chat_reports r ON r.id=c.report_id WHERE r.target_id<>?
          UNION ALL SELECT requested,actor,'import',mode,id,area FROM dashboard_jobs
          UNION ALL SELECT created,actor,'settings',action,'cron','Lịch nhập Chợ Tốt' FROM import_config_events
        ) a LEFT JOIN users u ON u.id=a.admin_id ORDER BY a.created DESC LIMIT 300
    """, (actor,))
    return {'events': [{k: row[k] for k in ('created', 'actor', 'kind', 'action', 'target', 'label')}
                       for row in rows]}
