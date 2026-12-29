import {init,validate,audit} from './studio.mjs';
import { DatabaseSync } from 'node:sqlite';
import { mkdirSync, readFileSync, writeFileSync, unlinkSync, existsSync } from 'node:fs';
import { join } from 'node:path';
import { randomBytes, scryptSync, timingSafeEqual, createHash } from 'node:crypto';
import { isDeepStrictEqual as equal } from 'node:util';
import { check, validateBatch, validateConfig } from './validation.mjs';

const dayFormatter = new Intl.DateTimeFormat('sv-SE', {
  timeZone: 'Asia/Almaty', year: 'numeric', month: '2-digit', day: '2-digit',
});
const localDay = date => dayFormatter.format(new Date(date));
const token = bytes => randomBytes(bytes).toString('hex');
const digest = value => createHash('sha256').update(value).digest('hex');
const metrics = `count(DISTINCT installId) activeUsers,
  count(*) FILTER (WHERE type='open') opens, count(*) FILTER (WHERE type='view') views,
  count(*) FILTER (WHERE type='designer') designers, count(*) FILTER (WHERE type='whatsapp') whatsapp`;

// The main editor publishes immediately. Carry unrelated changes into a saved
// Studio draft, leaving overlapping edits stale for explicit review in Studio.
function advanceDraft(db, old, next, stock) {
  const row = db.prepare('SELECT content FROM draft WHERE id=1').get();
  if (!row) return;
  const draft = JSON.parse(row.content);
  if (draft.revision !== old.revision) return;
  if (stock) {
    const option = draft.studio?.items.find(o => o.item === stock.item);
    if (!option) return;
    option.stock += stock.delta;
    if (option.stock < 0 || option.stock > 100_000_000) return;
  } else {
    for (const key of ['products', 'promos', 'settings', 'studio']) {
      if (equal(old[key], next[key]) || equal(draft[key], next[key])) continue;
      if (equal(draft[key], old[key])) {
        draft[key] = next[key];
        continue;
      }
      if (key !== 'products' && key !== 'promos') return;
      const previous = old[key];
      if (previous.length !== next[key].length) return;
      const byId = new Map(draft[key].map(p => [p.id, p]));
      for (const [i, p] of next[key].entries()) {
        const base = previous[i];
        if (base.id !== p.id) return;
        const target = byId.get(p.id);
        if (equal(p, base) || equal(p, target)) continue;
        if (!equal(base, target)) return;
        Object.assign(target, p);
      }
    }
  }
  draft.revision = next.revision;
  db.prepare('UPDATE draft SET version=version+1, content=? WHERE id=1').run(JSON.stringify(draft));
}

export class Store {
  constructor(paths) {
    this.paths = paths;
    mkdirSync(join(paths.data, 'uploads'), { recursive: true, mode: 0o700 });
    this.passwordFile = join(paths.data, 'password.txt');
    this.db = new DatabaseSync(join(paths.data, 'go-lenta.sqlite'));
    if (paths.cloud) {
      this.db.exec('CREATE TABLE IF NOT EXISTS media(path TEXT PRIMARY KEY)');
      paths.fileExists = path => path.startsWith('/uploads/')
        ? Boolean(this.db.prepare('SELECT 1 FROM media WHERE path=?').get(path))
        : paths.bundled.includes(path);
    }
    this.db.exec(`
      PRAGMA busy_timeout=4000;
      PRAGMA journal_mode=WAL;
      CREATE TABLE IF NOT EXISTS config(id INTEGER PRIMARY KEY CHECK(id=1), revision INTEGER, content TEXT);
      CREATE TABLE IF NOT EXISTS credentials(id INTEGER PRIMARY KEY CHECK(id=1), salt TEXT, hash BLOB);
      CREATE TABLE IF NOT EXISTS sessions(hash TEXT PRIMARY KEY, expires INTEGER);
      CREATE TABLE IF NOT EXISTS events(
        id TEXT PRIMARY KEY, installId TEXT, type TEXT, at TEXT, day TEXT,
        itemId TEXT, quantity INTEGER, amount INTEGER, status TEXT DEFAULT 'new'
      );
      CREATE INDEX IF NOT EXISTS events_day ON events(day);
      CREATE INDEX IF NOT EXISTS events_type_time ON events(type, at);
      CREATE TABLE IF NOT EXISTS installs(
        id TEXT PRIMARY KEY, firstSeen TEXT, firstDay TEXT, lastSeen TEXT,
        lang TEXT, version TEXT, opens INTEGER
      );
      CREATE INDEX IF NOT EXISTS installs_day ON installs(firstDay);
    `);
    init(this.db);
    if (!this.db.prepare('SELECT 1 FROM config').get()) {
      const config = validateConfig(JSON.parse(readFileSync(paths.seed, 'utf8').replace(/^\uFEFF/, '')), paths);
      this.db.prepare('INSERT OR IGNORE INTO config VALUES (1, ?, ?)').run(config.revision, JSON.stringify(config));
    }
    if (!this.db.prepare('SELECT 1 FROM credentials').get()) {
      // Never log a password. The one-time file is removed after the first change.
      if (paths.cloud) {
        const [salt, hash] = (paths.bootstrap || '').trim().split('.');
        check(/^[a-f0-9]{32}$/.test(salt) && /^[a-f0-9]{128}$/.test(hash), 'Баптау қажет', 503);
        this.db.prepare('INSERT INTO credentials VALUES(1, ?, ?)').run(salt, Buffer.from(hash, 'hex'));
      } else {
        if (!existsSync(this.passwordFile)) {
          writeFileSync(this.passwordFile, randomBytes(18).toString('base64url'), { flag: 'wx', mode: 0o600 });
        }
        this.setPassword(readFileSync(this.passwordFile, 'utf8').trim());
      }
    }
    this.db.prepare('DELETE FROM sessions WHERE expires <= ?').run(Date.now());
  }

