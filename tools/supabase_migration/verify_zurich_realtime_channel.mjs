// Join an inert destination channel to verify hosted Realtime and let its
// supported service create the rolling managed partitions. Sends no event.
import { spawn } from 'node:child_process';
import { resolve } from 'node:path';

const REF = 'rvmrcmxktkfjaknohopv';
if (process.env.APPROVE_ZURICH_REHEARSAL !== REF ||
    process.env.DEST_PROJECT_REF !== REF ||
    !process.env.DEST_PUBLISHABLE_KEY ||
    !process.env.DEST_SUPABASE_URL?.includes(REF)) {
  throw new Error('Approved Zurich rehearsal and publishable key required.');
}
if (typeof WebSocket !== 'function') throw new Error('Run Node with --experimental-websocket.');
const url = `wss://${REF}.supabase.co/realtime/v1/websocket?apikey=${encodeURIComponent(process.env.DEST_PUBLISHABLE_KEY)}&vsn=1.0.0`;
const ws = new WebSocket(url);
const topic = 'realtime:migration-rehearsal-inert';
let joined = false;
const outcome = await new Promise((resolveOutcome, reject) => {
  const timer = setTimeout(() => { ws.close(); reject(new Error('Realtime join timed out.')); }, 20000);
  ws.addEventListener('open', () => {
    ws.send(JSON.stringify({topic, event:'phx_join', payload:{config:{broadcast:{ack:false,self:false},presence:{enabled:false},postgres_changes:[],private:false}}, ref:'1', join_ref:'1'}));
  });
  ws.addEventListener('message', event => {
    try {
      const frame = JSON.parse(String(event.data));
      if (frame.event === 'phx_reply' && frame.ref === '1') {
        joined = frame.payload?.status === 'ok';
        clearTimeout(timer);
        ws.close();
        resolveOutcome({joined, reason: joined ? null : String(frame.payload?.response?.reason ?? 'join rejected').slice(0,120)});
      }
    } catch { /* Ignore unrelated frames without logging them. */ }
  });
  ws.addEventListener('error', () => { clearTimeout(timer); reject(new Error('Realtime transport failed.')); });
  ws.addEventListener('close', () => { if (!joined) { clearTimeout(timer); reject(new Error('Realtime closed before join.')); } });
});
if (!outcome.joined) throw new Error(`Realtime join failed: ${outcome.reason}`);
const sql = "BEGIN READ ONLY; SELECT count(*)::int FROM pg_inherits WHERE inhparent='realtime.messages'::regclass; COMMIT;";
const psql = resolve('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe');
const child = spawn(psql,['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1'],{env:process.env,stdio:['pipe','pipe','pipe'],windowsHide:true});
const stdout=[],stderr=[]; child.stdout.on('data',x=>stdout.push(x)); child.stderr.on('data',x=>stderr.push(x)); child.stdin.end(sql);
if (await new Promise(done=>child.once('close',done)) !== 0) throw new Error('Realtime partition read-back failed.');
const partitions = Number(Buffer.concat(stdout).toString('utf8').trim());
console.log(JSON.stringify({status:'realtime_inert_channel_joined',joined:true,managed_daily_partitions:partitions,broadcasts_sent:0,source_contacted:false}));
