// Scan encrypted deployed bundles in memory. Report configuration names only.
import { createDecipheriv, scryptSync } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const root=resolve(import.meta.dirname,'../..');
const base=join(root,'.tmp/supabase-migration');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key) throw new Error('Backup key missing.');
const secrets=JSON.parse(await readFile(join(base,'edge-secret-escrow-deep-20261226/manifest.json'),'utf8'));
const names=[...Object.keys(secrets.matched_sources),...secrets.unmatched_custom_secret_names].sort();
if(names.length!==27) throw new Error('Custom configuration inventory incomplete.');
const edgeDir=join(base,'edge-backup-20261226');
const edge=JSON.parse(await readFile(join(edgeDir,'manifest.json'),'utf8'));
if(!edge.complete||edge.entries.length!==23) throw new Error('Deployed Edge archive incomplete.');
const providers=['BRAVE','TAQNYAT','FOURJAWALY','RESEND','BREVO','INFOBIP','FIREBASE','MOYASAR','GROQ','GEMINI','OPENROUTER'];
const result=[];
for(const entry of edge.entries) {
  const bytes=await readFile(join(edgeDir,entry.file));
  const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));
  cipher.setAuthTag(bytes.subarray(-16));
  const plain=Buffer.concat([cipher.update(bytes.subarray(36,-16)),cipher.final()]);
  const body=plain.toString('latin1');
  const braveIdentifiers=[...new Set((body.match(/\b[A-Za-z_][A-Za-z0-9_]*[Bb][Rr][Aa][Vv][Ee][A-Za-z0-9_]*\b/g)??[]).filter(value=>value.length<100))].sort();
  const envNames=[...body.matchAll(/(?:Deno\.env\.get\s*\(\s*['"]|process\.env\.)([A-Z][A-Z0-9_]+)/g)].map(match=>match[1]);
  result.push({slug:entry.slug,zip_like:plain.subarray(0,2).toString('ascii')==='PK',literal_name_matches:names.filter(name=>plain.includes(Buffer.from(name))),provider_markers:providers.filter(name=>body.toUpperCase().includes(name)),brave_identifiers:braveIdentifiers,brave_word:/\bbrave\b/i.test(body),brave_search_phrase:/brave\s+search/i.test(body),brave_api_host:/search\.brave\.com/i.test(body),other_provider_env_names:[...new Set(envNames.filter(name=>/BRAVE|TAQNYAT|FOURJAWALY/.test(name)))]});
}
process.stdout.write(JSON.stringify({deployed_functions:result,secret_values_printed:false})+'\n');
