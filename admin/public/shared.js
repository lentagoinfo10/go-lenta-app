export const categories = ['9–11 сынып','4 сынып','Сәтен шарфтар','Мата шарфтар','Өзге аксессуарлар','Қоңыраулар','Банттар','Погондар'];
export const pages = {
  overview: ['Шолу', 'layout-dashboard', 'Негізгі'],
  app: ['Қолданба', 'smartphone', 'Негізгі'],
  analytics: ['Аналитика', 'chart-no-axes-combined', 'Негізгі'],
  users: ['Қолданушылар', 'users', 'Негізгі'],
  insights: ['Белсенділік', 'activity', 'Негізгі'],
  orders: ['Тапсырыстар', 'clipboard-list', 'Сатылым'],
  inquiries: ['WhatsApp өтінімдері', 'message-circle-more', 'Сатылым'],
  finance: ['Қаржы', 'wallet', 'Сатылым'],
  catalog: ['Ленталар', 'layers', 'Каталог'],
  accessories: ['Аксессуарлар', 'shopping-bag', 'Каталог'],
  categories: ['Санаттар', 'layout-grid', 'Каталог'],
  items: ['Қойма және опциялар', 'boxes', 'Каталог'],
  products: ['Бағалар мен реті', 'list-ordered', 'Каталог'],
  rules: ['Жеңілдіктер', 'tags', 'Ілгерілету'],
  promos: ['Акциялар', 'megaphone', 'Ілгерілету'],
  links: ['Баннер сілтемелері', 'link', 'Ілгерілету'],
  notices: ['Хабарламалар', 'bell', 'Ілгерілету'],
  design: ['Конструктор', 'pen-tool', 'Мазмұн'],
  texts: ['Мәтіндер', 'languages', 'Мазмұн'],
  faq: ['Сұрақтар мен жауаптар', 'circle-help', 'Мазмұн'],
  media: ['Медиа', 'images', 'Мазмұн'],
  history: ['Өзгерістер тарихы', 'history', 'Жүйе'],
  workers: ['Қызметкерлер', 'users-round', 'Жүйе'],
  settings: ['Баптаулар', 'settings-2', 'Жүйе']
};
export const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export const icon = (name, size=18) => `<i data-lucide="${esc(name)}" width="${size}" height="${size}" aria-hidden="true"></i>`;
export const icons = () => window.lucide?.createIcons({attrs:{'stroke-width':'1.85'}});
export const money = n => Number(n).toLocaleString('ru-RU') + ' ₸';
export const number = n => Number(n).toLocaleString('ru-RU');
export const image = path => path ? '/' + path.replace(/^\/+/, '') : '';
const months = ['қаң','ақп','нау','сәу','мам','мау','шіл','там','қыр','қаз','қар','жел'];
const localDate = new Intl.DateTimeFormat('en-GB', {
  day:'2-digit', month:'numeric', hour:'2-digit', minute:'2-digit', hourCycle:'h23', timeZone:'Asia/Almaty'
});
export function date(iso, time=false) {
  const parts = Object.fromEntries(localDate.formatToParts(new Date(iso)).map(p=>[p.type,p.value]));
  return parts.day+' '+months[Number(parts.month)-1]+(time?' '+parts.hour+':'+parts.minute:'');
}
export const productName = (products, id) => products.find(p => p.id === id)?.titleKk ||
  ({'design-flat':'Тегіс лента · Жеке дизайн','design-scarf':'Шарф-лента · Жеке дизайн'}[id] ?? (id || 'Жеке дизайн'));
export const pageFor = p => p.category < 4 ? 'catalog' : 'accessories';
export const editLink = p => '#' + pageFor(p) + '?edit=' + encodeURIComponent(p.id);
export const brand = '<div class="brand"><img src="/logo.svg" alt="" width="44" height="44"><div><strong>GO LENTA</strong><small>Басқару орталығы</small></div></div>';

export async function api(path, options = {}) {
  const request = {method:'GET', signal:AbortSignal.timeout(15000), ...options};
  if (request.body && !(request.body instanceof Blob)) {
    request.headers = {'Content-Type':'application/json', ...request.headers};
    request.body = JSON.stringify(request.body);
  }
  let response;
  try { response = await fetch(path, request); }
  catch { throw new Error('Серверге қосылу мүмкін болмады. Қайта көріңіз.'); }
  const data = await response.json().catch(() => ({}));
  if (response.status === 401 && path !== '/api/login') {
    window.dispatchEvent(new Event('signed-out'));
  }
  if (!response.ok) {
    throw new Error(response.status === 409
      ? 'Басқа өзгеріс сақталып қойды. Бетті жаңартып, қайта көріңіз.'
      : data.error || 'Сұрауды орындау мүмкін болмады.');
  }
  return data;
}

let timer;
export function toast(message, type='success') {
  const node = document.querySelector('#alerts');
  node.className = type;
  node.textContent = message;
  clearTimeout(timer);
  timer = setTimeout(() => { node.textContent = ''; }, 4500);
}

export function exportCsv(name, rows) {
  const quote = value => {
    const text = String(value ?? '');
    const safe = /^[\s]*[=+@-]/.test(text) ? "'" + text : text;
    return '"' + safe.replaceAll('"','""') + '"';
  };
  const csv = '\uFEFF' + rows.map(row => row.map(quote).join(';')).join('\r\n');
  const url = URL.createObjectURL(new Blob([csv], {type:'text/csv;charset=utf-8'}));
  const a = Object.assign(document.createElement('a'), {href:url, download:name+'.csv'});
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

// Keep the native select as the source of truth when an editor resets its filters.
export function filterBar(select, container) {
  const bar = document.createElement('div');
  bar.className = 'filter-bar';
  bar.setAttribute('role','group');
  bar.setAttribute('aria-label',select.getAttribute('aria-label'));
  for (const option of select.options) {
    const button = document.createElement('button');
    button.type = 'button';
    const symbols={'':'layers',true:'eye',false:'eye-off',new:'inbox',processing:'clock-3',done:'check-check',cancelled:'circle-x',ru:'languages',kk:'languages'};
    button.innerHTML = `<span>${icon(symbols[option.value],16)}${esc(option.text)}</span><strong></strong>`;
    button.dataset.filter = option.value;
    button.onclick = () => {
      select.value = option.value;
      select.dispatchEvent(new Event('change'));
    };
    bar.append(button);
  }
  select.hidden = true;
  container.prepend(bar);
  return (rows, field) => {
    for (const button of bar.children) {
      const value=button.dataset.filter;
      const count=value ? rows.filter(r=>String(r[field])===value).length : rows.length;
      button.querySelector("strong").textContent=number(count);
      button.style.setProperty("--share", (rows.length?100*count/rows.length:0)+"%");
      button.setAttribute('aria-pressed',String(button.dataset.filter === select.value));
    }
  };
}
