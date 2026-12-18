// Reuse selected backed-up approved product photos under new Storage paths.
// Requires NEW_COFFEE_STORAGE_BACKUP to point to verified object export.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve, join, basename } from 'node:path';
import { spawnSync } from 'node:child_process';
const root=resolve('tools/synthetic_seed'),project='webzzasosevzymftgszn';
const backup=process.env.NEW_COFFEE_STORAGE_BACKUP;
if(!backup)throw Error('Explicit verified Storage backup path required');
const manifest=JSON.parse(readFileSync(join(backup,'manifest.json'),'utf8'));
const execute=process.argv.includes('--execute');
if(execute&&(process.env.NEW_COFFEE_SEED_TARGET!==project||!process.env.SUPABASE_SERVICE_ROLE_KEY||!process.env.PGPASSWORD))throw Error('Explicit target and credentials required');
const source=new Map();
for(const x of manifest){if(x.bucket!=='product-images'||(!x.path.startsWith('products/')&&!x.path.startsWith('bundles/')))continue;const name=basename(x.path).toLowerCase();if(!source.has(name))source.set(name,x)}
const selected=['espresso.jpg','americano.jpg','cappuccino.jpg','latte.jpg','flat white.jpg','cortado.jpg','macchiato.jpg','spanishlatte.jpg','mocha.jpg','v60.jpg','chemex.jpg','kalita.jpg','icedlatte.jpg','icedamericano.jpg','icedspanishlatte.jpg','icedmocha.jpg','icedpistachio.jpg','v60cold.jpg','chemexcold.jpg','kalitacold.jpg','pistachiolatte.jpg','tiramisu.jpg','cookies.jpg','cup-glass.png','cup-saucer.png','cup-topview.png'];
for(const name of selected)if(!source.has(name))throw Error(`Approved named image missing: ${name}`);
function id(scope,n){const b=Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0,16));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;const h=b.toString('hex');return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`}
const q=s=>`'${String(s).replaceAll("'","''")}'`;
const statePath=resolve(root,'.seed_images_checkpoint.json');const state=existsSync(statePath)?JSON.parse(readFileSync(statePath,'utf8')):{project,uploaded:[],database:false};if(state.project!==project)throw Error('Image checkpoint project mismatch');
const paths=new Map(selected.map((name,i)=>[name,`synthetic-v1/reused/${String(i+1).padStart(2,'0')}-${name.replaceAll(' ','-')}`]));
const groups=[['espresso.jpg','americano.jpg','cappuccino.jpg','latte.jpg','flat white.jpg','cortado.jpg','macchiato.jpg','spanishlatte.jpg','mocha.jpg','pistachiolatte.jpg'],['latte.jpg','cappuccino.jpg','flat white.jpg'],['icedlatte.jpg','icedamericano.jpg','icedspanishlatte.jpg','icedmocha.jpg','icedpistachio.jpg'],['v60.jpg','chemex.jpg','kalita.jpg'],['v60cold.jpg','chemexcold.jpg','kalitacold.jpg'],['cup-glass.png'],['cup-saucer.png'],['mocha.jpg'],['icedlatte.jpg','icedmocha.jpg'],['tiramisu.jpg','cookies.jpg'],['cookies.jpg'],['cup-topview.png']];
if(execute){for(const name of selected){const target=paths.get(name);if(state.uploaded.includes(target))continue;const item=source.get(name),file=join(backup,item.local_file);if(!existsSync(file))throw Error(`Backed-up file unavailable: ${name}`);const bytes=readFileSync(file);if(bytes.length!==item.bytes||createHash('sha256').update(bytes).digest('hex').toUpperCase()!==item.sha256.toUpperCase())throw Error(`Backup integrity failed: ${name}`);const endpoint=`https://${project}.supabase.co/storage/v1/object/product-images/${target.split('/').map(encodeURIComponent).join('/')}`;const response=await fetch(endpoint,{method:'POST',headers:{apikey:process.env.SUPABASE_SERVICE_ROLE_KEY,Authorization:`Bearer ${process.env.SUPABASE_SERVICE_ROLE_KEY}`,'Content-Type':item.content_type,'x-upsert':'true'},body:bytes,signal:AbortSignal.timeout(30000)});if(!response.ok)throw Error(`Storage upload HTTP ${response.status}: ${name}`);state.uploaded.push(target);writeFileSync(statePath,JSON.stringify(state,null,2));}}
const rows=[];
for(let i=0;i<120;i++){const group=groups[Math.floor(i/10)],name=group[i%group.length],path=paths.get(name),url=`https://${project}.supabase.co/storage/v1/object/public/product-images/${path.split('/').map(encodeURIComponent).join('/')}`;rows.push(`update catalog.products set image_url=${q(url)} where id='${id('product',i)}';`);rows.push(`insert into catalog.product_images(id,product_id,image_url,alt_ar,alt_en,is_primary) select '${id('product_image',i)}',p.id,${q(url)},p.name_ar,p.name_en,true from catalog.products p where p.id='${id('product',i)}' on conflict (id) do nothing;`)}
rows.push(`do $$ begin if (select count(*) from catalog.products where image_url like '%/synthetic-v1/reused/%')<>120 then raise exception 'product image mapping incomplete'; end if; end $$;`);
const sql=`begin;\n${rows.join('\n')}\ncommit;\n`;writeFileSync(resolve(root,'image_mapping.sql'),sql);
if(execute&&!state.database){if(state.uploaded.length!==selected.length)throw Error('Not all reusable images uploaded');const r=spawnSync(resolve('.tmp/postgres-tools/bin/psql.exe'),['-X','-v','ON_ERROR_STOP=1','-h',`db.${project}.supabase.co`,'-U','postgres','-d','postgres','-f','-'],{input:sql,encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:8*1024*1024});if(r.status!==0)throw Error(`Product image mapping failed: ${r.stderr.slice(0,800)}`);state.database=true;writeFileSync(statePath,JSON.stringify(state,null,2))}
console.log(execute?'Reused selected backed-up photos under new Storage paths':'Generated image map; no hosted writes');

