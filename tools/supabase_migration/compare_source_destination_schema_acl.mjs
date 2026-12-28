// Compare effective schema USAGE for client roles in explicit read-only sessions.
import fs from 'node:fs';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const SOURCE='webzzasosevzymftgszn',DEST='rvmrcmxktkfjaknohopv';
if(process.env.DEST_PROJECT_REF!==DEST||process.env.PGSSLMODE!=='verify-full')throw new Error('Verified destination required.');
function field(file,name){return fs.readFileSync(file,'utf8').split(/\r?\n/).find(x=>x.startsWith(`${name}=`))?.slice(name.length+1).trim().replace(/^(['"])(.*)\1$/,'$2')}
const sourcePassword=field('.env','PASSWORD');if(!sourcePassword)throw new Error('Source read-only connection unavailable.');
const ca=fs.readFileSync(process.env.PGSSLROOTCERT,'utf8');
const cfg=(host,user,password)=>({host,port:5432,user,password,database:'postgres',ssl:{ca,rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:20000});
const targets=[{name:'source',config:cfg('aws-0-ap-northeast-2.pooler.supabase.com',`postgres.${SOURCE}`,sourcePassword)},{name:'destination',config:cfg(process.env.PGHOST,process.env.PGUSER,process.env.PGPASSWORD)}];
const out={};
for(const t of targets){const c=new Client(t.config);try{await c.connect();await c.query('BEGIN READ ONLY');const ro=await c.query("SELECT current_setting('transaction_read_only') AS ro");if(ro.rows[0].ro!=='on')throw new Error('Read-only session not enforced.');const q=await c.query("SELECT n.nspname AS schema,r.rolname AS role,has_schema_privilege(r.oid,n.oid,'USAGE') AS usage FROM pg_namespace n CROSS JOIN pg_roles r WHERE n.nspname !~ '^pg_' AND n.nspname <> 'information_schema' AND r.rolname IN ('anon','authenticated','service_role') ORDER BY 1,2");const grants=await c.query("SELECT n.nspname AS schema,pg_get_userbyid(a.grantor) AS grantor,CASE WHEN a.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END AS grantee,a.privilege_type AS privilege,a.is_grantable FROM pg_namespace n CROSS JOIN LATERAL aclexplode(n.nspacl) a WHERE n.nspname !~ '^pg_' AND n.nspname <> 'information_schema' AND a.privilege_type='USAGE' ORDER BY 1,2,3");await c.query('COMMIT');out[t.name]=new Map(q.rows.map(x=>[`${x.schema}|${x.role}`,x.usage]));out[`${t.name}_grants`]=new Set(grants.rows.map(x=>`${x.schema}|${x.grantor}|${x.grantee}|${x.privilege}|${x.is_grantable}`));}finally{await c.end().catch(()=>{})}}
const keys=[...new Set([...out.source.keys(),...out.destination.keys()])].sort(),differences=keys.filter(k=>out.source.get(k)!==out.destination.get(k)).map(k=>({schema:k.split('|')[0],role:k.split('|')[1],source_usage:out.source.get(k)??null,destination_usage:out.destination.get(k)??null}));
const missingDirectGrants=[...out.source_grants].filter(x=>!out.destination_grants.has(x)).sort(),extraDirectGrants=[...out.destination_grants].filter(x=>!out.source_grants.has(x)).sort();
console.log(JSON.stringify({status:'schema_usage_compared',effective_acl_entries:keys.length,differences,missing_direct_grants:missingDirectGrants,extra_direct_grants:extraDirectGrants,source_and_destination_read_only:true,values_printed:false}));
