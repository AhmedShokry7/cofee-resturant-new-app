// Catalog-only Vault compatibility inspection; no secret rows or function bodies.
import fs from 'node:fs';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const ca=fs.readFileSync('.tmp/supabase-migration/prod-ca-2021.crt','utf8');
function cfg(file){const s=fs.readFileSync(file,'utf8');return s.split(/\r?\n/).find(x=>x.startsWith('PASSWORD='))?.slice(9).trim().replace(/^(['"])(.*)\1$/,'$2')}
const targets=[['Seoul','aws-0-ap-northeast-2.pooler.supabase.com','postgres.webzzasosevzymftgszn',cfg('.env')],['Zurich','aws-1-eu-central-2.pooler.supabase.com','postgres.rvmrcmxktkfjaknohopv',cfg('.env copy')]];
const sql=`SELECT c.relname AS relation,a.attnum,a.attname AS column,pg_catalog.format_type(a.atttypid,a.atttypmod) AS data_type,a.attnotnull AS not_null,pg_catalog.pg_get_expr(d.adbin,d.adrelid) AS default_expr FROM pg_catalog.pg_class c JOIN pg_catalog.pg_namespace n ON n.oid=c.relnamespace JOIN pg_catalog.pg_attribute a ON a.attrelid=c.oid LEFT JOIN pg_catalog.pg_attrdef d ON d.adrelid=c.oid AND d.adnum=a.attnum WHERE n.nspname='vault' AND c.relkind IN ('r','v') AND a.attnum>0 AND NOT a.attisdropped ORDER BY c.relname,a.attnum`;
const result={};
for(const [label,host,user,password] of targets){const client=new Client({host,port:5432,user,password,database:'postgres',ssl:{ca,rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:8000});try{await client.connect();await client.query('BEGIN READ ONLY');const rows=(await client.query(sql)).rows;await client.query('COMMIT');result[label]=rows}catch(e){result[label]={error:e.code||'QUERY_FAILURE'}}finally{await client.end().catch(()=>{})}}
const source=result.Seoul,dest=result.Zurich;
console.log(JSON.stringify({read_only:true,source_relation_columns:Array.isArray(source)?source.length:null,destination_relation_columns:Array.isArray(dest)?dest.length:null,layout_equal:Array.isArray(source)&&Array.isArray(dest)&&JSON.stringify(source)===JSON.stringify(dest),source_relations:Array.isArray(source)?[...new Set(source.map(x=>x.relation))]:null,destination_relations:Array.isArray(dest)?[...new Set(dest.map(x=>x.relation))]:null,source_error:source?.error||null,destination_error:dest?.error||null}));
