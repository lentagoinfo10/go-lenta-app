import {api, brand, categories, editLink, esc, icon, icons, image, money, pages, toast} from './shared.js';
import {mountContent} from './content.js';
import {mountDashboard} from './dashboard.js';
import {mountRecords, mountSettings} from './records.js';
import {createManager} from './management.js';
import {roles} from './schema.js';

const app = document.querySelector('#app');
const search = document.querySelector('#search');
const manager = createManager();
const inventory = ['catalog','accessories','promos'];
const core = ['overview','analytics','users','inquiries','settings',...inventory];
const staffRoutes = {
  manager:['orders','finance'],
  finance:['finance','orders'],
  designer:['orders'],
  production:['orders'],
  content:[...inventory,'categories','items','products','design','texts','faq','rules','notices','links','app','media','history']
};
let config, stats, loadId = 0, current = '', days = 7;
let authenticated = false, profile, allowed = [];
document.documentElement.dataset.theme = localStorage.getItem('go-theme') === 'dark' ? 'dark' : 'light';
const canLeave = () => !manager.isDirty() || confirm('Сақталмаған өзгерістер жоғалады. Жалғастыру керек пе?');
window.addEventListener('beforeunload', event => {
  if (!manager.isDirty()) return;
  event.preventDefault();
  event.returnValue = true;
});

function login(message='') {
  loadId++;
  authenticated = false;
  profile = config = stats = null;
  allowed = [];
  manager.reset();
  search.close();
  search.replaceChildren();
  document.title = 'Кіру · GO LENTA';
  app.innerHTML = `<main class="login"><div class="login-box">
    <div class="login-main">${brand}
      <form id="login">
        <h1>Әкімші панелі</h1>
        <p class="muted">Дүкенді басқару үшін құпиясөзді енгізіңіз.</p>
        <label class="field">Қызметкер логині<input type="text" name="worker" maxlength="50" autocomplete="username" placeholder="Әкімші үшін бос қалдырыңыз"></label>
        <label class="field">Құпиясөз
          <span class="pass"><input type="password" name="password" required autocomplete="current-password" maxlength="128">
          <button type="button" class="icon-btn" aria-label="Құпиясөзді көрсету">${icon('eye')}</button></span>
        </label>
        <div role="alert" class="error">${esc(message)}</div>
        <button class="btn primary" type="submit">Кіру ${icon('arrow-right')}</button>
      </form>
    </div>
    <div class="login-photo" aria-hidden="true"></div>
  </div></main>`;
  icons();
  const form = document.querySelector('#login');
  const input = form.elements.password;
  form.querySelector('button[type=button]').onclick = e => {
    input.type = input.type === 'password' ? 'text' : 'password';
    e.currentTarget.setAttribute('aria-label',input.type==='text' ? 'Құпиясөзді жасыру' : 'Құпиясөзді көрсету');
    e.currentTarget.innerHTML = icon(input.type === 'text' ? 'eye-off' : 'eye'); icons();
  };
  form.onsubmit = async e => {
    e.preventDefault();
    const btn = form.querySelector('[type=submit]');
    btn.disabled = true;
    try {
      await api('/api/login',{method:'POST',body:{password:input.value,name:form.elements.worker.value.trim()}});
      await enter();
    } catch (error) {
      form.querySelector('[role=alert]').textContent = error.message;
      input.focus();
    } finally {btn.disabled=false;}
  };
}

