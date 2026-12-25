import { $, $$, state, esc, request, title, show, current, money, number, when, slug,
  button, icon, badge, label, select, filters, pages, slice, grid, block, photo, sourceLink,
  modal, dismiss, modalError, bindForm, buttons, confirmForm, fields, actionNames,
  trackBlob, uid, csv, toast } from './ui.js';
import {newListing} from './listing.js';

const titles={inventory:'Tin đăng',accounts:'Tài khoản',environment:'Phản ánh môi trường',chat:'Báo cáo tin nhắn',catalog:'Danh mục',activity:'Nhật ký quản trị',stats:'Thống kê'};
const catalogNames={roomTypes:'Loại phòng',amenities:'Tiện nghi',environment:'Môi trường',schools:'Trường học'};
const categories={scam:'Lừa đảo',harassment:'Quấy rối',spam:'Tin rác',other:'Khác'};
const groups={listing:'Tin đăng',account:'Tài khoản',environment:'Phản ánh',chat:'Tin nhắn',catalog:'Danh mục',import:'Nhập tin',settings:'Cấu hình'};
const statusOptions=names=>Object.fromEntries(names.map(k=>[k,label(k)]));
const statuses=(names)=>select('status','Trạng thái',{all:'Tất cả trạng thái',...statusOptions(names)},state.filters.status);
const results = (text,sub='') => '<strong class="item-title">'+esc(text)+'</strong>'+(sub?'<small>'+esc(sub)+'</small>':'');
const searchable = (values,term) => !term || slug(values.join(' ')).includes(slug(term.trim()));
const open = (action,i,caption='Chi tiết') => button(caption,action,'text-btn','', 'data-i="'+i+'"');
const fullStatus = row => badge(row.status)+(row.ownerStatus==='locked'?'<small>Chủ tin bị khóa</small>':'');
let list=[], catalog={}, exported=[], dayData=null, reload;
let statMetric='publications';
const ids = r=>({ownerId:r.ownerId,listingId:r.listingId,revision:r.revision});
function exportBtn(){return button('Xuất CSV','csv','secondary','export')}
function section(tools,content,total,size=12){
  show(block('',tools+content+pages(total,size),'','table-panel'));
}
async function save(path,body,message,method='POST') {
  await request(path,body,method);
  dismiss(); toast(message); await reload();
}
function rowButton(index, title, sub, img=''){
  return '<button type="button" data-act="item" data-i="'+index+'" class="row-button">'+
    img+'<span>'+results(title,sub)+'</span></button>';
}
function statsTitle(name,n,suffix){title(name,number(n)+' '+suffix)}
function searchParams(size) {
  const {ownerName,...filters}=state.filters;
  return '?'+new URLSearchParams({...filters,offset:state.page*size,limit:size});
}
function batchControls() {
  const all=$('#selectPage');
  if(!all)return;
  const checks=$$('input[name="review"]');
  const selection=()=>checks.filter(b=>b.checked).map(b=>list[Number(b.value)]);
  function update(){
    const count=selection().length;
    $('#selectedCount').textContent=count?'Đã chọn '+count+' / '+checks.length:'Chọn '+checks.length+' tin chờ duyệt trên trang';
    all.checked=count===checks.length;
    all.indeterminate=count>0&&count<checks.length;
    $$('[data-review]').forEach(b=>b.hidden=!count);
  }
  all.onchange=()=>{checks.forEach(x=>x.checked=all.checked);update()};
  checks.forEach(x=>x.onchange=update);
  $$('[data-review]').forEach(b=>b.onclick=()=>{
    const rows=selection();
    const action=b.dataset.review;
    const reason=action==='requestChanges';
    const heading=reason?'Yêu cầu chỉnh sửa':'Duyệt '+rows.length+' tin';
    const detail='<ul class="batch-titles">'+rows.map(x=>'<li>'+esc(x.title)+'</li>').join('')+'</ul>';
    confirmForm(heading,reason?'Lý do sẽ được gửi cho từng chủ tin trong danh sách.':'Tin đã duyệt của chủ tài khoản đang hoạt động sẽ được công khai.',
      text=>save('admin/inventory/batch',{items:rows.map(ids),action,reason:text},'Đã xử lý '+rows.length+' tin đăng.'),
      {reason:reason?'Lý do yêu cầu sửa':'',detail,danger:reason});
  });
  update();
}
async function inventory(epoch){
  const data=await request('admin/inventory'+searchParams(12));
  if(!current(epoch))return;
  if(!data.items.length && state.page>0) { state.page--; return reload() }
  list=data.items;
  statsTitle(titles.inventory,data.total,'tin đã gửi · Không bao gồm bản nháp');
  const tools=filters('Tiêu đề, địa chỉ, mã tin',statuses(['pending','public','approved','hidden','changesRequested','closed'])+
    select('source','Nguồn',{all:'Tất cả nguồn',member:'Thành viên',nhatot:'Chợ Tốt'},state.filters.source)+
    select('sort','Thứ tự',{newest:'Mới đăng',priceLow:'Giá tăng dần',priceHigh:'Giá giảm dần'},state.filters.sort),
    exportBtn()+button('Tạo tin','newListing','primary','plus'));
  const check=list.some(x=>x.status==='pending')?'<div class="selection"><label class="check"><input type="checkbox" id="selectPage"><span id="selectedCount"></span></label>'+
    '<button class="secondary" data-review="requestChanges" hidden>Yêu cầu sửa</button><button class="primary" data-review="approve" hidden>Duyệt đã chọn</button></div>':'';
  const owner=state.filters.ownerName?'<p class="filter-owner">Người đăng <strong>'+esc(state.filters.ownerName)+'</strong></p>':'';
  const rows=list.map((r,i)=>['<div class="selectable">'+(r.status==='pending'?'<input type="checkbox" name="review" value="'+i+'" aria-label="Chọn tin '+esc(r.title)+'">':'')+
    rowButton(i,r.title,r.address,photo(r.cover,r.title))+'</div>',
    esc(r.ownerId==='nhatot'?'Chợ Tốt':r.ownerName),
    results(money(r.price),r.area+' m²'),fullStatus(r),open('item',i,'Xem')]);
  section(owner+tools+check,grid(['Tin đăng','Người đăng','Giá / tháng','Trạng thái',''],rows),data.total);
  batchControls();
}
async function listingDetail(r){
  const id=modal('Chi tiết tin đăng','<p>Đang tải chi tiết…</p>',true);
  const [{item:x}, {groups:choices}]=await Promise.all([
    request('admin/inventory/detail?'+new URLSearchParams(ids(r))),request('admin/catalog')]);
  if(state.modalId!==id)return;
  const f=x.fields;
  const display=(kind,value)=>choices[kind].find(item=>item.value===value)?.label||value;
  const history=x.history.map(h=>'<li>'+results(actionNames[h.action]||h.action,h.actor+' · '+when(h.created))+
    (h.reason?'<p>'+esc(h.reason)+'</p>':'')+'</li>').join('');
  const actions={pending:['approve','requestChanges'],approved:['hide','close'],hidden:['show','close']}[x.status]||[];
  const imageList=x.photos.map((p,i)=>'<button class="thumb" data-img="'+i+'" aria-label="Xem ảnh '+(i+1)+'">'+photo(p)+'</button>').join('');
  const info=[['Mã tin',x.listingId],['Nguồn',x.ownerId==='nhatot'?'Chợ Tốt':x.ownerName],
    ['Giá mỗi tháng',money(f.price)+(x.shared?' / người':'')],['Diện tích',f.area+' m²'],
    ['Loại phòng',display('roomTypes',f.roomType||'Phòng trọ')+(x.shared?' · Ở ghép':'')],['Tiền cọc',money(f.deposit)],
    ['Đã công khai',when(x.publishedAt)],['Ngày vào ở',f.availableDate || 'Chưa cung cấp']];
  for(const [k,v] of Object.entries({electricity:'Điện / kWh',water:'Nước / người',parking:'Gửi xe',internet:'Internet',service:'Phí dịch vụ'})) {
    if(f[k])info.push([v,money(f[k])]);
  }
  const coords = Number.isFinite(x.latitude)&&Number.isFinite(x.longitude)?
    '<a class="text-link" target="_blank" rel="noopener noreferrer" href="https://www.openstreetmap.org/?mlat='+x.latitude+'&amp;mlon='+x.longitude+'#map=16/'+x.latitude+'/'+x.longitude+'">'+icon('pin',16)+' Xem vị trí trên bản đồ</a>':'';
  modal('Chi tiết tin đăng','<div class="line">'+fullStatus(x)+sourceLink(x.source?.url)+'</div>'+
    '<h3 class="subject">'+esc(f.title)+'</h3><p>'+esc(f.address)+'</p>'+
    (imageList?'<div class="gallery"><div id="cover">'+photo(x.photos[0],f.title)+'</div>'+(x.photos.length>1?'<div class="thumbs">'+imageList+'</div>':'')+'</div>':'')+
    fields(info)+coords+'<h3>Mô tả</h3><p class="wrap-text">'+esc(f.description)+'</p>'+
    (x.amenities.length?'<p><strong>Tiện nghi</strong> · '+esc(x.amenities.map(a=>display('amenities',a)).join(', '))+'</p>':'')+
    (f.rules?'<p><strong>Nội quy</strong> · '+esc(f.rules)+'</p>':'')+
    (x.shared?fields([['Số chỗ',f.slots],['Người ở cùng',f.roommates],['Chia chi phí',f.sharingCosts],['Yêu cầu',f.preferences]]):'')+
    (x.ownerId!=='nhatot'?button('Xem tài khoản người đăng','viewOwner','link'):'')+
    (history?'<h3>Lịch sử duyệt</h3><ul class="timeline">'+history+'</ul>':'')+
    '<div class="actions">'+actions.map((a,i)=>button(actionNames[a],'decision',i?'secondary':'primary','', 'data-action="'+a+'"')).join('')+'</div>',true);
  if(x.ownerId!=='nhatot')$('[data-act="viewOwner"]').onclick=()=>accountDetail({id:x.ownerId}).catch(modalError);
  $$('[data-img]').forEach(btn=>btn.onclick=()=>$('#cover').innerHTML=photo(x.photos[Number(btn.dataset.img)]));
  $$('[data-act="decision"]').forEach(b=>b.onclick=()=>{
    const action=b.dataset.action;
    const reason=['hide','close','requestChanges'].includes(action);
    confirmForm(actionNames[action],(action==='close'?'Tin đã đóng sẽ ngừng nhận yêu cầu. ':'')+'“'+f.title+'”',
      text=>save('admin/inventory/state',{...ids(x),action,reason:text},'Đã cập nhật tin đăng.'),
      {danger:reason,reason:reason?'Lý do xử lý':''});
  });
}
async function accounts(epoch){
  const data=await request('admin/accounts'+searchParams(30));
  if(!current(epoch))return;
  list=data.accounts;
  statsTitle(titles.accounts,data.total,'tài khoản');
  const tools=filters('Tên hoặc số điện thoại',statuses(['active','locked']));
  const rows=list.map((r,i)=>[rowButton(i,r.name,r.phone),esc(r.role==='admin'?'Quản trị viên':'Thành viên'),
    results(number(r.publicListings)+' công khai',number(r.totalListings)+' tin'),esc(when(r.joinedAt,'date')),
    badge(r.status),open('item',i)]);
  section(tools,grid(['Tài khoản','Vai trò','Tin đăng','Ngày tham gia','Trạng thái',''],rows),data.total,30);
}
async function accountDetail(r){
  const id=modal('Thông tin tài khoản','<p>Đang tải hồ sơ…</p>');
  const {account:x}=await request('admin/accounts/'+encodeURIComponent(r.id));
  if(state.modalId!==id)return;
  const history=x.events.map(e=>'<li>'+results(actionNames[e.action],e.adminName+' · '+when(e.createdAt))+'<p>'+esc(e.reason)+'</p></li>').join('');
  const opts=x.status==='locked'?['unlock']:['warn','lock'];
  modal('Thông tin tài khoản','<div class="line"><h3>'+esc(x.name)+'</h3>'+badge(x.status)+'</div>'+
    fields([['Điện thoại',x.phone],['Vai trò',x.role==='admin'?'Quản trị viên':'Thành viên'],['Công khai',number(x.publicListings)+' tin'],['Tham gia',when(x.joinedAt)]])+
    (x.lockReason?'<p class="notice warn">'+esc(x.lockReason)+'</p>':'')+
    '<button class="link" data-go="inventory" data-owner="'+esc(x.id)+'" data-owner-name="'+esc(x.name)+'">Xem tin đã gửi của tài khoản</button>'+
    '<h3>Lịch sử xử lý</h3>'+(history?'<ul class="timeline">'+history+'</ul>':'<p>Chưa có quyết định xử lý.</p>')+
    (x.canManage?'<div class="actions">'+opts.map(a=>button(actionNames[a],'account',a==='lock'?'danger':'secondary','', 'data-action="'+a+'"')).join('')+'</div>':'<p>Không thể xử lý tài khoản quản trị viên.</p>'));
  $$('[data-act="account"]').forEach(b=>b.onclick=()=>{
    const action=b.dataset.action, clientId=uid();
    confirmForm(actionNames[action],x.name+(action==='lock'?' sẽ bị đăng xuất và các tin công khai sẽ tạm ẩn.':''),
      reason=>save('admin/accounts/'+encodeURIComponent(x.id),{reason,action,clientId,revision:x.revision},'Đã cập nhật tài khoản.'),
      {reason:'Lý do',max:1000,danger:action==='lock'});
  });
}
async function reports(epoch,chat) {
  const [data,cat]=await Promise.all([request('admin/'+(chat?'chat-reports':'environment-reports')),chat?null:request('admin/catalog')]);
  if(!current(epoch))return;
  if(cat)catalog=cat.groups;
  const f=state.filters;
  const rows=data.reports.filter(r=>(!f.status||f.status==='all'||r.status===f.status)&&
    (!f.type||f.type==='all'||(chat?r.category:r.severity)===f.type)&&
    searchable([r.roomTitle,r.room?.fields.title,r.reporterName,r.targetName,r.description],f.q));
  statsTitle(titles[state.route],rows.length,chat?'báo cáo':'phản ánh');
  const extra=select('type',chat?'Lý do':'Mức độ',{all:chat?'Mọi lý do':'Mọi mức độ',
    ...chat?categories:statusOptions(['minor','noticeable','serious'])},f.type);
  const tools=filters('Tin phòng, người gửi, nội dung',statuses(chat?['pending','resolved','dismissed']:['pending','approved','needsEvidence','rejected'])+extra);
  list=slice(rows);
  const table=list.map((r,i)=>[rowButton(i,chat?r.roomTitle:r.room.fields.title,r.description),
    esc(r.reporterName),chat?esc(categories[r.category]):badge(r.severity),
    esc(when(r.createdAt)),badge(r.status),open('item',i,'Xem')]);
  section(tools,grid(['Nội dung','Người gửi',chat?'Lý do':'Mức độ','Ngày gửi','Trạng thái',''],table,
    chat?'Chưa có báo cáo phù hợp':'Chưa có phản ánh phù hợp',rows.length?'':'Các yêu cầu mới sẽ xuất hiện tại đây.'),rows.length);
}
async function reportDetail(r,chat) {
  let x=r;
  if(chat){
    const id=modal('Báo cáo tin nhắn','<p>Đang tải bằng chứng…</p>');
    x=(await request('admin/chat-reports/'+r.id)).report;
    if(id!==state.modalId)return;
  }
  const tags=chat?categories[x.category]:x.categories.map(c=>catalog.environment.find(e=>e.value===c)?.label||c).join(', ');
  const proof=chat?x.evidence.map(e=>'<li>'+results(e.senderName,when(e.createdAt))+'<p class="wrap-text">'+esc(e.text)+'</p>'+photo(e.image,'Ảnh được báo cáo')+'</li>').join(''):
    x.evidence.map((e,i)=>'<li>'+button((e.kind==='image'?'Xem ảnh ':'Xem video ')+(i+1)+' ('+Math.ceil(e.size/1024)+' KB)','evidence','secondary','','data-i="'+i+'"')+'<div class="media"></div></li>').join('');
  let options=[];
  if(chat&&x.status==='pending')options=[['resolved','Xác nhận xử lý'],['dismissed','Bác bỏ báo cáo']];
  if(!chat&&['pending','approved','needsEvidence'].includes(x.status)){
    if(x.status==='pending')options.push(['approve','Duyệt phản ánh']);
    options.push(['needsEvidence','Yêu cầu bổ sung'],['reject',x.status==='approved'?'Gỡ công khai':'Từ chối']);
  }
  const id=modal(chat?'Báo cáo tin nhắn':'Phản ánh môi trường',
    badge(x.status)+'<h3 class="subject">'+esc(chat?x.roomTitle:x.room.fields.title)+'</h3>'+
    fields([['Người gửi',x.reporterName],[chat?'Người bị báo cáo':'Công khai tên',chat?x.targetName:x.anonymous?'Ẩn danh':'Hiện tên'],
      [chat?'Lý do':'Nhóm vấn đề',tags],['Ngày gửi',when(x.createdAt)],
      ...chat?[]:[['Mức độ',label(x.severity)],['Ghi nhận',x.observedAt||'Không ghi rõ']]])+
    '<p class="wrap-text">'+esc(x.description)+'</p>'+
    (x.feedback?'<p class="notice">'+esc(x.feedback)+'</p>':'')+
    '<h3>Minh chứng đã gửi</h3>'+(proof?'<ul class="evidence">'+proof+'</ul>':'<p>Không có tệp đính kèm.</p>')+
    (chat&&x.targetId?button('Xem tài khoản bị báo cáo','target','text-btn'):'')+
    (!chat&&x.room?.id?button('Xem tin được phản ánh','reportListing','text-btn'):'')+
    '<div class="actions">'+options.map(([a,t],i)=>button(t,'report',i?'secondary':'primary','','data-action="'+a+'"')).join('')+'</div>',true);
  if(chat&&x.targetId)$('[data-act="target"]').onclick=()=>accountDetail({id:x.targetId}).catch(modalError);
  if(!chat&&x.room?.id)$('[data-act="reportListing"]').onclick=()=>listingDetail({
    ownerId:x.room.ownerId,listingId:x.room.id.slice(x.room.id.indexOf(':')+1)
  }).catch(modalError);
  $$('[data-act="evidence"]').forEach(b=>b.onclick=async()=>{
    const box=b.nextElementSibling;
    if(box.children.length){box.hidden=!box.hidden;return}
    b.disabled=true;
    try{
      const e=x.evidence[Number(b.dataset.i)];
      const blob=await request('environment-reports/'+x.id+'/evidence/'+e.index,undefined,'GET',true);
      if(id!==state.modalId)return;
      const media=document.createElement(e.kind==='video'?'video':'img');
      media.controls=true; media.alt='Minh chứng';media.src=trackBlob(blob);
      box.append(media);
    }catch(err){if(id===state.modalId)modalError(err)}finally{b.disabled=false}
  });
  $$('[data-act="report"]').forEach(b=>b.onclick=()=>{
    const action=b.dataset.action;
    confirmForm(b.textContent,x.description,feedback=>save(chat?'admin/chat-reports/'+x.id:'admin/environment-review',
      {reportId:x.id,revision:x.revision,action,feedback},'Đã lưu quyết định.'),
      {reason:action==='approve'?'':'Phản hồi cho người gửi',max:chat?1000:500,danger:['reject','dismissed'].includes(action)});
  });
}
async function catalogPage(epoch){
  const data=await request('admin/catalog');
  if(!current(epoch))return;
  catalog=data.groups;
  const kind=state.filters.kind||'roomTypes';
  const tabs='<div class="tabs">'+Object.entries(catalogNames).map(([key,name])=>'<button data-kind="'+key+'" aria-pressed="'+(kind===key)+'">'+esc(name)+' <span>'+catalog[key].length+'</span></button>').join('')+'</div>';
  const filtered=catalog[kind].filter(x=>searchable([x.label,x.description,x.address],state.filters.q));
  list=slice(filtered);
  title('Danh mục','Quản lý lựa chọn trên ứng dụng');
  const tools=filters('Tìm trong danh mục','',button('Thêm mục','new','primary','plus'));
  const rows=list.map((r,i)=>[rowButton(i,r.label,r.description||r.address),esc(r.position),
    badge(r.active?'enabled':'disabled'),open('item',i,'Chỉnh sửa')]);
  section(tabs+tools,grid(['Tên hiển thị','Thứ tự','Trạng thái',''],rows,'Chưa có mục phù hợp','Thêm mục mới hoặc kiểm tra từ khóa tìm kiếm.'),filtered.length);
  $$('[data-kind]').forEach(b=>b.onclick=()=>{state.filters={kind:b.dataset.kind};state.page=0;reload()});
}
function editCatalog(x){
  const kind=state.filters.kind||'roomTypes';
  const submit=x?'Lưu thay đổi':'Thêm mục';
  const input=(caption,name,attrs='')=>'<label>'+caption+'<input name="'+name+'" value="'+esc(x?.[name]??'')+'" '+attrs+'></label>';
  modal(x?'Chỉnh sửa danh mục':'Thêm mục mới','<form><p>'+esc(catalogNames[kind])+'</p>'+
    input('Tên hiển thị','label','required maxlength="100" autofocus')+
    '<label>Mô tả<textarea name="description" maxlength="500" rows="3">'+esc(x?.description)+'</textarea></label>'+
    (kind==='schools'?input('Địa chỉ','address','required maxlength="500"')+'<div class="pair">'+
      input('Vĩ độ','latitude','type="number" required min="-90" max="90" step="any"')+
      input('Kinh độ','longitude','type="number" required min="-180" max="180" step="any"')+'</div>':'')+
    '<div class="pair"><label>Thứ tự<input type="number" min="0" max="9999" required name="position" value="'+(x?.position??catalog[kind].length)+'"></label>'+
    '<label>Trạng thái'+select('active','Trạng thái',{true:'Đang dùng',false:'Ngừng dùng'},x?.active??true)+'</label></div>'+buttons(submit)+'</form>');
  const clientId=uid();
  bindForm(data=>save('admin/catalog'+(x?'/'+x.id:''),{...data,kind,position:Number(data.position),active:data.active==='true',
    revision:x?.revision||0,clientId,...kind==='schools'?{latitude:Number(data.latitude),longitude:Number(data.longitude)}:{}},
    'Đã lưu danh mục.',x?'PUT':'POST'));
}
async function activity(epoch){
  const {events}=await request('admin/activity');
  if(!current(epoch))return;
  exported=events.filter(e=>(!state.filters.kind||state.filters.kind==='all'||e.kind===state.filters.kind)&&
    searchable([e.label,e.actor,e.target,actionNames[e.action]],state.filters.q));
  list=slice(exported,15);
  title(titles.activity,'300 quyết định và thao tác gần nhất');
  const tools=filters('Tên, tiêu đề, mã đối tượng',select('kind','Nhóm thao tác',{all:'Tất cả nhóm',...groups},state.filters.kind),exportBtn());
  section(tools,grid(['Thời gian','Người thực hiện','Nhóm','Thao tác','Đối tượng'],list.map(r=>
    [esc(when(r.created)),esc(r.actor),esc(groups[r.kind]),esc(actionNames[r.action]||r.action),
     results(r.kind==='import'?(r.label==='dalat'?'Đà Lạt':'Toàn quốc'):r.label,r.target)]),'Chưa có thao tác phù hợp'),exported.length,15);
}
async function statistics(epoch,chart){
  const data=await request('admin/statistics?tz=vn&days='+state.statsDays);
  if(!current(epoch))return;
  dayData=data.daily;
  title('Thống kê','Hoạt động theo ngày · Giờ Việt Nam');
  const periods='<div class="tabs">'+[7,30,90].map(d=>'<button data-days="'+d+'" aria-pressed="'+(state.statsDays===d)+'">'+d+' ngày</button>').join('')+'</div>';
  const kpi=[['Thành viên mới',data.activity.users],['Tin nhắn',data.activity.messages],['Lịch hẹn',data.activity.appointments],
    ['Yêu cầu ở ghép',data.activity.roommateRequests],['Phản ánh mới',data.activity.environmentReports]];
  const sections=[['Tin đăng',data.listingStatuses],['Lịch hẹn',data.appointmentStatuses],['Phản ánh',data.environmentStatuses]];
  const breakdown=sections.map(([name,values])=>block(name,Object.keys(values).length?
    fields(Object.entries(values).map(([k,v])=>[label(k),number(v)])):'<p class="muted">Chưa có dữ liệu.</p>')).join('');
  const activityKeys={publications:'Tin đã công khai',messages:'Tin nhắn',appointments:'Lịch hẹn',users:'Thành viên mới',
    environmentReports:'Phản ánh mới',chatReports:'Báo cáo tin nhắn',roommateRequests:'Yêu cầu ở ghép'};
  show('<div class="line controls">'+periods+exportBtn()+'</div>'+
    '<div class="statline">'+kpi.map(([k,v])=>'<div><span>'+k+'</span><strong>'+number(v)+'</strong></div>').join('')+'</div>'+
    block('Hoạt động theo ngày','<div id="trend"></div>',select('metric','Chỉ số',activityKeys,statMetric))+
    '<h2 class="section-title">Trạng thái hiện tại</h2><div class="trio">'+breakdown+'</div>'+
    block('Toàn hệ thống',fields([['Tài khoản',number(data.totals.users)],['Đang hoạt động',number(data.totals.activeUsers)],
      ['Bị khóa',number(data.totals.lockedUsers)],['Quản trị viên',number(data.totals.administrators)],
      ['Lượt lưu phòng',number(data.totals.savedRooms)],['Cuộc trò chuyện',number(data.totals.conversations)],
      ['Báo cáo tin nhắn',number(data.totals.chatReports)],['Yêu cầu ở ghép',number(data.totals.roommateRequests)]])));
  const metric=$('[name="metric"]');
  const update=()=>{
    statMetric=metric.value;
    chart($('#trend'),dayData.map(d=>({date:d.date,value:d[statMetric]})),activityKeys[statMetric]);
  };
  metric.onchange=update;
  update();
  $$('[data-days]').forEach(b=>b.onclick=()=>{state.statsDays=Number(b.dataset.days);reload()});
}
async function download(btn){
  if(state.route==='activity')return csv('nhat-ky.csv',[['Thời gian','Người thực hiện','Nhóm','Thao tác','Đối tượng','Mã'],
    ...exported.map(r=>[when(r.created),r.actor,groups[r.kind],actionNames[r.action]||r.action,r.label,r.target])]);
  if(state.route==='stats')return csv('thong-ke.csv',[['Ngày UTC+7','Tài khoản mới','Tin nhắn','Lịch hẹn','Phản ánh','Báo cáo tin nhắn','Ở ghép','Tin đã công khai'],
    ...dayData.map(r=>[r.date,r.users,r.messages,r.appointments,r.environmentReports,r.chatReports,r.roommateRequests,r.publications])]);
  const epoch=state.epoch, all=[];
  btn.disabled=true;
  try {
    let offset=0;
    while(current(epoch)){
      const data=await request('admin/inventory?'+new URLSearchParams({...state.filters,offset,limit:50,lean:'1'}));
      all.push(...data.items);offset+=data.items.length;
      if(!data.items.length || offset>=data.total)break;
    }
    if(current(epoch))csv('tin-dang.csv',[['Mã','Tiêu đề','Địa chỉ','Diện tích','Giá','Nguồn','Trạng thái'],
      ...all.map(r=>[r.listingId,r.title,r.address,r.area,r.price,r.ownerId==='nhatot'?'Chợ Tốt':'Thành viên',label(r.status)])]);
  } finally {btn.disabled=false}
}
export async function manage(route,epoch,refresh,chart){
  reload=refresh;
  const pages={inventory,accounts,environment:e=>reports(e,false),chat:e=>reports(e,true),catalog:catalogPage,activity,stats:e=>statistics(e,chart)};
  return pages[route](epoch);
}
export async function manageAction(action,btn){
  const item=list[Number(btn.dataset.i)];
  if(action==='new')return editCatalog();
  if(action==='newListing')return newListing(reload);
  if(action==='csv')return download(btn);
  if(action==='item'){
    return ({inventory:listingDetail,accounts:accountDetail,catalog:editCatalog,environment:r=>reportDetail(r,false),chat:r=>reportDetail(r,true)})[state.route](item);
  }
}
