'use strict';
const el = id => document.getElementById(id);
const labels = {
  ok: 'Hoàn tất', partial: 'Nhập một phần', running: 'Đang chạy',
  interrupted: 'Gián đoạn', failed: 'Gặp lỗi', idle: 'Chờ chạy'
};
const pageSize = 8;
let runs = [], page = 0;
const zone = { timeZone: 'Asia/Ho_Chi_Minh' };
const format = (value, options) => new Intl.DateTimeFormat('vi-VN', {...zone, ...options}).format(value * 1000);
const time = v => format(v, {hour:'2-digit', minute:'2-digit', hourCycle:'h23'});
const date = v => format(v, {day:'2-digit', month:'2-digit', year:'numeric'});
const stamp = v => time(v) + ' ngày ' + date(v);
const num = x => Number(x).toLocaleString('vi-VN');
function element(tag, text) {
  const item = document.createElement(tag);
  if (text !== undefined) item.textContent = text;
  return item;
}
function badge(status) {
  const result = element('span', labels[status] || 'Chưa rõ');
  result.className = 'badge ' + status;
  return result;
}
function service(id, active, label) {
  el(id).textContent = label + (active ? ' hoạt động' : ' chưa phản hồi');
  el(id).className = active ? 'on' : 'off';
}
function table() {
  const choice = el('filter').value;
  const list = runs.filter(r => !choice || r.status === choice);
  const max = Math.ceil(list.length / pageSize);
  page = Math.min(page, Math.max(0, max - 1));
  const rows = list.slice(page * pageSize, (page + 1) * pageSize);
  const body = el('history');
  body.replaceChildren();
  for (const r of rows) {
    const tr = element('tr');
    const at = element('td', time(r.cutoff));
    at.append(element('small', date(r.cutoff)));
    tr.append(at);
    for (const k of ['read', 'created', 'duplicate']) {
      tr.append(element('td', r.finished ? num(r[k]) : '…'));
    }
    const cell = element('td');
    cell.append(badge(r.status));
    tr.append(cell);
    body.append(tr);
  }
  el('empty').hidden = list.length > 0;
  el('empty').textContent = runs.length ? 'Không có lượt nhập nào khớp với bộ lọc.' : 'Cron sẽ ghi lại kết quả sau lần chạy đầu tiên.';
  el('pages').hidden = max <= 1;
  el('prev').disabled = page === 0;
  el('after').disabled = page + 1 >= max;
  el('position').textContent = 'Trang ' + (page + 1) + ' / ' + max;
}
function render(data) {
  runs = data.runs;
  const latest = runs[0], cron = data.cron;
  service('api', data.online, 'API');
  service('cron', cron.alive, 'Cron');
  el('scope').textContent = cron.area ?
    [(cron.area === 'dalat' ? 'Đà Lạt' : 'Toàn quốc'), 'tối đa ' + num(cron.limit) + ' tin mỗi lượt',
     cron.publish ? 'tự duyệt tin mới' : 'chờ quản trị viên duyệt'].join(', ') :
    'Đang chờ tín hiệu từ cron.';
  el('outcome').replaceChildren(badge(latest?.status || 'idle'));
  el('next').textContent = data.next ? stamp(data.next) : 'Khi cron khởi động';
  el('window').textContent = latest ?
    'Tin đăng từ ' + stamp(latest.cutoff - data.interval) + ' đến ' + stamp(latest.cutoff) :
    'Chưa có dữ liệu. Mỗi lượt chỉ lấy tin đăng trong 5 giờ gần nhất.';
  el('activity').hidden = !latest;
  if (latest) {
    const r = latest;
    const skipped = r.skipped + r.invalidTime + r.outsideWindow;
    const pending = !r.finished;
    for(const key of ['read','created','duplicate']) el(key).textContent = pending ? '…' : num(r[key]);
    el('skipped').textContent = pending ? '…' : num(skipped);
    const message = el('message');
    message.className = r.status === 'ok' || r.status === 'running' ? '' : 'warning';
    const notes = [];
    if (r.status === 'running') notes.push('Cron đang lấy tin. Số liệu sẽ cập nhật sau khi hoàn tất.');
    else if (r.status === 'interrupted') notes.push('Lượt nhập bị gián đoạn. Các tin đã lưu vẫn được giữ lại.');
    else if (r.status === 'partial') notes.push('Đã lưu ' + num(r.created) + ' tin. Quá trình nhập gặp ' + num(r.failed) + ' lỗi. Xem nhật ký cron để biết chi tiết.');
    else if (r.status === 'failed') notes.push('Lượt nhập gặp lỗi. Kiểm tra nhật ký cron.');
    else notes.push('Hoàn tất trong ' + Math.max(0,r.finished - r.started) + ' giây.');
    if (r.error) notes.push(r.error + '.');
    if (r.failed && r.status !== 'partial') notes.push('Số lỗi ghi nhận là ' + num(r.failed) + '.');
    if (r.outsideWindow) notes.push(num(r.outsideWindow) + ' tin ngoài khoảng 5 giờ.');
    if (r.invalidTime) notes.push(num(r.invalidTime) + ' tin thiếu thời gian hợp lệ.');
    if (r.skipped) notes.push(num(r.skipped) + ' tin thiếu dữ liệu hoặc sai định dạng.');
    message.textContent = notes.join(' ');
  }
  for(const [key, value] of Object.entries(data.totals)) el(key).textContent = num(value);
  el('collisions').textContent = num(data.collisions);
  el('collisions').classList.toggle('problem',data.collisions > 0);
  const regions = el('regions');
  regions.replaceChildren();
  for(const [name, count] of data.regions) {
    const row = element('div');
    row.className = 'region';
    const meter = element('meter');
    meter.max = data.totals.imported || 1;
    meter.value = count;
    meter.setAttribute('aria-label',name);
    row.append(element('span',name), element('strong',num(count)),meter);
    regions.append(row);
  }
  if(!data.regions.length) regions.append(element('p','Chưa có tin từ Chợ Tốt.'));
  table();
  el('stamp').textContent = 'Cập nhật lúc ' + stamp(data.time);
  el('contents').hidden = false;
}
async function refresh() {
  if(el('refresh').disabled) return;
  el('refresh').disabled = true;
  const controller = new AbortController();
  const timeout = setTimeout(()=>controller.abort(),10000);
  try {
    const response = await fetch('/api/summary',{cache:'no-store',signal:controller.signal});
    if(!response.ok) throw Error('summary');
    render(await response.json());
    el('offline').hidden = true;
  } catch {
    el('offline').hidden = false;
    el('scope').textContent = 'Chưa cập nhật được dữ liệu.';
    for (const [id,name] of [['api','API'],['cron','Cron']]) {
      el(id).className = '';
      el(id).textContent = name + ' chưa rõ';
    }
  } finally {
    clearTimeout(timeout);
    el('refresh').disabled = false;
  }
}
el('refresh').addEventListener('click',refresh);
el('filter').addEventListener('change',()=>{page=0;table()});
el('prev').addEventListener('click',()=>{page--;table()});
el('after').addEventListener('click',()=>{page++;table()});
setInterval(()=>{ if(!document.hidden)refresh() },30000);
document.addEventListener('visibilitychange',()=>{if(!document.hidden)refresh()});
refresh();
