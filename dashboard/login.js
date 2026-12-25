import { $, request, state } from './ui.js';

const form=$('#loginForm');
const password=$('#password');
const error=$('#loginError');
const submit=$('button[type="submit"]',form);
const hint=$('#loginHint');

function showLogin(message=''){
  hint.textContent='Dùng tài khoản quản trị viên của Trọ Tốt.';
  form.hidden=false;
  error.hidden=!message;
  error.textContent=message;
  if(message)password.focus();
}

$('#reveal').onclick=e=>{
  const reveal=password.type==='password';
  password.type=reveal?'text':'password';
  e.currentTarget.textContent=reveal?'Ẩn':'Hiện';
  e.currentTarget.setAttribute('aria-label',reveal?'Ẩn mật khẩu':'Hiện mật khẩu');
  e.currentTarget.setAttribute('aria-pressed',String(reveal));
};

async function enter(){
  const {user,html}=await request('console');
  if(user?.role!=='admin'||!html)throw Error('Cần tài khoản quản trị viên.');
  const dashboard=await import('./dashboard.js');
  form.reset();
  state.user=user;
  document.body.className='';
  document.body.innerHTML=html;
  dashboard.start();
}

form.onsubmit=async e=>{
  e.preventDefault();
  if(submit.disabled)return;
  submit.disabled=true;
  submit.textContent='Đang đăng nhập…';
  error.hidden=true;
  try {
    await request('auth/login',{phone:$('#phone').value.trim(),password:password.value});
    password.value='';
    await enter();
  } catch(err){
    password.value='';
    showLogin(err.message);
  } finally {
    submit.disabled=false;
    submit.textContent='Đăng nhập';
  }
};

async function boot(){
  try{
    const {user}=await request('auth/me');
    if(user?.role==='admin')return await enter();
    showLogin();
  }catch(err){
    showLogin(err.status===401?'Phiên đăng nhập đã hết hạn. Hãy đăng nhập lại.':err.message);
  }
}

boot();
