"""Configuration and bounded manual imports, shared by the API and cron."""
from argparse import Namespace
import hashlib
import json
import os
import secrets
import time

import nhatot

SCHEMA = """
CREATE TABLE IF NOT EXISTS import_config_events (
    revision INTEGER PRIMARY KEY, created REAL NOT NULL, actor TEXT NOT NULL,
    action TEXT NOT NULL, config TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS dashboard_jobs (
    id TEXT PRIMARY KEY, actor TEXT NOT NULL, client_id TEXT NOT NULL,
    fingerprint TEXT NOT NULL, requested REAL NOT NULL, started REAL, finished REAL,
    mode TEXT NOT NULL, area TEXT NOT NULL, max_rows INTEGER NOT NULL,
    status TEXT NOT NULL, summary TEXT NOT NULL DEFAULT '{}',
    records TEXT NOT NULL DEFAULT '[]', items TEXT NOT NULL DEFAULT '[]',
    UNIQUE (actor,client_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS one_dashboard_job
    ON dashboard_jobs((1)) WHERE status IN ('queued','running','stopping');
"""


def config(db):
    row = db.execute('SELECT * FROM import_config_events ORDER BY revision DESC LIMIT 1').fetchone()
    if row:
        return json.loads(row['config']) | {'revision': row['revision'], 'changed': row['created']}
    return {'enabled': True, 'area': os.getenv('CHOTOT_AREA', 'all').strip().lower(),
            'limit': int(os.getenv('CHOTOT_LIMIT', '200')),
            'publish': os.getenv('CHOTOT_PUBLISH', 'true').strip().lower() == 'true', 'revision': 0}


def save_config(db, actor, data, error):
    current = config(db)
    if type(data.get('revision')) is not int or data['revision'] != current['revision']:
        raise error('Cấu hình đã thay đổi. Hãy tải lại trước khi lưu.', 409)
    new = {k: data.get(k) for k in ('area', 'limit', 'publish', 'enabled')}
    if (new['area'] not in ('all', 'dalat') or type(new['limit']) is not int or not 1 <= new['limit'] <= 200
            or type(new['publish']) is not bool or type(new['enabled']) is not bool):
        raise error('Vùng, giới hạn hoặc trạng thái nhập không hợp lệ.')
    action = 'configure' if current['enabled'] == new['enabled'] else ('resume' if new['enabled'] else 'pause')
    db.execute('INSERT INTO import_config_events VALUES (?,?,?,?,?)',
               (current['revision']+1, time.time(), actor, action, json.dumps(new)))
    return config(db)


def job_view(row):
    result = {k: row[k] for k in ('id','mode','area','requested','started','finished','status')}
    result.update(limit=row['max_rows'], counts=json.loads(row['summary']), items=json.loads(row['items']))
    return result


def cleanup(db, now):
    db.execute("""UPDATE dashboard_jobs SET status='interrupted',finished=?,records='[]'
                  WHERE status IN ('queued','running','stopping') AND requested < ?""", (now, now-7200))
    db.execute("""UPDATE dashboard_jobs SET records='[]' WHERE status NOT IN ('queued','running','stopping')
                  AND records<>'[]' AND requested < ?""", (now-1800,))


def recover_on_startup(api):
    """The single API process owns the worker. Its threads cannot survive a restart."""
    with api.connect() as db:
        db.execute("""UPDATE dashboard_jobs SET status='interrupted',finished=?,records='[]'
                      WHERE status IN ('queued','running','stopping')""", (time.time(),))
        cleanup(db, time.time())


def jobs(db, actor):
    cleanup(db, time.time())
    return [job_view(r) | {'mine': r['actor'] == actor}
            for r in db.execute('SELECT * FROM dashboard_jobs ORDER BY requested DESC LIMIT 25')]


def create_job(api, db, actor, data, error):
    from import_nhatot import AD_FIELDS
    now = time.time()
    cleanup(db, now)
    client = api.text(data, 'clientId', 100)
    mode = data.get('mode')
    area, limit = data.get('area'), data.get('limit')
    if (mode not in ('preview','pending','publish') or area not in ('all','dalat') or
            type(limit) is not int or not 1 <= limit <= 200):
        raise error('Chọn khu vực, chế độ và giới hạn từ 1 đến 200 tin.')
    fingerprint = hashlib.sha256(json.dumps(data, sort_keys=True).encode()).hexdigest()
    previous = db.execute('SELECT * FROM dashboard_jobs WHERE actor=? AND client_id=?', (actor, client)).fetchone()
    if previous:
        if previous['fingerprint'] != fingerprint:
            raise error('Mã thao tác đã được dùng cho lượt nhập khác.', 409)
        return job_view(previous), False
    if db.execute("SELECT 1 FROM dashboard_jobs WHERE status IN ('queued','running','stopping')").fetchone():
        raise error('Đang có một lượt nhập thủ công. Hãy chờ hoặc dừng lượt đó.', 409)
    records = []
    if mode == 'preview':
        if 'ads' in data:
            ads = data['ads']
            if not isinstance(ads, list) or not 1 <= len(ads) <= 200 or any(not isinstance(r, dict) for r in ads):
                raise error('Tệp cần chứa từ 1 đến 200 đối tượng tin.')
            keys = (*AD_FIELDS, 'area_v2', 'image', 'thumbnail_image')
            records = [{k: r[k] for k in keys if k in r} for r in ads[:limit]]
    else:
        preview = api.text(data, 'previewId', 100)
        source = db.execute("SELECT * FROM dashboard_jobs WHERE id=? AND actor=? AND mode='preview' AND status IN ('ok','partial')",
                            (preview, actor)).fetchone()
        if not source or source['requested'] < now-1800:
            raise error('Bản xem trước đã hết hạn hoặc không tồn tại. Hãy xem trước lại.', 409)
        selected = data.get('ids')
        if not isinstance(selected, list) or not selected or any(not isinstance(i, str) for i in selected):
            raise error('Chọn ít nhất một tin để nhập.')
        available = {str(ad['list_id']): ad for ad in json.loads(source['records'])}
        if any(i not in available for i in selected):
            raise error('Tin được chọn không có trong bản xem trước.', 409)
        records = [available[i] for i in dict.fromkeys(selected)]
        area, limit = source['area'], len(records)
    job_id = secrets.token_hex(12)
    db.execute("""INSERT INTO dashboard_jobs
                (id,actor,client_id,fingerprint,requested,mode,area,max_rows,status,records)
                VALUES(?,?,?,?,?,?,?,?,'queued',?)""",
               (job_id, actor, client, fingerprint, now, mode, area, limit, json.dumps(records)))
    return job_view(db.execute('SELECT * FROM dashboard_jobs WHERE id=?', (job_id,)).fetchone()), True


