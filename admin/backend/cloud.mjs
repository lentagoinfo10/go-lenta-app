import { gzipSync, gunzipSync } from 'node:zlib';
import { mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
import { Store } from './store.mjs';
import { createHandler } from '../server.mjs';

// Commit before returning success. Each invocation has a separate SQLite file.
// In a write race, rerun the operation on the latest revision, including its
// permission checks, order versions, draft revisions and event deduplication.
export async function dispatch(request, paths) {
  const {cloud} = paths;
  const write = !['GET','HEAD'].includes(request.method);
  for (let attempt = 0; attempt < 5; attempt++) {
    const state = await cloud.load();
    const dir = await mkdtemp(join(tmpdir(), 'go-lenta-'));
    const filename = join(dir, 'go-lenta.sqlite');
    let store;
    try {
      if (state) await writeFile(filename, gunzipSync(state.bytes));
      store = new Store({...paths, data:dir});
      const output = {
        status:200, headers:{},
        setHeader(key,value) { this.headers[key] = value; },
        writeHead(status,headers) { this.status=status; Object.assign(this.headers,headers); return this; },
        end(body) { this.body=body; },
      };
      await createHandler(store,!request.url.startsWith('/api/app/'))(request,output);
      const {status,headers,body} = output;
      store.db.close();
      store = null;
      if (write && status >= 200 && status < 300) {
        const bytes = gzipSync(await readFile(filename), {level:3});
        try { await cloud.save(bytes, state?.etag); }
        catch(error) {
          if (!cloud.conflict(error)) throw error;
          await delay((15+Math.random()*40) * (attempt+1));
          continue;
        }
      }
      return {status,headers,body};
    } finally {
      store?.db.close();
      // Only remove this request's freshly created private temporary directory.
      await rm(dir,{force:true,recursive:true});
    }
  }
  return {status:409,headers:{'Content-Type':'application/json'},body:JSON.stringify({error:'Қайта көріңіз'})};
}
