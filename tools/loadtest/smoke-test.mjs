import { spawn } from 'node:child_process';
import { once } from 'node:events';

const server = spawn(process.execPath, ['-e', "require('http').createServer((_,res)=>{res.writeHead(200,{'content-type':'application/json'});res.end('{\"ok\":true}');}).listen(18080,'127.0.0.1')"], { stdio: 'ignore' });
try {
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error('local test server did not start')), 5000);
    const poll = async () => {
      try { if ((await fetch('http://127.0.0.1:18080/health')).ok) { clearTimeout(timer); resolve(); return; } } catch {}
      if (server.exitCode !== null) { clearTimeout(timer); reject(new Error('local test server exited early')); return; }
      setTimeout(poll, 50);
    };
    poll();
  });
  const run = async args => {
    const child = spawn(process.execPath, args, { stdio: ['ignore', 'pipe', 'pipe'] });
    let stdout = '', stderr = '';
    child.stdout.setEncoding('utf8').on('data', x => stdout += x);
    child.stderr.setEncoding('utf8').on('data', x => stderr += x);
    const [code] = await once(child, 'close');
    return { code, stdout, stderr };
  };
  const load = await run(['tools/loadtest/local-read-load.mjs', '--url', 'http://127.0.0.1:18080/health', '--users', '10', '--seconds', '2', '--think-ms', '10']);
  if (load.code !== 0) throw new Error(`local GET smoke failed: ${load.stderr}`);
  const result = JSON.parse(load.stdout);
  if (!result.successful || result.errors || result.latency_ms.p95 === null) throw new Error('load summary assertions failed');
  const guard = await run(['tools/loadtest/local-read-load.mjs', '--url', 'https://webzzasosevzymftgszn.supabase.co', '--users', '1', '--seconds', '1']);
  if (guard.code === 0 || !guard.stderr.includes('loopback')) throw new Error('hosted-target safety guard failed');
  console.log(JSON.stringify({ local_get_requests: result.requests, errors: result.errors, p95_ms: result.latency_ms.p95, hosted_target_rejected: true }, null, 2));
} finally {
  server.kill();
  await once(server, 'close');
}
