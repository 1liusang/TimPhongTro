"""Nhập phòng trọ Chợ Tốt / Nhà Tốt bằng Python và thư viện chuẩn."""
import argparse
import base64
import json
import os
from pathlib import Path
import sys
import time
from html.parser import HTMLParser
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

from nhatot import listing_time_ms, prepare, utc_time
from api_error import ApiError


SOURCE = 'https://gateway.chotot.com/v1/public/ad-listing'
AGENT = 'TroTot/1.0 (student rental listings)'
MAX_JSON = 8 * 1024 * 1024
MAX_IMAGE = 250 * 1024
AD_FIELDS = ('category', 'type', 'status', 'state', 'is_price_not_valid', 'list_id', 'ad_id',
             'street_name', 'ward_name', 'area_name', 'region_name', 'subject', 'size',
             'price', 'latitude', 'longitude', 'deposit', 'account_id', 'list_time')


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


http = build_opener(NoRedirect)


def read_url(request, max_size, mime):
    with http.open(request, timeout=15) as response:
        if response.headers.get_content_type() not in mime:
            raise ValueError('Sai định dạng phản hồi.')
        raw = response.read(max_size + 1)
        if not raw or len(raw) > max_size:
            raise ValueError('Phản hồi rỗng hoặc quá lớn.')
        return raw


def fetch_ads(dalat, offset, limit):
    params = {'cg': 1050, 'st': 'u'}
    if dalat:
        params.update(region_v2=9057, area_v2=905701)
    params['limit'] = limit
    if offset or dalat:
        params['o'] = offset
    req = Request(SOURCE + '?' + urlencode(params), headers={'User-Agent': AGENT, 'Accept': 'application/json'})
    for attempt in range(3):
        try:
            data = json.loads(read_url(req, MAX_JSON, ('application/json',)))
            break
        except HTTPError as exc:
            if exc.code == 429 or (exc.code == 500 and b'status: 429' in exc.read(1024)):
                raise ValueError('Chợ Tốt đang giới hạn lượt truy cập. Hãy thử lại sau hoặc dùng --input.') from exc
            if exc.code not in (500, 502, 503, 504) or attempt == 2:
                raise
        except (URLError, TimeoutError):
            if attempt == 2:
                raise
        delay = 5 * (attempt + 1)
        print(f'Nguồn tạm thời không phản hồi. Thử lại từ dòng {offset + 1} sau {delay} giây.')
        time.sleep(delay)
    if not isinstance(data, dict) or not isinstance(data.get('ads'), list):
        raise ValueError('Nguồn không trả về danh sách ads.')
    return data['ads'], data.get('total')


def fetch_photo(ad):
    for url in dict.fromkeys(u for u in (ad.get('image'), ad.get('thumbnail_image')) if isinstance(u, str)):
        parsed = urlsplit(url)
        if parsed.scheme != 'https' or parsed.netloc != 'cdn.chotot.com' or not parsed.path.startswith('/'):
            continue
        req = Request(url, headers={'User-Agent': AGENT, 'Accept': 'image/jpeg,image/png'})
        raw = read_url(req, MAX_IMAGE, ('image/jpeg', 'image/png'))
        return base64.b64encode(raw).decode('ascii')
    raise ValueError('Thiếu ảnh bìa công khai trên cdn.chotot.com.')


class SavedPage(HTMLParser):
    """Read embedded JSON from a saved page without executing its scripts."""
    def __init__(self):
        super().__init__()
        self.reading = False
        self.blocks = []

    def handle_starttag(self, tag, attrs):
        if tag == 'script' and dict(attrs).get('type') == 'application/json':
            self.reading = True

    def handle_endtag(self, tag):
        if tag == 'script':
            self.reading = False

    def handle_data(self, data):
        if self.reading:
            try:
                self.blocks.append(json.loads(data))
            except ValueError:
                pass


