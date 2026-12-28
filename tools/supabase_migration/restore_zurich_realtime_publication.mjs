import fs from 'node:fs';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv';
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal required');
const source=JSON.parse(fs.readFileSync('.tmp/supabase-migration/source-inventory/inventory.json'));
const publication=source.sections.publications.find(x=>x.name==='supabase_realtime_messages_publication');
const table=source.sections.publication_tables.find(x=>x.pubname===publication?.name&&x.schemaname==='realtime'&&x.tablename==='messages');
if(!publication||!table||!publication.pubinsert||publication.pubupdate||publication.pubdelete||publication.pubtruncate)throw new Error('Captured Realtime publication contract differs');
const c=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}});
try{await c.connect();await c.query('BEGIN');
  const pre=await c.query("SELECT (SELECT count(*)::int FROM pg_publication WHERE pubname='supabase_realtime_messages_publication') AS publications,(SELECT count(*)::int FROM cron.job) AS jobs,(SELECT count(*)::int FROM net.http_request_queue) AS queued");
  if(pre.rows[0].jobs!==0||pre.rows[0].queued!==0)throw new Error('Realtime side-effect gate failed');
  if(pre.rows[0].publications===0)await c.query("CREATE PUBLICATION supabase_realtime_messages_publication FOR TABLE realtime.messages WITH (publish = 'insert')");
  await c.query('COMMIT');
}catch(e){await c.query('ROLLBACK').catch(()=>{});throw e}finally{await c.end().catch(()=>{})}
const check=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}});
try{await check.connect();await check.query('BEGIN READ ONLY');const r=await check.query("SELECT p.pubinsert,p.pubupdate,p.pubdelete,p.pubtruncate,pg_get_userbyid(p.pubowner) AS owner,(SELECT count(*)::int FROM pg_publication_rel pr WHERE pr.prpubid=p.oid AND pr.prrelid='realtime.messages'::regclass) AS messages_root_registered,(SELECT count(*)::int FROM pg_publication_tables) AS visible_publication_tables FROM pg_publication p WHERE p.pubname='supabase_realtime_messages_publication'");await check.query('COMMIT');const x=r.rows[0];if(!x||!x.pubinsert||x.pubupdate||x.pubdelete||x.pubtruncate||x.messages_root_registered!==1||x.visible_publication_tables<41)throw new Error('Destination Realtime publication registration failed');console.log(JSON.stringify({status:x.visible_publication_tables===42?'realtime_publication_functional_parity':'realtime_root_registered_partition_pending',visible_publication_tables:x.visible_publication_tables,root_registered:true,managed_owner_delta:x.owner!=='supabase_admin',source_unchanged:true,scheduled_jobs_active:false}))}finally{await check.end().catch(()=>{})}
