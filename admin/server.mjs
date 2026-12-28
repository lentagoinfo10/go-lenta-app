import { createServer } from 'node:http';
import { createHash } from 'node:crypto';
import { readFile, readdir, writeFile } from 'node:fs/promises';
import { join, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Store } from './backend/store.mjs';
import { check, HttpError, validateImage, assetPattern, uploadPattern } from './backend/validation.mjs';

const root = fileURLToPath(new URL('.', import.meta.url));
const mime = {
  '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
  '.html': 'text/html; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.png': 'image/png', '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg', '.webp': 'image/webp', '.ico': 'image/x-icon',
};
const ok = { ok: true };
// The image picker previews unpublished /uploads/... on this origin too.
const cookie = 'Path=/; HttpOnly; SameSite=Strict';
const mb = 1024 * 1024;

function json(res, object, status = 200) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(object));
}

async function read(req, max) {
  const chunks = [];
  let length = 0;
  check(Number(req.headers['content-length'] || 0) <= max, 'Файл тым үлкен', 413);
  for await (const chunk of req) {
    length += chunk.length;
    check(length <= max, 'Файл тым үлкен', 413);
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

async function jsonBody(req, max = 4096) {
  check(/^application\/json(?:;|$)/i.test(req.headers['content-type'] || ''), 'JSON қажет', 415);
  const data = await read(req, max);
  let value;
  try { value = JSON.parse(data.toString('utf8')); }
  catch { throw new HttpError(400, 'JSON пішімі дұрыс емес'); }
  check(value && typeof value === 'object' && !Array.isArray(value));
  return value;
}

function limiter(limit, duration) {
  let count = 0, reset = 0;
  return () => {
    if (Date.now() >= reset) { count = 0; reset = Date.now() + duration; }
    check(++count <= limit, 'Сұрау тым көп. Кейінірек қайталаңыз', 429);
  };
}

async function sendFile(res, path, cache = 'no-cache') {
  const type = mime[extname(path)];
  check(type, 'Файл табылмады', 404);
  const bytes = await readFile(path);
  res.writeHead(200, { 'Content-Type': type, 'Cache-Control': cache, 'Content-Length': bytes.length });
  res.end(bytes);
}

function guard(req, res) {
  res.setHeader('Content-Security-Policy', "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; object-src 'none'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'");
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('X-Frame-Options', 'DENY');
  res.setHeader('Cross-Origin-Resource-Policy', 'same-origin');
  res.setHeader('Referrer-Policy', 'no-referrer');
  res.setHeader('Cache-Control', 'no-store');
  const { host, origin } = req.headers;
  check(['127.0.0.1', 'localhost'].some(name => host === name + ':' + req.socket.localPort),
    'Мекенжай дұрыс емес', 403);
  check(!origin || origin === 'http://' + host, 'Кіруге рұқсат жоқ', 403);
  check(!req.headers['sec-fetch-site'] || ['same-origin', 'none'].includes(req.headers['sec-fetch-site'])
      || (req.method === 'GET' && req.headers['sec-fetch-mode'] === 'navigate'),
    'Кіруге рұқсат жоқ', 403);
  check(req.url.startsWith('/') && !req.url.startsWith('//') && !req.url.includes('\\'));
  return new URL(req.url, 'http://' + host);
}

function createHandler(store, isAdmin) {
  const { app, data } = store.paths;
  const limitPasswords = limiter(12, 60_000);
  const limitEvents = limiter(600, 60_000);
  const limitRequests = limiter(3000, 60_000);
  return async (req, res) => {
    try {
      const { pathname, searchParams } = guard(req, res);
      limitRequests();
      const route = req.method + ' ' + pathname;
      const file = pathname.slice(1);
      if (['GET', 'HEAD'].includes(req.method)) {
        if (assetPattern.test(file)) return await sendFile(res, join(app, file), 'public, max-age=3600');
        if (uploadPattern.test(pathname)) {
          if (!isAdmin || !store.session(req.headers.cookie)) {
            const cfg = store.getConfig(true);
            check([...cfg.products, ...cfg.promos].some(item => item.image === pathname),
              'Сурет табылмады', 404);
          }
          return await sendFile(res, join(data, file), 'private, max-age=86400');
        }
      }
      if (!isAdmin) {
        if (route === 'GET /api/app/config') {
          const config = store.getConfig(true);
          const tag = '"' + config.revision + '"';
          res.setHeader('ETag', tag);
          if (req.headers['if-none-match'] === tag) return res.writeHead(304).end();
          return json(res, config);
        }
        if (route === 'POST /api/app/events') {
          limitEvents();
          store.record(await jsonBody(req, 128 * 1024));
          return json(res, ok);
        }
        throw new HttpError(404, 'Табылмады');
      }

      if (!pathname.startsWith('/api/')) {
        check(['GET', 'HEAD'].includes(req.method), 'Әдіс қолжетімсіз', 405);
        if (file === 'assets/fonts/Manrope.ttf') return await sendFile(res, join(app, file));
        if (file === 'vendor/lucide.min.js') {
          return await sendFile(res, join(root, 'node_modules/lucide/dist/umd/lucide.min.js'));
        }
        check(!file || /^(?:[\w-]+\/)*[\w.-]+$/.test(file), 'Файл табылмады', 404);
        return await sendFile(res, join(root, 'public', file || 'index.html'));
      }
      const session = store.session(req.headers.cookie);
      if (route === 'GET /api/session') return json(res, { authenticated: Boolean(session) });
      if (route === 'POST /api/login') {
        const { password } = await jsonBody(req);
        limitPasswords();
        store.verifyPassword(password);
        if (session) store.logout(session);
        res.setHeader('Set-Cookie', 'go_lenta_session=' + store.login() + '; Max-Age=43200; ' + cookie);
        return json(res, ok);
      }
      check(session, 'Басқару панеліне кіріңіз', 401);
      switch (route) {
        case 'POST /api/logout':
          await jsonBody(req);
          store.logout(session);
          res.setHeader('Set-Cookie', 'go_lenta_session=; Max-Age=0; ' + cookie);
          return json(res, ok);
        case 'POST /api/password': {
          const { currentPassword, newPassword } = await jsonBody(req);
          limitPasswords();
          store.verifyPassword(currentPassword, 400);
          check(currentPassword !== newPassword, 'Жаңа құпиясөз басқаша болуы тиіс');
          store.setPassword(newPassword, session);
          return json(res, ok);
        }
        case 'GET /api/config': return json(res, store.getConfig());
        case 'PUT /api/config': return json(res, store.saveConfig(await jsonBody(req, 2 * mb)));
        case 'GET /api/stats': return json(res, store.stats(Number(searchParams.get('days') || 7)));
        case 'GET /api/images': {
          const bundled = (await readdir(join(app, 'assets/img'))).map(n => 'assets/img/' + n).filter(p => assetPattern.test(p));
          const uploads = (await readdir(join(data, 'uploads'))).map(n => '/uploads/' + n).filter(p => uploadPattern.test(p));
          return json(res, { images: [...uploads.sort(), ...bundled.sort()] });
        }
        case 'POST /api/images': {
          const bytes = await read(req, 5 * mb);
          const ext = validateImage(bytes, req.headers['content-type']?.split(';')[0]);
          const name = createHash('sha256').update(bytes).digest('hex') + '.' + ext;
          try { await writeFile(join(data, 'uploads', name), bytes, { flag: 'wx', mode: 0o600 }); }
          catch (error) { if (error.code !== 'EEXIST') throw error; }
          return json(res, { image: '/uploads/' + name });
        }
        default: {
          const id = /^PATCH \/api\/inquiries\/([a-f0-9]{32})$/.exec(route)?.[1];
          check(id, 'Табылмады', 404);
          store.setStatus(id, (await jsonBody(req)).status);
          return json(res, ok);
        }
      }
    } catch (error) {
      if (res.headersSent) return res.end();
      if (error instanceof HttpError) return json(res, { error: error.message }, error.status);
      if (error.code === 'ENOENT') return json(res, { error: 'Табылмады' }, 404);
      console.error('GO LENTA server error', error.code || error.name);
      json(res, { error: 'Сервер қатесі' }, 500);
    }
  };
}

export async function start({
  adminPort = Number(process.env.ADMIN_PORT || 8790), appPort = Number(process.env.APP_PORT || 8791),
  dataDir = process.env.GO_LENTA_DATA_DIR || join(root, '.local'),
  seed = join(root, 'seed.json'),
} = {}) {
  const store = new Store({ data: resolve(dataDir), seed, app: resolve(root, '../go_lenta_app') });
  const servers = [];
  const close = async () => {
    await Promise.all(servers.map(server => new Promise(done => {
      server.close(done);
      server.closeAllConnections();
    })));
    store.db.close();
  };
  try {
    for (const [port, isAdmin] of [[adminPort, true], [appPort, false]]) {
      const server = createServer({ requestTimeout: 30_000, headersTimeout: 10_000 }, createHandler(store, isAdmin));
      servers.push(server);
      await new Promise((ok, fail) => server.once('error', fail).listen(port, '127.0.0.1', ok));
    }
    const [admin, app] = servers.map(s => 'http://127.0.0.1:' + s.address().port);
    return { admin, app, close };
  } catch (error) {
    await close();
    throw error;
  }
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const service = await start();
  console.log('GO LENTA Admin', service.admin);
  console.log('GO LENTA App API', service.app);
  process.once('SIGINT', service.close);
  process.once('SIGTERM', service.close);
}
