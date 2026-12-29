import {filterBar, api, esc, icon, icons, date, money, productName, toast, exportCsv} from './shared.js';

const statuses={new:'Жаңа', processing:'Өңделуде', done:'Аяқталды', cancelled:'Бас тартылды'};

export function mountRecords(root,page,ui){
  const people=page==='users';
  const fields=people ? ['Құрылғы коды','Алғаш кірді','Соңғы әрекет','Ашылу','Тіл','Нұсқа']
    : ['Уақыты','Тауар','Саны','Сомасы','Күйі'];
  const rows=people?ui.stats.users:ui.stats.inquiries;
  const filters=people?{kk:'Қазақша',ru:'Орысша'}:statuses;
  const name=r=>productName(ui.config.products,r.itemId);
  const cells=r=>people
    ? [r.id,date(r.firstSeen,true),date(r.lastSeen,true),r.opens,r.lang==='kk'?'Қазақша':'Орысша',r.version]
    : [date(r.at,true),name(r),r.quantity,money(r.amount),statuses[r.status]];
  root.innerHTML=`<div class="card records">
    <div class="table-tools">
      <h2>${people?'Бірегей орнатулар':'WhatsApp өтінімдері'} <span class="pill" id="count"></span></h2>
      <label class="record-search">${icon("search",17)}<input type="search" placeholder="${people?'Код немесе нұсқа':'Тауар атауы'}" aria-label="Іздеу"></label>
      <select aria-label="Сүзгі"><option value="">${people?'Барлық тіл':'Барлық күй'}</option>
      ${Object.entries(filters).map(([k,v])=>`<option value="${k}">${v}</option>`).join('')}</select>
    </div>
    <div class="table-scroll"><table><thead><tr>${fields.map(f=>`<th>${f}</th>`).join('')}</tr></thead><tbody></tbody></table></div>
    <div class="pagination"></div>
  </div>`;
  const input=root.querySelector('input'),filter=root.querySelector('select');
  const body=root.querySelector('tbody'),pager=root.querySelector('.pagination');
  const syncFilters=filterBar(filter,root.querySelector('.records'));
  let offset=0, filtered=[];
  const limit=25;
  function draw(){
    syncFilters(rows,people?'lang':'status');
    const q=input.value.toLowerCase().trim();
    filtered=rows.filter(r=>(!filter.value || (people?r.lang:r.status)===filter.value)
      && (!q || (people?r.id+' '+r.version:name(r)).toLowerCase().includes(q)));
    if(offset>=filtered.length)offset=0;
    root.querySelector('#count').textContent=filtered.length;
    body.innerHTML=filtered.slice(offset,offset+limit).map((r,i)=>{
      const values=cells(r).map(v=>`<td>${esc(v)}</td>`);
      if(people) values[0]=`<td><span class="id">${icon('smartphone',17)} ${esc(r.id)}</span></td>`;
      else values[4]=`<td><select class="status ${esc(r.status)}" aria-label="${esc(name(r))} күйі" data-index="${offset+i}">
        ${Object.entries(statuses).map(([k,v])=>`<option value="${k}" ${r.status===k?'selected':''}>${v}</option>`).join('')}
      </select></td>`;
      return '<tr>'+values.join('')+'</tr>';
    }).join('') || `<tr><td class="empty" colspan="${fields.length}"><span class="empty-icon">${icon(rows.length?"search-x":people?"users":"inbox",26)}</span>${rows.length?'Сүзгіге сәйкес нәтиже жоқ.':people?'Қолданба алғаш рет қосылғанда деректер осында шығады.':'Әзірге өтінім жоқ.'}</td></tr>`;
    pager.innerHTML=filtered.length<=limit?'':`<button class="btn" ${offset===0?'disabled':''}>Алдыңғы</button>
      ${offset+1}–${Math.min(offset+limit,filtered.length)} / ${filtered.length}
      <button class="btn" ${offset+limit>=filtered.length?'disabled':''}>Келесі</button>`;
    pager.querySelectorAll('button').forEach((btn,i)=>btn.onclick=()=>{offset+=i?limit:-limit;draw();});
    icons();
  }
  body.onchange=async e=>{
    const select=e.target;
    const r=filtered[+select.dataset.index];
    const status=select.value;
    select.disabled=true;
    try{
      await api('/api/inquiries/'+encodeURIComponent(r.id),{method:'PATCH',body:{status}});
      r.status=status;
      const badge=document.querySelector('#inbox');
      if(badge)badge.textContent=rows.filter(r=>r.status==='new').length||'';
      toast('Өтінім күйі сақталды');
    }catch(error){toast(error.message,'error');}
    draw();
  };
  input.oninput=filter.onchange=()=>{offset=0;draw();};
  ui.download.onclick=()=>exportCsv(page,[fields,...filtered.map(cells)]);
  draw();
}

