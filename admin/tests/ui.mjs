import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { chromium } from 'playwright-core';
import { start } from '../server.mjs';

// Never use the running admin, its credentials or its database.
const parent = resolve(tmpdir());
const dataDir = mkdtempSync(join(parent, 'golenta-ui-'));
const id = () => randomBytes(16).toString('hex');
const adminRoutes = [
  'overview', 'analytics', 'users', 'insights', 'orders', 'inquiries', 'finance', 'catalog',
  'accessories', 'categories', 'items', 'products', 'rules', 'promos', 'links', 'notices',
  'app', 'design', 'texts', 'faq', 'media', 'history', 'workers', 'settings',
];
let service, browser;
try {
  service = await start({ adminPort: 0, appPort: 0, dataDir });
  const installId = id();
  const events = ['open', 'view', 'whatsapp'].map(type => ({
    id: id(), type, at: new Date().toISOString(), lang: 'kk', version: '1.1.3+11',
    itemId: type === 'open' ? '' : 'fab-style',
    ...(type === 'whatsapp' ? { quantity: 2, amount: 7580 } : {}),
  }));
  const result = await fetch(service.app + '/api/app/events', {
    method: 'POST', headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ installId, events }),
  });
  assert.equal(result.status, 200);

  const executablePath = process.env.CHROME_PATH || [
    'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
    'C:/Program Files/Google/Chrome/Application/chrome.exe',
    'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
    '/usr/bin/google-chrome','/usr/bin/chromium','/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  ].find(path=>existsSync(path));
  browser = await chromium.launch({executablePath, headless:true});
  const page = await browser.newPage({ viewport: { width: 1440, height: 960 }, acceptDownloads: true });
  await page.clock.install();
  page.setDefaultTimeout(8000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('console', message => { if (message.type() === 'error') errors.push(message.text()); });
  page.on('response', response => {
    if (response.status() >= 400) errors.push(response.status() + ' ' + response.url());
  });
  const ready = () => page.waitForSelector('#main:not([aria-busy=true]) #page > *');
  const routes = () => page.locator('#sidebar [data-route]').evaluateAll(links => links.map(a => a.dataset.route).sort());
  const publicConfig = async () => (await fetch(service.app + '/api/app/config')).json();
  async function login(password, worker = '') {
    await page.fill('#login [name=worker]', worker);
    await page.fill('#login [name=password]', password);
    await page.click('#login [type=submit]');
    await ready();
  }
  async function route(name) {
    if (await page.isVisible('#menu')) await page.click('#menu');
    await page.click('[data-route="' + name + '"]');
    await page.waitForSelector('[data-route="' + name + '"][aria-current="page"]', { state: 'attached' });
    await ready();
    assert.equal(new URL(page.url()).pathname, '/');
  }
  async function csv(selector) {
    const [download] = await Promise.all([page.waitForEvent('download'), page.click(selector)]);
    assert.match(download.suggestedFilename(), /\.csv$/);
    return readFileSync(await download.path(), 'utf8');
  }
  const adminPassword = readFileSync(join(dataDir, 'password.txt'), 'utf8');
  await page.goto(service.admin);
  await login(adminPassword);
  assert.deepEqual(await routes(), [...adminRoutes].sort());
  await route('app');
  await page.waitForSelector('.phone');
  await page.fill('[data-key=brand]','GO TEST');
  await route('texts');
  await route('app');
  assert.equal(await page.inputValue('[data-key=brand]'), 'GO TEST');
  await page.click('#save');
  await page.waitForSelector('#dirty:text-is("Жоба · 1")');
  assert.equal((await publicConfig()).studio, undefined);
  page.once('dialog',d=>d.accept());
  await page.click('#publish');
  await page.waitForSelector('#dirty:text-is("Жарияланған · v2")');
  assert.equal((await publicConfig()).studio.app.brand, 'GO TEST');
  await route('orders');
  await page.click('#newOrder');
  await page.fill('[name=name]','Test');
  await page.fill('[name=phone]','70000000000');
  await page.click('dialog[open] .primary');
  await page.waitForSelector('.ticket');
  const orderId = await page.getAttribute('.ticket', 'data-order');
  await route('finance');
  assert.ok((await csv('#csv')).includes(orderId.slice(0, 8)));
  await route('overview');
  await page.click('[data-days="14"]');
  await page.waitForSelector('[data-days="14"][aria-pressed=true]');
  await page.click('[data-series=views]');
  assert.equal(await page.textContent('#chart .chart-readout strong'), '1');
  const update = await fetch(service.app + '/api/app/events', {
    method: 'POST', headers: { 'content-type':'application/json' },
    body: JSON.stringify({installId, events:[{...events[1], id:id()}]}),
  });
  assert.equal(update.status, 200);
  await page.clock.fastForward(21000);
  await page.waitForSelector('#chart .chart-readout strong:text-is("2")');
  await page.click('[data-days="30"]');
  await page.waitForSelector('[data-days="30"][aria-pressed=true]');
  assert.equal(await page.getAttribute('[data-series=views]', 'aria-pressed'), 'true');
  assert.equal(await page.locator('.plot-col').count(), 30);
  await page.click('#theme');
  assert.equal(await page.getAttribute('html', 'data-theme'), 'dark');

  await page.keyboard.press('Control+k');
  await page.fill('#search input', 'STYLE');
  await page.waitForSelector('#search a[href="#catalog?edit=fab-style"]');
  await page.click('#search .search-line button');
  await route('analytics');
  assert.equal(await page.textContent('.metric[data-series=views] strong'), '2');
  await page.click('.metric[data-series=views]');
  await page.click('[data-days="14"]');
  await page.waitForSelector('[data-days="14"][aria-pressed=true]');
  assert.equal(await page.getAttribute('.metric[data-series=views]', 'aria-pressed'), 'true');
  assert.equal(await page.locator('.trend-plot .point').count(), 14);
  assert.equal(await page.locator('.heat-grid i').count(), 35);
  assert.equal((await csv('#download')).trim().split(/\r?\n/).length, 15);
  for (const width of [320, 375, 768, 945, 1440]) {
    await page.setViewportSize({width, height:812});
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1), 'analytics overflow '+width);
  }
  await route('users');
  assert.ok((await page.textContent('tbody')).includes(installId.slice(0, 12)));
  assert.ok((await csv('#download')).includes(installId.slice(0, 12)));
  await route('inquiries');
  await page.selectOption('select.status', 'processing');
  await page.waitForSelector('select.status.processing');
  await page.click('#refresh');
  await ready();
  assert.equal(await page.inputValue('select.status'), 'processing');

  await route('settings');
  await page.fill('#store-form [name=scarfPrice]', '3225');
  const [saved] = await Promise.all([
    page.waitForResponse(r => r.url().endsWith('/api/config') && r.request().method() === 'PUT'),
    page.click('#store-form [type=submit]'),
  ]);
  assert.equal(saved.status(), 200);
  const config = await publicConfig();
  assert.equal(config.settings.scarfPrice, 3225);
  await route('catalog');
  await page.locator('[data-id="fab-style"] .ce-name').click();
  await page.fill('[data-editor] [name=price]','3350');
  await page.click('[data-editor] [type=submit]');
  await page.waitForSelector('[data-editor][open]', {state:'detached'});
  const updated = await publicConfig();
  assert.equal(updated.products.find(p=>p.id==='fab-style').price,3350);
  assert.equal(updated.settings.scarfPrice,3225);
  assert.equal(updated.studio.app.brand, 'GO TEST');

  await route('workers');
  const password = id();
  for (const role of ['manager', 'content', 'designer', 'production', 'finance']) {
    await page.fill('#staff [name=login]', 'test-' + role);
    await page.fill('#staff [name=pass]', password);
    await page.selectOption('#staff [name=role]', role);
    await page.click('#staff button');
    await page.waitForSelector('[data-name="test-' + role + '"]');
  }
  await page.setViewportSize({ width: 375, height: 812 });
  for (const name of adminRoutes) {
    await route(name);
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
    if (overflow > 1) errors.push(name + ' horizontal overflow: ' + overflow + 'px');
  }
  await page.click('#menu');
  await page.click('#logout');
  await page.waitForSelector('#login');
  await page.reload();
  await page.waitForSelector('#login');
  await page.setViewportSize({ width: 1440, height: 960 });
  // A restricted user opening an administrator bookmark only sees allowed views.
  for (const role of ['manager', 'designer', 'production', 'finance', 'content']) {
    await page.goto(service.admin + '/#settings');
    await login(password, 'test-' + role);
    assert.equal(await page.getAttribute('html', 'data-theme'), 'dark');
    assert.equal(await page.locator('#store-form, #staff, #publish').count(), 0);
    assert.equal((await page.request.get(service.admin + '/api/config')).status(), 403);
    if (role === 'content') {
      assert.ok((await routes()).includes('catalog'));
      assert.ok(!(await routes()).includes('orders'));
      assert.equal((await page.request.get(service.admin + '/api/orders')).status(), 403);
      await route('catalog');
      await page.click('[data-id="fab-style"] .ce-name');
      await page.fill('[data-editor] [name=price]', '3475');
      await page.click('[data-editor] [type=submit]');
      await page.waitForSelector('[data-editor][open]', {state:'detached'});
      await page.click('#save');
      await page.waitForSelector('#dirty:text-is("Жоба · 1")');
      assert.equal((await publicConfig()).products.find(p=>p.id==='fab-style').price, 3350);
    } else {
      const finance = role === 'finance' || role === 'manager';
      assert.deepEqual(await routes(), finance ? ['finance', 'orders'] : ['orders']);
      await route('orders');
      await page.waitForSelector('.ticket');
      assert.equal(await page.isVisible('#newOrder'), role === 'manager');
      assert.equal((await page.textContent('.ticket')).includes('Test'), role === 'manager');
    }
    await page.click('#logout');
    await page.waitForSelector('#login');
  }
  await page.goto(service.admin + '/#app');
  await login(adminPassword);
  await page.waitForSelector('#publish');
  page.once('dialog',d=>d.accept());
  await page.click('#publish');
  await page.waitForSelector('#dirty:text-is("Жарияланған · v5")');
  assert.equal((await publicConfig()).products.find(p=>p.id==='fab-style').price, 3475);
  await page.click('#logout');
  await page.waitForSelector('#login');
  assert.deepEqual(errors, []);
  console.log('Admin UI passed: 24 mobile views, 5 staff roles, draft review, orders, analytics, CSV and sign-out.');
} finally {
  await browser?.close();
  await service?.close();
  assert.equal(dirname(dataDir), parent);
  assert.ok(dataDir.startsWith(join(parent, 'golenta-ui-')));
  rmSync(dataDir, { recursive: true, force: true });
}
