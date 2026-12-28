// Inspect decrypted archive TOC in memory; never writes database plaintext.
import { createDecipheriv, createHash } from 'node:crypto';
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { scryptSync } from 'node:crypto';

const SOURCE = 'webzzasosevzymftgszn';
const root = resolve(import.meta.dirname, '../..');
const privateRoot = resolve(root, '.tmp/supabase-migration');
const directory = resolve(root, process.argv[2] ?? '.tmp/supabase-migration/database-backup-20261226');
const inventoryPath = resolve(root, process.argv[3] ?? '.tmp/supabase-migration/source-inventory/inventory.json');
if (!directory.startsWith(privateRoot + '\\') || !inventoryPath.startsWith(privateRoot + '\\')) throw new Error('Evidence must stay in the private migration directory.');
const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
if (!passphrase) throw new Error('Backup key is unavailable.');
const manifest = JSON.parse(await readFile(join(directory,'manifest.json'),'utf8'));
const inventory = JSON.parse(await readFile(inventoryPath,'utf8'));
if (manifest.source_project_ref !== SOURCE || inventory.source_project_ref !== SOURCE || !manifest.complete) throw new Error('Source identity or archive completion mismatch.');
async function decryptEntry(entry) {
  const bytes = await readFile(join(directory, entry.file));
  if (bytes.length !== entry.encrypted_size_bytes || createHash('sha256').update(bytes).digest('hex') !== entry.encrypted_sha256) throw new Error(`${entry.kind} encrypted archive checksum mismatch.`);
  const decipher = createDecipheriv('aes-256-gcm',scryptSync(passphrase,bytes.subarray(8,24),32),bytes.subarray(24,36));
  decipher.setAuthTag(bytes.subarray(-16));
  const plain = Buffer.concat([decipher.update(bytes.subarray(36,-16)),decipher.final()]);
  if (plain.length !== entry.plaintext_size_bytes || createHash('sha256').update(plain).digest('hex') !== entry.plaintext_sha256) throw new Error(`${entry.kind} plaintext archive checksum mismatch.`);
  return plain;
}
async function tocForEntry(entry) {
  const plain = await decryptEntry(entry);
  const restore = spawn(resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe'),['--list'],{stdio:['pipe','pipe','pipe'],windowsHide:true});
  let toc = '';
  restore.stdout.on('data', bytes => { toc += bytes.toString('utf8'); });
  restore.stderr.resume();
  restore.stdin.on('error', () => {});
  const exit = new Promise(resolveExit => restore.once('close', code => resolveExit(code)));
  restore.stdin.end(plain);
  if (await exit !== 0) throw new Error(`pg_restore rejected ${entry.kind}.`);
  return toc.split(/\r?\n/);
}
const main = manifest.files.find(item => item.kind === 'database');
if (!main) throw new Error('Main database archive is missing.');
const mainRows = await tocForEntry(main);
const supplemental = manifest.files.find(item => item.kind === 'pg_net_runtime');
const net = supplemental ? JSON.parse((await decryptEntry(supplemental)).toString('utf8')) : null;
if (net && (!Array.isArray(net.responses) || !Array.isArray(net.request_queue) || !net.request_queue_sequence)) throw new Error('Supplemental pg_net data is incomplete.');
const rows = mainRows;
const tableData = new Set();
for (const line of rows) {
  const match = line.match(/^\d+;\s+\d+\s+\d+\s+TABLE DATA\s+(\S+)\s+(\S+)\s+/);
  if (match) tableData.add(`${match[1]}.${match[2]}`);
}
if (net) { tableData.add('net._http_response'); tableData.add('net.http_request_queue'); }
const baseTables = inventory.sections.relations.filter(item => item.relkind === 'r' && !item.relispartition).map(item => `${item.schema_name}.${item.name}`);
const missing = baseTables.filter(name => !tableData.has(name));
const sequenceSets = new Set();
for (const line of rows) {
  const match = line.match(/^\d+;\s+\d+\s+\d+\s+SEQUENCE SET\s+(\S+)\s+(\S+)\s+/);
  if (match) sequenceSets.add(`${match[1]}.${match[2]}`);
}
if (net) sequenceSets.add('net.http_request_queue_id_seq');
const expectedSequences = inventory.sections.sequences.map(item => `${item.schemaname}.${item.sequencename}`);
const missingSequences = expectedSequences.filter(name => !sequenceSets.has(name));
const countsEntry = manifest.files.find(item => item.kind === 'snapshot_counts');
const countLines = countsEntry ? (await decryptEntry(countsEntry)).toString('utf8').trim().split(/\r?\n/) : [];
if (countsEntry && countLines.shift() !== 'read_only|on') throw new Error('Snapshot count session was not read-only.');
const rootLines = countLines.filter(line => !line.startsWith('partition|'));
const partitionLines = countLines.filter(line => line.startsWith('partition|'));
const counts = new Map(rootLines.map(line => { const split = line.lastIndexOf('|'); return [line.slice(0,split),Number(line.slice(split+1))]; }));
const partitionCounts = partitionLines.map(line => { const match=line.match(/^partition\|([^|]+)\|([^|]+)\|(\d+)$/); if (!match) throw new Error('Malformed partition count.'); return {root:match[1], child:match[2], count:Number(match[3])}; });
const countTargets = inventory.sections.relations.filter(item => ['r','p'].includes(item.relkind) && !item.relispartition).map(item => `${item.schema_name}.${item.name}`);
const missingCounts = countTargets.filter(name => !counts.has(name));
const netCountMismatch = !!net && (counts.get('net._http_response') !== net.responses.length || counts.get('net.http_request_queue') !== net.request_queue.length);
const partitionRoots = inventory.sections.relations.filter(item => item.relkind === 'p' && !item.relispartition).map(item => `${item.schema_name}.${item.name}`);
const partitions = inventory.sections.relations.filter(item => item.relispartition && item.relkind === 'r').map(item => `${item.schema_name}.${item.name}`);
const missingPartitionData = partitions.filter(name => !tableData.has(name));
const missingPartitionCounts = partitions.filter(name => !partitionCounts.some(item => item.child===name));
const partitionRootMismatches = partitionRoots.filter(root => counts.get(root)!==partitionCounts.filter(item=>item.root===root).reduce((sum,item)=>sum+item.count,0));
const required = ['auth.users','auth.identities','storage.buckets','storage.objects','supabase_migrations.schema_migrations','cron.job'];
const special = ['cron.job','cron.job_run_details','cron.jobid_seq','cron.runid_seq','vault.secrets','net._http_response','net.http_request_queue','net.http_request_queue_id_seq','catalog.active_categories_cache','catalog.popular_products_cache','marketing.active_coupons_cache','marketing.published_banners_cache'];
const specialEntries = Object.fromEntries(special.map(name => {
  const [schema, object] = name.split('.');
  const matches = rows.filter(line => new RegExp(`^\\d+;\\s+\\d+\\s+\\d+\\s+(.+?)\\s+${schema}\\s+${object}(?:\\s|$)`).test(line));
  return [name, matches.map(line => line.match(new RegExp(`^\\d+;\\s+\\d+\\s+\\d+\\s+(.+?)\\s+${schema}\\s+${object}(?:\\s|$)`))?.[1] ?? 'unknown')];
}));
if (net) {
  specialEntries['net._http_response'] = ['ENCRYPTED JSON ROW EXPORT'];
  specialEntries['net.http_request_queue'] = ['ENCRYPTED JSON ROW EXPORT'];
  specialEntries['net.http_request_queue_id_seq'] = ['ENCRYPTED SEQUENCE STATE'];
}
const result = {
  source_project_ref: SOURCE,
  archive_readable: true,
  authenticated_decryption_verified: true,
  table_data_entries: tableData.size,
  main_table_data_entries: mainRows.filter(line => /^\d+;\s+\d+\s+\d+\s+TABLE DATA\s+/.test(line)).length,
  supplemental_json_tables: net ? 2 : 0,
  supplemental_pg_net_response_rows: net?.responses.length ?? null,
  supplemental_pg_net_queued_requests: net?.request_queue.length ?? null,
  supplemental_pg_net_sequence_captured: !!net?.request_queue_sequence,
  supplemental_counts_match_snapshot: net ? !netCountMismatch : null,
  inventoried_nonpartition_base_tables: baseTables.length,
  missing_inventoried_table_data: missing,
  inventoried_count_targets: countTargets.length,
  snapshot_count_entries: counts.size,
  key_snapshot_counts: Object.fromEntries(['auth.users','auth.identities','storage.buckets','storage.objects','supabase_migrations.schema_migrations','cron.job','vault.secrets','realtime.messages'].map(name=>[name,counts.get(name)??null])),
  missing_snapshot_counts: missingCounts,
  partition_roots: partitionRoots,
  partition_children: partitions.length,
  missing_partition_data: missingPartitionData,
  partition_child_count_entries: partitionCounts.length,
  missing_partition_child_counts: missingPartitionCounts,
  partition_root_sum_mismatches: partitionRootMismatches,
  inventoried_sequences: expectedSequences.length,
  sequence_set_entries: sequenceSets.size,
  missing_inventoried_sequence_sets: missingSequences,
  required_table_data: Object.fromEntries(required.map(name => [name, tableData.has(name)])),
  special_archive_entries: specialEntries,
  function_toc_entries: rows.filter(line => /^\d+;\s+\d+\s+\d+\s+FUNCTION\s+/.test(line)).length,
  extension_toc_entries: rows.filter(line => /^\d+;\s+\d+\s+\d+\s+EXTENSION\s+/.test(line)).length,
  full_restore_verified: false,
};
process.stdout.write(JSON.stringify(result) + '\n');
if (missing.length || missingSequences.length || missingCounts.length || missingPartitionData.length || missingPartitionCounts.length || partitionRootMismatches.length || netCountMismatch || required.some(name => !tableData.has(name))) process.exitCode = 2;
