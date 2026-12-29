import { randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { check, validateConfig, validateImage, uploadPattern, assetPattern, available } from './validation.mjs';
import { groups, defaults, stages, roles, quote } from '../public/schema.js';

function str(v = '', max = 500) {
  check(typeof v === 'string' && v.length <= max && !v.includes('\0'));
  return v.trim();
}
function count(n, max = 100000000) {
  check(Number.isSafeInteger(n) && n >= 0 && n <= max);
  return n;
}
function studio(raw, paths) {
  const out = {};
  function photo(v) {
    if (v)
      check(
        (uploadPattern.test(v) || assetPattern.test(v)) && available(paths, v),
        'Сурет табылмады',
      );
    return v;
  }
  for (const [key, [, , fields]] of Object.entries(groups)) {
    const rows = key === 'app' ? [{ ...defaults, ...raw.app }] : (raw[key] ?? []);
    check(Array.isArray(rows) && rows.length <= 200);
    out[key] = rows.map((row) => {
      check(row && typeof row === 'object');
      const r = {};
      for (const [k, def] of Object.entries(fields)) {
        const type = Array.isArray(def) ? def[1] : 'text',
          v = row[k];
        if (type === 'bool') {
          check(v === undefined || typeof v === 'boolean');
          r[k] = !!v;
        } else if (type === 'number') r[k] = count(v ?? 0, k === 'percent' ? 99 : 100000000);
        else if (type === 'images') {
          check(Array.isArray(v ?? []) && (v ?? []).length <= 12);
          r[k] = (v ?? []).map((x) => photo(str(x)));
        } else {
          r[k] = str(v);
          if (type === 'select') check(def[2].includes(v));
          if (!r[k]) continue;
          if (type === 'font')
            check(/^\/uploads\/[a-f0-9]{64}\.ttf$/.test(v) && available(paths, v));
          if (type === 'image') photo(r[k]);
          if (type === 'color') check(/^#[a-f0-9]{6}$/i.test(v));
          if (type === 'datetime') check(Number.isFinite(Date.parse(v)));
          if (type === 'url')
            check(URL.canParse(v) && new URL(v).protocol === 'https:', 'HTTPS сілтемесі қажет');
        }
      }
      if (r.from && r.until) check(Date.parse(r.from) < Date.parse(r.until), 'Мерзімді тексеріңіз');
      if (key === 'rules') check(r.percent || r.price, 'Баға немесе жеңілдік енгізіңіз');
      if (key === 'items') check(r.item, 'Тауарды таңдаңыз');
      if (key === 'categories')
        check(r.name && r.ru && r.products, 'Санат атауы мен тауар кодтарын енгізіңіз');
      if (key === 'design') check(r.name, 'Атау енгізіңіз');
      if (key === 'notices' && r.kind === 'Push') check(r.from, 'Жіберу уақытын көрсетіңіз');
      if (key === 'notices') check(r.kk && r.ru, 'Екі тілде мәтін енгізіңіз');
      return r;
    });
  }
  out.app = out.app[0];
  check(
    /^0[123]{3}$/.test(out.app.nav) && new Set(out.app.nav).size === 4,
    'Мәзір реті 0123 тәрізді болуы керек',
  );
  check(!out.app.minBuild || out.app.update, 'Жаңарту сілтемесін енгізіңіз');
  check(new Set(out.items.map((x) => x.item)).size === out.items.length, 'Тауарды екі рет таңдадыңыз');
  return out;
}
export function init(db) {
  db.exec(`
    CREATE TABLE IF NOT EXISTS versions(id INTEGER PRIMARY KEY, at TEXT, actor TEXT, action TEXT, snapshot TEXT);
    CREATE TABLE IF NOT EXISTS draft(id INTEGER PRIMARY KEY, version INTEGER, content TEXT);
    CREATE TABLE IF NOT EXISTS workers(name TEXT PRIMARY KEY, role TEXT, salt TEXT, hash BLOB);
    CREATE TABLE IF NOT EXISTS operators(session TEXT PRIMARY KEY, name TEXT);
    CREATE TRIGGER IF NOT EXISTS cleanup_operators AFTER DELETE ON sessions
      BEGIN DELETE FROM operators WHERE session = old.hash; END;
    DELETE FROM operators WHERE session NOT IN (SELECT hash FROM sessions);
    CREATE TABLE IF NOT EXISTS orders(id TEXT PRIMARY KEY, at TEXT, version INTEGER, content TEXT);
    CREATE TABLE IF NOT EXISTS journey(id TEXT PRIMARY KEY, at INTEGER, stage TEXT, banner TEXT);
    CREATE TABLE IF NOT EXISTS activity(id TEXT PRIMARY KEY, at INTEGER, content TEXT);
  `);
}
export function validate(raw, paths) {
  const value = validateConfig(raw, paths);
  if (raw.studio) value.studio = studio(raw.studio, paths);
  return value;
}
export function audit(db, user, action, snapshot = null) {
  db.prepare('INSERT INTO versions(at,actor,action,snapshot) VALUES(?,?,?,?)').run(
    new Date().toISOString(),
    user.name,
    action,
    snapshot ? JSON.stringify(snapshot) : null,
  );
}
export function identity(db, session) {
  const op = db.prepare('SELECT name FROM operators WHERE session=?').get(session);
  if (!op) return { role: 'admin', name: 'Admin' };
  const worker = db.prepare('SELECT name,role FROM workers WHERE name=?').get(op.name);
  check(worker, 'Сеанс аяқталды', 401);
  return worker;
}
export function verifyWorker(db, name, password) {
  const w = db.prepare('SELECT * FROM workers WHERE name=?').get(str(name, 50));
  check(
    w &&
      typeof password === 'string' &&
      password.length <= 128 &&
      timingSafeEqual(w.hash, scryptSync(password, w.salt, 64)),
    'Кіру деректері дұрыс емес',
    401,
  );
  return w.name;
}
export function newOrder(store, body, staff = false) {
  const cfg = store.getConfig(true),
    s = cfg.studio || {},
    app = s.app || {};
  check(staff || (app.crm && !app.paused && !app.maintenance), 'Тапсырыс қабылданбайды', 409);
  const item = str(body.item, 80),
    p = cfg.products.find((x) => x.id === item);
  const price =
    p?.price ?? { 'design-flat': cfg.settings.flatPrice, 'design-scarf': cfg.settings.scarfPrice }[item];
  check(Number.isSafeInteger(price), 'Тауар табылмады');
  const qty = count(body.qty, 9999),
    code = str(body.code, 50);
  check(qty > 0);
  const opt = s.items?.find((o) => o.item === item);
  const selections = body.selections ?? [];
  check(
    Array.isArray(selections) && selections.length <= 10 && new Set(selections).size === selections.length,
  );
  const extra = selections.reduce((n, i) => {
    check(s.design?.[count(i, 199)]);
    return n + s.design[i].extra;
  }, 0);
  const amount = quote(s, item, qty, price, code, extra);
  const id = staff ? randomBytes(16).toString('hex') : str(body.id, 32);
  check(/^[a-f0-9]{32}$/.test(id));
  const row = {
    name: str(body.name, 120),
    phone: str(body.phone, 32),
    city: str(body.city, 120),
    school: str(body.school, 150),
    grade: str(body.grade, 40),
    design: str(body.design, 6000),
    note: str(body.note, 1000),
    item,
    title: p?.titleKk || item,
    qty,
    amount,
    code,
    paid: 0,
    stage: 0,
    comment: '',
    options: selections.map((i) => s.design[i].name),
  };
  check(row.name && /^\+?[\d ()-]{7,32}$/.test(row.phone) && row.phone.replace(/\D/g, '').length >= 7,
    'Аты мен телефон нөмірін тексеріңіз');
  if (body.preview) {
    check(
      typeof body.preview === 'string' &&
        body.preview.length < 1400000 &&
        /^iVBORw0KGgo[A-Za-z0-9+/=]+$/.test(body.preview),
    );
    validateImage(Buffer.from(body.preview, 'base64'), 'image/png');
  }
  row.preview = body.preview || '';
  if (!staff) {
    const previous = store.db.prepare('SELECT content FROM orders WHERE id=?').get(id);
    if (previous) {
      // A lost acknowledgement may be retried after staff accepted the order.
      // Never report success for a different order sharing the same client ID.
      const saved = JSON.parse(previous.content);
      const fields = ['item','qty','name','phone','city','school','grade','design','note','code','preview'];
      check(fields.every(key => saved[key] === row[key]) && saved.amount === body.amount &&
        JSON.stringify(saved.options) === JSON.stringify(row.options),
        'Бұл нөмірмен басқа тапсырыс тіркелген', 409);
      return {id, amount: saved.amount};
    }
    check(body.amount === amount && body.revision === cfg.revision, 'Баға өзгерді. Қайта ашыңыз', 409);
  }
  if (opt) check(opt.stock >= qty, 'Қоймада жеткіліксіз', 409);
  store.db
    .prepare('INSERT INTO orders VALUES(?,?,1,?)')
    .run(id, new Date().toISOString(), JSON.stringify(row));
  return { id, amount };
}
export function studioApi(store, user, route, b) {
  const db = store.db,
    admin = user.role === 'admin',
    content = admin || user.role === 'content';
  const allow = (ok) => check(ok, 'Рұқсат жоқ', 403);
  const config = store.getConfig();
  const draft = () => db.prepare('SELECT * FROM draft WHERE id=1').get();
  switch (route) {
    case 'GET /api/studio': {
      const d = draft();
      return {
        user,
        push: !!store.push,
        demo: !!store.paths.demo,
        config: content ? config : undefined,
        products: config.products.map(({ id, titleKk, price }) => ({ id, titleKk, price })),
        draft: content && d ? JSON.parse(d.content) : null,
        version: d?.version || 0,
        history: content
          ? db
              .prepare(
                'SELECT id,at,actor,action,snapshot IS NOT NULL AS restore FROM versions ORDER BY id DESC LIMIT 120',
              )
              .all()
          : [],
        workers: admin ? db.prepare('SELECT name,role FROM workers').all() : [],
        funnel: admin
          ? Object.fromEntries(
              db
                .prepare("SELECT stage,count(*) n FROM journey WHERE at>? AND stage!='click' GROUP BY stage")
                .all(Date.now() - 2592000000)
                .map((x) => [x.stage, x.n]),
            )
          : {},
        campaigns: admin
          ? db
              .prepare(
                "SELECT banner,sum(stage='click') clicks,sum(stage='sent') orders FROM journey WHERE at>? AND banner!='' GROUP BY banner ORDER BY clicks DESC LIMIT 30",
              )
              .all(Date.now() - 2592000000)
          : [],
        activity: admin
          ? db
              .prepare('SELECT at,content FROM activity WHERE at>?')
              .all(Date.now() - 30 * 86400000)
              .map((x) => ({ ...JSON.parse(x.content), at: x.at }))
          : [],
      };
    }
    case 'PUT /api/studio': {
      allow(content);
      const pending = draft();
      const version = pending?.version || 0;
      check(
        version === b.version && b.data?.revision === config.revision,
        'Нұсқа өзгерді. Бетті жаңартыңыз',
        409,
      );
      const next = validate(b.data, store.paths);
      if (!admin) next.settings = pending ? JSON.parse(pending.content).settings : config.settings;
      if (b.publish) {
        allow(admin);
        store.transaction(() => {
          store.saveConfig(next, user, {publish:true});
          db.exec('DELETE FROM draft');
        });
      } else {
        db.prepare('INSERT OR REPLACE INTO draft VALUES(1,?,?)').run(version + 1, JSON.stringify(next));
        audit(db, user, 'Жоба сақталды');
      }
      return { ok: true };
    }
    case 'POST /api/restore': {
      allow(admin);
      const row = db.prepare('SELECT snapshot FROM versions WHERE id=?').get(count(b.id));
      check(
        row?.snapshot && config.revision === b.revision && (draft()?.version || 0) === b.version,
        'Нұсқа өзгерді',
        409,
      );
      const previous = JSON.parse(row.snapshot);
      for (const v of previous.studio?.items ?? []) {
        const now = config.studio?.items.find((x) => x.item === v.item);
        if (now) v.stock = now.stock;
      }
      previous.revision = config.revision;
      db.prepare('INSERT OR REPLACE INTO draft VALUES(1,?,?)').run(b.version + 1, JSON.stringify(previous));
      audit(db, user, 'Жобаға қайтарылды #' + b.id);
      return { ok: true };
    }
    case 'POST /api/worker': {
      allow(admin);
      const name = str(b.name, 50);
      check(/^[\p{L}\d_.-]{2,50}$/u.test(name) && name.toLowerCase() !== 'admin');
      if (b.remove) db.prepare('DELETE FROM workers WHERE name=?').run(name);
      else {
        check(
          Object.hasOwn(roles, b.role) &&
            typeof b.password === 'string' &&
            b.password.trim().length >= 10 &&
            b.password.length <= 128,
        );
        const salt = randomBytes(16).toString('hex');
        check(!db.prepare('SELECT name FROM workers WHERE name=?').get(name), 'Бұл логин бар');
        db.prepare('INSERT INTO workers VALUES(?,?,?,?)').run(
          name,
          b.role,
          salt,
          scryptSync(b.password, salt, 64),
        );
      }
      db.prepare('DELETE FROM sessions WHERE hash IN (SELECT session FROM operators WHERE name=?)').run(name);
      audit(db, user, (b.remove ? 'Қызметкер өшірілді · ' : 'Қызметкер қосылды · ') + name);
      return { ok: true };
    }
    case 'GET /api/orders': {
      allow(user.role !== 'content');
      return db
        .prepare(
          "SELECT id,at,version,json_remove(content,'$.preview') AS content FROM orders ORDER BY at DESC",
        )
        .all()
        .map((x) => {
          const o = JSON.parse(x.content);
          if (!admin && user.role !== 'manager')
            for (const field of ['name', 'phone', 'city', 'school', 'grade', 'note']) delete o[field];
          if (['designer', 'production'].includes(user.role)) {
            delete o.paid;
            delete o.amount;
          }
          if (user.role === 'finance') {
            delete o.design;
            delete o.comment;
          }
          delete o.preview;
          return { id: x.id, at: x.at, version: x.version, ...o };
        });
    }
    case 'GET /api/preview': {
      allow(admin || ['manager', 'designer', 'production'].includes(user.role));
      const row = db.prepare('SELECT content FROM orders WHERE id=?').get(b.id);
      check(row);
      return { preview: JSON.parse(row.content).preview };
    }
    case 'POST /api/orders': {
      allow(admin || user.role === 'manager');
      const result = newOrder(store, b, true);
      audit(db, user, 'Тапсырыс қосылды · ' + result.id.slice(0, 8));
      return result;
    }
    case 'PATCH /api/orders': {
      allow(user.role !== 'content');
      const row = db.prepare('SELECT * FROM orders WHERE id=?').get(str(b.id));
      check(row && row.version === b.version, 'Тапсырыс өзгерді. Бетті жаңартыңыз', 409);
      const o = JSON.parse(row.content);
      if (user.role !== 'finance') {
        o.stage = count(b.stage, stages.length - 1);
        o.comment = str(b.comment, 1200);
      }
      if (admin || ['manager', 'finance'].includes(user.role)) o.paid = count(b.paid, o.amount);
      const reserve = o.stage >= 1 && o.stage <= 5;
      const variant = config.studio?.items.find((p) => p.item === o.item);
      store.transaction(() => {
        if (variant && reserve !== Boolean(o.reserved)) {
          if (reserve) check(variant.stock >= o.qty, 'Қоймада жеткіліксіз');
          const delta = reserve ? -o.qty : o.qty;
          variant.stock += delta;
          o.reserved = reserve;
          store.saveConfig(config, user, {stock:{item:o.item,delta}});
        }
        db.prepare('UPDATE orders SET content=?,version=version+1 WHERE id=?').run(JSON.stringify(o), b.id);
        audit(db, user, 'Тапсырыс · ' + b.id.slice(0, 8) + ' · ' + stages[o.stage]);
      });
      return { ok: true };
    }
    default:
      check(false, 'Табылмады', 404);
  }
}
