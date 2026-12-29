import { existsSync } from 'node:fs';
import { join } from 'node:path';

export class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

export function check(condition, message = 'Деректерді тексеріңіз', status = 400) {
  if (!condition) throw new HttpError(status, message);
}

export const assetPattern = /^assets\/img\/[\w-]+\.(webp|png|jpe?g)$/;
export const uploadPattern = /^\/uploads\/[a-f0-9]{64}\.(webp|png|jpg)$/;
export function available(paths, path) {
  if (paths.fileExists) return paths.fileExists(path);
  return existsSync(join(path.startsWith('/uploads/') ? paths.data : paths.app, path));
}
const reference = /^[a-zA-Z0-9_-]{1,80}$/;
const identifier = /^[0-9a-f]{32}$/;
const types = new Set(['open', 'view', 'designer', 'whatsapp']);

function text(value, max, required = true) {
  check(typeof value === 'string' && value.length <= max && !value.includes('\0'),
    'Мәтін тым ұзын немесе пішімі дұрыс емес');
  check(!required || value.trim(), 'Міндетті өрістерді толтырыңыз');
  return value.trim();
}

function list(values) {
  check(Array.isArray(values) && values.length <= 60, 'Тізімде 60 жолдан артық болмауы керек');
  return values.map(line => text(line, 500));
}

function price(value) {
  check(Number.isInteger(value) && value > 0 && value <= 100_000_000,
    'Баға 1 мен 100 000 000 аралығындағы бүтін сан болуы керек');
  return value;
}

function entries(items, isPromo, paths) {
  check(Array.isArray(items) && items.length <= (isPromo ? 100 : 2000), 'Тізімнің көлемін тексеріңіз');
  const ids = new Set();
  return items.map(row => {
    const id = text(row?.id, 80);
    check(reference.test(id) && !ids.has(id), 'Код жарамсыз немесе қайталанған');
    ids.add(id);
    const image = text(row.image, 180, !isPromo);
    if (image) {
      check(
        (assetPattern.test(image) || uploadPattern.test(image)) && available(paths, image),
        'Суретті кітапханадан таңдаңыз немесе қайта жүктеңіз',
      );
    }
    check(typeof row.visible === 'boolean');
    const common = { id, title: text(row.title, 180), titleKk: text(row.titleKk, 180),
      image, visible: row.visible };
    if (isPromo) {
      check(['home', 'promo'].includes(row.placement), 'Баннер орнын таңдаңыз');
      return {
        ...common, placement: row.placement,
        subtitle: text(row.subtitle, 500, false), subtitleKk: text(row.subtitleKk, 500, false),
        badge: text(row.badge, 80, false), badgeKk: text(row.badgeKk, 80, false),
      };
    }
    check(Number.isInteger(row.category) && row.category >= 0 && row.category <= 7, 'Санатты таңдаңыз');
    check(price(row.oldPrice) >= price(row.price), 'Ескі баға жаңа бағадан кем болмауы керек');
    return {
      ...common, category: row.category, price: row.price, oldPrice: row.oldPrice,
      includes: list(row.includes), includesKk: list(row.includesKk),
      gifts: list(row.gifts), giftsKk: list(row.giftsKk),
      note: text(row.note, 1000, false), noteKk: text(row.noteKk, 1000, false),
    };
  });
}

export function validateConfig(raw, paths) {
  const s = raw?.settings;
  check(Number.isSafeInteger(raw?.revision) && raw.revision > 0 && s);
  check(typeof s.whatsapp === 'string' && /^7\d{10}$/.test(s.whatsapp),
    'WhatsApp нөмірі 7 санынан басталатын 11 цифрдан тұруы керек');
  return {
    revision: raw.revision, products: entries(raw.products, false, paths),
    promos: entries(raw.promos, true, paths),
    settings: {
      whatsapp: s.whatsapp, address: text(s.address, 500), addressKk: text(s.addressKk, 500),
      hours: text(s.hours, 250), hoursKk: text(s.hoursKk, 250),
      flatPrice: price(s.flatPrice), scarfPrice: price(s.scarfPrice),
    },
  };
}

// Persist only the documented, structured data. Never store client IPs, phone
// numbers, message bodies, names or the text entered in the designer.
export function validateBatch(body) {
  check(typeof body?.installId === 'string' && identifier.test(body.installId));
  check(Array.isArray(body.events) && body.events.length > 0 && body.events.length <= 100);
  return body.events.map(event => {
    check(typeof event?.id === 'string' && identifier.test(event.id) && types.has(event.type));
    const { id, type, lang, version, itemId = '', amount = 0, quantity = 0 } = event;
    check(['kk', 'ru'].includes(lang));
    check(typeof version === 'string' && /^[0-9a-zA-Z.+_-]{0,40}$/.test(version));
    check(typeof itemId === 'string' && (itemId === '' || reference.test(itemId)));
    check(!['view', 'whatsapp'].includes(type) || itemId);
    check(Number.isSafeInteger(amount) && amount >= 0 && Number.isSafeInteger(quantity) && quantity >= 0);
    check(typeof event.at === 'string' && /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d{1,6})?Z$/.test(event.at));
    const time = Date.parse(event.at);
    check(time > 0 && time <= Date.now() + 900_000);
    return { installId: body.installId, id, type, lang, version, itemId, amount, quantity,
      at: new Date(time).toISOString() };
  });
}

function jpegDimensions(bytes) {
  let i = 2;
  while (i + 8 < bytes.length && bytes[i] === 0xff) {
    const code = bytes[i + 1];
    const length = bytes.readUInt16BE(i + 2);
    if (length < 2 || i + 2 + length > bytes.length) break;
    if ([0xc0, 0xc1, 0xc2].includes(code)) return [bytes.readUInt16BE(i + 5), bytes.readUInt16BE(i + 7)];
    i += 2 + length;
  }
  return [0, 0];
}

export function validateImage(bytes, type) {
  const error = 'PNG, JPEG немесе WebP суретін таңдаңыз';
  check(bytes.length >= 30, error);
  let width = 0, height = 0, extension;
  if (type === 'image/png' && bytes.toString('hex', 0, 8) === '89504e470d0a1a0a'
      && bytes.toString('ascii', 12, 16) === 'IHDR'
      && bytes.toString('ascii', bytes.length - 8, bytes.length - 4) === 'IEND') {
    extension = 'png';
    width = bytes.readUInt32BE(16);
    height = bytes.readUInt32BE(20);
  } else if (type === 'image/jpeg' && bytes.readUInt16BE() === 0xffd8
      && bytes.readUInt16BE(bytes.length - 2) === 0xffd9) {
    extension = 'jpg';
    [width, height] = jpegDimensions(bytes);
  } else if (type === 'image/webp' && bytes.toString('ascii', 0, 4) === 'RIFF'
      && bytes.toString('ascii', 8, 12) === 'WEBP' && bytes.readUInt32LE(4) + 8 === bytes.length) {
    extension = 'webp';
    switch (bytes.toString('ascii', 12, 16)) {
      case 'VP8 ': width = bytes.readUInt16LE(26) & 16383; height = bytes.readUInt16LE(28) & 16383; break;
      case 'VP8L': width = (bytes.readUInt32LE(21) & 16383) + 1;
        height = ((bytes.readUInt32LE(21) >>> 14) & 16383) + 1; break;
      case 'VP8X': width = bytes.readUIntLE(24, 3) + 1; height = bytes.readUIntLE(27, 3) + 1; break;
    }
  }
  check(width && height, error);
  check(width <= 8192 && height <= 8192 && width * height <= 32_000_000, 'Суреттің өлшемі тым үлкен');
  return extension;
}