async function enter() {
  const data = await api('/api/studio');
  profile = data.user;
  const admin = profile.role==='admin';
  allowed = admin ? Object.keys(pages) : staffRoutes[profile.role] || [];
  if(!allowed.length) throw new Error('Бұл аккаунтқа қолжетімді бөлім жоқ.');
  const role = admin ? 'Әкімші' : roles[profile.role];
  authenticated = true;
  const sections = [...new Set(allowed.map(id=>pages[id][2]))];
  app.innerHTML = `<div class="shell">
    <button id="scrim" aria-label="Мәзірді жабу" tabindex="-1"></button>
    <aside id="sidebar">
      <div class="brand-row"><a class="brand-link" href="#${allowed[0]}">${brand}</a>
        <button id="close-menu" class="icon-btn" aria-label="Мәзірді жабу">${icon('x')}</button>
      </div>
      <nav aria-label="Негізгі бөлімдер">
      ${sections.map(group => `<section><h2>${group}</h2>
       ${Object.entries(pages).filter(([id,p])=>allowed.includes(id) && p[2]===group).map(([id,p])=>
        `<a href="#${id}" data-route="${id}" title="${p[0]}">${icon(p[1],19)} ${p[0]}${id==='inquiries'?'<span id="inbox"></span>':''}</a>`).join('')}
       </section>`).join('')}
      </nav>
      <div class="account"><span class="initials">${admin?'GL':esc(profile.name.slice(0,2).toUpperCase())}</span><div><b>${admin?role:esc(profile.name)}</b><small>${admin?'GO LENTA':esc(role)}</small></div>
      <button class="icon-btn" id="logout" title="Шығу" aria-label="Шығу">${icon('log-out')}</button></div>
    </aside>
    <div class="workspace">
      <header class="topbar">
        <button class="icon-btn" id="menu" aria-label="Мәзір" aria-controls="sidebar" aria-expanded="false">${icon('menu',22)}</button>
        <div class="crumb"></div>
        <button class="search-btn" aria-label="Іздеу" aria-keyshortcuts="Control+k Meta+k">${icon('search')} <span>Іздеу</span><kbd>Ctrl K</kbd></button>
        <span class="online" role="status"><i></i> <span>Қосылды</span></span>
        <button class="icon-btn" id="theme"></button>
      </header>
      <main id="main" tabindex="-1"></main>
    </div>
  </div>`;
  const menu = document.querySelector('#menu');
  const drawer = document.querySelector('#sidebar');
  const workspace = document.querySelector('.workspace');
  const toggleMenu = open => {
    document.querySelector('.shell')?.classList.toggle('drawer-open',open);
    workspace.inert = open;
    menu.setAttribute('aria-expanded',String(open));
    if(open) (drawer.querySelector('[aria-current]') || drawer.querySelector('a')).focus();
    else menu.focus({preventScroll:true});
  };
  menu.onclick = () => toggleMenu(menu.getAttribute('aria-expanded') !== 'true');
  document.querySelector('#scrim').onclick = () => toggleMenu(false);
  document.querySelector('#close-menu').onclick = () => toggleMenu(false);
  drawer.onclick = e => {
    if (e.target.closest('a') && workspace.inert) toggleMenu(false);
  };
  document.querySelector('#logout').onclick = async () => {
    if(!canLeave()) return;
    try { await api('/api/logout',{method:'POST',body:{}}); login(); }
    catch(error){toast(error.message,'error');}
  };
  const theme = document.querySelector('#theme');
  const setTheme = value => {
    document.documentElement.dataset.theme = value;
    localStorage.setItem('go-theme',value);
    theme.innerHTML = icon(value === 'dark' ? 'sun' : 'moon',20);
    theme.title = value === 'dark' ? 'Жарық режим' : 'Қараңғы режим';
    theme.setAttribute('aria-label',theme.title);
    icons();
  };
  theme.onclick = () => setTheme(document.documentElement.dataset.theme === 'dark'?'light':'dark');
  setTheme(document.documentElement.dataset.theme);
  document.querySelector('.search-btn').onclick = openSearch;
  await render({data});
}

function openSearch() {
  if (!authenticated || document.querySelector('dialog[open],.drawer-open')) return;
  search.innerHTML = `<div class="search-line">${icon('search',21)}
    <input type="search" placeholder="Бөлім немесе тауар іздеу" aria-label="Бөлім немесе тауар іздеу" autofocus>
    <button class="icon-btn" aria-label="Жабу">${icon('x')}</button></div><div class="hits"></div>`;
  const input = search.querySelector('input');
  const hits = search.querySelector('.hits');
  const list = allowed.map(key=>['#'+key,...pages[key]]);
  for (const product of config?.products || []) {
    list.push([editLink(product),product.titleKk,'package',categories[product.category],product.title]);
  }
  for(const promo of config?.promos || []){
    list.push(['#promos?edit='+encodeURIComponent(promo.id),promo.titleKk,'megaphone','Акциялар',promo.title]);
  }
  const update = () => {
    const q=input.value.toLowerCase().trim();
    hits.innerHTML = list.filter(([,t,,g,r]) => [t,g,r].join(' ').toLowerCase().includes(q)).slice(0,q?30:allowed.length)
      .map(([href,label,ic,group]) => `<a href="${esc(href)}">${icon(ic)} ${esc(label)} <small>${esc(group)}</small></a>`).join('')
      || '<p class="empty">Ештеңе табылмады</p>';
    icons();
  };
  input.oninput=update;
  search.onkeydown = e => {
    const links = [...hits.querySelectorAll('a')];
    if (e.key==='Enter' && e.target===input) links[0]?.click();
    if (e.key==='ArrowDown' || e.key==='ArrowUp') {
      e.preventDefault();
      const index=links.indexOf(document.activeElement)+(e.key==='ArrowDown'?1:-1);
      (index<0?input:links[index]||links[0])?.focus();
    }
  };
  search.onclick = e => { if(e.target===search || e.target.closest('a,button')) search.close(); };
  update(); search.showModal(); input.focus();
}

