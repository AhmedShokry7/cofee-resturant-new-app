import dns from 'node:dns/promises';
import net from 'node:net';
const host='db.rvmrcmxktkfjaknohopv.supabase.co';
for (const family of [4,6]) {
  let addresses=[];
  try { addresses=family===4?await dns.resolve4(host):await dns.resolve6(host); }
  catch(e){console.log(JSON.stringify({host,family,dns:e.code||'DNS_FAILURE'}));continue}
  const ip=addresses[0];
  const connection=await new Promise(resolve=>{const s=net.connect({host:ip,port:5432,family});let done=false;const end=(code)=>{if(done)return;done=true;s.destroy();resolve(code)};s.setTimeout(5000,()=>end('TIMEOUT'));s.once('connect',()=>end('CONNECTED'));s.once('error',e=>end(e.code||'CONNECT_FAILURE'))});
  console.log(JSON.stringify({host,family,address_count:addresses.length,tcp_5432:connection}));
}
