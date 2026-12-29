import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import test from 'node:test';
import { start } from '../server.mjs';

const id = () => randomBytes(16).toString('hex');
const json = (body, method = 'POST') => ({
  method, headers: { 'content-type': 'application/json' }, body: JSON.stringify(body),
});
const event = (type, details) => ({
  id: id(), type, at: new Date().toISOString(), lang: 'kk', version: '1.1.3+11', ...details,
});

async function fixture(t) {
  const parent = resolve(tmpdir());
  const dataDir = mkdtempSync(join(parent, 'golenta-test-'));
  const open = () => start({ adminPort: 0, appPort: 0, dataDir });
  let server = await open();
  t.after(async () => {
    await server.close();
    assert.equal(dirname(dataDir), parent);
    assert.ok(dataDir.startsWith(join(parent, 'golenta-test-')));
    rmSync(dataDir, { recursive: true, force: true });
  });
  const path = join(dataDir, 'password.txt');
  const password = readFileSync(path, 'utf8');
  const admin = (url, init) => fetch(server.admin + url, init);
  const app = (url, init) => fetch(server.app + url, init);
  return {
    app, admin, password, path,
    async restart() { await server.close(); server = await open(); },
    async login(value = password) {
      const result = await admin('/api/login', json({ password: value }));
      assert.equal(result.status, 200);
      const header = result.headers.get('set-cookie');
      assert.match(header, /Path=\/; HttpOnly; SameSite=Strict/);
      const cookie = header.split(';')[0];
      return (url, init = {}) => admin(url, { ...init, headers: { ...init.headers, cookie } });
    },
  };
}

test('public and private endpoints, origin checks, login, rotation and logout', async t => {
  const f = await fixture(t);
  assert.equal((await f.app('/api/config')).status, 404);
  assert.equal((await f.app('/api/session')).status, 404);
  assert.equal((await f.app('/')).status, 404);
  assert.equal((await f.admin('/.local/password.txt')).status, 404);
  assert.equal((await f.admin('/api/config')).status, 401);
  assert.deepEqual(await (await f.admin('/api/session')).json(), { authenticated: false });
  assert.equal((await f.admin('/api/login', json({ password: 'invalid' }))).status, 401);
  const first = await f.login();
  const other = await f.login();
  assert.equal((await first('/api/session', { headers: { origin: 'https://example.org' } })).status, 403);
  assert.equal((await first('/api/stats?days=90')).status, 400);
  assert.deepEqual(await (await first('/api/session')).json(), { authenticated: true });
  const newPassword = id();
  assert.equal((await first('/api/password', json({ currentPassword: 'incorrect', newPassword }))).status, 400);
  assert.equal((await first('/api/password', json({ currentPassword: f.password, newPassword }))).status, 200);
  assert.equal(existsSync(f.path), false);
  assert.equal((await other('/api/config')).status, 401);
  assert.equal((await first('/api/config')).status, 200);
  await f.restart();
  assert.equal(existsSync(f.path), false);
  assert.equal((await first('/api/logout', json({}))).status, 200);
  assert.equal((await first('/api/config')).status, 401);
  assert.equal((await f.admin('/api/login', json({ password: f.password }))).status, 401);
  await f.login(newPassword);
});

test('content validation, hidden items, ETag, atomic changes and revisions survive a restart', async t => {
  const f = await fixture(t);
  const admin = await f.login();
  const config = await (await admin('/api/config')).json();
  const original = await f.app('/api/app/config');
  assert.ok(config.products.length > 0);
  assert.equal((await f.app('/api/app/config', { headers: { 'if-none-match': original.headers.get('etag') } })).status, 304);
  const save = data => admin('/api/config', json(data, 'PUT'));
  const row = config.products[0];
  assert.equal((await save({ ...config, products: [row, row] })).status, 400);
  assert.equal((await save({ ...config, products: [{ ...row, price: -2 }] })).status, 400);
  assert.equal((await save({ ...config, products: [{ ...row, image: 'not-an-image' }] })).status, 400);
  row.visible = false;
  config.promos[0].visible = false;
  config.settings.scarfPrice += 10;
  const persisted = await (await save(config)).json();
  assert.equal(persisted.revision, config.revision + 1);
  assert.equal((await save(config)).status, 409);
  await f.restart();
  const updated = await (await f.app('/api/app/config')).json();
  assert.equal(updated.settings.scarfPrice, config.settings.scarfPrice);
  assert.ok(!updated.products.some(item => item.id === row.id));
  assert.ok(!updated.promos.some(item => item.id === config.promos[0].id));
  assert.deepEqual(await (await admin('/api/config')).json(), persisted);
});