async function save(next) {
  try {
    config = await api('/api/config',{method:'PUT',body:next});
    return config;
  } catch(error) {toast(error.message,'error');throw error;}
}

function connection(online) {
  const node=document.querySelector('.online');
  node.classList.toggle('offline',!online);
  node.querySelector('span').textContent=online?'Қосылды':'Байланыс үзілді';
  node.title=online?(current==='overview'?'Статистика әр 20 секунд сайын жаңарады':'Серверге қосылды'):'Серверге қосылу мүмкін болмады';
}

function setStats(next) {
  stats=next;
  document.querySelector('#inbox').textContent=stats.inquiries.filter(i=>i.status==='new').length||'';
}

const selectedSeries=()=>document.querySelector('.trend-select')?.value || document.querySelector('[data-series][aria-pressed="true"]')?.dataset.series;
// Update the overview only. Never replace a form while the administrator is editing it.
async function updateOverview() {
  const id=loadId;
  const root=document.querySelector('#main:not([aria-busy]) #page');
  const active=()=>authenticated && id===loadId && current==='overview' && !document.hidden && !search.open;
  if(!root || !active()) return;
  try {
    const next=await api('/api/stats?days='+days);
    if(!active()) return;
    connection(true);
    if(JSON.stringify(next)===JSON.stringify(stats)) return;
    const focus=[...root.querySelectorAll('a,button,.plot-col')].indexOf(document.activeElement);
    setStats(next);
    mountDashboard(root,current,{stats,config,days,series:selectedSeries()});
    if(focus>=0) root.querySelectorAll('a,button,.plot-col')[focus]?.focus({preventScroll:true});
  } catch {
    if(active()) connection(false);
  }
}
setInterval(updateOverview,20000);

