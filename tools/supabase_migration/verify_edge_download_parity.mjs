// Exact source-file comparison of read-only Supabase CLI function downloads.
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
const privateRoot=path.resolve('.tmp/supabase-migration')+path.sep;
const source=path.resolve(process.argv[2]??'.tmp/supabase-migration/seoul-functions-20261227/supabase/functions');
const dest=path.resolve(process.argv[3]??'.tmp/supabase-migration/zurich-functions-verify-20261227/supabase/functions');
for(const dir of [source,dest])if(!dir.startsWith(privateRoot)||!fs.existsSync(dir))throw new Error('Function download evidence must exist under the private migration workspace');
const walk=dir=>fs.readdirSync(dir,{withFileTypes:true}).flatMap(e=>e.isDirectory()?walk(path.join(dir,e.name)):[path.join(dir,e.name)]).filter(p=>!p.endsWith('.test.ts')&&!p.endsWith('.env'));
const inventory=dir=>new Map(walk(dir).map(file=>[path.relative(dir,file).replaceAll('\\','/'),createHash('sha256').update(fs.readFileSync(file)).digest('hex')]));
const a=inventory(source),b=inventory(dest),keys=[...new Set([...a.keys(),...b.keys()])].sort(),differences=keys.filter(k=>a.get(k)!==b.get(k));
const functions=dir=>fs.readdirSync(dir,{withFileTypes:true}).filter(e=>e.isDirectory()&&e.name!=='_shared').map(e=>e.name).sort();
const sourceFunctions=functions(source),destFunctions=functions(dest),sameSlugs=sourceFunctions.length===destFunctions.length&&sourceFunctions.every((x,i)=>x===destFunctions[i]);
console.log(JSON.stringify({status:differences.length||!sameSlugs?'edge_source_file_mismatch':'edge_source_files_match',source_function_count:sourceFunctions.length,destination_function_count:destFunctions.length,matched_function_slugs:sameSlugs?sourceFunctions.length:0,source_file_count:a.size,destination_file_count:b.size,exact_file_matches:keys.length-differences.length,different_or_missing_files:differences.length,source_contents_printed:false,hashes_printed:false}));
if(differences.length||!sameSlugs)process.exitCode=2;
