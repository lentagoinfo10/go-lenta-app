export const categories = ['9–11 сынып','4 сынып','Сәтен шарфтар','Мата шарфтар','Өзге аксессуарлар','Қоңыраулар','Банттар','Погондар'];
export const pages = {
  overview: ['Шолу', 'layout-dashboard', 'Негізгі'],
  analytics: ['Аналитика', 'chart-no-axes-combined', 'Негізгі'],
  users: ['Қолданушылар', 'users', 'Негізгі'],
  inquiries: ['Өтінімдер', 'message-circle-more', 'Негізгі'],
  catalog: ['Ленталар', 'layers', 'Каталог'],
  accessories: ['Аксессуарлар', 'shopping-bag', 'Каталог'],
  promos: ['Акциялар', 'megaphone', 'Каталог'],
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
