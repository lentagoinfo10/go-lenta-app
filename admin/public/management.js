import { mountContent } from './content.js';
import { api, categories, icon, icons, esc as e, money, date, image, toast, exportCsv } from './shared.js';
import { groups, defaults, roles, stages } from './schema.js';
const request = (url, body, method = 'POST') => api('/api/' + url, { method, body });
const options = (values, v) =>
  values
    .map(
      ([key, text]) =>
        `<option value="${e(key)}" ${String(key) === String(v) ? 'selected' : ''}>${e(text)}</option>`,
    )
    .join('');
const btn = (id, label, ic = 'plus', cls = '') =>
  `<button type="button" class="btn ${cls}" id="${id}">${icon(ic, 16)} ${label}</button>`;
const stats = (items) =>
  `<div class="stats">${items.map(([label, value]) => `<div class="stat">${label}<strong>${e(value)}</strong></div>`).join('')}</div>`;
const inventories = ['catalog', 'accessories', 'promos'];

function newDraft(data) {
  const model = structuredClone(data.draft || data.config);
  if (model) {
    model.studio ??= {};
    model.studio.app = { ...defaults, ...model.studio.app };
    for (const k of Object.keys(groups)) model.studio[k] ??= [];
  }
  return { model, version: data.version, owner: data.user.name, role: data.user.role, dirty: false };
}

