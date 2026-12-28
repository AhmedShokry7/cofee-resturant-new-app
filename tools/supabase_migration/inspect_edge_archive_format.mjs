import fs from 'node:fs';
import {createDecipheriv,createHash,scryptSync} from 'node:crypto';
const SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE)throw new Error('Detached recovery set required.');
const m=JSON.parse(fs.readFileSync(`${SET}\\edge\\manifest.json`));
if(!m.complete||m.entries.length!==23)throw new Error('Edge archive incomplete.');
const formats={};let utf8=0,hardcodedSourceRef=0;
for(const e of m.entries){const b=fs.readFileSync(`${SET}\\edge\\${e.file}`);if(createHash('sha256').update(b).digest('hex')!==e.encrypted_sha256)throw new Error('Edge ciphertext mismatch.');const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);if(createHash('sha256').update(plain).digest('hex')!==e.sha256)throw new Error('Edge body mismatch.');const head=plain.subarray(0,8).toString('ascii');const format=head.startsWith('EZBR')?'ezbr':head.startsWith('ESZIP')?'eszip':head.startsWith('PK')?'zip':'other';formats[format]=(formats[format]??0)+1;if(Buffer.from(plain.toString('utf8'),'utf8').equals(plain))utf8++;if(plain.includes(Buffer.from('webzzasosevzymftgszn')))hardcodedSourceRef++}
console.log(JSON.stringify({status:'edge_bodies_verified',functions:m.entries.length,formats,utf8_bodies:utf8,hardcoded_source_project_refs:hardcodedSourceRef,body_bytes_printed:false}));