def saved_ads(path):
    with path.open('rb') as stream:
        raw = stream.read(MAX_JSON + 1)
    if len(raw) > MAX_JSON:
        raise ValueError('Tệp quá 8 MB.')
    if raw.lstrip().startswith(b'<'):
        page = SavedPage()
        page.feed(raw.decode('utf-8-sig'))
        def walk(obj):
            if isinstance(obj, list):
                for child in obj:
                    yield from walk(child)
            if isinstance(obj, dict):
                if 'list_id' in obj and obj.get('category') == 1050:
                    yield obj
                else:
                    for child in obj.values():
                        yield from walk(child)
        ads = list(walk(page.blocks))
    else:
        data = json.loads(raw)
        ads = data.get('ads') if isinstance(data, dict) else data
    if not isinstance(ads, list) or not ads:
        raise ValueError('Tệp không chứa danh sách phòng trọ. Hãy dùng JSON gồm ads hoặc HTML có dữ liệu nhúng.')
    return ads


def local_submit(path, actor='local:import_nhatot'):
    from server import Database
    api = Database(path)

    def submit(payload):
        with api.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            return api.imports.submit(db, payload, actor)
    return submit


def api_submit(base_url):
    url = urlsplit(base_url)
    if url.scheme != 'https' and not (url.scheme == 'http' and url.hostname in ('127.0.0.1', 'localhost', '::1')):
        raise ValueError('Chỉ dùng HTTPS hoặc HTTP trên máy cục bộ.')
    if not url.hostname or url.username or url.password or url.fragment or url.query:
        raise ValueError('URL máy chủ không hợp lệ.')
    token = os.environ.get('TROTOT_ADMIN_TOKEN')
    if not token:
        raise ValueError('Chế độ --api cần TROTOT_ADMIN_TOKEN của phiên quản trị.')

    def submit(payload):
        req = Request(base_url.rstrip('/') + '/admin/imports/nhatot',
                      data=json.dumps(payload, ensure_ascii=False).encode('utf-8'),
                      headers={'Content-Type': 'application/json', 'Authorization': 'Bearer ' + token})
        try:
            return json.loads(read_url(req, 16384, ('application/json',)))
        except HTTPError as exc:
            if exc.code == 400:
                raise ValueError(json.loads(exc.read(16384)).get('error', 'Tin không hợp lệ.')) from exc
            raise
    return submit


def source_rows(args):
    if args.input:
        for ad in saved_ads(args.input)[:args.limit]:
            yield ad
        return
    offset = 0
    seen_pages = set()
    while offset < args.limit:
        size = min(20, args.limit - offset)
        rows, total = fetch_ads(args.dalat, offset, size)
        if not rows:
            break
        page_ids = tuple(str(ad.get('list_id')) for ad in rows if isinstance(ad, dict))
        if page_ids in seen_pages:
            print('Nguồn trả lại cùng một trang, dừng phân trang.')
            break
        seen_pages.add(page_ids)
        yield from rows[:size]
        offset += min(size, len(rows))
        if (isinstance(total, int) and offset >= total) or (total is None and len(rows) < size):
            break
        if offset < args.limit:
            time.sleep(1)


