import { $, $$, state, esc, request, uid, select, modal, dismiss, modalError, buttons, bindForm, trackBlob, toast } from './ui.js';

const costs = {deposit:'Tiền cọc',electricity:'Điện / kWh',water:'Nước / người',internet:'Internet',parking:'Gửi xe',service:'Dịch vụ'};
const values = entries => Object.fromEntries(entries.filter(x=>x.active).map(x=>[x.value,x.label]));
const input=(name,caption,attrs='',value='')=>'<label>'+caption+'<input name="'+name+'" value="'+esc(value)+'" '+attrs+'></label>';
const pair=(a,b)=>'<div class="pair">'+a+b+'</div>';
const num='type="number" min="1" step="1" required';

// Re-encode local photos at upload size and omit embedded metadata.
async function compress(file){
  if(!['image/jpeg','image/png','image/webp'].includes(file.type)||file.size>12*1024*1024)throw Error('Chọn ảnh JPEG, PNG hoặc WebP tối đa 12 MB mỗi tệp.');
  let image;
  try { image=await createImageBitmap(file) } catch { throw Error('Không đọc được ảnh. Hãy chọn tệp khác.') }
  try {
    const canvas=document.createElement('canvas');
    const ratio=Math.min(1,1280/Math.max(image.width,image.height));
    canvas.width=Math.max(1,Math.round(image.width*ratio));
    canvas.height=Math.max(1,Math.round(image.height*ratio));
    const ctx=canvas.getContext('2d',{alpha:false});
    ctx.fillStyle='white';ctx.fillRect(0,0,canvas.width,canvas.height);
    ctx.drawImage(image,0,0,canvas.width,canvas.height);
    return canvas.toDataURL('image/jpeg',0.82).split(',')[1];
  } finally { image.close() }
}

export async function newListing(reload) {
  const id=modal('Tạo tin đăng','<p>Đang tải danh mục…</p>',true);
  const {groups}=await request('admin/catalog');
  if(state.modalId!==id)return;
  const types=values(groups.roomTypes);
  const amenities=Object.entries(values(groups.amenities)).map(([key,name])=>
    '<label class="check"><input type="checkbox" name="amenity" value="'+esc(key)+'">'+esc(name)+'</label>').join('');
  const html='<form id="listing-form"><p class="muted">Tin sẽ được gửi duyệt dưới tên '+esc(state.user.name)+'.</p>'+
    input('title','Tiêu đề','required minlength="10" maxlength="180" autofocus placeholder="Ít nhất 10 ký tự"')+
    pair('<label>Loại phòng'+select('roomType','Loại phòng',types,'Phòng trọ')+'</label>',
      '<label>Nhu cầu'+select('shared','Nhu cầu',{false:'Cho thuê',true:'Ở ghép'},false)+'</label>')+
    pair(input('price','Giá / tháng (đ)',num),input('area','Diện tích (m²)','type="number" min="0.1" step="any" required'))+
    input('address','Địa chỉ','required maxlength="500" autocomplete="street-address"')+
    pair(input('latitude','Vĩ độ','type="number" step="any" min="-90" max="90" required placeholder="Ví dụ 11.9404"'),
         input('longitude','Kinh độ','type="number" step="any" min="-180" max="180" required placeholder="Ví dụ 108.4583"'))+
    '<label>Mô tả<textarea name="description" rows="4" required minlength="20" maxlength="5000" placeholder="Ít nhất 20 ký tự"></textarea></label>'+
    '<label>Ảnh phòng (1–5 ảnh)<input type="file" name="images" multiple accept="image/jpeg,image/png,image/webp" required></label>'+
    '<div class="thumbs" id="uploadPreview" hidden></div>'+
    (amenities?'<fieldset><legend>Tiện nghi</legend><div class="pair">'+amenities+'</div></fieldset>':'')+
    '<div id="sharing" hidden>'+pair(input('slots','Số chỗ trống',num),
      input('roommates','Người ở cùng','required maxlength="500"'))+
      input('sharingCosts','Cách chia chi phí','required maxlength="500"')+'</div>'+
    '<details><summary>Chi phí khác và nội quy</summary><div class="pair">'+
      Object.entries(costs).map(([key,name])=>input(key,name+' (đ)','type="number" min="0"')).join('')+'</div>'+
      input('rules','Nội quy','maxlength="500"')+'</details>'+
    input('availableDate','Ngày có thể vào ở','required type="date"')+
    pair(input('contactName','Tên liên hệ','required maxlength="100"',state.user.name),
      input('phone','Điện thoại liên hệ','type="tel" inputmode="tel" required maxlength="10" pattern="0[0-9]{9}" placeholder="10 chữ số"'))+
    '<label class="check"><input type="checkbox" name="publicPhone">Hiện số điện thoại theo cài đặt riêng tư</label>'+
    buttons('Gửi duyệt')+'</form>';
  const modalId=modal('Tạo tin đăng',html,true);
  const form=$('#listing-form');
  const f=form.elements;
  f.shared.onchange=()=>{
    const hidden=f.shared.value!=='true';
    $('#sharing').hidden=hidden;
    for(const item of $$('#sharing input'))item.disabled=hidden;
  };
  f.shared.onchange();
  f.images.onchange=()=>{
    const box=$('#uploadPreview');
    box.replaceChildren();
    $('#formError').hidden=true;
    const files=Array.from(f.images.files);
    box.hidden=!files.length;
    if(files.length>5){
      f.images.value='';box.hidden=true;modalError(Error('Chọn tối đa 5 ảnh.'));return;
    }
    for(const file of files){
      const img=document.createElement('img');
      img.src=trackBlob(file);img.alt='Ảnh đã chọn';box.append(img);
    }
  };
  const clientId=uid();
  bindForm(async data=>{
    const photos=[];
    for(const file of Array.from(f.images.files))photos.push(await compress(file));
    if(state.modalId!==modalId)return;
    if(photos.some(x=>!x)||photos.join('').length>4*1024*1024)throw Error('Ảnh quá lớn. Hãy chọn ít ảnh hơn hoặc giảm dung lượng.');
    const fields={};
    for(const key of ['title','area','price','roomType','address','description','availableDate','contactName','phone',
      'slots','roommates','sharingCosts','rules',...Object.keys(costs)]){
      if(data[key])fields[key]=data[key].trim();
    }
    const listing={id:clientId,fields,shared:data.shared==='true',publicPhone:!!data.publicPhone,
      latitude:Number(data.latitude),longitude:Number(data.longitude),photos,amenities:new FormData(form).getAll('amenity')};
    const result=await request('admin/inventory',{listing});
    if(state.modalId!==modalId)return;
    dismiss();
    state.page=0;state.filters={q:result.id};
    await reload();
    toast(result.created?'Đã tạo tin và gửi duyệt.':'Tin đã tồn tại. Đã mở kết quả trùng.');
  });
}
