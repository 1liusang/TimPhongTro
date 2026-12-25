import { $, $$, state, esc, number, when, request, title, show, current, button, icon, badge, label, block, blank, modal, dismiss, modalError, bindForm, buttons, toast } from './ui.js';
import {manage,manageAction} from './manage.js';
import {importsPage,importAction,stopPolling} from './imports.js';

const sections = [
  ['overview','Tổng quan','home'],['inventory','Tin đăng','house'],['accounts','Tài khoản','users'],
  ['environment','Phản ánh','report'],['chat','Báo cáo tin nhắn','chat'],['catalog','Danh mục','catalog'],
  ['imports','Nhập dữ liệu','download'],['stats','Thống kê','chart'],['activity','Nhật ký','log']
];
let chartDays=7;
const place=val=>val==='Tp Hồ Chí Minh'?'TP. Hồ Chí Minh':val;
function navigate(id,f={}){
  if(location.hash!=='#'+id)history.pushState(null,'','#'+id);
  state.route=id;state.filters=f;state.page=0;
  dismiss();navVisible(false);window.scrollTo(0,0);
  return refresh();
}
function readRoute(){
  const id=location.hash.slice(1);
  navigate(sections.some(([key])=>key===id)?id:'overview');
}
function navVisible(open){
  $('body').classList.toggle('drawer',open);
  $('#veil').hidden=!open;
  $('#menuBtn').setAttribute('aria-expanded',String(open));
  $('main').inert=open;
  $('#rail').inert=!open&&window.innerWidth<=980;
  if(open) $('#dismissNav').focus();
}
function header(){
  const s=state.summary;
  const counts={inventory:s?.totals.pending,environment:s?.queues.environment_reports,chat:s?.queues.chat_reports};
  $('#menu').innerHTML=sections.map(([key,name,ico])=>
    (key==='imports'?'<span class="nav-section">Vận hành</span>':'')+
    '<a href="#'+key+'" '+(state.route===key?'aria-current="page"':'')+'>'+icon(ico,19)+
    '<span>'+name+'</span>'+(counts[key]?'<b>'+number(counts[key])+'</b>':'')+'</a>').join('');
  $('#session').innerHTML=state.user?
    '<div class="account"><span class="avatar">'+esc(state.user.name.slice(0,1).toUpperCase())+'</span><span class="username">'+
    esc(state.user.name)+'</span><button class="icon-btn" data-act="logout" aria-label="Đăng xuất" title="Đăng xuất">'+icon('logout',18)+'</button></div>':
    button('Đăng nhập','login','primary','lock');
  if(!s)return;
  for(const [id,text,ok] of [['apiState','API',s.online],['cronState','Cron',s.cron.alive]]){
    const paused=id==='cronState'&&s.cron.enabled===false;
    $('#'+id).textContent=text+(ok?(paused?' tạm dừng':' hoạt động'):' mất kết nối');
    $('#'+id).className='service '+(!ok?'down':paused?'paused':'online');
  }
}
function login(){
  modal('Đăng nhập quản trị','<form><p class="muted">Dùng tài khoản quản trị viên của Trọ Tốt.</p>'+
    '<label>Số điện thoại<input type="tel" name="phone" autocomplete="username" inputmode="numeric" required autofocus pattern="0[0-9]{9}" maxlength="10" placeholder="10 chữ số"></label>'+
    '<label>Mật khẩu<input type="password" name="password" required autocomplete="current-password" minlength="8" maxlength="128"></label>'+
    '<label class="check"><input type="checkbox" id="reveal"> Hiện mật khẩu</label>'+buttons('Đăng nhập')+'</form>');
  $('#reveal').onchange=e=>$('[name="password"]').type=e.target.checked?'text':'password';
  bindForm(async f=>{
    const {user}=await request('auth/login',{phone:f.phone.trim(),password:f.password});
    state.user=user;dismiss();await refresh();toast('Đã đăng nhập quản trị.');
  });
}
async function signout(){
  try{await request('auth/logout',{})}
  catch(err){ toast(err.message,true) }
  finally{state.user=null;await navigate('overview')}
}
function loginGate(){
  const page=sections.find(([k])=>k===state.route);
  title(page[1],'Quản trị Trọ Tốt');
  show('<section class="panel gated">'+icon('lock',30)+'<h2>Đăng nhập để tiếp tục</h2>'+
    '<p>Chỉ quản trị viên mới có thể truy cập mục này.</p>'+button('Đăng nhập quản trị','login','primary')+'</section>');
}
function chart(container,days,caption) {
  const max=Math.max(1,...days.map(d=>d.value));
  const scale=max<=4?4:Math.ceil(max/4)*4;
  const width=680,base=195,height=172,step=626/days.length;
  let svg='<svg viewBox="0 0 680 233" role="img" aria-label="'+esc(caption)+'">';
  for(let i=0;i<=4;i++){
    const y=base-i*height/4;
    svg+='<path d="M39 '+y+'H674" stroke="#e2e7df"/><text x="28" y="'+(y+4)+'" text-anchor="end">'+number(i*scale/4)+'</text>';
  }
  const cols=days.map((d,i)=>{
    const cx=44+step*(i+0.5), h=d.value/scale*height;
    const dt=d.date.split('-').reverse().slice(0,2).join('/');
    const showTick=(i%Math.max(1,Math.ceil(days.length/7)))===0;
    const w=Math.min(38,step*.61);
    return '<g data-bar="'+i+'"><rect class="hit" x="'+(cx-step/2)+'" y="7" width="'+step+'" height="195" fill="transparent"/>'+
      '<rect class="bar" x="'+(cx-w/2)+'" y="'+(base-h)+'" width="'+w+'" height="'+Math.max(h,1.5)+'" rx="'+Math.min(5,h/2,w/3)+'" fill="'+(d.value?'#356b54':'#c7d5ca')+'"/>'+
      (showTick?'<text x="'+cx+'" y="220" text-anchor="middle">'+dt+'</text>':'')+
      (d.value&&days.length<15?'<text class="quantity" x="'+cx+'" y="'+(base-h-8)+'" text-anchor="middle">'+number(d.value)+'</text>':'')+
      '<title>'+esc(dt+' · '+number(d.value)+' '+caption.toLowerCase())+'</title></g>';
  });
  svg+=cols.join('')+'</svg>';
  container.innerHTML='<div class="chart">'+svg+'<output></output></div>';
  const markers=$$('[data-bar]',container);
  const update=i=>{
    markers.forEach((g,j)=>g.classList.toggle('selected',i===j));
    const d=days[i];
    $('output',container).textContent=d.date.split('-').reverse().join('/')+' · '+number(d.value)+' '+caption.toLowerCase();
  };
  markers.forEach((g,i)=>{g.onpointerenter=()=>update(i);g.onclick=()=>update(i)});
  update(days.length-1);
}
function trendDays(s){
  const byDay=new Map(s.byDay.map(x=>[x.day,x]));
  return Array.from({length:chartDays},(_,i)=>{
    const date=new Date((s.time+7*3600-(chartDays-1-i)*86400)*1000).toISOString().slice(0,10);
    return {date,value:byDay.get(date)?.total||0};
  });
}
function overview(){
  const s=state.summary, t=s.totals, last=s.runs[0], c=s.cron;
  title('Tổng quan','Cập nhật lúc '+when(s.time,'time')+' · '+when(s.time,'date'));
  const metrics=[
    ['Đang công khai',t.public,'inventory','public','house'],['Tin chờ duyệt',t.pending,'inventory','pending','clock'],
    ['Phản ánh chờ duyệt',s.queues.environment_reports,'environment','pending','report'],['Báo cáo chờ xử lý',s.queues.chat_reports,'chat','pending','chat']
  ];
  const metricsHtml='<div class="metrics">'+metrics.map(([caption,n,route,status,glyph])=>
    '<button class="metric" data-go="'+route+'" data-status="'+status+'"><span>'+icon(glyph,18)+caption+'</span><b>'+number(n)+icon('next',18)+'</b></button>').join('')+'</div>';
  const periods='<div class="tabs compact">'+[7,30,90].map(d=>'<button data-duration="'+d+'" aria-pressed="'+(chartDays===d)+'">'+d+' ngày</button>').join('')+'</div>';
  const trend=block('Tin đã công khai theo ngày','<div id="trend"></div>',periods,'trend');
  const cut=last?when(last.cutoff):'Chờ lần chạy đầu tiên';
  const cronSummary=block('Nhập từ Chợ Tốt',
    '<div class="line"><p>'+esc(cut)+'</p>'+(last?badge(last.status):badge('idle'))+'</div>'+
    (last?'<dl class="summary-rows">'+[['Đã đọc',last.read],['Đã thêm',last.created],['Bỏ qua do trùng',last.duplicate],
      ['Lỗi',last.failed]].map(([k,v])=>'<div><dt>'+k+'</dt><dd>'+(!last.finished?'…':number(v))+'</dd></div>').join('')+'</dl>':
      '<p class="muted">Cron chỉ xét tin trong 5 giờ gần nhất.</p>')+
    '<div class="next-run">'+icon('clock',18)+'<div><small>Lượt tiếp theo</small><strong>'+
    (c.enabled===false?'Tạm dừng':s.next?when(s.next):'Khi cron khởi động')+'</strong></div></div>',
    '<button data-go="imports" class="icon-btn" aria-label="Xem lịch sử nhập">'+icon('more')+'</button>','latest');
  const areas=s.regions.map(([name,count])=>'<div class="region"><span>'+esc(place(name))+'</span><meter min="0" max="'+t.imported+'" value="'+count+'" aria-label="'+esc(name)+'"></meter><strong>'+number(count)+'</strong></div>').join('');
  const locations=block('Khu vực có tin nhập',areas?'<div class="locations">'+areas+'</div>':blank('Chưa có tin nhập','','pin'),'<small>'+number(t.imported)+' tin</small>','districts');
  const links=[['inventory','house','Xét duyệt tin đăng'],['accounts','users','Tra cứu tài khoản'],['imports','download','Nhập dữ liệu'],['activity','log','Xem nhật ký']];
  const shortcuts=block('Truy cập nhanh','<div class="quick">'+links.map(([go,ic,name])=>'<button data-go="'+go+'" '+(go==='inventory'?'data-status="pending"':'')+'>'+icon(ic,19)+'<span>'+name+'</span>'+icon('next',16)+'</button>').join('')+'</div>');
  const badRun=last && ['failed','partial','interrupted'].includes(last.status);
  const note=badRun?'<div class="notice warn callout">'+icon('alert',19)+'<span>'+
    (last.status==='partial'?'Lượt nhập gần nhất đã lưu '+number(last.created)+' tin trước khi gặp lỗi.':'Lượt nhập gần nhất chưa hoàn tất.')+
    '</span><button class="link" data-go="imports">Xem chi tiết</button></div>':'';
  show(metricsHtml+note+'<div class="columns">'+trend+cronSummary+locations+shortcuts+'</div>');
  chart($('#trend'),trendDays(s),'Tin công khai');
  $$('[data-duration]').forEach(btn=>btn.onclick=()=>{
    chartDays=Number(btn.dataset.duration);
    $$('[data-duration]').forEach(b=>b.setAttribute('aria-pressed',String(btn===b)));
    chart($('#trend'),trendDays(s),'Tin công khai');
  });
}
async function refresh(quiet=false) {
  const epoch=++state.epoch;
  const route=state.route;
  stopPolling();
  $('#warning').hidden=true;
  if(!quiet) {
    title(sections.find(x=>x[0]===route)[1]);
    $('#content').setAttribute('aria-busy','true');
    $('#content').innerHTML='<div class="skeleton" role="status" aria-label="Đang tải dữ liệu"></div>';
  }
  $('#refresh').disabled=true;
  try {
    const s=await request('summary');
    if(!current(epoch))return;
    state.summary=s;
    header();
    if(route==='overview')overview();
    else if(route==='imports')await importsPage(epoch,refresh);
    else if(!state.user)loginGate();
    else await manage(route,epoch,refresh,chart);
    if(!current(epoch))return;
    const form=$('#filters');
    if(form){
      const apply=()=>{
        state.filters={...state.filters,...Object.fromEntries(new FormData(form))};state.page=0;refresh();
      };
      form.onsubmit=e=>{e.preventDefault();apply()};
      $$('select',form).forEach(b=>b.onchange=apply);
      const input=$('input[type=search]',form);
      if(input)input.addEventListener('search',()=>{if(!input.value)apply()});
    }
  } catch(err){
    if(!current(epoch))return;
    if(!quiet)show(blank('Không tải được dữ liệu',err.message,'alert')+'<button class="secondary" data-act="retry">Thử lại</button>');
    else {$('#warning').textContent=err.message;$('#warning').hidden=false}
  } finally {if(current(epoch))$('#refresh').disabled=false}
}
function closeDialog(){
  dismiss();
  if(state.route==='imports')refresh(true);
}
document.addEventListener('click',async e=>{
  const el=e.target.closest('button,a');
  if(!el||el.disabled)return;
  if(el.matches('a[href^="#"]')&&!el.classList.contains('skip')){
    if(e.ctrlKey||e.metaKey)return;
    e.preventDefault();return navigate(el.hash.slice(1));
  }
  const {act,go,status,owner,ownerName}=el.dataset;
  if(go==='inventory'&&owner)return navigate(go,{ownerId:owner,ownerName});
  if(go)return navigate(go,status?{status}:{});
  if(!act)return;
  try{
    switch(act){
      case 'login':return login();
      case 'logout':return await signout();
      case 'dismiss':return closeDialog();
      case 'retry':return refresh();
      case 'prev':state.page--;return refresh();
      case 'next':state.page++;return refresh();
      case 'reset':return navigate(state.route,state.route==='catalog'?{kind:state.filters.kind||'roomTypes'}:{});
    }
    if(state.route==='imports')await importAction(act,el);
    else if(state.user)await manageAction(act,el);
  }catch(err){modalError(err)}
});
$('#dialog').oncancel=e=>{e.preventDefault();closeDialog()};
$('#menuBtn').innerHTML=icon('menu');
$('#dismissNav').innerHTML=icon('close');
$('#menuBtn').onclick=()=>navVisible(true);
$('#dismissNav').onclick=$('#veil').onclick=()=>navVisible(false);
$('#refresh').innerHTML=icon('refresh');
$('#refresh').onclick=()=>refresh();
window.addEventListener('resize',()=>navVisible(false));
document.addEventListener('keydown',e=>{
  if(e.key==='Escape'&&document.body.classList.contains('drawer'))navVisible(false);
});
window.addEventListener('hashchange',readRoute);
window.addEventListener('expired',()=>{
  state.user=null; dismiss();header();navigate('overview');toast('Phiên đăng nhập đã hết hạn.',true);
});
async function boot(){
  navVisible(false);header();
  try{ state.user=(await request('auth/me')).user }catch{state.user=null}
  readRoute();
}
setInterval(()=>{
  if(!document.hidden&&!$('#dialog').open&&!$('#refresh').disabled&&['imports','overview'].includes(state.route))refresh(true);
},30000);
boot();