export function mountSettings(root,ui){
  const labels = [
    ['whatsapp','WhatsApp нөмірі','tel'], ['addressKk','Мекенжай · қазақша'], ['address','Мекенжай · орысша'],
    ['hoursKk','Жұмыс уақыты · қазақша'], ['hours','Жұмыс уақыты · орысша'],
    ['flatPrice','Тегіс лента, ₸','number'], ['scarfPrice','Шарф-лента, ₸','number']
  ];
  const field=([key,label,type='text'])=>`<label class="field">${label}
      <input name="${key}" required type="${type}" value="${esc(ui.config.settings[key])}"
      ${type==='number'?'min="1" max="100000000" step="1"':type==='tel'?'pattern="7[0-9]{10}" title="77020041465" maxlength="11"':'maxlength="'+(key.startsWith('hours')?250:500)+'"'}></label>`;
  root.innerHTML=`<div class="settings-grid">
    <form class="card" id="store-form"><h2>${icon("contact")} Байланыс деректері</h2>
      ${field(labels[0])}<small class="muted">7-ден басталатын 11 санды бос орынсыз енгізіңіз.</small>
      <div class="pairs">${labels.slice(1,5).map(field).join('')}</div>
      <h2>${icon("tags")} Конструктордағы бір дана бағасы</h2>
      <div class="pairs">${labels.slice(5).map(field).join('')}</div>
      <button class="btn primary" type="submit">${icon('save')} Өзгерістерді сақтау</button></form>
    <form class="card" id="password-form"><h2>${icon("lock-keyhole")} Құпиясөзді өзгерту</h2>
      <label class="field">Қазіргі құпиясөз<input type="password" required autocomplete="current-password" maxlength="128" name="currentPassword"></label>
      <label class="field">Жаңа құпиясөз<input type="password" minlength="10" maxlength="128" required name="newPassword" autocomplete="new-password"></label>
      <small class="muted">Кемінде 10 таңба қолданыңыз.</small>
      <label class="field">Жаңа құпиясөзді қайталаңыз<input type="password" required autocomplete="new-password" name="confirm" maxlength="128"></label>
      <button class="btn" type="submit">${icon('lock-keyhole')} Құпиясөзді сақтау</button>
    </form>
  </div>`;
  let config=ui.config;
  root.querySelector('#store-form').onsubmit=async e=>{
    e.preventDefault();
    const form=e.currentTarget;
    const btn=form.querySelector('button');
    const settings=Object.fromEntries(new FormData(form));
    for(const [key,,type] of labels) settings[key]=type==='number'?Number(settings[key]):settings[key].trim();
    btn.disabled=true;
    try{
      config=await ui.save({...config,settings});
      toast('Баптаулар сақталды. Қолданба байланыс орнағанда жаңарады.');
    }catch{/* The shared save handler displays the reason. */}
    finally{btn.disabled=false;}
  };
  root.querySelector('#password-form').onsubmit=async e=>{
    e.preventDefault();
    const form=e.currentTarget;
    const {currentPassword,newPassword,confirm}=Object.fromEntries(new FormData(form));
    if (confirm!==newPassword) return toast('Құпиясөздер сәйкес келмейді.','error');
    const btn=form.querySelector('button');
    btn.disabled=true;
    try{
      await api('/api/password',{method:'POST',body:{currentPassword,newPassword}});
      toast('Құпиясөз өзгертілді'); form.reset();
    }catch(error){toast(error.message,'error');}
    finally{btn.disabled=false;}
  };
}
