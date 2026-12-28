// Read-only comparison of deployed function body bytes with source backup evidence.
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { resolve, join } from 'node:path';

const source='webzzasosevzymftgszn';
const ref=process.argv[2];
const directory=resolve(process.argv[3]??'.tmp/supabase-migration/edge-backup-20261226');
const token=process.env.DEST_SUPABASE_ACCESS_TOKEN;
if(!/^[a-z0-9]{20}$/.test(ref??'')||ref===source||!token) throw new Error('Destination identity or read token missing.');
const manifest=JSON.parse(await readFile(join(directory,'manifest.json'),'utf8'));
if(!manifest.complete||manifest.source_project_ref!==source||manifest.entries.length!==23) throw new Error('Source Edge backup incomplete.');
const mismatches=[];
for(const entry of manifest.entries) {
  if(!/^[a-z0-9-]+$/.test(entry.slug)) throw new Error('Unsafe Edge function identity.');
  const endpoint=`https://api.supabase.com/v1/projects/${ref}/functions/${entry.slug}/body`;
  let response;
  try {response=await fetch(endpoint,{headers:{Authorization:`Bearer ${token}`},signal:AbortSignal.timeout(30000)});}
  catch {throw new Error('Destination Edge body read failed.');}
  if(!response.ok) {mismatches.push({slug:entry.slug,reason:`HTTP ${response.status}`});continue;}
  const body=Buffer.from(await response.arrayBuffer());
  const actual=createHash('sha256').update(body).digest('hex');
  if(body.length!==entry.size_bytes||actual!==entry.sha256) mismatches.push({slug:entry.slug,reason:'body bytes differ'});
}
process.stdout.write(JSON.stringify({status:mismatches.length?'destination_edge_body_mismatch':'destination_edge_body_bytes_match',functions:manifest.entries.length,mismatches,read_only:true,source_contacted:false})+'\n');
if(mismatches.length) process.exitCode=2;
