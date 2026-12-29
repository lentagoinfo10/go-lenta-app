import {filterBar} from './shared.js';
const placements = {home: 'Басты бет', promo: 'Акциялар'};
const MAX_PRICE = 100_000_000;

export function mountContent(root, page, ui) {
  const {esc, icon, icons, categories, money} = ui;
  const isPromo = page === 'promos';
  const accessory = page === 'accessories';
  const collection = isPromo ? 'promos' : 'products';
  const group = isPromo ? 'placement' : 'category';
  const belongs = item => isPromo || (item.category >= 4) === accessory;
  const groups = Object.entries(isPromo ? placements : categories)
    .filter(([key]) => isPromo || (+key >= 4) === accessory);
  const noun = isPromo ? 'Баннер' : accessory ? 'Аксессуар' : 'Тауар';
  const options = value => groups.map(([id, label]) =>
    `<option value="${id}" ${String(value) === id ? 'selected' : ''}>${esc(label)}</option>`
  ).join('');
  const img = (path, alt = '') => path
    ? `<img loading="lazy" src="${esc(ui.image(path))}" alt="${esc(alt)}">`
    : icon(isPromo ? 'megaphone' : 'image', 22);
  const action = (name, glyph, label, disabled = false) =>
    `<button type="button" class="icon-btn ce-${name}" data-action="${name}"
      aria-label="${esc(label)}" title="${esc(label)}" ${disabled ? 'disabled' : ''}>${icon(glyph, 17)}</button>`;

  let config = ui.config;
  let saving = false;
  root.innerHTML = `<div class="ce-content">
    <div class="ce-filters">
      <label class="ce-search">${icon('search')}
        <input type="search" placeholder="${noun} іздеу" aria-label="${noun} іздеу" value="${esc(ui.query || '')}">
      </label>
      <select aria-label="${isPromo ? 'Орналасуы' : 'Санат'}" data-group>
        <option value="">${isPromo ? 'Барлық бөлімдер' : 'Барлық санаттар'}</option>${options()}
      </select>
      <select aria-label="Көріну күйі" data-state>
        <option value="">Барлық күй</option>
        <option value="true">Жарияланған</option><option value="false">Жасырын</option>
      </select>
      <button class="btn primary" type="button" data-add>${icon('plus')}${noun} қосу</button>
    </div>
    <div class="card ce-card">
      <div class="ce-summary">
        <strong>${isPromo ? 'Баннерлер' : accessory ? 'Аксессуарлар' : 'Тауарлар'} <span data-count></span></strong>
        <span class="muted" data-total></span>
      </div>
      <div data-list></div>
    </div>
    <dialog class="ce-dialog" aria-labelledby="ce-editor-title" data-editor></dialog>
    <dialog class="ce-dialog ce-media" aria-labelledby="ce-images-title" data-library></dialog>
    <dialog class="ce-dialog ce-confirm" aria-labelledby="ce-confirm-title" data-confirm></dialog>
  </div>`;
  const panel = root.querySelector('.ce-content');
  const $ = selector => panel.querySelector(selector);
  const search = $('input[type=search]');
  const filter = $('[data-group]');
  const status = $('[data-state]');
  const list = $('[data-list]');
  const editor = $('[data-editor]');
  const library = $('[data-library]');
  const confirm = $('[data-confirm]');

  const syncFilters = filterBar(status, panel);

  function matches(item) {
    const query = search.value.trim().toLowerCase();
    return (!filter.value || String(item[group]) === filter.value)
      && (!status.value || String(item.visible) === status.value)
      && (!query || [item.title, item.titleKk, item.id, item.subtitle, item.subtitleKk, item.badge, item.badgeKk]
        .some(value => value?.toLowerCase().includes(query)));
  }

  // Retain the source ordering, including hidden items. The app groups main
  // products by category and banners by placement, but lists all accessories.
  function siblings(item) {
    return config[collection].filter(other => belongs(other)
      && (accessory && !filter.value || other[group] === item[group]));
  }

  function render() {

    const all = config[collection].filter(belongs);
    syncFilters(all,'visible');
    const rows = all.filter(matches);
    const visible = all.filter(item => item.visible).length;
    $('[data-count]').textContent = rows.length;
    $('[data-total]').textContent = `${visible} жарияланған · ${all.length - visible} жасырын`;
    const filters = search.value.trim() || status.value || filter.value;
    list.innerHTML = rows.length ? `
      <div class="ce-row ce-heading">
        <span>${noun}</span><span>${isPromo ? 'Орналасуы' : 'Санат'}</span>
        <span>${isPromo ? 'Белгі' : 'Бағасы'}</span><span>Күйі</span><span>Әрекеттер</span>
      </div>${rows.map(renderItem).join('')}`
      : `<div class="empty">${filters ? 'Ештеңе табылмады' : 'Тізім әзірге бос'}
          ${filters ? '<button type="button" class="btn ghost" data-reset>Сүзгілерді тазарту</button>' : ''}
         </div>`;
    icons();
  }

  function renderItem(item) {
    const label = item.titleKk;
    const order = siblings(item);
    const position = order.indexOf(item);
    const locked = !!(search.value.trim() || status.value);
    const placement = isPromo ? placements[item.placement] : categories[item.category];
    return `<div class="ce-row" data-id="${esc(item.id)}">
      <button type="button" class="ce-name" data-action="edit">
        <span class="ce-thumbnail">${img(item.image)}</span>
        <span><strong>${esc(label)}</strong>
          ${label === item.title ? '' : `<small lang="ru">${esc(item.title)}</small>`}</span>
      </button>
      <span class="ce-group">${esc(placement)}</span>
      <div class="ce-price">${isPromo ? esc(item.badgeKk || '—')
        : `${money(item.price)}${item.oldPrice > item.price ? `<s>${money(item.oldPrice)}</s>` : ''}`}</div>
      <div class="ce-visibility">
        <button type="button" class="ce-state" data-action="toggle" aria-pressed="${item.visible}"
          title="${item.visible ? 'Қолданбадан жасыру' : 'Қолданбада көрсету'}">
          ${icon(item.visible ? 'eye' : 'eye-off', 15)} ${item.visible ? 'Жарияланған' : 'Жасырын'}
        </button>
      </div>
      <div class="ce-actions">
        ${action('up', 'arrow-up', 'Жоғары жылжыту', locked || !position)}
        ${action('down', 'arrow-down', 'Төмен жылжыту', locked || position === order.length - 1)}
        ${action('edit', 'pencil', 'Өңдеу')}
        ${action('delete', 'trash-2', 'Жою')}
      </div>
    </div>`;
  }

  async function commit(changes) {
    if (saving) return false;
    saving = true;
    panel.setAttribute('aria-busy', 'true');
    try {
      const updated = await ui.save({...config, [collection]: changes});
      config = updated;
      if (panel.isConnected) render();
      return true;
    } catch (error) {
      // The shell already displays a toast. Keep a persistent copy in the
      // editor, where the modal backdrop can otherwise hide the explanation.
      if (editor.open) editor.querySelector('[data-form-error]').textContent = error.message;
      return false;
    } finally {
      saving = false;
      panel.removeAttribute('aria-busy');
    }
  }

  function ask(title, description, submitLabel) {
    confirm.innerHTML = `<form method="dialog">
      <h2 id="ce-confirm-title">${esc(title)}</h2><p class="muted">${esc(description)}</p>
      <div class="ce-confirm-actions"><button class="btn" value="cancel" autofocus>Бас тарту</button>
        <button value="yes" class="btn danger">${esc(submitLabel)}</button></div>
    </form>`;
    confirm.returnValue = '';
    confirm.showModal();
    return new Promise(resolve => confirm.addEventListener('close',
      () => resolve(confirm.returnValue === 'yes'), {once: true}));
  }

  list.addEventListener('click', async event => {
    if (saving) return;
    if (event.target.closest('[data-reset]')) {
      filter.value = search.value = status.value = '';
      render();
      return;
    }
    const button = event.target.closest('[data-action]');
    if (!button) return;
    const id = button.closest('[data-id]').dataset.id;
    const items = [...config[collection]];
    const i = items.findIndex(entry => entry.id === id);
    const item = items[i];
    if (!item) return;
    const kind = button.dataset.action;
    if (kind === 'edit') return edit(item);
    if (kind === 'delete') {
      if (!(await ask('Тізімнен жою керек пе?', `«${item.titleKk}» қолданбадан да жойылады. Бұл әрекетті қайтару мүмкін емес.`, 'Жою'))) return;
      items.splice(i, 1);
    } else if (kind === 'toggle') {
      items[i] = {...item, visible: !item.visible};
    } else {
      const groupItems = siblings(item);
      const other = groupItems[groupItems.indexOf(item) + (kind === 'up' ? -1 : 1)];
      if (!other) return;
      const j = items.indexOf(other);
      [items[i], items[j]] = [items[j], items[i]];
    }
    if (await commit(items)) {
      if (kind === 'delete') ui.toast('Жойылды', 'success');
      else list.querySelector(`[data-id="${CSS.escape(id)}"] [data-action="${kind}"]:enabled`)?.focus();
    }
  });

  function edit(item) {
    if (saving || editor.open) return;
    const data = item || {};
    const heading = item ? (isPromo ? 'Баннерді өңдеу' : `${noun}ды өңдеу`) : `${noun} қосу`;
    let imagePath = data.image || '';
    let changed = false;
    const field = (key, label, limit, rows = 0, required = false) => {
      const input = kk => {
        const name = key + (kk ? 'Kk' : '');
        const value = Array.isArray(data[name]) ? data[name].join('\n') : (data[name] || '');
        const attrs = `name="${name}" lang="${kk ? 'kk' : 'ru'}" maxlength="${limit}" ${required ? 'required' : ''}`;
        return `<label class="field">${label} · ${kk ? 'Қазақша' : 'Орысша'}
          ${rows ? `<textarea ${attrs} rows="${rows}">${esc(value)}</textarea>`
            : `<input ${attrs} value="${esc(value)}">`}</label>`;
      };
      return `<div class="ce-two">${input(true)}${input(false)}</div>`;
    };
    const previous = data.oldPrice > data.price ? data.oldPrice : '';
    editor.innerHTML = `<form class="ce-edit-form">
      <div class="ce-title">
        <h2 id="ce-editor-title">${heading}</h2>${action('close','x','Жабу')}
      </div>
      <div class="ce-fields">
        <div class="ce-media-row">
          <button type="button" class="ce-preview" data-pick aria-label="Суретті өзгерту"></button>
          <div class="ce-choose">
            <button type="button" class="btn" data-pick>${icon('images')} Сурет таңдау</button>
            ${isPromo ? '<button type="button" class="btn ghost" data-remove>Суретті алып тастау</button>' : ''}
            <small class="muted">JPG, PNG, WebP · 4 МБ дейін</small>
          </div>
          <label class="ce-toggle"><input type="checkbox" name="visible" role="switch"
            ${data.visible !== false ? 'checked' : ''}>Қолданбада көрсету</label>
        </div>
        <label class="field">${isPromo ? 'Баннердің орналасуы' : 'Санат'}
          <select name="group">${options(data[group] ?? filter.value)}</select>
        </label>
        ${field('title', isPromo ? 'Тақырып' : 'Атауы', 180, 0, true)}
        ${isPromo ? field('subtitle', 'Сипаттама', 500, 3) + field('badge', 'Белгі', 80)
          : `<div class="ce-two">
              <label class="field">Бағасы, ₸
                <input type="number" name="price" value="${esc(data.price ?? '')}"
                  min="1" step="1" max="${MAX_PRICE}" required></label>
              <label class="field">Бұрынғы бағасы, ₸
                <input type="number" name="oldPrice" value="${esc(previous)}"
                  min="1" step="1" max="${MAX_PRICE}" placeholder="Жеңілдік болмаса, бос қалдырыңыз"></label>
            </div>`}
        ${!isPromo && !accessory ? `<div class="ce-detail-info">Жиынтық құрамы мен сыйлықтарды бөлек жолдарға жазыңыз.</div>
          ${field('includes', 'Жиынтық құрамы', 30060, 3)}
          ${field('gifts', 'Сыйлықтар', 30060, 2)}
          ${field('note', 'Ескертпе', 1000, 2)}` : ''}
      </div>
      <div class="ce-toolbar">
        <span role="alert" data-form-error></span>
        <button type="button" class="btn ghost" data-action="close">Бас тарту</button>
        <button class="btn primary" type="submit">${icon('check')} Сақтау</button>
      </div>
    </form>`;
    const form = editor.querySelector('form');
    const controls = form.elements;
    const error = form.querySelector('[data-form-error]');
    function selectImage(path) {
      imagePath = path;
      form.querySelector('.ce-preview').innerHTML = img(path);
      if (isPromo) form.querySelector('[data-remove]').hidden = !path;
      error.textContent = '';
      icons();
    }
    selectImage(imagePath);
    const close = async () => {
      if (saving) return;
      if (!changed || await ask('Өзгерістерді сақтамай шығу керек пе?', 'Сақталмаған өзгерістер жоғалады.', 'Сақтамай шығу')) {
        editor.close();
      }
    };
    editor.oncancel = event => { event.preventDefault(); close(); };
    form.querySelectorAll('[data-action="close"]').forEach(button => button.onclick = close);
    form.querySelectorAll('[data-pick]').forEach(button => button.onclick = () =>
      pickImage(imagePath, path => { changed = true; selectImage(path); }));
    if (isPromo) form.querySelector('[data-remove]').onclick = () => { changed = true; selectImage(''); };
    form.oninput = event => {
      changed = true;
      event.target.setCustomValidity('');
      error.textContent = '';
      if (!isPromo) controls.oldPrice.setCustomValidity('');
    };
    form.onsubmit = async event => {
      event.preventDefault();
      if (saving) return;
      const values = new FormData(form);
      const value = key => values.get(key)?.trim() || '';
      const invalid = (name, message) => {
        controls[name].setCustomValidity(message);
        controls[name].reportValidity();
      };
      const entry = {...data, id: data.id || (isPromo ? 'banner-' : accessory ? 'a-' : 'p-') + crypto.randomUUID(),
        image: imagePath, visible: controls.visible.checked};
      for (const suffix of ['Kk', '']) {
        for (const key of (isPromo ? ['title', 'subtitle', 'badge'] : ['title', 'note'])) {
          const name = key + suffix;
          entry[name] = controls[name] ? value(name) : data[name] || '';
          if (key === 'title' && !entry[name]) return invalid(name, 'Атауды енгізіңіз');
        }
        if (!isPromo) {
          for (const key of ['includes', 'gifts']) {
            const name = key + suffix;
            entry[name] = controls[name]
              ? value(name).split(/\r?\n/).map(line => line.trim()).filter(Boolean)
              : data[name] || [];
            if (entry[name].length > 60 || entry[name].some(line => line.length > 500)) {
              return invalid(name, 'Ең көбі 60 жол және әр жолда 500 таңба болуы керек');
            }
          }
        }
      }
      if (isPromo) entry.placement = value('group');
      else {
        entry.category = +value('group');
        entry.price = +value('price');
        entry.oldPrice = +value('oldPrice') || entry.price;
        if (entry.oldPrice < entry.price) return invalid('oldPrice', 'Бұрынғы баға қазіргі бағадан төмен болмауы керек');
        if (!imagePath) {
          error.textContent = 'Тауарға сурет таңдаңыз';
          form.querySelector('[data-pick]').focus();
          return;
        }
      }
      const items = [...config[collection]];
      if (item) items[items.indexOf(item)] = entry;
      else items.push(entry);
      form.inert = true;
      if (await commit(items)) {
        editor.close();
        ui.toast('Өзгерістер сақталды', 'success');
        if (!matches(entry)) {
          search.value = filter.value = status.value = '';
          render();
        }
        list.querySelector(`[data-id="${CSS.escape(entry.id)}"]`)?.scrollIntoView({block:'nearest'});
      }
      form.inert = false;
    };
    editor.showModal();
  }

  async function pickImage(current, onSelect) {
    library.innerHTML = `<div class="ce-title">
        <h2 id="ce-images-title">Сурет таңдау</h2>${action('close', 'x', 'Жабу')}
      </div>
      <div class="ce-filters">
        <label class="ce-search">${icon('search')}<input aria-label="Суретті іздеу" type="search" placeholder="Атауы бойынша іздеу"></label>
        <input hidden type="file" accept="image/png,image/jpeg,image/webp">
        <button type="button" class="btn primary" data-upload>${icon('upload')}Сурет жүктеу</button>
      </div>
      <div role="alert" data-media-error></div>
      <div class="ce-images"><span class="muted">Жүктелуде…</span></div>`;
    const grid = library.querySelector('.ce-images');
    const mediaError = library.querySelector('[data-media-error]');
    const input = library.querySelector('input[type=file]');
    const upload = library.querySelector('[data-upload]');
    const find = library.querySelector('input[type=search]');
    const selected = path => {
      if (!library.open || !grid.isConnected) return;
      onSelect(path);
      library.close();
    };
    const names = new Map(config.products.concat(config.promos)
      .filter(item => item.image).map(item => [item.image, item.titleKk]));
    library.querySelector('[data-action="close"]').onclick = () => library.close();
    upload.onclick = () => input.click();
    input.onchange = async () => {
      const file = input.files[0];
      if (!file) return;
      input.value = '';
      if (!['image/jpeg','image/png','image/webp'].includes(file.type) || !file.size || file.size > 4*1024*1024) {
        mediaError.textContent = 'JPG, PNG немесе WebP пішіміндегі 4 МБ дейінгі файл таңдаңыз';
        return;
      }
      upload.disabled = true;
      mediaError.textContent = 'Сурет жүктелуде…';
      try {
        const {image} = await ui.api('/api/images', {
          method:'POST', headers:{'Content-Type':file.type}, body:file,
        });
        selected(image);
      } catch (e) {
        mediaError.textContent = e.message;
      } finally {
        upload.disabled = false;
      }
    };
    icons();
    library.showModal();
    try {
      const {images} = await ui.api('/api/images');
      if (!grid.isConnected || !library.open) return;
      const renderMedia = () => {
        const term = find.value.trim().toLowerCase();
        grid.innerHTML = images.filter(path =>
          (path + ' ' + (names.get(path) || '')).toLowerCase().includes(term)
        ).map(path => {
          const label = names.get(path) || path.split('/').pop();
          return `<button type="button" data-image="${esc(path)}" title="${esc(label)}" aria-pressed="${path === current}">
            ${img(path, label)}<span>${esc(label)}</span>
          </button>`;
        }).join('') || '<span class="muted">Сурет табылмады</span>';
      };
      find.oninput = renderMedia;
      grid.onclick = event => {
        const button = event.target.closest('[data-image]');
        if (button) selected(button.dataset.image);
      };
      renderMedia();
    } catch (e) {
      grid.textContent = e.message;
    }
  }

  search.oninput = filter.onchange = status.onchange = render;
  $('[data-add]').onclick = () => edit();
  render();
  const target = ui.edit && config[collection].find(item => belongs(item) && item.id === ui.edit);
  if (target) edit(target);
  else if (ui.create) edit();
}
