// Explicit row-level FK verification after the restore transaction resets trigger enforcement.
import fs from 'node:fs';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv';
if(process.env.DEST_PROJECT_REF!==REF||process.env.PGSSLMODE!=='verify-full'||process.env.PGUSER!==`postgres.${REF}`)throw new Error('Verified Zurich connection required');
const c=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:120000});
const qi=x=>'"'+x.replaceAll('"','""')+'"';
try{
  await c.connect();await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const mode=await c.query("SELECT current_setting('transaction_read_only') AS read_only,current_setting('session_replication_role') AS trigger_mode");
  if(mode.rows[0].read_only!=='on'||mode.rows[0].trigger_mode!=='origin')throw new Error('Read-only or trigger mode gate failed');
  const r=await c.query(`SELECT co.conname AS name,ns.nspname AS child_schema,ch.relname AS child_table,pns.nspname AS parent_schema,pa.relname AS parent_table,co.confmatchtype AS match_type,co.convalidated AS validated,
    (SELECT array_agg(a.attname::text ORDER BY k.ord) FROM unnest(co.conkey) WITH ORDINALITY k(attnum,ord) JOIN pg_attribute a ON a.attrelid=co.conrelid AND a.attnum=k.attnum) AS child_columns,
    (SELECT array_agg(a.attname::text ORDER BY k.ord) FROM unnest(co.confkey) WITH ORDINALITY k(attnum,ord) JOIN pg_attribute a ON a.attrelid=co.confrelid AND a.attnum=k.attnum) AS parent_columns
    FROM pg_constraint co JOIN pg_class ch ON ch.oid=co.conrelid JOIN pg_namespace ns ON ns.oid=ch.relnamespace JOIN pg_class pa ON pa.oid=co.confrelid JOIN pg_namespace pns ON pns.oid=pa.relnamespace WHERE co.contype='f' ORDER BY ns.nspname,ch.relname,co.conname`);
  const constraints=r.rows,failures=[];let checked=0;
  for(let i=0;i<constraints.length;i+=30){
    const sql=constraints.slice(i,i+30).map((x,j)=>{
      if(!x.child_columns?.length||x.child_columns.length!==x.parent_columns?.length)throw new Error(`Malformed FK catalog entry: ${x.child_schema}.${x.child_table}.${x.name} child=${x.child_columns?.length??'none'} parent=${x.parent_columns?.length??'none'}`);
      const child=`${qi(x.child_schema)}.${qi(x.child_table)}`,parent=`${qi(x.parent_schema)}.${qi(x.parent_table)}`;
      const present=x.child_columns.map(a=>`c.${qi(a)} IS NOT NULL`).join(' AND ');
      const absent=x.child_columns.map(a=>`c.${qi(a)} IS NULL`).join(' AND ');
      const join=x.child_columns.map((a,k)=>`p.${qi(x.parent_columns[k])} IS NOT DISTINCT FROM c.${qi(a)}`).join(' AND ');
      const missing=`(${present} AND NOT EXISTS (SELECT 1 FROM ${parent} p WHERE ${join}))`;
      const violation=x.match_type==='f'?`(NOT (${present}) AND NOT (${absent})) OR ${missing}`:missing;
      return `SELECT ${i+j} AS id,count(*)::int AS n FROM ${child} c WHERE ${violation}`;
    }).join(' UNION ALL ');
    const result=await c.query(sql);
    checked+=result.rows.length;
    for(const row of result.rows)if(row.n!==0){const x=constraints[row.id];failures.push({constraint:`${x.child_schema}.${x.child_table}.${x.name}`,violations:row.n})}
  }
  await c.query('COMMIT');
  const unvalidated=constraints.filter(x=>!x.validated).map(x=>`${x.child_schema}.${x.child_table}.${x.name}`);
  const result={status:failures.length||unvalidated.length?'foreign_key_failure':'foreign_keys_verified',constraints:constraints.length,checked,violations:failures,unvalidated,read_only:true,trigger_mode:'origin'};
  console.log(JSON.stringify(result));if(failures.length||unvalidated.length)process.exitCode=2;
}finally{await c.end().catch(()=>{})}
