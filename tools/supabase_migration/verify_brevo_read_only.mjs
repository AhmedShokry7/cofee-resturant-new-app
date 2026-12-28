// Validates the private Zurich Brevo credential and sender using read-only APIs.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
const file=path.join(os.homedir(),'.supabase-migration-config','zurich-destination.env');
const values=new Map();for(const line of fs.readFileSync(file,'utf8').split(/\r?\n/)){if(!line||line.startsWith('#'))continue;const i=line.indexOf('=');if(i>0)values.set(line.slice(0,i),line.slice(i+1))}
const key=values.get('EDGE_BREVO_API_KEY'),sender=values.get('EDGE_EMAIL_FROM');
const present=x=>typeof x==='string'&&x.length>0&&!/^__.*__$/.test(x);
if(!present(key)||!present(sender))throw new Error('Brevo credential or sender is not configured privately');
const match=sender.match(/<([^<>\s]+@[^<>\s]+)>|^([^\s<>@]+@[^\s<>@]+)$/),email=(match?.[1]??match?.[2]??'').toLowerCase();
if(!email)throw new Error('Brevo sender format is invalid');
const headers={'api-key':key,accept:'application/json'};
const account=await fetch('https://api.brevo.com/v3/account',{headers,signal:AbortSignal.timeout(15000)});
let senderHttp=null,senderVerified=false,senderMatches=0,senderActive=0,senderVerifiedFlags=0;
if(account.ok){const senders=await fetch('https://api.brevo.com/v3/senders',{headers,signal:AbortSignal.timeout(15000)});senderHttp=senders.status;if(senders.ok){const body=await senders.json(),found=(body.senders??[]).filter(x=>String(x.email??'').toLowerCase()===email);senderMatches=found.length;senderActive=found.filter(x=>x.active===true).length;senderVerifiedFlags=found.filter(x=>x.verified===true||x.isVerified===true).length;senderVerified=senderActive>0||senderVerifiedFlags>0}}
console.log(JSON.stringify({status:account.ok&&senderVerified?'brevo_read_only_validation_passed':'brevo_read_only_validation_incomplete',account_http:account.status,senders_http:senderHttp,configured_sender_match_count:senderMatches,configured_sender_active_count:senderActive,configured_sender_verified_flag_count:senderVerifiedFlags,configured_sender_verified:senderVerified,email_sent:false,credential_printed:false,sender_address_printed:false}));
