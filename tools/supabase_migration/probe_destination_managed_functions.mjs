import fs from 'node:fs';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
if(process.env.DEST_PROJECT_REF!=='rvmrcmxktkfjaknohopv'||process.env.PGSSLMODE!=='verify-full')throw new Error('Unexpected target');
const c=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}});
try{await c.connect();await c.query('BEGIN READ ONLY');const r=await c.query("SELECT n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) AS args,pg_get_userbyid(p.proowner) AS owner FROM pg_catalog.pg_proc p JOIN pg_catalog.pg_namespace n ON n.oid=p.pronamespace WHERE (n.nspname='pgbouncer' AND p.proname='get_auth') OR (n.nspname='graphql_public' AND p.proname='graphql') ORDER BY 1,2,3");await c.query('COMMIT');console.log(JSON.stringify(r.rows))}finally{await c.end()}
