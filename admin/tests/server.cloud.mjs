import assert from 'node:assert/strict';
import {randomBytes, scryptSync} from 'node:crypto';
import {readdirSync, readFileSync} from 'node:fs';
import {join} from 'node:path';
import test from 'node:test';
import {fileURLToPath} from 'node:url';
import {dispatch} from '../backend/cloud.mjs';

const id = () => randomBytes(16).toString('hex');
const app = fileURLToPath(new URL('../../go_lenta_app/', import.meta.url));
const seed = fileURLToPath(new URL('../seed.json', import.meta.url));
const bundled = readdirSync(join(app, 'assets/img')).map(file => 'assets/img/' + file);

// Only the in-memory object store survives between dispatch calls.
async function fixture() {
  const salt = id(), password = id();
  const bootstrap = salt + '.' + scryptSync(password, salt, 64).toString('hex');
  const media = new Map(), conflict = new Error('ETag changed');
  let snapshot;
  const cloud = {
    retries: 0,
    load: async () => snapshot,
    async save(bytes, etag) {
      if (etag !== snapshot?.etag) {
        this.retries++;
        throw conflict;
      }
      snapshot = {bytes: Buffer.from(bytes), etag: id()};
    },
    conflict: error => error === conflict,
    get: async file => media.get(file),
    put: async (file, bytes) => media.set(file, Buffer.from(bytes)),
  };
  const request = (url, cookie, body, method = body ? 'POST' : 'GET') => dispatch({
    url, method,
    headers: {host: 'test.invalid', cookie, 'content-type': Buffer.isBuffer(body) ? 'image/webp' : 'application/json'},
    payload: !body || Buffer.isBuffer(body) ? body : Buffer.from(JSON.stringify(body)),
  }, {cloud, bootstrap, app, seed, bundled});
  const login = await request('/api/login', undefined, {password});
  assert.equal(login.status, 200);
  assert.match(login.headers['Set-Cookie'], /HttpOnly; SameSite=Strict; Secure/);
  const cookie = login.headers['Set-Cookie'].split(';')[0];
  return {cloud, request, admin: (url, body, method) => request(url, cookie, body, method)};
}

test('cloud sessions and media survive fresh invocations, and logout revokes access', async () => {
  const {admin, request} = await fixture();
  assert.equal((await request('/api/config')).status, 401);
  assert.equal(JSON.parse((await admin('/api/session')).body).authenticated, true);
  const bytes = readFileSync(join(app, 'assets/img/fabric-style.webp'));
  const {image} = JSON.parse((await admin('/api/images', bytes)).body);
  assert.ok(JSON.parse((await admin('/api/images')).body).images.includes(image));
  assert.equal((await request(image)).status, 404);
  assert.deepEqual((await admin(image)).body, bytes);
  const config = JSON.parse((await admin('/api/config')).body);
  config.products[0].image = image;
  assert.equal((await admin('/api/config', config, 'PUT')).status, 200);
  assert.equal(JSON.parse((await request('/api/app/config')).body).products[0].image, image);
  assert.deepEqual((await request(image)).body, bytes);
  assert.equal((await admin('/api/logout', {})).status, 200);
  assert.equal((await admin('/api/config')).status, 401);
});

test('concurrent cloud event writes retry stale snapshots without losing or duplicating events', async () => {
  const {admin, request, cloud} = await fixture();
  const batch = () => ({
    installId: id(),
    events: [{id: id(), type: 'open', at: new Date().toISOString(), lang: 'kk', version: '1.1.3+11'}],
  });
  const send = body => request('/api/app/events', undefined, body);
  const first = batch();
  const responses = await Promise.all([send(first), send(batch())]);
  assert.deepEqual(responses.map(r => r.status), [200, 200]);
  assert.equal(cloud.retries, 1);
  assert.equal((await send(first)).status, 200);
  const stats = JSON.parse((await admin('/api/stats?days=7')).body);
  assert.equal(stats.totalUsers, 2);
  assert.equal(stats.opens, 2);
});
