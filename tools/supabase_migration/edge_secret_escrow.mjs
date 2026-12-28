// Match authorized local values to remote SHA-256 digests and encrypt only proven matches.
import { createCipheriv, createDecipheriv, createHash, randomBytes, scryptSync } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readFile, readdir, stat, writeFile } from 'node:fs/promises';
import { spawnSync } from 'node:child_process';
import { join, resolve } from 'node:path';

const SOURCE='webzzasosevzymftgszn';
const root=resolve(import.meta.dirname,'../..');
const base=resolve(root,'.tmp/supabase-migration');
const configDir=join(base,'configuration-backup-20261226');
const expanded=process.argv.includes('--expanded');
const deep=process.argv.includes('--deep');
if(deep&&!expanded) throw new Error('Deep scan requires --expanded.');
const output=join(base,deep?'edge-secret-escrow-deep-20261226':expanded?'edge-secret-escrow-expanded-20261226':'edge-secret-escrow-20261226');
const MAGIC=Buffer.from('NCES0001');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key||key.length<20) throw new Error('Recovery key missing.');
const mode=process.argv[2];
if(!['capture','verify'].includes(mode)) throw new Error('Mode must be capture or verify.');
function digest(value) {return createHash('sha256').update(value).digest('hex');}
function unseal(bytes,magic) {
  if(bytes.length<52||!bytes.subarray(0,8).equals(magic)) throw new Error('Encrypted file format mismatch.');
  const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));
  cipher.setAuthTag(bytes.subarray(-16));
  return Buffer.concat([cipher.update(bytes.subarray(36,-16)),cipher.final()]);
}
function seal(plain) {
  const salt=randomBytes(16),nonce=randomBytes(12),cipher=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);
  return Buffer.concat([MAGIC,salt,nonce,cipher.update(plain),cipher.final(),cipher.getAuthTag()]);
}
const configManifest=JSON.parse(await readFile(join(configDir,'manifest.json'),'utf8'));
if(configManifest.source_project_ref!==SOURCE||!configManifest.complete) throw new Error('Configuration backup incomplete.');
const edgeEntry=configManifest.entries.find(item=>item.name==='edge_secrets_v1');
const edgeEncrypted=await readFile(join(configDir,edgeEntry.file));
if(digest(edgeEncrypted)!==edgeEntry.encrypted_sha256) throw new Error('Edge digest list checksum mismatch.');
const edgePlain=unseal(edgeEncrypted,Buffer.from('NCCF0001'));
if(digest(edgePlain)!==edgeEntry.plaintext_sha256) throw new Error('Edge digest list plaintext mismatch.');
const remote=JSON.parse(edgePlain.toString('utf8'));
if(!Array.isArray(remote)||remote.length!==34||remote.some(item=>!/^[a-f0-9]{64}$/i.test(item.value))) throw new Error('Remote Edge secret digest list incomplete.');
await mkdir(output,{recursive:true});
const path=join(output,'matched-values.enc');
const manifestPath=join(output,'manifest.json');
if(mode==='capture') {
  if(existsSync(path)||existsSync(manifestPath)) throw new Error('Edge secret escrow already exists.');
  const envFiles=['.env','.env.production','.env.phase2.local','.env.phase2.manifest.local','.env.llm','app/admin_app/.env','app/admin_app/.env.production'];
  if(expanded) {
    for(const directory of [root,join(root,'app/admin_app')]) {
      for(const item of await readdir(directory,{withFileTypes:true})) if(item.isFile()&&item.name.startsWith('.env')&&!item.name.endsWith('.example')) envFiles.push(join(directory,item.name));
    }
    const found=spawnSync('rg',['--files','--hidden','-g','.env*','-g','!**/node_modules/**','-g','!**/toolchain/**','.tmp'],{cwd:root,encoding:'utf8',windowsHide:true});
    if(found.status===0) for(const path of found.stdout.split(/\r?\n/).filter(Boolean)) if(!path.endsWith('.example')&&!path.includes('supabase-migration')) envFiles.push(path);
    if(deep) {
      const previous=spawnSync('rg',['--files','--hidden','-g','*.json','-g','*.jsonl','-g','*.txt','-g','*.local','-g','*.bak','.tmp'],{cwd:root,encoding:'utf8',windowsHide:true});
      if(previous.status===0) for(const file of previous.stdout.split(/\r?\n/).filter(Boolean)) {
        if(/(?:toolchain|pgsql|postgresql|node_modules|pub-cache|flutter-user|supabase-migration|\.example)/i.test(file)) continue;
        if(/(?:env|secret|config|backup|deploy|snapshot)/i.test(file)) envFiles.push(file);
      }
    }
  }
  const candidates=new Map();
  const provenance=new Map();
  function add(name,value,file) {
    candidates.set(name,[...(candidates.get(name)??[]),value]);
    const sources=provenance.get(`${name}|${digest(value)}`)??[];
    sources.push(file);provenance.set(`${name}|${digest(value)}`,sources);
  }
  for(const file of new Set(envFiles)) {
    const location=resolve(root,file);
    if(!existsSync(location)) continue;
    if((await stat(location)).size>1_000_000) continue;
    const content=await readFile(location,'utf8');
    for(const line of content.split(/\r?\n/)) {
      const match=line.match(/^([A-Za-z_][A-Za-z0-9_]*)=(.*)$/);
      if(!match) continue;
      const options=[match[2]];
      if(/^(['"]).*\1$/.test(match[2])) options.push(match[2].slice(1,-1));
      for(const value of options) add(match[1],value,file);
    }
    if(location.endsWith('.json')) try {
      const json=JSON.parse(content);
      function addJson(value) {
        if(!value||typeof value!=='object') return;
        for(const [name,child] of Object.entries(value)) {
          if(typeof child==='string') add(name,child,file);
          else addJson(child);
        }
      }
      addJson(json);
    }catch{}
  }
  if(expanded) {
    const files=spawnSync('rg',['--files','--hidden','-g','*.ps1','-g','*.sh','-g','*.yml','-g','*.yaml','-g','*.json','-g','*.toml','-g','*.js','-g','*.mjs','-g','*.ts','tools','tool','supabase','.github'],{cwd:root,encoding:'utf8',windowsHide:true});
    if(files.status===0) for(const file of files.stdout.split(/\r?\n/).filter(Boolean)) {
      const location=resolve(root,file);
      if(!existsSync(location)||(await stat(location)).size>200_000) continue;
      const content=await readFile(location,'utf8');
      for(const line of content.split(/\r?\n/)) {
        const match=line.match(/^\s*(?:export\s+|\$env:)?([A-Za-z_][A-Za-z0-9_]*)\s*[:=]\s*(.+?)\s*$/);
        if(!match) continue;
        const raw=match[2].replace(/,\s*$/,'');
        add(match[1],raw,file);
        if(/^(['"]).*\1$/.test(raw)) add(match[1],raw.slice(1,-1),file);
      }
    }
  }
  const matched={};
  const matchedSources={};
  const missing=[];
  for(const item of remote) {
    if(item.name.startsWith('SUPABASE_')) continue;
    const match=(candidates.get(item.name)??[]).find(value=>digest(value)===item.value.toLowerCase());
    if(match===undefined) missing.push(item.name);
    else {matched[item.name]=match;matchedSources[item.name]=[...new Set(provenance.get(`${item.name}|${digest(match)}`)??[])];}
  }
  const plain=Buffer.from(JSON.stringify(matched),'utf8');
  const encrypted=seal(plain);
  await writeFile(path,encrypted);
  const manifest={source_project_ref:SOURCE,complete:true,scan_scope:deep?'project env files, private configuration/backup text files, deployment/config scripts':expanded?'project env files, private env backups, deployment/config scripts':'selected active env files',custom_secret_names:remote.filter(item=>!item.name.startsWith('SUPABASE_')).length,matched_custom_secrets:Object.keys(matched).length,matched_sources:matchedSources,unmatched_custom_secret_names:missing,encrypted_sha256:digest(encrypted),plaintext_sha256:digest(plain),captured_at_utc:new Date().toISOString()};
  await writeFile(manifestPath,JSON.stringify(manifest,null,2));
}
const manifest=JSON.parse(await readFile(manifestPath,'utf8'));
if(manifest.source_project_ref!==SOURCE||!manifest.complete) throw new Error('Edge secret escrow manifest incomplete.');
const encrypted=await readFile(path);
if(digest(encrypted)!==manifest.encrypted_sha256) throw new Error('Edge secret escrow ciphertext mismatch.');
const plain=unseal(encrypted,MAGIC);
if(digest(plain)!==manifest.plaintext_sha256) throw new Error('Edge secret escrow plaintext mismatch.');
const values=JSON.parse(plain.toString('utf8'));
for(const [name,value] of Object.entries(values)) {
  const item=remote.find(item=>item.name===name);
  if(!item||digest(value)!==item.value.toLowerCase()) throw new Error('Escrowed Edge value no longer matches remote digest evidence.');
}
if(Object.keys(values).length!==manifest.matched_custom_secrets) throw new Error('Escrowed Edge value count mismatch.');
process.stdout.write(JSON.stringify({status:'verified',custom_secret_names:manifest.custom_secret_names,matched_custom_secrets:manifest.matched_custom_secrets,unmatched_custom_secrets:manifest.unmatched_custom_secret_names.length,values_printed:false,source_contacted:false})+'\n');
