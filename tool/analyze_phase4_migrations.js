// Read-only comparison of local migration files against an exported ledger.
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const root = path.resolve(__dirname, '..');
const dir = path.join(root, 'supabase', 'migrations');
const ledgerPath = path.join(root, '.tmp', 'phase4-backup', 'migration-ledger.jsonl');
const outPath = path.join(root, '.tmp', 'phase4-backup', 'migration-content-map.json');
const sha = s => crypto.createHash('sha256').update(s).digest('hex');
const normalize = s => s.replace(/^\uFEFF/, '').replace(/\r/g, '').replace(/\s+/g, ' ').trim().replace(/;+$/, '').trim();
// Supabase stores older migrations as split statements without SQL terminators.
// Keep semicolons inside strings, quoted identifiers, comments, and dollar bodies.
function withoutTerminators(sql) {
  let out = '', state = 'normal', dollarTag = '';
  for (let i = 0; i < sql.length; i++) {
    const c = sql[i], next = sql[i + 1];
    if (state === 'normal') {
      if (c === '-' && next === '-') { state = 'line'; out += '--'; i++; }
      else if (c === '/' && next === '*') { state = 'block'; out += '/*'; i++; }
      else if (c === "'") { state = 'single'; out += c; }
      else if (c === '"') { state = 'double'; out += c; }
      else if (c === '$') {
        const match = /^\$[A-Za-z_0-9]*\$/.exec(sql.slice(i));
        if (match) { state = 'dollar'; dollarTag = match[0]; out += dollarTag; i += dollarTag.length - 1; }
        else out += c;
      } else out += c === ';' ? ' ' : c;
    } else if (state === 'line') {
      out += c;
      if (c === '\n') state = 'normal';
    } else if (state === 'block') {
      out += c;
      if (c === '*' && next === '/') { out += '/'; i++; state = 'normal'; }
    } else if (state === 'single' || state === 'double') {
      out += c;
      const quote = state === 'single' ? "'" : '"';
      if (c === quote && next === quote) { out += next; i++; }
      else if (c === quote) state = 'normal';
    } else if (state === 'dollar') {
      if (sql.startsWith(dollarTag, i)) { out += dollarTag; i += dollarTag.length - 1; state = 'normal'; }
      else out += c;
    }
  }
  return out;
}
const canonical = s => normalize(withoutTerminators(s));
const local = fs.readdirSync(dir).filter(n => n.endsWith('.sql')).sort().map(name => {
  const body = fs.readFileSync(path.join(dir, name), 'utf8');
  return { name, version: /^([0-9]+)_/.exec(name)?.[1] ?? null,
    sha256: sha(body), normalizedHash: sha(canonical(body)), bytes: Buffer.byteLength(body), body };
});
const remote = fs.readFileSync(ledgerPath, 'utf8').trim().split(/\r?\n/).map(line => {
  const row = JSON.parse(line);
  const body = Array.isArray(row.statements) ? row.statements.join('\n') : '';
  return {version: row.version, name: row.name, statementCount: row.statements?.length ?? 0,
    normalizedHash: sha(canonical(body)), body};
});
const byHash = new Map();
for (const r of remote) {
  const list = byHash.get(r.normalizedHash) ?? [];
  list.push({version:r.version,name:r.name});
  byHash.set(r.normalizedHash,list);
}
const records = local.map(l => {
  const sameVersion = remote.filter(r => r.version === l.version).map(r => ({version:r.version,name:r.name,
    exactNormalized:r.normalizedHash===l.normalizedHash}));
  const exactBody = byHash.get(l.normalizedHash) ?? [];
  return {name:l.name,version:l.version,sha256:l.sha256,bytes:l.bytes,
    sameVersion,exactBody};
});
const remoteRecords = remote.map(r => ({version:r.version,name:r.name,statementCount:r.statementCount,
  normalizedHash:r.normalizedHash,matchedLocal:local.filter(l=>l.normalizedHash===r.normalizedHash).map(l=>l.name)}));
fs.writeFileSync(outPath, JSON.stringify({local:records,remote:remoteRecords},null,2));
console.log(JSON.stringify({local:local.length,remote:remote.length,
  exactBody:records.filter(r=>r.exactBody.length).length,
  sameVersionExact:records.filter(r=>r.sameVersion.some(s=>s.exactNormalized)).length,
  sameVersionDifferent:records.filter(r=>r.sameVersion.length && !r.sameVersion.some(s=>s.exactNormalized)).length,
  noVersionNoBody:records.filter(r=>!r.sameVersion.length&&!r.exactBody.length).length,
  remoteWithoutExact:remoteRecords.filter(r=>!r.matchedLocal.length).length,
  collisions:records.filter(r=>['222','223','262','263'].includes(r.version))},null,2));
