// Resumable Storage byte transfer from the verified encrypted backup, no source reads.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal, verified TLS, and detached recovery set required');
const conf=fs.readFileSync(`${process.env.USERPROFILE}\\.supabase-migration-config\\zurich-destination.env`,'utf8').split(/\r?\n/);
const config=new Map(conf.filter(x=>/^[A-Z][A-Z0-9_]*=/.test(x)).map(x=>{const i=x.indexOf('=');return [x.slice(0,i),x.slice(i+1)]}));
const url=`https://${REF}.supabase.co`,credential=config.get('DEST_SERVICE_ROLE_KEY');
if(config.get('DEST_PROJECT_REF')!==REF||config.get('DEST_SUPABASE_URL')!==url||!credential||credential.startsWith('__'))throw new Error('Private Zurich Storage credential unavailable');
function unseal(b,magic){if(b.subarray(0,8).toString('ascii')!==magic)throw new Error('Encrypted member format mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));return Buffer.concat([d.update(b.subarray(36,-16)),d.final()])}
const manifest=JSON.parse(unseal(fs.readFileSync(`${SET}\\storage\\manifest.json.enc`),'NCMM0001'));
if(!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn'||manifest.entries?.length!==18)throw new Error('Source Storage manifest incomplete');
const entries=[...manifest.entries].sort((a,b)=>a.size_bytes-b.size_bytes);
const selected=process.argv.includes('--one')?entries.slice(0,1):entries;
const headers={apikey:credential};if(!credential.startsWith('sb_secret_'))headers.Authorization=`Bearer ${credential}`;
const pg=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}});
await pg.connect();
const results=[];
try{
  await pg.query('BEGIN READ ONLY');
  const pre=await pg.query("SELECT (SELECT count(*)::int FROM storage.buckets) AS buckets,(SELECT count(*)::int FROM storage.objects) AS objects,(SELECT count(*)::int FROM cron.job) AS jobs,(SELECT count(*)::int FROM net.http_request_queue) AS queued");
  await pg.query('COMMIT');
  const gate=pre.rows[0];if(gate.buckets!==5||gate.objects!==18||gate.jobs!==0||gate.queued!==0)throw new Error('Destination Storage metadata or side-effect precondition failed');
  for(const entry of selected){
    const file=fs.readFileSync(`${SET}\\storage\\${entry.encrypted_file}`);
    if(createHash('sha256').update(file).digest('hex')!==entry.encrypted_sha256)throw new Error('Storage encrypted object checksum mismatch');
    const plain=unseal(file,'NCSM0001');
    if(plain.length!==entry.size_bytes||createHash('sha256').update(plain).digest('hex')!==entry.sha256)throw new Error('Storage object plaintext checksum mismatch');
    const endpoint=`${url}/storage/v1/object/authenticated/${encodeURIComponent(entry.bucket_id)}/${entry.path.split('/').map(encodeURIComponent).join('/')}`;
    const metaBefore=(await pg.query('SELECT to_jsonb(o) AS value FROM storage.objects o WHERE bucket_id=$1 AND name=$2',[entry.bucket_id,entry.path])).rows[0]?.value;
    if(!metaBefore)throw new Error('Restored Storage metadata row missing');
    const existing=await fetch(endpoint,{headers,signal:AbortSignal.timeout(30000)});
    let uploaded=false;
    if(existing.ok){const content=Buffer.from(await existing.arrayBuffer());if(content.length!==plain.length||createHash('sha256').update(content).digest('hex')!==entry.sha256)throw new Error('Existing destination object bytes differ from source; refusing overwrite')}
    else if(existing.status===400||existing.status===404){
      const uploadPath=`${url}/storage/v1/object/${encodeURIComponent(entry.bucket_id)}/${entry.path.split('/').map(encodeURIComponent).join('/')}`;
      const response=await fetch(uploadPath,{method:'POST',headers:{...headers,'x-upsert':'true','content-type':entry.content_type||'application/octet-stream',...(entry.cache_control?{'cache-control':entry.cache_control}:{})},body:plain,signal:AbortSignal.timeout(60000)});
      if(!response.ok)throw new Error(`Destination Storage upload HTTP ${response.status}`);
      uploaded=true;
    }else throw new Error(`Destination Storage pre-read HTTP ${existing.status}`);
    const verified=await fetch(endpoint,{headers,signal:AbortSignal.timeout(30000)});
    if(!verified.ok)throw new Error(`Destination Storage verification HTTP ${verified.status}`);
    const actual=Buffer.from(await verified.arrayBuffer());
    if(actual.length!==entry.size_bytes||createHash('sha256').update(actual).digest('hex')!==entry.sha256)throw new Error('Destination Storage byte checksum mismatch');
    const metaAfter=(await pg.query('SELECT to_jsonb(o) AS value FROM storage.objects o WHERE bucket_id=$1 AND name=$2',[entry.bucket_id,entry.path])).rows[0]?.value;
    if(!metaAfter)throw new Error('Destination Storage metadata disappeared');
    const changed=Object.keys(metaBefore).filter(k=>JSON.stringify(metaBefore[k])!==JSON.stringify(metaAfter[k]));
    const fields=metaAfter.metadata??{};
    const metadataMatches=Number(fields.size)===entry.size_bytes&&(!entry.content_type||fields.mimetype===entry.content_type)&&(!entry.cache_control||fields.cacheControl===entry.cache_control);
    if(!metadataMatches)throw new Error('Destination Storage content metadata differs from backup manifest');
    results.push({bucket:entry.bucket_id,object_name_sha256:createHash('sha256').update(entry.path).digest('hex'),bytes:entry.size_bytes,uploaded,metadata_changed_fields:changed,metadata_keys:Object.keys(fields).sort(),metadata_matches_manifest:metadataMatches,id_preserved:metaBefore.id===metaAfter.id,owner_preserved:metaBefore.owner===metaAfter.owner&&metaBefore.owner_id===metaAfter.owner});
  }
}finally{await pg.end().catch(()=>{})}
console.log(JSON.stringify({status:'storage_bytes_verified_metadata_review_required',objects:results.length,uploaded:results.filter(x=>x.uploaded).length,results,source_unchanged:true,secret_printed:false}));