  setPassword(password, session = '') {
    check(typeof password === 'string' && password.trim().length >= 10 && password.length <= 128,
      'Құпиясөз 10–128 таңбадан тұруы керек');
    const salt = token(16);
    const hash = scryptSync(password, salt, 64);
    this.transaction(() => {
      this.db.prepare('INSERT OR REPLACE INTO credentials VALUES(1, ?, ?)').run(salt, hash);
      this.db.prepare('DELETE FROM sessions WHERE hash != ?').run(session);
    });
    if (session && existsSync(this.passwordFile)) unlinkSync(this.passwordFile);
  }

  verifyPassword(password, status = 401) {
    const { salt, hash } = this.db.prepare('SELECT salt, hash FROM credentials').get();
    check(typeof password === 'string' && password.length <= 128
      && timingSafeEqual(hash, scryptSync(password, salt, 64)), 'Құпиясөз дұрыс емес', status);
  }

  login() {
    const value = token(32);
    this.db.prepare('DELETE FROM sessions WHERE expires <= ?').run(Date.now());
    this.db.prepare('INSERT INTO sessions VALUES (?, ?)').run(digest(value), Date.now() + 43_200_000);
    return value;
  }

  session(cookie = '') {
    const value = (this.paths.demo ? /(?:^|;\s*)go_lenta_demo=([0-9a-f]{64})(?:;|$)/ : /(?:^|;\s*)go_lenta_session=([0-9a-f]{64})(?:;|$)/).exec(cookie)?.[1];
    if (!value) return null;
    return this.db.prepare('SELECT hash FROM sessions WHERE hash=? AND expires>?')
      .get(digest(value), Date.now())?.hash;
  }

  logout(session) {
    this.db.prepare('DELETE FROM sessions WHERE hash=?').run(session);
  }

  getConfig(visible = false) {
    const config = JSON.parse(this.db.prepare('SELECT content FROM config').get().content);
    if (visible) {
      config.products = config.products.filter(item => item.visible);
      config.promos = config.promos.filter(item => item.visible);
    }
    return config;
  }

  saveConfig(body, user = {name:'Admin'}, {publish = false, stock} = {}) {
    const old=this.getConfig();
    const data=validate(body,this.paths);
    if (!publish && old.studio && !body.studio) data.studio=old.studio;
    const revision = data.revision++;
    const result = this.db.prepare('UPDATE config SET revision=?, content=? WHERE revision=?')
      .run(data.revision, JSON.stringify(data), revision);
    check(result.changes, 'Деректер өзгерді. Бетті жаңартып, қайта сақтаңыз', 409);
    if (!publish) advanceDraft(this.db, old, data, stock);
    audit(this.db,user,'Жарияланды · v'+data.revision,old);
    return data;
  }

