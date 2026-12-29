// Shared by the editor and server. Each field is [label, type, choices].
export const groups = {
  app: [
    'Қосымша',
    'smartphone',
    {
      brand: 'Бренд',
      logo: ['Логотип', 'image'],
      accent: ['Негізгі түс', 'color'],
      button: 'Тапсырыс батырмасы · KZ',
      buttonRu: 'Тапсырыс батырмасы · RU',
      home: ['Басты бет баннерлері', 'bool'],
      promoFirst: ['Акцияларды тауарлардан бұрын көрсету', 'bool'],
      info: ['Компания туралы блок', 'bool'],
      banners: ['Акциялар блогы', 'bool'],
      designer: ['Конструктор', 'bool'],
      accessories: ['Аксессуарлар', 'bool'],
      contacts: ['Байланыс', 'bool'],
      nav: 'Мәзір реті · 0 каталог, 1 дизайн, 2 аксессуарлар, 3 байланыс',
      maintenance: ['Техникалық жұмыс', 'bool'],
      paused: ['Өтінім қабылдауды тоқтату', 'bool'],
      crm: ['Тапсырысты CRM жүйесіне жіберу', 'bool'],
      minBuild: ['Міндетті нұсқа · build', 'number'],
      latestBuild: ['Соңғы нұсқа · build', 'number'],
      update: ['Жаңарту сілтемесі', 'url'],
      instagram: ['Instagram', 'url'],
      tiktok: ['TikTok', 'url'],
      map: ['2GIS', 'url'],
      delivery: 'Жеткізу · KZ',
      deliveryRu: 'Жеткізу · RU',
      shipping: ['Жеткізу · ₸', 'number'],
      giftAt: ['Сыйлық берілетін саны', 'number'],
      gift: 'Сыйлық · KZ',
      giftRu: 'Сыйлық · RU',
    },
  ],
  texts: ['Мәтіндер', 'languages', { source: 'Қосымшадағы бастапқы RU мәтіні', kk: 'Қазақша', ru: 'Орысша' }],
  faq: [
    'Сұрақтар',
    'message-circle-question-mark',
    { kk: 'Сұрақ · KZ', ru: 'Сұрақ · RU', answer: 'Жауап · KZ', answerRu: 'Жауап · RU' },
  ],
  categories: [
    'Санаттар',
    'layout-grid',
    { name: 'Жаңа санат · KZ', ru: 'Санат · RU', products: 'Тауар кодтары · үтір арқылы' },
  ],
  items: [
    'Тауар опциялары',
    'sliders-horizontal',
    {
      item: ['Тауар', 'product'],
      badge: 'Белгі',
      stock: ['Қалдық · дана', 'number'],
      colors: 'Түстер',
      sizes: 'Өлшемдер',
      photos: ['Галерея', 'images'],
      video: ['Бейне сілтемесі', 'url'],
      related: 'Ұсынылатын тауар кодтары',
    },
  ],
  design: [
    'Конструктор',
    'pen-tool',
    {
      kind: ['Элемент', 'select', ['Мата', 'Түс', 'Жазу түсі', 'Шаблон', 'Логотип', 'Ою', 'Шрифт']],
      name: 'Атауы',
      value: 'Мәтін немесе қаріп атауы',
      color: ['Түс', 'color'],
      image: ['Сурет', 'image'],
      font: ['Қаріп файлы', 'font'],
      extra: ['Қосымша ақы · ₸', 'number'],
      position: ['Орналасуы', 'select', ['Сол жақ', 'Орта', 'Оң жақ']],
    },
  ],
  rules: [
    'Бағалар',
    'tags',
    {
      item: ['Тауар · бос болса барлығына', 'product'],
      min: ['Ең аз саны', 'number'],
      percent: ['Жеңілдік · %', 'number'],
      price: ['Бір дананың бағасы · ₸', 'number'],
      code: 'Промокод',
      from: ['Басталуы', 'datetime'],
      until: ['Аяқталуы', 'datetime'],
    },
  ],
  notices: [
    'Хабарламалар',
    'bell',
    {
      kind: ['Түрі', 'select', ['Pop-up', 'Push']],
      kk: 'Мәтін · KZ',
      ru: 'Мәтін · RU',
      city: 'Қала',
      item: ['Тауарға өту', 'product'],
      from: ['Жіберу уақыты', 'datetime'],
      until: ['Аяқталуы', 'datetime'],
    },
  ],
  links: [
    'Баннерлер',
    'panels-top-left',
    {
      banner: ['Баннер', 'banner'],
      item: ['Тауарға өту', 'product'],
      url: ['Сілтеме', 'url'],
      from: ['Басталуы', 'datetime'],
      until: ['Аяқталуы', 'datetime'],
    },
  ],
};
export const defaults = {
  brand: 'GO LENTA',
  home: true,
  info: true,
  banners: true,
  designer: true,
  accessories: true,
  contacts: true,
  nav: '0123',
};
export const stages = ['Жаңа', 'Қабылданды', 'Келісу', 'Өндірісте', 'Дайын', 'Жеткізілді', 'Бас тартылды'];
export const roles = {
  manager: 'Менеджер',
  designer: 'Дизайнер',
  content: 'Контент менеджер',
  production: 'Өндіріс',
  finance: 'Бухгалтер',
};
export const active = (r, t = Date.now()) =>
  (!r.from || Date.parse(r.from) <= t) && (!r.until || Date.parse(r.until) > t);
export function quote(studio, item, qty, price, code = '', extra = 0) {
  let unit = price;
  for (const r of studio.rules || []) {
    if (
      !active(r) ||
      (r.item && r.item !== item) ||
      qty < r.min ||
      (r.code && r.code.toUpperCase() !== code.trim().toUpperCase())
    )
      continue;
    unit = Math.min(unit, r.price || Math.max(1, Math.round((price * (100 - r.percent)) / 100)));
  }
  return (unit + extra) * qty + (studio.app?.shipping || 0);
}
