import { $, $$, state, esc, request, title, show, current, money, number, when, button, icon, badge, label, select, pages, slice, grid, blank, block, sourceLink, modal, dismiss, bindForm, buttons, confirmForm, fields, uid, csv, toast } from './ui.js';

let settings=null, jobs=[], selected=[], refresh, recheck;
const modes={preview:'Xem trước',pending:'Nhập chờ duyệt',publish:'Nhập và duyệt'};
const areas={all:'Toàn quốc',dalat:'Đà Lạt'};
const keys={id:'Mã tin',ad:'Mã bài',photo:'Ảnh và diện tích',content:'Nội dung',unit:'Địa chỉ và giá',repost:'Đăng lại',batch:'Trùng trong lượt'};
const active=j=>['queued','running','stopping'].includes(j.status);
const valid=j=>j.mine && j.mode==='preview' && ['ok','partial'].includes(j.status) && (state.summary.time-j.requested)<1800 && j.items.some(x=>x.status==='preview');
const counter=(r,key)=>r[key]===undefined?'…':number(r[key]);
function info(job){
  if(job.error?.startsWith('HTTP '))return 'Nguồn dữ liệu trả về '+job.error+'. Các tin đã lưu vẫn được giữ lại.';
  if(job.error==='TimeoutError')return 'Nguồn dữ liệu không phản hồi kịp. Hãy thử lại sau.';
  if(job.failed||job.error)return 'Không tải được một phần dữ liệu. Hãy kiểm tra kết nối hoặc nguồn tin.';
  if(job.read&&job.invalidTime+job.skipped===job.read)return 'Không có tin hợp lệ. Kiểm tra khu vực, giờ đăng và định dạng dữ liệu.';
  return '';
}
export function stopPolling(){clearTimeout(recheck)}
export function historyTable(runs,limit=8) {
  const status=state.filters.status;
  const rows=runs.filter(r=>!status||status==='all'||r.status===status);
  selected=slice(rows,limit);
  const control=select('status','Lọc trạng thái',{all:'Tất cả trạng thái',ok:'Hoàn tất',partial:'Nhập một phần',running:'Đang chạy',interrupted:'Gián đoạn',failed:'Gặp lỗi'},status);
  return block('Lịch sử chạy tự động',
    grid(['Thời điểm','Đã đọc','Đã thêm','Trùng','Kết quả',''],selected.map((r,i)=>[
      esc(when(r.cutoff)),r.finished?number(r.read):'…', r.finished?number(r.created):'…', r.finished?number(r.duplicate):'…',
      badge(r.status),button('Chi tiết','run','text-btn','','data-i="'+i+'"')]),'Chưa có lượt chạy phù hợp','Mỗi lần chạy tự động cách nhau 5 giờ.')+
      pages(rows.length,limit),'<div class="tools">'+control+button('Xuất CSV','cronCsv','secondary','export')+'</div>','history');
}
function summary(r){
  return fields([['Đã đọc',counter(r,'read')],['Đã thêm',counter(r,'created')],['Có thể nhập',r.preview||0],
    ['Đã trùng',counter(r,'duplicate')],['Ngoài 5 giờ',counter(r,'outsideWindow')],['Thiếu giờ đăng',counter(r,'invalidTime')],
    ['Loại khác',counter(r,'skipped')],['Lỗi',counter(r,'failed')]])+
    (info(r)?'<p class="notice warn">'+esc(info(r))+'</p>':'');
}
function showRun(r) {
  modal('Lượt nhập tự động',badge(r.status)+fields([['Bắt đầu',when(r.started)],['Kết thúc',when(r.finished)],
    ['Nhận tin sau',when(r.cutoff-state.summary.interval)],['Đến hết',when(r.cutoff)]])+summary(r));
}
function manualTable(){
  const rows=jobs.map((j,i)=>[esc(when(j.requested)),esc(modes[j.mode]),esc(areas[j.area]),
    counter(j.counts,'read')+' / '+number(j.limit),counter(j.counts,j.mode==='preview'?'preview':'created'),
    badge(j.status),button(valid(j)?'Chọn tin':'Chi tiết','job','text-btn','','data-i="'+i+'"')]);
  return block('Nhập thủ công',grid(['Thời điểm','Tác vụ','Khu vực','Đã đọc','Kết quả','Trạng thái',''],rows,
      'Chưa có lượt nhập thủ công','Xem trước tin Chợ Tốt hoặc chọn một tệp JSON để bắt đầu.','download'),
    button('Xem trước tin','preview','primary','plus',jobs.some(active)?'disabled':''),'history');
}
export async function importsPage(epoch,reload) {
  refresh=reload;
  const s=state.summary;
  const data=state.user?await request('admin/imports'):null;
  if(!current(epoch))return;
  settings=data?.config||s.cron;
  jobs=data?.jobs||[];
  const enabled=settings.enabled!==false;
  title('Nhập dữ liệu','Nguồn Chợ Tốt · Chỉ nhận tin trong 5 giờ gần nhất');
  const config=fields([['Khu vực',areas[settings.area]||'Chưa xác định'],['Giới hạn',settings.limit?settings.limit+' tin mỗi lượt':'Chưa xác định'],
      ['Sau khi nhập',settings.publish?'Tự duyệt':'Chờ duyệt'],['Lượt tiếp theo',!enabled?'Tạm dừng':s.next?when(s.next):'Khi cron khởi động']]);
  const access=state.user?button('Cấu hình','config','secondary','edit'):button('Đăng nhập để quản lý','login','secondary','lock');
  const health='<div class="inline-note">'+icon(s.collisions?'alert':'check',17)+
    'Đã nhập '+number(s.totals.imported)+' tin · '+number(s.collisions)+' khóa nhận diện bị trùng</div>';
  show(block('Lịch tự động',config+'<div class="schedule-notes"><div class="inline-note">'+icon('clock',17)+
      'Mỗi 5 giờ. Nhập thủ công không đổi lịch tự động.</div>'+health+'</div>','<div class="tools">'+
      badge(!enabled?'paused':s.cron.alive?'active':'failed',!enabled?'Tạm dừng':s.cron.alive?'Đang chạy':'Chưa phản hồi')+access+'</div>','schedule')+
    (state.user?manualTable():'')+historyTable(s.runs));
  $('[name="status"]').onchange=e=>{state.filters.status=e.target.value;state.page=0;reload()};
  if (jobs.some(active)) {
    recheck=setTimeout(()=>{if(current(epoch)&&!$('#dialog').open)reload(true)},3000);
  }
}
function controls(config){
  return '<div class="pair"><label>Khu vực'+select('area','Chọn khu vực',areas,config.area)+'</label>'+
    '<label>Số tin tối đa<input type="number" name="limit" min="1" max="200" value="'+config.limit+'" required></label></div>';
}
function configForm(){
  const original=settings;
  modal('Cấu hình nhập Chợ Tốt','<form>'+controls(original)+
    '<label>Trạng thái lịch'+select('enabled','Trạng thái lịch',{true:'Đang bật',false:'Tạm dừng'},original.enabled)+'</label>'+
    '<label>Xử lý tin mới'+select('publish','Xử lý tin mới',{false:'Gửi quản trị viên duyệt',true:'Tự duyệt và công khai'},original.publish)+'</label>'+
    '<p class="muted">Áp dụng cho lượt tiếp theo. Lượt đang chạy sẽ tiếp tục đến khi kết thúc.</p>'+buttons('Lưu cấu hình')+'</form>');
  bindForm(async f=>{
    await request('admin/imports/config',{limit:Number(f.limit),publish:f.publish==='true',enabled:f.enabled==='true',area:f.area,revision:original.revision},'PUT');
    dismiss();toast('Đã lưu cấu hình cron.');await refresh();
  });
}
function preview(){
  modal('Xem trước tin mới','<form>'+controls({area:settings.area,limit:Math.min(settings.limit,20)})+
    '<label>Dữ liệu'+select('source','Nguồn dữ liệu',{online:'Chợ Tốt trực tuyến',file:'Tệp JSON trên máy'},'online')+'</label>'+
    '<label id="upload" hidden>Tệp JSON<input type="file" accept="application/json,.json" name="upload"></label>'+
    '<p class="muted">Xem trước chỉ kiểm tra tin đăng trong 5 giờ gần nhất. Ảnh sẽ được kiểm tra lại khi nhập. Bản xem trước có hiệu lực 30 phút.</p>'+buttons('Xem trước')+'</form>');
  const selector=$('[name="source"]');
  selector.onchange=()=>$('#upload').hidden=selector.value!=='file';
  const clientId=uid();
  bindForm(async f=>{
    const payload={mode:'preview',area:f.area,limit:Number(f.limit),clientId};
    if(f.source==='file'){
      if(!f.upload?.size||f.upload.size>5*1024*1024)throw Error('Chọn tệp JSON dưới 5 MB.');
      let obj;
      try {obj=JSON.parse(await f.upload.text())}catch{throw Error('Không đọc được JSON. Kiểm tra lại tệp.')}
      const ads=Array.isArray(obj)?obj:obj?.ads;
      if(!Array.isArray(ads)||!ads.length)throw Error('Tệp cần chứa một mảng tin hoặc trường ads.');
      payload.ads=ads.slice(0,payload.limit);
    }
    await startJob(payload);
  });
}
async function startJob(payload){
  const res=await request('admin/imports/run',payload);
  dismiss();state.job=res.job.id;toast('Đã nhận yêu cầu. Bạn có thể theo dõi ở mục Nhập thủ công.');
  await refresh();
}
function jobDetail(j){
  const previewable=valid(j);
  const items=j.items;
  const table=grid(['Tin phòng','Giá / tháng','Kết quả'],items.map(x=>x.row?['Dòng '+number(x.row),'—',badge(x.status)]:[
    '<div class="checkrow">'+(previewable&&x.status==='preview'?'<input type="checkbox" name="id" value="'+esc(x.id)+'" aria-label="Chọn tin '+esc(x.id)+'" checked>':'')+
    '<div><strong>'+esc(x.title)+'</strong><small>'+esc(x.address)+' · '+esc(x.area)+' m²</small>'+sourceLink(x.source)+'</div></div>',
    esc(money(x.price)),badge(x.status)+(x.duplicateBy?'<small>'+esc(keys[x.duplicateBy]||x.duplicateBy)+'</small>':'')
  ]),'Chưa có tin để hiển thị',active(j)?'Hệ thống đang lấy dữ liệu. Chọn cập nhật để xem tiến độ.':'Kiểm tra thời gian đăng và điều kiện lọc.');
  modal(modes[j.mode]+' · '+areas[j.area],badge(j.status)+summary(j.counts)+
    (previewable?'<div class="line"><label class="check"><input id="all" type="checkbox" checked> Chọn tất cả</label><span id="chosen"></span></div>':'')+
    table+(previewable?'<div class="actions">'+button('Gửi duyệt','commitPending','secondary')+button('Nhập và công khai','commitPublish','primary')+'</div>':'')+
    (active(j)?'<div class="actions">'+button('Dừng lượt này','cancelJob','danger','',j.status==='stopping'?'disabled':'')+button('Cập nhật tiến độ','jobRefresh','secondary','refresh')+'</div>':'')+
    (!previewable&&j.mode==='preview'&&j.counts.preview>0&&!active(j)?'<p class="muted">Bản xem trước đã hết hạn hoặc thuộc quản trị viên khác. Hãy tạo lượt xem trước mới.</p>':''),true);
  state.job=j.id;
  if(previewable){
    const toggle=$('#all');
    const items=$$('input[name="id"]');
    function update(){
      const count=items.filter(x=>x.checked).length;
      $('#chosen').textContent='Đã chọn '+count+' / '+items.length;
      $$('[data-act^="commit"]').forEach(b=>b.disabled=count===0);
      toggle.indeterminate=count>0&&count<items.length;
      toggle.checked=count===items.length;
    }
    toggle.onchange=()=>{for(const el of items)el.checked=toggle.checked;update()};
    items.forEach(b=>b.onchange=update);update();
  }
}
export async function importAction(action,btn) {
  if(action==='cronCsv'){
    const s=state.filters.status;
    const rows=state.summary.runs.filter(x=>!s||s==='all'||x.status===s);
    csv('lich-su-nhap.csv',[['Thời điểm','Trạng thái','Đã đọc','Đã thêm','Trùng','Ngoài 5 giờ','Thiếu thời gian','Loại khác','Lỗi'],
      ...rows.map(r=>[when(r.cutoff),label(r.status),r.read,r.created,r.duplicate,r.outsideWindow,r.invalidTime,r.skipped,r.failed])]);
    return;
  }
  if(action==='run')return showRun(selected[Number(btn.dataset.i)]);
  if(action==='config')return configForm();
  if(action==='preview')return preview();
  if(action==='job')return jobDetail(jobs[Number(btn.dataset.i)]);
  const j=jobs.find(j=>j.id===state.job);
  if(!j)return;
  if(action==='jobRefresh'){
    const modalId=state.modalId;
    const updated=await request('admin/imports');
    const job=updated.jobs.find(x=>x.id===j.id);
    if(job && state.modalId===modalId && $('#dialog').open){ jobs=updated.jobs;return jobDetail(job) }
  }
  if(action==='cancelJob')return confirmForm('Dừng lượt nhập','Các tin đã lưu vẫn được giữ lại.',async()=>{
    await request('admin/imports/cancel',{id:j.id});dismiss();toast('Đã yêu cầu dừng.');await refresh();
  },{danger:true});
  if(action==='commitPublish'||action==='commitPending'){
    const ids=$$('input[name="id"]:checked').map(x=>x.value);
    const publish=action==='commitPublish';
    const clientId=uid();
    return confirmForm(publish?'Nhập và công khai':'Gửi duyệt',
      'Bạn đã chọn '+ids.length+' tin. Hệ thống sẽ kiểm tra lại thời gian đăng và loại bỏ bản trùng trước khi lưu.',
      ()=>startJob({mode:publish?'publish':'pending',previewId:j.id,area:j.area,limit:ids.length,ids,clientId}));
  }
}
