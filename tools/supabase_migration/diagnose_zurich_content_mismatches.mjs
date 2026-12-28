// Reports only column names and row counts for three managed-table divergences.
import fs from 'node:fs';
import {createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
const SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.DEST_PROJECT_REF!=='rvmrcmxktkfjaknohopv'||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Verified inputs required');
const b=fs.readFileSync(`${SET}\\database\\database.enc`),d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
const restore=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--data-only','--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});const chunks=[];restore.stdout.on('data',x=>chunks.push(x));restore.stderr.resume();restore.stdin.on('error',()=>{});restore.stdin.end(plain);if(await new Promise(resolve=>restore.once('close',resolve))!==0)throw new Error('Archive COPY render failed');
const dump=Buffer.concat(chunks).toString('utf8');
const names=['auth.users','auth.identities','supabase_migrations.schema_migrations','storage.buckets','realtime.schema_migrations','realtime.subscription','storage.migrations'];const out=[];
for(const name of names){
  const start=dump.indexOf(`COPY ${name} (`);if(start<0)throw new Error(`Source ${name} COPY missing`);
  const block=dump.slice(start).match(/^COPY [^ ]+ \(([^)]+)\) FROM stdin;\r?\n([\s\S]*?)\r?\n\\\./);if(!block)throw new Error(`Source ${name} COPY malformed`);
  const columns=block[1].split(',').map(x=>x.trim().replaceAll('"',''));
  const left=block[2].split(/\r?\n/).filter(Boolean).map(x=>x.split('\t'));
  const sql=`BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\nSET LOCAL DateStyle TO ISO;\nSET LOCAL IntervalStyle TO postgres;\nSET LOCAL extra_float_digits TO 3;\nSET LOCAL bytea_output TO hex;\nSET LOCAL TimeZone TO 'UTC';\nCOPY (SELECT ${columns.map(x=>'"'+x.replaceAll('"','""')+'"').join(',')} FROM ${name}) TO STDOUT WITH (FORMAT text);\nCOMMIT;\n`;
  const p=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1'],{env:process.env,stdio:['pipe','pipe','pipe'],windowsHide:true});const target=[];p.stdout.on('data',x=>target.push(x));p.stderr.resume();p.stdin.end(sql);if(await new Promise(resolve=>p.once('close',resolve))!==0)throw new Error(`Destination ${name} COPY failed`);
  const right=Buffer.concat(target).toString('utf8').trim().split(/\r?\n/).filter(Boolean).map(x=>x.split('\t'));
  const keyIndex=columns.includes('id')?columns.indexOf('id'):0;
  const a=new Map(left.map(x=>[x[keyIndex],x])),z=new Map(right.map(x=>[x[keyIndex],x]));const changed={};let same=0;
  for(const [id,row] of a){const match=z.get(id);if(!match)continue;let diff=false;for(let i=0;i<columns.length;i++)if(row[i]!==match[i]){changed[columns[i]]=(changed[columns[i]]||0)+1;diff=true}if(!diff)same++}
  const entityIndex=columns.indexOf('entity');
  const entityDifferences=name==='realtime.subscription'?[...a].filter(([id,row])=>z.has(id)&&row[entityIndex]!==z.get(id)[entityIndex]).map(([id,row])=>({source_relation:row[entityIndex],destination_relation:z.get(id)[entityIndex]})):undefined;
  out.push({table:name,source_rows:left.length,destination_rows:right.length,matching_primary_keys:[...a.keys()].filter(x=>z.has(x)).length,source_only_keys:[...a.keys()].filter(x=>!z.has(x)).length,destination_only_keys:[...z.keys()].filter(x=>!a.has(x)).length,identical_rows:same,changed_columns:changed,...(entityDifferences?{entity_differences:entityDifferences}:{})});
}
console.log(JSON.stringify({status:'managed_content_differences_classified',tables:out,values_printed:false,source_contacted:false}));