test('uploaded image preview is only visible to the admin until published', async t => {
  const f = await fixture(t);
  const admin = await f.login();
  const bytes = readFileSync(new URL('../../go_lenta_app/assets/img/fabric-style.webp', import.meta.url));
  const upload = body => admin('/api/images', { method: 'POST', headers: { 'content-type': 'image/webp' }, body });
  assert.equal((await upload(Buffer.from('not an image'))).status, 400);
  const { image } = await (await upload(bytes)).json();
  assert.match(image, /^\/uploads\/[0-9a-f]{64}\.webp$/);
  assert.equal((await (await upload(bytes)).json()).image, image);
  const library = await (await admin('/api/images')).json();
  assert.equal(library.images.filter(path => path === image).length, 1);
  assert.equal((await f.app(image)).status, 404);
  assert.equal((await f.admin(image)).status, 404);
  assert.equal((await admin(image)).status, 200);
  const config = await (await admin('/api/config')).json();
  config.products[0].image = image;
  assert.equal((await admin('/api/config', json(config, 'PUT'))).status, 200);
  assert.deepEqual(Buffer.from(await (await f.app(image)).arrayBuffer()), bytes);
});

test('real analytics count unique installs, deduplicate retries and preserve inquiry state', async t => {
  const f = await fixture(t);
  const admin = await f.login();
  const stats = async days => (await admin('/api/stats?days=' + days)).json();
  const send = (installId, events) => f.app('/api/app/events', json({ installId, events }));
  const a = id(), b = id();
  const empty = await stats(7);
  assert.equal(empty.totalUsers, 0);
  assert.equal(empty.daily.length, 7);
  const itemId = 'fab-style';
  const opened = event('open');
  const chat = event('whatsapp', { itemId, quantity: 3, amount: 11370 });
  const batch = [opened, event('designer'), event('view', { itemId }), chat];
  assert.equal((await send(a, [opened, event('unsupported')])).status, 400);
  assert.equal((await stats(14)).totalUsers, 0);
  assert.equal((await send(a, batch)).status, 200);
  assert.equal((await send(a, batch)).status, 200);
  const early = new Date(Date.now() - 10 * 86_400_000).toISOString();
  await send(a, [event('open', { at: early, lang: 'ru' })]);
  await send(b, [event('open'), event('view', { itemId })]);
  const week = await stats(7);
  assert.equal(week.totalUsers, 2);
  assert.equal(week.newUsers, 1);
  assert.equal(week.activeUsers, 2);
  assert.equal(week.opens, 2);
  assert.equal(week.views, 2);
  assert.equal(week.designers, 1);
  assert.equal(week.whatsapp, 1);
  assert.equal(week.recent.length, 6);
  assert.ok(week.recent.every(e => e.userId.length === 12));
  assert.equal(week.daily.reduce((count, d) => count + d.opens, 0), week.opens);
  assert.deepEqual(week.popular, [{ itemId, views: 2, whatsapp: 1 }]);
  const user = week.users.find(person => person.id === a.slice(0, 12));
  assert.equal(user.firstSeen, early);
  assert.equal(user.lang, 'kk');
  assert.equal(user.opens, 2);
  const month = await stats(30);
  assert.equal(month.daily.length, 30);
  assert.equal(month.opens, 3);
  assert.equal(month.newUsers, 2);
  assert.equal(month.inquiries[0].status, 'new');
  const update = (eventId, status) => admin('/api/inquiries/' + eventId, json({ status }, 'PATCH'));
  assert.equal((await update(chat.id, 'invalid')).status, 400);
  assert.equal((await update(opened.id, 'done')).status, 404);
  assert.equal((await update(chat.id, 'processing')).status, 200);
  await send(a, [chat]);
  await f.restart();
  const { inquiries } = await stats(14);
  assert.equal(inquiries.length, 1);
  assert.equal(inquiries[0].status, 'processing');
});

test('login attempts are rate-limited', async t => {
  const f = await fixture(t);
  for (let i = 0; i < 12; i++) {
    const result = await f.admin('/api/login', json({ password: 'incorrect' }));
    assert.equal(result.status, 401);
  }
  assert.equal((await f.admin('/api/login', json({ password: 'incorrect' }))).status, 429);
});

