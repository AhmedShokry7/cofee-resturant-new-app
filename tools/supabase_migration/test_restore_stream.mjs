import { spawn } from 'node:child_process';
import { createReadStream } from 'node:fs';
import { resolve } from 'node:path';

const source = resolve(process.argv[2] ?? '');
const root = resolve(import.meta.dirname, '../..');
if (!source.startsWith(resolve(root, '.tmp') + '\\')) throw new Error('Test archive must be private.');
const restore = spawn(resolve(root, '.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe'), ['--list'], { stdio: ['pipe','ignore','pipe'], windowsHide: true });
let diagnostic = '';
restore.stderr.on('data', bytes => { diagnostic += bytes.toString('utf8').slice(0, 200); });
restore.stdin.on('error', () => {});
createReadStream(source).pipe(restore.stdin);
restore.once('exit', code => {
  const error_kind = /seek|random.access|position/i.test(diagnostic) ? 'requires_seek' : /valid archive|format/i.test(diagnostic) ? 'archive_format' : /open|file/i.test(diagnostic) ? 'open_error' : 'other';
  process.stdout.write(JSON.stringify({ pg_restore_stdin_list_exit: code, error_kind }) + '\n');
  process.exitCode = code ?? 1;
});