def cancel_job(api, db, data, error):
    job_id = api.text(data, 'id', 100)
    row = db.execute('SELECT * FROM dashboard_jobs WHERE id=?', (job_id,)).fetchone()
    if not row or row['status'] not in ('running', 'queued', 'stopping'):
        raise error('Lượt nhập đã kết thúc hoặc không tồn tại.', 409)
    db.execute("UPDATE dashboard_jobs SET status='stopping' WHERE id=?", (job_id,))
    return {'ok': True}


class Cancelled(Exception):
    pass


def execute(api, job_id):
    """Run network operations outside write transactions; recheck every accepted row."""
    import import_nhatot as tool
    now = time.time()
    with api.connect() as db:
        db.execute('BEGIN IMMEDIATE')
        job = db.execute('SELECT * FROM dashboard_jobs WHERE id=?', (job_id,)).fetchone()
        if job is None or job['status'] != 'queued':
            db.execute("""UPDATE dashboard_jobs SET status='cancelled',finished=?,records='[]'
                          WHERE id=? AND status='stopping' AND started IS NULL""", (now, job_id))
            return
        db.execute("UPDATE dashboard_jobs SET status='running',started=? WHERE id=?", (now, job_id))
    args = Namespace(limit=job['max_rows'], dalat=job['area']=='dalat', input=None, api=None,
                     hours=5, dry_run=job['mode']=='preview', publish=job['mode']=='publish')
    counts, items, accepted = {}, [], []
    def check(db):
        row = db.execute("""SELECT j.status,u.account_status,u.role FROM dashboard_jobs j
                            LEFT JOIN users u ON u.id=j.actor WHERE j.id=?""", (job_id,)).fetchone()
        if not row or row['status'] != 'running' or row['account_status'] != 'active' or row['role'] != 'admin':
            raise Cancelled()

    def submit(payload):
        with api.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            check(db)
            return api.imports.submit(db, payload, job['actor'])

    def progress(ad, result, totals):
        if result is None:
            reason = next((key for key in ('outsideWindow', 'invalidTime', 'skipped', 'failed')
                           if totals[key] > counts.get(key, 0)), 'failed')
            items.append({'row': totals['read'], 'status': reason})
        counts.update(totals)
        if result is not None:
            item = nhatot.prepare(ad)[0]
            fields = item['fields']
            items.append({'id': item['id'], 'title': fields['title'], 'address': fields['address'],
                          'price': fields['price'], 'area': fields['area'], 'source': item['source']['url'],
                          'status': 'duplicate' if result.get('duplicate') else result['status'],
                          'duplicateBy': result.get('duplicateBy')})
            if args.dry_run and result['status'] == 'preview' and not result.get('duplicate'):
                keys = (*tool.AD_FIELDS, 'area_v2', 'image', 'thumbnail_image')
                accepted.append({k: ad[k] for k in keys if k in ad})
        with api.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            check(db)
            db.execute('UPDATE dashboard_jobs SET summary=?,items=? WHERE id=?',
                       (json.dumps(counts), json.dumps(items), job_id))

    try:
        records = json.loads(job['records'])
        counts = tool.run(args, submit, end_ms=int(now*1000), rows=records or None, progress=progress)
        status = 'ok'
        if counts['failed'] or (counts['read'] and counts['invalidTime']+counts['skipped'] == counts['read']):
            status = 'partial' if counts['created'] or counts['preview'] else 'failed'
    except Cancelled:
        status = 'cancelled'
    except Exception as exc:
        status = 'partial' if counts.get('created') or counts.get('preview') else 'failed'
        counts['error'] = type(exc).__name__
    with api.connect() as db:
        db.execute("""UPDATE dashboard_jobs SET status=CASE WHEN status='stopping' THEN 'cancelled' ELSE ? END,
                      finished=?,summary=?,items=?,records=? WHERE id=? AND status IN ('running','stopping')""",
                   (status, time.time(), json.dumps(counts), json.dumps(items),
                    json.dumps(accepted if status in ('ok','partial') else []), job_id))
