import { get, put, BlobPreconditionFailedError } from '@vercel/blob';
import { join } from 'node:path';
import { readFileSync } from 'node:fs';
import { dispatch } from '../backend/cloud.mjs';

const dbName = 'private/go-lenta-v1.sqlite.gz';
const dbOptions = {access:'private', useCache:false};
const bytes = async result => Buffer.from(await new Response(result.stream).arrayBuffer());
const cloud = {
  async load() {
    const result=await get(dbName,dbOptions);
    if (!result) return null;
    // The CDN prepends W/ on compressed GET responses. The storage API
    // compares the quoted origin tag, identical to the one returned by PUT.
    const etag=result.blob.etag.replace(/^W\//,'');
    if (!etag) throw new Error('Missing database revision');
    return {etag, bytes:await bytes(result)};
  },
  async save(body, etag) {
    await put(dbName,body,{
      access:'private', contentType:'application/octet-stream', addRandomSuffix:false,
      ...(etag ? {allowOverwrite:true, ifMatch:etag} : {allowOverwrite:false}),
    });
  },
  conflict: err=> err instanceof BlobPreconditionFailedError || /already exists|precondition failed/i.test(err.message),
  async get(file) {
    const result=await get(file,dbOptions);
    return result && bytes(result);
  },
  async put(file,body,contentType) {
    // Upload filenames are content hashes. Two matching uploads have identical bytes.
    await put(file,body,{access:'private',contentType,allowOverwrite:true,addRandomSuffix:false});
  },
};

const attempts = new Map();
function allowed(ip, path) {
  const now = Date.now();
  if (attempts.size>5000) for (const [key,v] of attempts) if(v.until<now) attempts.delete(key);
  const key=ip+':'+path;
  let entry=attempts.get(key);
  if (!entry || entry.until<now) {
    entry={until: now+60000, count:0};
    attempts.set(key,entry);
  }
  return ++entry.count <= (path==='/api/app/orders'?30:12);
}

async function requestBody(req) {
  if (req.method === 'GET' || req.method === 'HEAD') return undefined;
  if (Buffer.isBuffer(req.body)) return req.body;
  if (typeof req.body === 'string') return Buffer.from(req.body);
  if (req.body != null) return Buffer.from(JSON.stringify(req.body));
  const chunks=[];
  for await (const chunk of req) chunks.push(chunk);
  return Buffer.concat(chunks);
}

export default async function handler(req,res) {
  const fail=(status,error)=>res.writeHead(status,{'Content-Type':'application/json'}).end(JSON.stringify({error}));
  res.setHeader('Cache-Control','private, no-store');
  res.setHeader('X-Content-Type-Options','nosniff');
  try {
    const url=new URL(req.url,'https://localhost');
    if(url.pathname==='/api/dispatch' || url.pathname==='/api/dispatch.mjs') {
      url.pathname='/'+(url.searchParams.get('endpoint') || '');
    }
    url.searchParams.delete('endpoint');
    const path=url.pathname;
    if (!/^\/(api|uploads)\/[A-Za-z0-9_./-]+$/.test(path) || path==='/api/dispatch')
      return fail(404,'Табылмады');
    if (['/api/login','/api/password','/api/app/orders'].includes(path)
      && !allowed(req.headers['x-real-ip'] || req.socket.remoteAddress || '',path))
      return fail(429,'Бір минуттан кейін қайталаңыз');
    if(req.method==='GET' && path==='/api/session' && !req.headers.cookie)
      return res.writeHead(200,{'Content-Type':'application/json'}).end('{"authenticated":false}');
    const input={url:path+url.search, method:req.method, headers:req.headers, payload:await requestBody(req)};
    const root=process.cwd();
    const {status,headers,body}=await dispatch(input, {
      cloud, bootstrap:process.env.GO_LENTA_BOOTSTRAP, app:root,
      bundled:JSON.parse(readFileSync(join(root,'bundled.json'),'utf8')),
      seed:join(root,'seed.json'),
    });
    res.writeHead(status,headers).end(body);
  } catch(error) {
    console.error('GO LENTA request failed',error.name,error.code);
    if (!res.headersSent) return fail(503,'Сервер уақытша қолжетімсіз. Қайта көріңіз.');
    res.end();
  }
}