// Keep unpublished changes in this session while navigating the shared admin menu.
// Each mounted page owns its own DOM and ignores late requests from previous views.
export function createManager() {
  let session, generation = 0, lang = 'kk';
  function reset() {
    generation++;
    session = undefined;
    lang = 'kk';
  }
  async function mount(root, page, data, ui = {}) {
    const role = data.user.role;
    if (!session?.dirty || session.owner !== data.user.name || session.role !== role) session = newDraft(data);
    const draft = session;
    const work = document.createElement('div');
    work.className = 'management';
    root.replaceChildren(work);
    const id = ++generation;
    const active = () => generation === id && work.isConnected;
    const $ = selector => work.querySelector(selector);
    const admin = role === 'admin';
    const inventory = role === 'content' && inventories.includes(page);
    const edit = Object.hasOwn(groups, page) || page === 'products' || inventory;
    const canView = admin || (role === 'content' && (edit || page === 'media' || page === 'history')) ||
      (role !== 'content' && (page === 'orders' || (page === 'finance' && ['manager', 'finance'].includes(role))));
    if (!canView) throw new Error('Бұл бөлімді ашуға рұқсат жоқ.');
    let { model } = draft;
    let orders, drag;
    const changed = () => {
      draft.dirty = true;
      draft.model = model;
      if ($('#dirty') && !stale()) $('#dirty').textContent = 'Сақталмаған өзгерістер';
      preview();
    };
    function handle(fn) {
      return async ev => {
        if (!active()) return;
        try {
          await fn(ev);
        } catch (err) {
          if (active()) toast(err.message, 'error');
        }
      };
    }
    async function refresh() {
      const fresh = await api('/api/studio');
      if (active()) await mount(root, page, fresh, {});
    }
    function preview() {
      const phone = $('.phone');
      if (!phone || !model) return;
      const a = model.studio.app,
        products = model.products.filter((p) => p.visible && p.category < 4).slice(0, 4);
      const banner = model.promos.find((p) => p.visible && p.placement === 'home');
      const t = (r, k) => (lang === 'kk' ? r[k + 'Kk'] : r[k]);
      phone.style.setProperty('--preview', /^#[a-f0-9]{6}$/i.test(a.accent) ? a.accent : '#714eed');
      phone.innerHTML = `<div class="row phone-brand">${a.logo ? `<img src="${e(image(a.logo))}" alt="">` : ''}<b>${e(a.brand || 'GO LENTA')}</b><button id="lang">${lang === 'kk' ? 'KZ' : 'RU'} ${icon('arrow-left-right', 14)}</button></div>
        ${
          a.maintenance
            ? `<div class="hero">${lang === 'kk' ? 'Техникалық жұмыс' : 'Технические работы'}</div>`
            : `
        ${a.home && banner ? `<div class="hero" ${banner.image ? `style="background-image:linear-gradient(#21134155,#21134188),url('${e(image(banner.image))}')"` : ''}>${e(t(banner, 'title'))}</div>` : ''}
        ${page === 'design' ? `<div class="mini-ribbon" style="background:${e(model.studio.design.findLast((r) => r.kind === 'Түс')?.color || '#7551e4')}">${e(model.studio.design.findLast((r) => r.kind === 'Шаблон')?.value || 'Түлек 2027')}</div>` : ''}
        ${page === 'notices' ? model.studio.notices.map((r) => '<p>' + e(r[lang]) + '</p>').join('') : ''}
        <div class="tiles">${products.map((p) => `<div><img src="${e(image(p.image))}" alt=""><b>${e(t(p, 'title'))}</b>${money(p.price)}</div>`).join('')}</div>
        <div class="hero">${e(a.paused ? (lang === 'kk' ? 'Уақытша жабық' : 'Временно закрыто') : (lang === 'kk' ? a.button : a.buttonRu) || (a.crm ? (lang === 'kk' ? 'Тапсырыс беру' : 'Оформить заказ') : 'WhatsApp'))}</div>`
        }
        <footer>${Array.from(a.nav || '0123')
          .filter((i) => [true, a.designer, a.accessories, a.contacts][i])
          .map((i) => icon(['layout-grid', 'pen-tool', 'shopping-bag', 'phone'][i], 18))
          .join('')}</footer>`;
      $('#lang').onclick = () => {
        lang = lang === 'kk' ? 'ru' : 'kk';
        preview();
      };
      icons();
    }

    function stale() {
      return model.revision !== data.config.revision || draft.version !== data.version;
    }
    function controls() {
      const status = stale() ? 'Нұсқа өзгерді. Соңғы өзгерістерді тексеріңіз.'
        : draft.dirty ? 'Сақталмаған өзгерістер'
        : data.draft ? 'Жоба · ' + data.version : 'Жарияланған · v' + model.revision;
      const actions = stale()
        ? (draft.version === data.version ? btn('rebase', 'Қайта салыстыру', 'refresh-cw') : '')
          + btn('reloadDraft', 'Соңғы нұсқаны ашу', 'rotate-ccw')
        : btn('save', 'Жобаны сақтау', 'save') + (admin ? btn('publish', 'Жариялау', 'upload', 'primary') : '');
      return `<div class="strip actions ${stale() ? 'error' : ''}"><span id="dirty" role="status">${status}</span>${actions}</div>`;
    }
    function bindControls() {
      if ($('#reloadDraft')) $('#reloadDraft').onclick = handle(async () => {
        if (draft.dirty && !confirm('Сақталмаған өзгерістер жойылады. Соңғы нұсқаны ашасыз ба?')) return;
        const fresh = await api('/api/studio');
        if (!active()) return;
        draft.dirty = false;
        await mount(root, page, fresh);
      });
      if ($('#rebase')) $('#rebase').onclick = handle(async () => {
        if (!confirm('Жобадағы тауарлар, бағалар мен қалдықтар соңғы жарияланған нұсқадан алынады. Қолданба баптаулары сақталады. Жалғастыру керек пе?')) return;
        for (const v of model.studio.items) {
          const now = data.config.studio?.items?.find((x) => x.item === v.item);
          if (now) v.stock = now.stock;
        }
        model = { ...structuredClone(data.config), studio: model.studio };
        changed();
        await render();
      });
      for (const action of ['save', 'publish']) {
        const node = $('#' + action);
        if (!node) continue;
        node.onclick = handle(async () => {
          const publish = action === 'publish';
          if (publish && !confirm('Жобаның барлық өзгерісін жариялайсыз ба?' +
            (data.push ? ' Жоспарланған Push хабарламалары да жіберіледі.' : ''))) return;
          work.inert = true;
          try {
            await request('studio', { version: draft.version, data: model, publish }, 'PUT');
            if (!active()) return;
            draft.dirty = false;
            toast(publish ? 'Жарияланды' : 'Жоба сақталды');
            await refresh();
          } catch (err) {
            // Resolve concurrent publications explicitly and preserve all unsaved input.
            if (active() && draft.dirty) {
              const latest = await api('/api/studio').catch(() => null);
              if (latest && active() && (latest.version !== draft.version || model.revision !== latest.config?.revision)) {
                data = latest;
                $('.actions').outerHTML = controls();
                bindControls();
                icons();
              }
            }
            throw err;
          } finally {
            work.inert = false;
          }
        });
      }
    }

    function field(k, def, v) {
      const [label, type, values] = Array.isArray(def) ? def : [def, 'text'];
      let input;
      if (['product', 'banner', 'select'].includes(type)) {
        const list =
          type === 'select'
            ? values.map((x) => [x, x])
            : [
                ['', '—'],
                ...(type === 'product' ? model.products : model.promos).map((p) => [
                  p.id,
                  p.titleKk + ' · ' + p.id,
                ]),
              ];
        input = `<select data-key="${k}">${options(list, v)}</select>`;
      } else if (type === 'bool')
        return `<label class="toggle"><input data-key="${k}" type="checkbox" ${v ? 'checked' : ''}><span>${label}</span></label>`;
      else if (type === 'font') {
        input = admin
          ? `<input type="file" accept=".ttf,.otf" data-font="font"><small>${v ? 'Жүктелді' : ''}</small>`
          : 'Әкімші жүктейді';
      } else if (type === 'image' || type === 'images') {
        input = `<input type="file" accept="image/jpeg,image/png,image/webp" data-photo="${k}" ${type === 'images' ? 'multiple' : ''}><small>${e([v].flat().filter(Boolean).join(', '))}</small>`;
      } else {
        if (type === 'datetime' && v)
          v = new Date(Date.parse(v) - new Date(v).getTimezoneOffset() * 60000).toISOString().slice(0, 16);
        input = `<input data-key="${k}" type="${type === 'datetime' ? 'datetime-local' : type}" value="${e(type === 'color' ? v || '#7056ce' : v ?? '')}" ${type === 'number' ? 'min="0"' : ''}>`;
      }
      if (['image', 'images', 'font'].includes(type) && (type !== 'font' || admin)) {
        const hasFile = [v].flat().some(Boolean);
        return `<div class="file-field"><label>${label}${input}</label>
          <button type="button" data-clear="${k}" ${hasFile ? '' : 'hidden'}>${icon('x', 14)} Файлды алып тастау</button></div>`;
      }
      return `<label>${label}${input}</label>`;
    }
    async function upload(file) {
      if (file.size > 4 * 1024 * 1024) throw Error('Сурет 4 МБ-тан аспауы тиіс.');
      return (await api('/api/images', { method: 'POST', body: file })).image;
    }
    function editor() {
      const [title, , fields] = groups[page],
        single = page === 'app',
        list = single ? [model.studio.app] : model.studio[page];
      work.insertAdjacentHTML(
        'beforeend',
        `<div class="edit"><div class="stack">
        ${page === 'notices' && !data.push ? '<div class="strip">Pop-up қолданбада көрсетіледі. Push жеткізу үшін Firebase қосылуы керек.</div>' : ''}
        ${page === 'design' ? '<div class="strip">Қаріпке қосымшадағы қаріп атауын енгізіңіз. Логотип пен ою үшін PNG таңдаңыз.</div>' : ''}
        ${page === 'items' ? '<div class="strip">Қалдық 0 болса тапсырыс қабылданбайды. Жаңа тауар опциясына қалдық енгізіңіз.</div>' : ''}
        ${!single ? btn('add', title + ' · Қосу') : ''}
        ${!list.length ? '<div class="box muted">Әзірге жазба жоқ. Қосу батырмасын басыңыз.</div>' : ''}
        ${list
          .map(
            (
              r,
              i,
            ) => `<details data-index="${i}" ${single || i === list.length - 1 ? 'open' : ''}><summary>${e(r.name || r.kk || r.code || r.item || r.banner || title)}${single ? '' : `<small>№ ${i + 1}</small>`}</summary><div class="fields">${Object.entries(
              fields,
            )
              .map(([k, f]) => field(k, f, r[k]))
              .join('')}</div>
        ${single ? '' : `<div class="row">${btn('up' + i, 'Жоғары', 'arrow-up')}${btn('down' + i, 'Төмен', 'arrow-down')}${btn('remove' + i, 'Өшіру', 'trash-2', 'danger')}</div>`}</details>`,
          )
          .join('')}
        </div><div class="stack mock"><div class="phone"></div><small>Қолданбадағы көрінісі</small></div></div>`,
      );
      if (!single)
        $('#add').onclick = () => {
          const obj = {};
          for (const [k, f] of Object.entries(fields))
            if (Array.isArray(f) && f[1] === 'select') obj[k] = f[2][0];
          if ('color' in fields) obj.color = '#7056ce';
          list.push(obj);
          changed();
          render();
          work.querySelector('details:last-child')?.scrollIntoView({ block: 'center' });
        };
      work.querySelectorAll('details').forEach((el, i) => {
        el.querySelectorAll('[data-clear]').forEach(button => {
          button.onclick = () => {
            const key = button.dataset.clear;
            const field = button.closest('.file-field');
            list[i][key] = fields[key][1] === 'images' ? [] : '';
            field.querySelector('input').value = '';
            field.querySelector('small').textContent = '';
            button.hidden = true;
            changed();
          };
        });
        el.oninput = (ev) => {
          const t = ev.target,
            k = t.dataset.key;
          if (!k) return;
          list[i][k] =
            t.type === 'checkbox'
              ? t.checked
              : t.type === 'number'
                ? Number(t.value)
                : t.type === 'datetime-local' && t.value
                  ? new Date(t.value).toISOString()
                  : t.value;
          changed();
        };
        el.onchange = handle(async (ev) => {
          const t = ev.target;
          if (!t.files?.length || !(t.dataset.font || t.dataset.photo)) return;
          work.inert = true;
          const row = list[i];
          try {
            if (t.dataset.font) {
              if (t.files[0].size > 4 * 1024 * 1024) throw Error('Қаріп 4 МБ-тан аспауы тиіс.');
              const result = await api('/api/fonts', { method: 'POST', body: t.files[0] });
              if (!active()) return;
              row.font = result.font;
              t.nextElementSibling.textContent = 'Жүктелді';
            } else {
              if (t.files.length > 12) throw Error('12 суретке дейін таңдаңыз.');
              const urls = await Promise.all(Array.from(t.files, upload));
              if (!active()) return;
              row[t.dataset.photo] = t.multiple ? urls : urls[0];
              t.nextElementSibling.textContent = 'Жүктелді · ' + urls.length;
            }
            t.closest('.file-field').querySelector('[data-clear]').hidden = false;
            changed();
          } finally {
            work.inert = false;
          }
        });
        if (!single) {
          $('#remove' + i).onclick = () => {
            if (!confirm('Осы жолды жобадан өшіресіз бе?')) return;
            list.splice(i, 1);
            changed();
            render();
          };
          for (const [key, n] of [
            ['up', -1],
            ['down', 1],
          ])
            $('#' + key + i).onclick = () => {
              if (list[i + n]) {
                [list[i], list[i + n]] = [list[i + n], list[i]];
                changed();
                render();
              }
            };
        }
      });
      preview();
    }
    function catalog() {
      const list = model.products;
      work.insertAdjacentHTML(
        'beforeend',
        `<div class="edit"><div class="stack"><div class="box row"><input id="percent" type="number" min="-99" max="500" value="0" aria-label="Пайыз"> % ${btn('bulk', 'Барлық бағаны өзгерту', 'percent')}</div>
      <div class="box stack">${list.map((p, i) => `<div class="product" draggable="true" data-index="${i}">${icon('grip-vertical')}<img src="${e(image(p.image))}" alt=""><div>${e(p.titleKk)}<br><small>${e(p.id)}</small></div><input type="number" min="1" aria-label="Бағасы" max="100000000" value="${p.price}"><button aria-pressed="${p.visible}" aria-label="Көрінуі">${icon(p.visible ? 'eye' : 'eye-off')}</button></div>`).join('')}</div></div><div class="phone"></div></div>`,
      );
      const price = (p, v) => {
        p.price = v;
        p.oldPrice = Math.max(v, p.oldPrice);
      };
      $('#bulk').onclick = () => {
        const n = Number($('#percent').value);
        if (!Number.isFinite(n) || n < -99 || n > 500) return toast('Пайыз −99 бен 500 аралығында болуы тиіс.', 'error');
        if (!n || !confirm('Барлық тауар бағасын ' + n + '% өзгертесіз бе?')) return;
        list.forEach((p) => price(p, Math.max(1, Math.round(p.price * (1 + n / 100)))));
        changed();
        render();
      };
      work.querySelectorAll('.product').forEach((row, i) => {
        row.ondragstart = () => (drag = i);
        row.ondragend = () => (drag = null);
        row.ondragover = (ev) => ev.preventDefault();
        row.ondrop = (ev) => {
          ev.preventDefault();
          if (drag == null) return;
          list.splice(i, 0, ...list.splice(drag, 1));
          drag = null;
          changed();
          render();
        };
        row.querySelector('input').oninput = (ev) => {
          price(list[i], Number(ev.target.value));
          changed();
        };
        row.querySelector('button').onclick = () => {
          list[i].visible = !list[i].visible;
          changed();
          render();
        };
      });
      preview();
    }

    async function render() {
      if (!active()) return;
      work.innerHTML = edit ? controls() : '';
      if (edit) {
        bindControls();
        if (Object.hasOwn(groups, page)) editor();
        else if (inventory) {
          work.insertAdjacentHTML('beforeend', '<div class="draft-inventory"></div>');
          mountContent($('.draft-inventory'), page, {
            ...ui, config: model, esc: e, api, icon, icons, money, toast, categories, image,
            save: async next => {
              if (active()) {
                model = next;
                changed();
              }
              return next;
            }
          });
        } else catalog();
      } else if (page === 'history') {
        if (admin && (draft.dirty || data.draft)) {
          work.insertAdjacentHTML('beforeend', controls());
          bindControls();
        }
        work.insertAdjacentHTML('beforeend', data.history.map(h =>
          `<div class="row box"><small>${date(h.at, true)} · ${e(h.actor)}</small>${e(h.action)}
            ${h.restore && admin ? `<button class="btn" data-restore="${h.id}">Жобаға қайтару</button>` : ''}</div>`
        ).join('') || '<div class="box muted">Әзірге өзгеріс жоқ</div>');
        work.querySelectorAll('[data-restore]').forEach(b => {
          b.onclick = handle(async () => {
            if (!confirm('Сақталмаған өзгерістер мен ағымдағы жоба осы нұсқамен ауыстырылады. Жалғастырасыз ба?')) return;
            await request('restore', { id: +b.dataset.restore, revision: data.config.revision, version: data.version });
            if (!active()) return;
            draft.dirty = false;
            toast('Нұсқа жобаға қайтарылды. Тексеріп, жариялаңыз.');
            await refresh();
          });
        });
      } else if (page === 'media') {
        work.insertAdjacentHTML('beforeend', '<label class="box">Сурет жүктеу<input type="file" id="media" accept="image/png,image/jpeg,image/webp" multiple></label><div class="gallery"></div>');
        $('#media').onchange = handle(async ev => {
          const input = ev.target;
          input.disabled = true;
          try {
            for (const file of input.files) await upload(file);
            if (active()) {
              toast('Суреттер жүктелді');
              await render();
            }
          } finally {
            input.disabled = false;
          }
        });
        const {images} = await api('/api/images');
        if (!active()) return;
        $('.gallery').innerHTML = images.map(path =>
          `<div class="box"><img loading="lazy" src="${e(image(path))}" alt=""><small>${e(path)}</small></div>`
        ).join('');
      } else if (page === 'workers') workers();
      else {
        orders = await api('/api/orders');
        if (!active()) return;
        if (page === 'orders') board();
        else if (page === 'finance') finance();
        else insights();
      }
      icons();
    }
    function workers() {
      work.insertAdjacentHTML('beforeend', `
        <form class="box" id="staff">
          <div class="fields"><label>Логин<input name="login" minlength="2" maxlength="50" required></label>
          <label>Рөл<select name="role">${options(Object.entries(roles))}</select></label>
          <label>Құпиясөз<input type="password" autocomplete="new-password" name="pass" minlength="10" maxlength="128" required></label></div>
          <button class="btn primary">Қызметкер қосу</button>
        </form>
        ${data.workers.map(w=>`<div class="box row"><b>${e(w.name)}</b>${roles[w.role]}<button class="btn danger" data-name="${e(w.name)}">Кіруді тоқтату</button></div>`).join('')}`);
      $('#staff').onsubmit = handle(async ev => {
        ev.preventDefault();
        const f = ev.target.elements;
        const submit = ev.target.querySelector('button');
        submit.disabled = true;
        try {
          await request('worker', {name:f.login.value.trim(), password:f.pass.value, role:f.role.value});
          if (active()) await refresh();
        } finally {
          submit.disabled = false;
        }
      });
      work.querySelectorAll('[data-name]').forEach(b => {
        b.onclick = handle(async () => {
          if (!confirm('Қызметкердің кіруін тоқтатасыз ба?')) return;
          await request('worker', {name:b.dataset.name, remove:true});
          if (active()) await refresh();
        });
      });
    }

    function board() {
      const can = admin || role === 'manager';
      work.insertAdjacentHTML(
        'beforeend',
        `<div class="row"><input type="search" id="q" placeholder="Код, телефон, тауар">${can ? btn('newOrder', 'Тапсырыс қосу', 'plus', 'primary') : ''}</div><div class="board"></div><dialog class="order-dialog" aria-labelledby="order-title"></dialog>`,
      );
      if (can) $('#newOrder').onclick = handle(() => order());
      function draw() {
        const q = $('#q').value.trim().toLowerCase();
        if (!orders.length) {
          $('.board').innerHTML = '<div class="box muted">Әзірге тапсырыс жоқ. Тапсырыстар клиенттің келісімімен қолданбадан немесе менеджер арқылы түседі.</div>';
          return;
        }
        $('.board').innerHTML = stages
          .map((label, i) => {
            const items = orders.filter(
              (o) =>
                o.stage === i && [o.name, o.id, o.phone, o.title, o.city].join(' ').toLowerCase().includes(q),
            );
            return `<div class="lane"><h2>${label} · ${items.length}</h2>${items.map((o) => `<button class="ticket" data-order="${o.id}"><small>#${o.id.slice(0, 8)} · ${date(o.at, true)}</small><b>${e(o.title)} × ${o.qty}</b>${e(o.name || '')}${o.amount != null ? `<b>${money(o.amount)}</b><small>Қалдық · ${money(o.amount - o.paid)}</small>` : ''}</button>`).join('')}</div>`;
          })
          .join('');
        work
          .querySelectorAll('[data-order]')
          .forEach((b) => (b.onclick = handle(() => order(orders.find((o) => o.id === b.dataset.order)))));
      }
      $('#q').oninput = draw;
      draw();
    }
    async function order(o) {
      const fields = {
        name: 'Аты-жөні',
        phone: 'Телефон',
        city: 'Қала',
        school: 'Мектеп',
        grade: 'Сынып',
        qty: 'Саны',
        code: 'Промокод',
        design: 'Дизайн',
        note: 'Ескертпе',
      };
      const photo = o && role !== 'finance' ? (await api('/api/preview?id=' + o.id)).preview : '';
      if (!active()) return;
      const dialog = $('.order-dialog');
      if (dialog.open) return;
      dialog.innerHTML = `<form><div class="row"><h2 id="order-title">${o ? '#' + o.id.slice(0, 8) : 'Жаңа тапсырыс'}</h2>${btn('close', 'Жабу', 'x')}</div>
      ${
        o
          ? `<b>${e(o.title)} × ${o.qty} · ${o.amount != null ? money(o.amount) : ''}</b><pre>${e(
              Object.keys(fields)
                .filter((k) => o[k])
                .map((k) => fields[k] + ' · ' + o[k])
                .concat(o.options?.length ? ['Опциялар · ' + o.options.join(', ')] : [])
                .join('\n'),
            )}</pre>${photo ? `<img alt="Макет" src="data:image/png;base64,${photo}">` : ''}
      ${
        role !== 'finance'
          ? `<label>Күйі<select name="stage">${options(
              stages.map((v, i) => [i, v]),
              o.stage,
            )}</select></label><label>Менеджер пікірі<textarea name="comment">${e(o.comment)}</textarea></label>`
          : ''
      }
      ${o.amount != null ? `<label>Төленді · ₸<input name="paid" type="number" required min="0" max="${o.amount}" value="${o.paid}"></label>` : ''}${btn('print', 'Басып шығару / PDF', 'printer')}`
          : `<label>Тауар<select name="item">${options(data.products.map((p) => [p.id, p.titleKk + ' · ' + money(p.price)]))}</select></label>
      <div class="fields">${Object.entries(fields)
        .map(
          ([k, v]) =>
            `<label>${v}<input name="${k}" ${['name', 'phone', 'qty'].includes(k) ? 'required' : ''} ${k === 'qty' ? 'type="number" min="1" max="9999" value="1"' : ''}></label>`,
        )
        .join('')}</div>`
      }
      <div class="error"></div><button class="btn primary">Сақтау</button></form>`;
      $('#close').onclick = () => dialog.close();
      if (o) $('#print').onclick = () => window.print();
      dialog.querySelector('form').onsubmit = async (ev) => {
        ev.preventDefault();
        const form = ev.target,
          body = Object.fromEntries(new FormData(form));
        for (const k of ['stage', 'qty', 'paid']) if (k in body) body[k] = +body[k];
        try {
          form.querySelector('.primary').disabled = true;
          await request('orders', o ? { ...body, id: o.id, version: o.version } : body, o ? 'PATCH' : 'POST');
          if (!active()) return;
          dialog.close();
          toast('Тапсырыс сақталды');
          await refresh();
        } catch (err) {
          if (dialog.open) form.querySelector('.error').textContent = err.message;
          else if (active()) toast(err.message, 'error');
        } finally {
          form.querySelector('.primary').disabled = false;
        }
      };
      icons();
      dialog.showModal();
    }
    function finance() {
      const rows = orders.filter((o) => o.stage !== 6),
        sum = (k) => rows.reduce((n, o) => n + o[k], 0);
      const table = [
        ['Код', 'Күні', 'Тауар', 'Саны', 'Сома', 'Төленді', 'Қалдық', 'Күйі'],
        ...orders.map((o) => [
          o.id.slice(0, 8),
          date(o.at),
          o.title,
          o.qty,
          o.amount,
          o.paid,
          o.amount - o.paid,
          stages[o.stage],
        ]),
      ];
      work.insertAdjacentHTML(
        'beforeend',
        stats([
          ['Тапсырыстар', rows.length],
          ['Жалпы сома', money(sum('amount'))],
          ['Төленді', money(sum('paid'))],
          ['Қалдық', money(sum('amount') - sum('paid'))],
        ]) +
          `<small>Жиынтыққа бас тартылған тапсырыстар кірмейді.</small>${btn('csv', 'CSV', 'download')}<div class="box scroll"><table>${table.map((row) => `<tr>${row.map((v) => `<td>${e(v)}</td>`).join('')}</tr>`).join('')}</table></div>`,
      );
      $('#csv').onclick = () => exportCsv('finance', table);
    }
    function insights() {
      const rows = data.activity;
      const funnel = data.funnel || {};
      work.insertAdjacentHTML(
        'beforeend',
        stats([
          ['Форма ашылды', funnel.open || 0],
          ['Толтыру', funnel.fill || 0],
          ['Расталды', funnel.sent || 0],
          ['Аяқталмады', funnel.abandon || 0],
        ]),
      );
      work.insertAdjacentHTML(
        'beforeend',
        stats([
          ['Онлайн · 90 с', rows.filter((x) => Date.now() - x.at < 90000).length],
          ['Android', rows.filter((x) => x.platform === 'android').length],
          ['iOS', rows.filter((x) => x.platform === 'ios').length],
          ['Дизайн · минут', Math.round(rows.reduce((n, r) => n + r.seconds, 0) / 60)],
        ]) +
          '<small>Соңғы 30 күнде әр құрылғыдан алынған соңғы күй. Қалалар CRM тапсырыстарынан алынады.</small>',
      );
      const campaigns = data.campaigns || [];
      if (campaigns.length)
        work.insertAdjacentHTML(
          'beforeend',
          `<div class="box stack"><h2>Баннерлер · 30 күн</h2>${campaigns.map((c) => `<div class="row">${e(data.config.promos.find((p) => p.id === c.banner)?.titleKk || c.banner)}<b>${c.clicks} басу · ${c.orders} тапсырыс</b></div>`).join('')}</div>`,
        );
      for (const [key, title] of Object.entries({
        screen: 'Соңғы бет',
        color: 'Лента түстері',
        font: 'Қаріптер',
        banner: 'Соңғы баннер',
        city: 'Қалалар',
      })) {
        const groups = new Map();
        for (const r of key === 'city' ? orders : rows)
          if (r[key]) groups.set(r[key], (groups.get(r[key]) || 0) + 1);
        work.insertAdjacentHTML(
          'beforeend',
          `<div class="box stack"><h2>${title}</h2>${
            [...groups]
              .sort((a, b) => b[1] - a[1])
              .slice(0, 12)
              .map(([k, v]) => `<div class="row">${e(k)}<b>${v}</b></div>`)
              .join('') || '<small>Дерек жоқ</small>'
          }</div>`,
        );
      }
    }

    await render();
  }

  return { mount, isDirty: () => Boolean(session?.dirty), reset };
}