def run(args, submit, *, end_ms=None, rows=None, progress=None):
    counts = {'read': 0, 'created': 0, 'preview': 0, 'duplicate': 0, 'skipped': 0,
              'outsideWindow': 0, 'invalidTime': 0, 'failed': 0}
    hours = getattr(args, 'hours', None)
    if hours is not None:
        if end_ms is None:
            end_ms = time.time_ns() // 1_000_000
        start_ms = end_ms - hours * 3_600_000
        print(f'Khoảng đăng tin UTC: ({utc_time(start_ms)}, {utc_time(end_ms)}]')
    seen = set()
    try:
        for ad in source_rows(args) if rows is None else rows:
            counts['read'] += 1
            label = f"Dòng {counts['read']}"
            result = None
            try:
                if hours is not None:
                    listed = listing_time_ms(ad)
                    if listed is None:
                        counts['invalidTime'] += 1
                        continue
                    if not start_ms < listed <= end_ms:
                        counts['outsideWindow'] += 1
                        continue
                item, keys = prepare(ad)
                label = item['id']
                if args.dalat and ad.get('area_v2') != 905701:
                    raise ValueError('Ngoài Đà Lạt.')
                if args.dry_run and keys.intersection(seen):
                    counts['duplicate'] += 1
                    result = {'duplicate': True, 'status': 'duplicate', 'duplicateBy': 'batch'}
                    print(f'{label}: bỏ qua, trùng trong đợt nhập.')
                    continue
                payload = {'ad': {k: ad[k] for k in AD_FIELDS if k in ad}, 'dryRun': True}
                result = submit(payload)
                if not args.dry_run and (result.get('duplicateBy') != 'id' or ad.get('ad_id') is not None):
                    # A repost can be remembered as an alias without fetching the cover again.
                    if not result['duplicate']:
                        payload['photo'] = fetch_photo(ad)
                    result = submit({**payload, 'dryRun': False, 'publish': args.publish})
                if result['duplicate']:
                    counts['duplicate'] += 1
                    print(f"{label}: bỏ qua, trùng ({result['duplicateBy']}).")
                elif result['created']:
                    counts['created'] += 1
                    print(f"{label}: {result['status']} | {item['fields']['address']}")
                else:
                    counts['preview'] += 1
                    seen.update(keys)
                    print(f"{label}: có thể nhập | {item['fields']['address']} | {item['fields']['price']} đ/tháng")
            except (ValueError, ApiError) as exc:
                result = None
                counts['skipped'] += 1
                print(f'{label}: bỏ qua, {exc}')
            except HTTPError as exc:
                result = None
                counts['error'] = f'HTTP {exc.code}'
                if exc.code in (401, 403, 429) or exc.url.startswith(args.api or 'local:'):
                    raise
                counts['failed'] += 1
                print(f'{label}: không tải được ảnh (HTTP {exc.code}).')
            except (URLError, TimeoutError, OSError) as exc:
                result = None
                counts['error'] = type(exc).__name__
                counts['failed'] += 1
                print(f'{label}: lỗi kết nối ({type(exc).__name__}).')
            finally:
                if progress is not None:
                    progress(ad, result, counts)
    except (HTTPError, URLError, OSError, ValueError) as exc:
        counts['failed'] += 1
        counts['error'] = f'HTTP {exc.code}' if isinstance(exc, HTTPError) else type(exc).__name__
        print(f'Dừng nhập: {exc}', file=sys.stderr)
    print('Tổng: ' + json.dumps(counts, ensure_ascii=False))
    return counts


def main(argv=None):
    from server import DEFAULT_DB
    parser = argparse.ArgumentParser(description=__doc__)
    target = parser.add_mutually_exclusive_group()
    target.add_argument('--db', default=DEFAULT_DB, help='SQLite của server hiện tại.')
    target.add_argument('--api', help='API Trọ Tốt, dùng TROTOT_ADMIN_TOKEN.')
    parser.add_argument('--dalat', action='store_true', help='Chỉ lấy phòng ở Đà Lạt.')
    parser.add_argument('--hours', type=int, help='Chỉ nhận tin trong số giờ gần nhất. Mặc định 5 giờ khi tải từ Chợ Tốt.')
    parser.add_argument('--input', type=Path, help='Tệp JSON hoặc HTML đã lưu có dữ liệu tin đăng.')
    parser.add_argument('--limit', type=int, default=20, help='Số bản ghi nguồn tối đa, từ 1 đến 200.')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--dry-run', action='store_true', help='Xem trước, không tải ảnh hay tạo tin.')
    mode.add_argument('--publish', action='store_true', help='Duyệt ngay các tin mới bằng quyền quản trị.')
    args = parser.parse_args(argv)
    if args.hours is None and args.input is None:
        args.hours = 5
    if not 1 <= args.limit <= 200:
        parser.error('--limit cần từ 1 đến 200.')
    if args.hours is not None and not 1 <= args.hours <= 168:
        parser.error('--hours cần từ 1 đến 168.')
    try:
        submit = api_submit(args.api) if args.api else local_submit(args.db)
    except ValueError as exc:
        parser.error(str(exc))
    counts = run(args, submit)
    return int(bool(counts['failed'] or (counts['skipped'] and counts['skipped'] == counts['read'])))


if __name__ == '__main__':
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
        sys.stderr.reconfigure(encoding='utf-8')
    sys.exit(main())
