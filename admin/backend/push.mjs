import { createHash } from 'node:crypto';
import { active } from '../public/schema.js';
import { audit } from './studio.mjs';

export async function startPush(store) {
  if (store.paths.demo || process.env.GO_LENTA_PUSH !== '1' || !process.env.GOOGLE_APPLICATION_CREDENTIALS)
    return async () => {};
  const { initializeApp, applicationDefault, deleteApp } = await import('firebase-admin/app');
  const { getMessaging } = await import('firebase-admin/messaging');
  const app = initializeApp({ credential: applicationDefault() }, 'golenta-' + Date.now());
  const messaging = getMessaging(app);
  const db = store.db;
  db.exec('CREATE TABLE IF NOT EXISTS deliveries(id TEXT PRIMARY KEY, at TEXT)');
  let closed = false,
    pending;
  async function send() {
    const cfg = store.getConfig().studio;
    if (!cfg) return;
    for (const row of cfg.notices.filter((r) => r.kind === 'Push' && active(r) && r.from)) {
      for (const lang of ['kk', 'ru']) {
        if (closed) return;
        const id = createHash('sha256')
          .update(JSON.stringify([lang, row]))
          .digest('hex');
        if (db.prepare('SELECT 1 FROM deliveries WHERE id=?').get(id)) continue;
        const city = row.city ? '-' + Buffer.from(row.city.trim().toLowerCase()).toString('base64url') : '';
        await messaging.send({
          topic: 'go-' + lang + city,
          notification: { title: cfg.app.brand || 'GO LENTA', body: row[lang] },
          data: { item: row.item },
        });
        db.prepare('INSERT INTO deliveries VALUES(?,?)').run(id, new Date().toISOString());
        audit(db, { name: 'FCM' }, 'Push · ' + lang + ' · ' + row.from);
      }
    }
  }
  const timer = setInterval(() => {
    if (!pending)
      pending = send()
        .catch((err) => console.warn('FCM', err.code))
        .finally(() => (pending = null));
  }, 30000);
  store.push = true;
  return async () => {
    closed = true;
    clearInterval(timer);
    await pending;
    await deleteApp(app);
  };
}
