import {mkdir, copyFile, readdir, writeFile, readFile} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import {join, dirname} from 'node:path';
import {assetPattern} from './backend/validation.mjs';

// Stage only application files, never the working database, user files or secrets.
const root=fileURLToPath(new URL('.',import.meta.url));
const output=join(root,'.local','vercel-project');
const mobile=join(root,'../go_lenta_app');
const save=async (name, data) => writeFile(join(output,name),JSON.stringify(data,null,2)+'\n');
async function copy(src,dest=src,dir=root) {
  await mkdir(dirname(join(output,dest)),{recursive:true});
  await copyFile(join(dir,src),join(output,dest));
}
for(const path of ['vercel.json','server.mjs','seed.json','api/dispatch.mjs','package-lock.json']) await copy(path);
const pkg=JSON.parse(await readFile(join(root,'package.json'),'utf8'));
delete pkg.scripts;
pkg.engines={node:'24.x'};
await save('package.json',pkg);
for (const dir of ['backend','public']) {
  for (const name of await readdir(join(root,dir))) {
    if (/^[a-z-]+\.(mjs|js|svg|html|css)$/.test(name) && !name.startsWith('studio.')) await copy(dir+'/'+name);
  }
}
// Internal application logic, never part of the static output.
await copy('backend/studio.mjs');
await copy('node_modules/lucide/dist/umd/lucide.min.js','public/vendor/lucide.min.js');
for (const name of ['Manrope.ttf','manrope-OFL.txt']) await copy('assets/fonts/'+name,'public/assets/fonts/'+name,mobile);
const bundled=(await readdir(join(mobile,'assets/img'))).map(name=>'assets/img/'+name).filter(p=>assetPattern.test(p)).sort();
for (const file of bundled) await copy(file,'public/'+file,mobile);
await save('bundled.json',bundled);
await writeFile(join(output,'.vercelignore'),'.env*\n*.sqlite*\n*.log\nnode_modules/\n');
console.log('Ready in admin/.local/vercel-project, '+bundled.length+' bundled images.');