  transaction(callback) {
    this.db.exec('BEGIN IMMEDIATE');
    try {
      const result = callback();
      this.db.exec('COMMIT');
      return result;
    } catch (error) {
      this.db.exec('ROLLBACK');
      throw error;
    }
  }

  record(body) {
    const batch = validateBatch(body);
    const insert = this.db.prepare(`INSERT INTO events (id, installId, type, at, day, itemId, quantity, amount)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(id) DO NOTHING`);
    // Replayed offline batches may arrive out of chronological order.
    const install = this.db.prepare(`INSERT INTO installs VALUES (?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(id) DO UPDATE SET
      firstSeen=min(firstSeen,excluded.firstSeen), firstDay=min(firstDay,excluded.firstDay),
      lang=CASE WHEN excluded.lastSeen>=lastSeen THEN excluded.lang ELSE lang END,
      version=CASE WHEN excluded.lastSeen>=lastSeen THEN excluded.version ELSE version END,
      lastSeen=max(lastSeen,excluded.lastSeen), opens=opens+excluded.opens`);
    this.transaction(() => {
      for (const e of batch) {
        const day = localDay(e.at);
        const result = insert.run(e.id, e.installId, e.type, e.at, day, e.itemId, e.quantity, e.amount);
        if (result.changes) {
          install.run(e.installId, e.at, day, e.at, e.lang, e.version, Number(e.type === 'open'));
        }
      }
    });
  }

  setStatus(id, status) {
    check(['new', 'processing', 'done', 'cancelled'].includes(status));
    const result = this.db.prepare("UPDATE events SET status=? WHERE id=? AND type='whatsapp'").run(status, id);
    check(result.changes, 'Өтінім табылмады', 404);
  }

  stats(days) {
    check([7, 14, 30].includes(days), '7, 14 немесе 30 күнді таңдаңыз');
    const today = localDay(Date.now());
    const dates = Array.from({ length: days }, (_, i) =>
      new Date(Date.parse(today) - 86_400_000 * (days - i - 1)).toISOString().slice(0, 10));
    const range = [dates[0], today];
    const { totalUsers, newUsers } = this.db.prepare(`SELECT count(*) totalUsers,
      count(*) FILTER (WHERE firstDay BETWEEN ? AND ?) newUsers FROM installs`).get(...range);
    const totals = this.db.prepare(`SELECT ${metrics} FROM events WHERE day BETWEEN ? AND ?`).get(...range);
    const activity = this.db.prepare(`SELECT day, ${metrics} FROM events WHERE day BETWEEN ? AND ?
      GROUP BY day`).all(...range);
    const installs = this.db.prepare(`SELECT firstDay, count(*) n FROM installs
      WHERE firstDay BETWEEN ? AND ? GROUP BY firstDay`).all(...range);
    const daily = dates.map(date => {
      const { day, ...counts } = activity.find(row => row.day === date) || {};
      return { date, newUsers: installs.find(row => row.firstDay === date)?.n || 0,
        activeUsers: 0, opens: 0, views: 0, designers: 0, whatsapp: 0, ...counts };
    });
    const users = this.db.prepare(`SELECT substr(id, 1, 12) id, firstSeen, lastSeen, opens, lang, version
      FROM installs ORDER BY lastSeen DESC, firstSeen DESC`).all();
    const inquiries = this.db.prepare(`SELECT id, at, itemId, quantity, amount, status
      FROM events WHERE type='whatsapp' ORDER BY at DESC`).all();
    const popular = this.db.prepare(`SELECT itemId, count(*) FILTER (WHERE type='view') views,
      count(*) FILTER (WHERE type='whatsapp') whatsapp FROM events
      WHERE day BETWEEN ? AND ? AND type IN ('view','whatsapp') GROUP BY itemId
      ORDER BY views DESC, whatsapp DESC, itemId`).all(...range);
    const recent = this.db.prepare(`SELECT type, at, itemId, substr(installId,1,12) userId
      FROM events WHERE day BETWEEN ? AND ? ORDER BY at DESC, rowid DESC LIMIT 20`).all(...range);
    return { totalUsers, newUsers, ...totals, daily, users, inquiries, popular, recent };
  }
}