async function render({refresh=false, data}={}) {
  if(!authenticated) return;
  const id=++loadId;
  const [route,query='']=location.hash.slice(1).split('?');
  const params = new URLSearchParams(query);
  const page=allowed.includes(route)?route:allowed[0];
  if(route && page!==route) {
    history.replaceState(null,'','#'+page);
    params.delete('edit');
    params.delete('create');
  }
  const managed = profile.role!=='admin' || !core.includes(page);
  const [title,,group]=pages[page];
  const main=document.querySelector('#main');
  const dashboard=['overview','analytics'].includes(page);
  const series=refresh?selectedSeries():undefined;
  if(!refresh) {
    window.scrollTo(0,0);
    main.innerHTML='<div class="skeleton" role="status" aria-label="Жүктелуде"></div>';
  }
  current=page;
  document.title=title+' · GO LENTA';
  document.querySelector('.crumb').innerHTML = `${icon('panels-top-left')} ${group} ${icon('chevron-right',15)} <b>${title}</b>`;
  for(const a of document.querySelectorAll('[data-route]')) {
    if(a.dataset.route===page) a.setAttribute('aria-current','page');
    else a.removeAttribute('aria-current');
  }
  main.setAttribute('aria-busy','true');
  try {
    if(managed) {
      data ??= await api('/api/studio');
      if(id!==loadId) return;
      if(data.user.role!==profile.role || data.user.name!==profile.name) {
        login('Аккаунт өзгерді. Қайта кіріңіз.');
        return;
      }
      config=data.config;
    } else {
      const withStats=dashboard || page==='users' || page==='inquiries';
      const [content, metrics]=await Promise.all([
        data?.config || api('/api/config'), withStats ? api('/api/stats?days='+days) : null,
      ]);
      if(id!==loadId) return;
      config=content;
      if(metrics) setStats(metrics);
    }
    if(id!==loadId) return;
    connection(true);
    const subtitles={
      overview:'Қолданба белсенділігі мен дүкен көрсеткіштері',
      analytics:'Күндер бойынша белсенділік · Астана уақыты',
      users:'Әр орнатуға бір кездейсоқ код беріледі. Бір адам бірнеше құрылғы қолдануы мүмкін.',
      inquiries:'WhatsApp-та тапсырыс терезесі ашылғанда тіркеледі. Хабарламаның жіберілгенін менеджер тексереді.',
      catalog:'Түлектерге арналған ленталар мен жиынтықтар',
      accessories:'Банттар, қоңыраулар және басқа аксессуарлар',
      promos:'Басты бет пен тауар бетіндегі баннерлер',
      settings:'Қолданбадағы бағалар, байланыс және әкімші құпиясөзі',
      app:'Бренд, басты бет, мәзір және тапсырыс қабылдау',
      orders:'Тапсырыстың күйін өзгерту үшін карточканы ашыңыз.',
      rules:'Санына, мерзіміне және промокодқа қарай жеңілдік белгілеңіз.',
      products:'Тауарларды сүйреп жылжытыңыз немесе бағасын бірге өзгертіңіз.',
      history:'Өзгерістерді қарап, алдыңғы нұсқаны жобаға қайтарыңыз.',
      insights:'Тапсырыс нысаны, баннерлер және құрылғылар бойынша көрсеткіштер'
    };
    main.innerHTML=`<div class="page-head">
      <div><h1>${title}</h1>${subtitles[page]?`<p class="muted">${subtitles[page]}</p>`:''}</div>
      <div class="head-actions">
      ${dashboard?`<div class="switch" aria-label="Мерзім">${[7,14,30].map(n=>`<button aria-pressed="${days===n}" data-days="${n}">${n} күн</button>`).join('')}</div>`:''}
      <button id="refresh" class="btn" aria-label="Жаңарту" title="Жаңарту">${icon('refresh-cw',16)} <span>Жаңарту</span></button>
      ${page==='overview'?`<a class="btn primary" href="#catalog?create=1">${icon('plus',18)} Тауар қосу</a>`:''}
      ${['analytics','users','inquiries'].includes(page)?`<button class="btn primary" id="download">${icon('download',17)} CSV жүктеу</button>`:''}
      </div></div><section id="page"></section>`;
    const root=main.querySelector('#page');
    main.querySelector('#refresh').onclick = async () => {
      if(await render({refresh:true})) toast('Деректер жаңартылды');
    };
    for (const button of main.querySelectorAll('[data-days]')) {
      button.onclick = () => { days=Number(button.dataset.days); render({refresh:true}); };
    }
    const ui={config, stats, days, series, api, save, toast, esc, icon, icons, money, image, categories,
      download:main.querySelector('#download'), query:params.get('q')||'',
      create:params.has('create'), edit:params.get('edit')};
    if(managed) await manager.mount(root,page,data,ui);
    else if(dashboard) mountDashboard(root,page,ui);
    else if(page==='settings') mountSettings(root,ui);
    else if(['users','inquiries'].includes(page)) mountRecords(root,page,ui);
    else mountContent(root,page,ui);
    if(id!==loadId) return;
    if(query && inventory.includes(page)) history.replaceState(null,'','#'+page);
    icons();
    return true;
  } catch(error) {
    if(id!==loadId) return;
    connection(false);
    main.innerHTML=`<div class="card empty"><p>${esc(error.message)}</p><button class="btn">Қайта көру</button></div>`;
    main.querySelector('button').onclick=()=>render();
  } finally {
    if(id===loadId) main.removeAttribute('aria-busy');
  }
}

window.addEventListener('hashchange',()=>render());
window.matchMedia('(max-width:960px)').addEventListener('change',()=>{
  if(document.querySelector('.drawer-open')) document.querySelector('#scrim').click();
});
window.addEventListener('signed-out',()=>login('Сеанс аяқталды. Қайта кіріңіз.'));
document.addEventListener('keydown',e=>{
  if (!authenticated) return;
  if ((e.ctrlKey||e.metaKey) && e.key.toLowerCase()==='k') {e.preventDefault();openSearch();}
  if (e.key==='Escape' && document.querySelector('.drawer-open')) document.querySelector('#scrim').click();
});

async function start(){
  try {
    const session=await api('/api/session');
    if(session.authenticated) await enter();
    else login();
  }
  catch(error) {login(error.message);}
}
start();