test('studio draft, publish, quote, CRM, restore and restricted staff access',async t=>{
  const f=await fixture(t),admin=await f.login();
  const state=async()=> (await admin('/api/studio')).json();
  const data=(await state()).config;
  data.studio={app:{crm:true,shipping:200},items:[{item:data.products.find(p=>p.visible).id,stock:20}],rules:[{code:'SALE',min:10,percent:10}]};
  const save=(version,publish)=>admin('/api/studio',json({version,data,publish},'PUT'));
  assert.equal((await save(0,false)).status,200);
  assert.equal((await (await f.app('/api/app/config')).json()).studio,undefined);
  assert.equal((await save(0,true)).status,409);
  assert.equal((await save(1,true)).status,200);
  const published=(await state()).config;
  const p=published.products.find(p=>p.visible);
  const order={id:id(),name:'Тест',phone:'70000000000',city:'Алматы',item:p.id,qty:10,code:'sale',revision:published.revision,amount:1};
  assert.equal((await f.app('/api/app/orders',json(order))).status,409);
  order.amount=Math.round(p.price*.9)*10+200;
  for(let i=0;i<2;i++)assert.equal((await f.app('/api/app/orders',json(order))).status,200);
  const rows=await (await admin('/api/orders')).json();
  assert.equal(rows.length,1);
  assert.equal((await admin('/api/orders',json({...rows[0],stage:2,paid:100},'PATCH'))).status,200);
  assert.equal((await admin('/api/orders',json(rows[0],'PATCH'))).status,409);
  assert.equal((await state()).config.studio.items[0].stock,10);
  assert.equal((await admin('/api/orders',json({id:rows[0].id,stage:6,paid:0,version:2},'PATCH'))).status,200);
  assert.equal((await state()).config.studio.items[0].stock,20);
  const person={name:'testuser',role:'production',password:id()};
  assert.equal((await admin('/api/worker',json(person))).status,200);
  const session=await f.admin('/api/login',json({...person,name:' '+person.name+' '}));
  const headers={cookie:session.headers.get('set-cookie').split(';')[0]};
  assert.equal((await f.admin('/api/config',{headers})).status,403);
  const [limited]=await (await f.admin('/api/orders',{headers})).json();
  assert.equal(limited.phone,undefined);
  assert.equal(limited.amount,undefined);
  await admin('/api/worker',json({name:person.name,remove:true}));
  assert.equal((await f.admin('/api/orders',{headers})).status,401);
  const snap=(await state()).history.findLast(h=>h.restore);
  assert.equal((await admin('/api/restore',json({id:snap.id,revision:(await state()).config.revision,version:0}))).status,200);
  assert.equal((await state()).draft.studio,undefined);
  assert.equal((await f.app('/api/orders')).status,404);
});

test('saved drafts retain edits through stock changes and independent dashboard updates', async t => {
  const f = await fixture(t);
  const admin = await f.login();
  const state = async () => (await admin('/api/studio')).json();
  const save = (data, version, publish) => admin('/api/studio', json({data, version, publish}, 'PUT'));
  const seed = (await state()).config;
  const item = seed.products[0];
  seed.studio = {app:{crm:true}, items:[{item:item.id, stock:10}]};
  assert.equal((await save(seed, 0, true)).status, 200);
  const edit = (await state()).config;
  edit.products[0].titleKk = 'Жаңа атау';
  assert.equal((await save(edit, 0, false)).status, 200);
  const order = {id:id(), name:'Тест', phone:'70000000000', item:item.id,
    qty:7, amount:7*item.price, revision:edit.revision};
  const send = body => f.app('/api/app/orders', json(body));
  assert.equal((await send(order)).status, 200);
  const patch = (stage, version) => admin('/api/orders', json({id:order.id, paid:0, stage, version}, 'PATCH'));
  assert.equal((await patch(1, 1)).status, 200);
  assert.equal((await send(order)).status, 200);
  assert.equal((await send({...order, name:'Басқа'})).status, 409);
  assert.equal((await save(edit, 1, true)).status, 409);
  const reserved = await state();
  assert.equal(reserved.draft.studio.items[0].stock, 3);
  assert.equal(reserved.draft.revision, reserved.config.revision);
  reserved.config.products[1].titleKk = 'Екінші атау';
  delete reserved.config.studio; // Existing dashboard clients omit the Studio fields.
  assert.equal((await admin('/api/config', json(reserved.config, 'PUT'))).status, 200);
  const current = await state();
  assert.equal(current.draft.products[0].titleKk, 'Жаңа атау');
  assert.equal(current.draft.products[1].titleKk, 'Екінші атау');
  assert.equal((await save(current.draft, current.version, true)).status, 200);
  assert.equal((await state()).config.studio.items[0].stock, 3);
  assert.equal((await patch(6, 2)).status, 200);
  assert.equal((await state()).config.studio.items[0].stock, 10);
});
