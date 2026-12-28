import { spawn, spawnSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { start } from './server.mjs';

const adminPort = Number(process.env.ADMIN_PORT || 8790);
const appPort = Number(process.env.APP_PORT || 8791);
const url = 'http://127.0.0.1:' + adminPort + '/';

async function running() {
  try {
    const res = await fetch(url + 'api/session', {signal: AbortSignal.timeout(1500)});
    return res.ok && typeof (await res.json()).authenticated === 'boolean';
  } catch {
    return false;
  }
}

function connectUsb() {
  const properties = new URL('../go_lenta_app/android/local.properties', import.meta.url);
  const sdk = existsSync(properties) && readFileSync(properties,'utf8')
    .match(/^sdk\.dir=(.+)$/m)?.[1].trim().replace(/\\([\\:])/g,'$1');
  const dirs = [process.env.ANDROID_SDK_ROOT, process.env.ANDROID_HOME, sdk,
    process.env.LOCALAPPDATA && join(process.env.LOCALAPPDATA,'Android','Sdk')];
  const adb = dirs.filter(Boolean).map(d=>join(d,'platform-tools','adb.exe')).find(f=>existsSync(f)) || 'adb.exe';
  const result = spawnSync(adb, ['-d','reverse','tcp:8791','tcp:'+appPort], {windowsHide:true, timeout:10000});
  console.log(result.status===0 ? 'Android USB connected.' :
    'No USB connection. To sync, connect one Android device with ADB enabled and run start.cmd again.');
}

if (!await running()) {
  const service = await start({adminPort, appPort});
  process.once('SIGINT', service.close);
  process.once('SIGTERM', service.close);
  console.log('Keep this window open. Press Ctrl+C to stop.');
}
console.log('GO LENTA Admin', url);
connectUsb();
if (!process.argv.includes('--no-open')) {
  const browser = spawn('explorer.exe', [url], {stdio:'ignore', windowsHide:true});
  browser.on('error', () => console.log('Open the address above in your browser.'));
  browser.unref();
}
