export const $ = (s, root = document) => root.querySelector(s);
export const $$ = (s, root = document) => Array.from(root.querySelectorAll(s));
export const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({
  '&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'
})[c]);
export const number = n => new Intl.NumberFormat('vi-VN').format(n ?? 0);
export const money = n => n === '' || n == null ? 'Chưa cung cấp' : number(n) + ' đ';
export function when(value, format='short') {
  if (!value) return 'Chưa ghi nhận';
  const date = new Date(typeof value === 'number' ? value*1000 : value);
  if (Number.isNaN(date.getTime())) return 'Chưa ghi nhận';
  return new Intl.DateTimeFormat('vi-VN', {timeZone:'Asia/Ho_Chi_Minh',
    ...(format==='time'?{}:{day:'2-digit',month:'2-digit',year:'numeric'}),
    ...(format==='date'?{}:{hour:'2-digit',minute:'2-digit',hourCycle:'h23'})
  }).format(date);
}
export const slug = s => String(s ?? '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'').replaceAll('đ','d');
export const uid = () => crypto.randomUUID();
export const state = { user:null, summary:null, route:'overview', epoch:0, busy:false, page:0,
  filters:{}, modalId:0, action:null, statsDays:7, job:null };
const names = {
  approved:'Đã duyệt', public:'Đang công khai', hidden:'Đã ẩn', closed:'Đã đóng', draft:'Bản nháp', changesRequested:'Cần chỉnh sửa',
  pending:'Chờ duyệt', active:'Hoạt động', locked:'Đã khóa', idle:'Chờ chạy',
  ok:'Hoàn tất', failed:'Gặp lỗi', partial:'Nhập một phần', interrupted:'Gián đoạn',
  queued:'Đang chờ', running:'Đang chạy', stopping:'Đang dừng', cancelled:'Đã hủy',
  needsEvidence:'Cần bổ sung', rejected:'Đã từ chối', resolved:'Đã xử lý', dismissed:'Đã bác bỏ',
  serious:'Nghiêm trọng', noticeable:'Đáng lưu ý', minor:'Nhẹ', duplicate:'Trùng lặp', preview:'Có thể nhập',
  outsideWindow:'Ngoài 5 giờ',invalidTime:'Thiếu giờ hợp lệ',skipped:'Không hợp lệ',
  enabled:'Đang dùng', disabled:'Ngừng dùng', confirmed:'Đã xác nhận', completed:'Hoàn thành',
  declined:'Đã từ chối', proposed:'Đề xuất giờ', paused:'Tạm dừng'
};
export const label = k => names[k] ?? k;
export const badge = (k, text = label(k)) => {
  const color = ['approved','ok','resolved','active','preview','enabled','completed','confirmed'].includes(k) ? 'good'
    : ['failed','locked','serious','rejected'].includes(k) ? 'bad'
    : ['partial','pending','needsEvidence','noticeable','changesRequested','queued','paused','stopping'].includes(k) ? 'warn'
    : ['running'].includes(k) ? 'info' : '';
  return '<span class="badge '+color+'">'+esc(text)+'</span>';
};
const shapes = {
  home:'M3 4h7v6H3zM14 4h7v10h-7zM3 14h7v6H3zM14 18h7v2h-7z',
  house:'M3 10 12 3l9 7v10H3zM9 20v-7h6v7',
  users:'M16 21v-2a5 5 0 0 0-5-5H7a5 5 0 0 0-5 5v2M13 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0M17 4a3.5 3.5 0 0 1 0 7M18 15q4 0 4 6',
  report:'M12 3c-4.5 0-8 3.2-8 7.5 0 5.3 8 11 8 11s8-5.7 8-11C20 6.2 16.5 3 12 3ZM12 7v4M12 14h.01',
  chat:'M4 4h16a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9l-6 4v-4a2 2 0 0 1-1-2V6a2 2 0 0 1 2-2zM7 9h10M7 13h6',
  catalog:'M9 5h12M9 12h12M9 19h12M3 4h2v2H3zM3 11h2v2H3zM3 18h2v2H3z',
  download:'M12 2v13m-5-5 5 5 5-5M4 15v5h16v-5',
  chart:'M4 3v18h17M8 16l4-6 3 2 6-8',
  log:'M3 5v5h5M3 10a9 9 0 1 1 2 8M12 7v5l3 2',
  refresh:'M20 4v6h-6M4 20v-6h6M4 10a8 8 0 0 1 16 0M20 14a8 8 0 0 1-16 0',
  close:'M5 5l14 14M5 19 19 5', next:'M9 6l6 6-6 6', back:'M15 6l-6 6 6 6',
  menu:'M3 5h18M3 12h18M3 19h18', more:'M4 12h16m-6-6 6 6-6 6',
  search:'M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0M15 15l6 6',
  logout:'M9 4H4v16h5M9 12h12m-5-5 5 5-5 5',
  lock:'M5 10h14v11H5zM8 10V7a4 4 0 0 1 8 0v3M12 14v3',
  clock:'M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0M12 7v5l3 2',
  plus:'M5 12h14M12 5v14', check:'m4 12 5 5L20 6',
  export:'M4 15v5h16v-5M12 16V3M7 8l5-5 5 5',
  edit:'m4 16 12-12 4 4L8 20H4ZM13 7l4 4',
  alert:'M12 3 2 21h20ZM12 10v4M12 17h.01',
  pin:'M12 22S4 15 4 10a8 8 0 0 1 16 0c0 5-8 12-8 12ZM15 10a3 3 0 1 1-6 0 3 3 0 0 1 6 0'
};
export const icon = (name, size=20) => '<svg aria-hidden="true" width="'+size+'" height="'+size+'" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="'+shapes[name]+'"/></svg>';
export async function request(path, body, method=body===undefined?'GET':'POST', binary=false) {
  const controller=new AbortController();
  const timer=setTimeout(()=>controller.abort(),25000);
  try {
    const result=await fetch('/api/'+path, {method,cache:'no-store',signal:controller.signal,
      headers:{'X-TroTot':'dashboard','Content-Type':'application/json'},
      body:body===undefined?undefined:JSON.stringify(body)});
    if (result.ok && binary) return await result.blob();
    const json=await result.json();
    if (!result.ok) {
      if (state.user && (result.status===401 || (result.status===403 && ['summary','auth/me'].includes(path)))) {
        window.dispatchEvent(new Event('expired'));
      }
      const error=new Error(json.error || 'Thao tác không thành công.');
      error.status=result.status;
      throw error;
    }
    return json;
  } catch (err) {
    if (err.name==='AbortError'||err instanceof TypeError||err instanceof SyntaxError)
      throw new Error('Không nhận được phản hồi từ máy chủ. Vui lòng thử lại.');
    throw err;
  } finally {clearTimeout(timer)}
}
export const title = (name,sub='') => {
  $('#heading').textContent=name;
  $('#stamp').textContent=sub;
  document.title=name+' · Trọ Tốt';
};
export const button = (text,action,cls='',glyph='',extra='') =>
  '<button type="button" class="'+cls+'" data-act="'+action+'" '+extra+'>'+(glyph?icon(glyph,17):'')+esc(text)+'</button>';
export const options = (pairs,value) => Object.entries(pairs).map(([k,v])=>
  '<option value="'+esc(k)+'" '+(String(value)===k?'selected':'')+'>'+esc(v)+'</option>').join('');
export const select = (id,caption,pairs,value) =>
  '<select name="'+id+'" aria-label="'+esc(caption)+'">'+options(pairs,value)+'</select>';
export const search = (hint,q='') => '<label class="search">'+icon('search',18)+
  '<input type="search" name="q" placeholder="'+esc(hint)+'" aria-label="'+esc(hint)+'" maxlength="100" value="'+esc(q)+'"></label>';
export function filters(hint='', choices='',actions='') {
  return '<form id="filters" class="toolbar">'+(hint?search(hint,state.filters.q):'')+choices+
    (hint?'<button class="subtle" type="submit">Tìm</button>':'')+
    (Object.entries(state.filters).some(([k,x])=>x&&x!=='all'&&x!=='newest'&&!(k==='kind'&&state.route==='catalog'))?button('Đặt lại','reset','link'):'')+actions+'</form>';
}
export const blank = (heading,desc='',glyph='search') => '<div class="blank">'+icon(glyph,29)+'<h3>'+esc(heading)+'</h3><p>'+esc(desc)+'</p></div>';
export const block = (heading,content,actions='',cls='') =>
  '<section class="panel '+cls+'">'+(heading?'<div class="line"><h2>'+esc(heading)+'</h2>'+actions+'</div>':'')+content+'</section>';
export function grid(headers, rows, empty='Không có kết quả', hint='Thử thay đổi bộ lọc hoặc từ khóa.') {
  if (!rows.length) return blank(empty,hint);
  return '<div class="list-wrap"><table><thead><tr>'+headers.map(x=>'<th scope="col">'+esc(x)+'</th>').join('')+
    '</tr></thead><tbody>'+rows.map(row=>'<tr>'+row.map((cell,i)=>'<td data-col="'+esc(headers[i])+'">'+cell+'</td>').join('')+'</tr>').join('')+
    '</tbody></table></div>';
}
export function pages(total,size=12) {
  if (!total && !state.page) return '';
  const start=state.page*size;
  return '<div class="pager"><span>'+number(total?start+1:0)+'–'+number(Math.min(total,start+size))+' trong '+number(total)+'</span><div>'+
    button('Trước','prev','secondary','back',state.page===0?'disabled':'')+
    button('Sau','next','secondary','next',start+size>=total?'disabled':'')+'</div></div>';
}
export function slice(rows,size=12) {
  state.page=Math.max(0,Math.min(state.page,Math.ceil(rows.length/size)-1));
  return rows.slice(state.page*size,(state.page+1)*size);
}
export const fact = (l,v) => '<div><dt>'+esc(l)+'</dt><dd>'+esc(v??'Chưa cung cấp')+'</dd></div>';
export function photo(encoded,alt='Ảnh phòng') {
  const mime=encoded?.startsWith('iVBOR')?'png':encoded?.startsWith('/9j/')?'jpeg':encoded?.startsWith('UklGR')?'webp':'';
  return mime ? '<img loading="lazy" alt="'+esc(alt)+'" src="data:image/'+mime+';base64,'+esc(encoded)+'">' : '';
}
export function sourceLink(value) {
  try {
    const url = new URL(value);
    if(url.origin==='https://www.nhatot.com' && !url.username && !url.password && url.pathname.endsWith('.htm'))
      return '<a class="text-link" href="'+esc(url.href)+'" rel="noopener noreferrer" target="_blank">Mở tin gốc</a>';
  } catch {}
  return '';
}
let timer;
export function toast(message, isError=false) {
  const box=$('#toast');
  box.textContent=message;
  box.className=isError?'negative':'';
  box.hidden=false;
  clearTimeout(timer);
  timer=setTimeout(()=>box.hidden=true,4400);
}
let blobs = [];
export function trackBlob(blob) {
  const url=URL.createObjectURL(blob); blobs.push(url); return url;
}
function cleanModal(){
  blobs.forEach(url=>URL.revokeObjectURL(url));blobs=[];
  state.modalId++;
}
export function dismiss() {
  const d=$('#dialog');
  if(d.open)d.close();
  d.innerHTML='';
  cleanModal();
}
export function modal(heading,html,wide=false) {
  cleanModal();
  const d=$('#dialog');
  d.className=wide?'wide':'';
  d.innerHTML='<div class="dialog-head"><h2 id="dialogTitle">'+esc(heading)+'</h2><button class="icon-btn" data-act="dismiss" type="button" aria-label="Đóng">'+
    icon('close')+'</button></div><div class="dialog-body">'+html+
    '<p id="formError" class="notice bad" role="alert" hidden></p></div>';
  if(!d.open)d.showModal();
  d.scrollTop=0;
  const focus=$('[autofocus]',d)||$('#dialogTitle',d);
  if(focus){ focus.tabIndex=focus.tagName==='H2'?-1:0;focus.focus({preventScroll:true}) }
  return state.modalId;
}
export function modalError(e){
  const box=$('#formError');
  if(!box) return toast(e.message,true);
  const pending=$('.dialog-body>p:first-child');
  if(pending?.textContent.startsWith('Đang tải'))pending.remove();
  box.hidden=false;box.textContent=e.message;
  box.scrollIntoView({block:'nearest'});
}
export function bindForm(handler,selector='#dialog form'){
  const form=$(selector);
  form.onsubmit=async e=>{
    e.preventDefault();
    if(form.dataset.saving)return;
    const input=Object.fromEntries(new FormData(form));
    form.dataset.saving='1';
    const btn=$('button[type=submit]',form);
    const content=btn.innerHTML;
    btn.disabled=true;
    btn.textContent='Đang xử lý…';
    if($('#formError'))$('#formError').hidden=true;
    try { await handler(input,form) }
    catch (err) { if(form.isConnected)modalError(err);else toast(err.message,true) }
    finally { delete form.dataset.saving;btn.disabled=false;btn.innerHTML=content }
  };
}
export function buttons(submit,cls='primary') {
  return '<div class="actions">'+button('Hủy','dismiss','secondary')+
    '<button type="submit" class="'+cls+'">'+esc(submit)+'</button></div>';
}
export function confirmForm(heading, text, handler, {reason='',max=500, danger=false,detail=''}={}) {
  modal(heading,'<form><p>'+esc(text)+'</p>'+detail+
    (reason?'<label>'+esc(reason)+'<textarea name="reason" rows="4" maxlength="'+max+'" autofocus required></textarea></label>':'')+
    buttons(heading,danger?'danger':'primary')+'</form>');
  bindForm(async data=>{
    if(reason&&!data.reason.trim())throw Error('Vui lòng nhập nội dung.');
    await handler(data.reason?.trim()||'');
  });
}
export function csv(filename, rows){
  const encode=v=>{
    let text=String(v??'');
    if (/^[\s]*[=+@-]/.test(text))text="'"+text;
    return '"'+text.replaceAll('"','""')+'"';
  };
  const blob=new Blob(['\uFEFF'+rows.map(row=>row.map(encode).join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'});
  const a=elementLink(blob,filename);
  a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);
}
function elementLink(blob,filename) {
  const a=document.createElement('a');a.href=URL.createObjectURL(blob);a.download=filename;return a;
}
export const current = epoch => epoch===state.epoch;
export function show(html) {
  $('#content').innerHTML=html;
  $('#content').setAttribute('aria-busy','false');
}
export const fields = (list)=>'<dl class="facts">'+list.map(pair=>fact(...pair)).join('')+'</dl>';
export const actionNames={approve:'Duyệt tin',requestChanges:'Yêu cầu sửa',hide:'Ẩn tin',show:'Hiện lại',close:'Đóng tin',
  warn:'Cảnh báo',lock:'Khóa tài khoản',unlock:'Mở khóa',create:'Thêm mục',update:'Sửa mục',resolved:'Đã xử lý',
  dismissed:'Bác bỏ',needsEvidence:'Yêu cầu bổ sung',reject:'Từ chối',configure:'Sửa cấu hình',pause:'Tạm dừng',
  resume:'Tiếp tục',publish:'Nhập và duyệt',pending:'Nhập chờ duyệt',preview:'Xem trước'};
