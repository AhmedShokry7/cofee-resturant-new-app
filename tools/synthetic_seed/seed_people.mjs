// Application identity rows for Auth users created by seed_auth.mjs.
import { createHash } from 'node:crypto';
import { readFileSync, existsSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';
const root=resolve('tools/synthetic_seed');
const authPath=resolve(root,'.seed_auth_checkpoint.json');
const statePath=resolve(root,'.seed_people_checkpoint.json');
const sqlPath=resolve(root,'people.sql');
const project='webzzasosevzymftgszn';
const q=v=>`'${String(v).replaceAll("'","''")}'`;
function id(scope,n){const b=Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0,16));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;const h=b.toString('hex');return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`}
if(!existsSync(authPath)) throw Error('Auth checkpoint missing. Create supported Auth users first.');
const auth=JSON.parse(readFileSync(authPath,'utf8'));
if(auth.project!==project) throw Error('Auth checkpoint project mismatch');
const names=['عبدالله','محمد','أحمد','خالد','سارة','نورة','فاطمة','ريم','ليان','هند','راشد','عمر','يوسف','فيصل','عبدالعزيز','مريم','دانة','جود','تركي','مشاعل'];
const families=['العتيبي','القحطاني','الشمري','الغامدي','الحربي','الدوسري','المطيري','الزهراني','السبيعي','المالكي'];
const roles=['manager','branch_manager','cashier','staff','kitchen'];
const sql=[];
const all=Object.keys(auth.created);
if(all.length!==1040) throw Error(`Expected 1040 Auth users, found ${all.length}`);
for(let i=1;i<=1000;i++){
  const email=`customer${String(i).padStart(4,'0')}@newcoffee.example`,uid=auth.created[email];
  if(!uid) throw Error(`Missing Auth user ${email}`);
  const name=`${names[(i-1)%20]} ${names[Math.floor((i-1)/20)%20]} ${families[Math.floor((i-1)/400)%10]}`;
  sql.push(`insert into identity.profiles(id,full_name,email,language,is_vip) values ('${uid}',${q(name)},${q(email)},${q(i%5===0?'en':'ar')},${i%20===0}) on conflict (id) do update set full_name=excluded.full_name,email=excluded.email,language=excluded.language,is_vip=excluded.is_vip;`);
}
for(let i=1;i<=40;i++){
  const kind=i<=25?'employee':'representative',index=i<=25?i:i-25;
  const email=`${kind}${String(index).padStart(3,'0')}@newcoffee.example`,uid=auth.created[email];
  if(!uid) throw Error(`Missing Auth staff user ${email}`);
  const staffId=id('staff',i),branchId=id('branch',i<=25?Math.floor((i-1)/5):(i-26)%5);
  const role=i<=25?roles[(i-1)%5]:'staff';
  const name=`${names[(i+3)%20]} ${families[(i+2)%10]}`;
  sql.push(`insert into identity.staff_members(id,user_id,status,full_name,email,accepted_at) values ('${staffId}','${uid}','active',${q(name)},${q(email)},now()) on conflict (id) do nothing;`);
  sql.push(`insert into identity.staff_roles(staff_id,role_id,branch_id) select '${staffId}',r.id,${role==='manager'?'null':`'${branchId}'`} from identity.roles r where r.code=${q(role)} on conflict do nothing;`);
  if(kind==='representative') sql.push(`insert into orders.delivery_representatives(id,branch_id,staff_id,active,availability,max_concurrent_deliveries) values ('${id('rep',index)}','${branchId}','${staffId}',true,'available',3) on conflict (id) do nothing;`);
}
sql.push(`do $$ begin if (select count(*) from identity.profiles where email like '%@newcoffee.example') <> 1000 then raise exception 'customer profile seed count mismatch'; end if; if (select count(*) from identity.staff_members where email like '%@newcoffee.example') <> 40 then raise exception 'staff seed count mismatch'; end if; if (select count(*) from identity.staff_roles sr join identity.staff_members sm on sm.id=sr.staff_id where sm.email like '%@newcoffee.example') <> 40 then raise exception 'staff role assignment count mismatch'; end if; end $$;`);
writeFileSync(sqlPath,`begin;\n${sql.join('\n')}\ncommit;\n`);
const execute=process.argv.includes('--execute');
if(!execute){console.log('Generated people.sql for 1000 customer profiles, 25 employees, and 15 representatives. No hosted writes.');process.exit(0)}
if(process.env.NEW_COFFEE_SEED_TARGET!==project || !process.env.PGPASSWORD) throw Error('Explicit project and database password required');
if(existsSync(statePath)){console.log('People phase already checkpointed.');process.exit(0)}
const psql=resolve('.tmp/postgres-tools/bin/psql.exe');
const result=spawnSync(psql,['-X','-v','ON_ERROR_STOP=1','-h',`db.${project}.supabase.co`,'-U','postgres','-d','postgres','-f',sqlPath],{encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:1024*1024*8});
if(result.status!==0) throw Error(`People phase failed: ${result.stderr.slice(0,1200)}`);
writeFileSync(statePath,JSON.stringify({project,complete:true,auth_count:all.length}));
console.log('People phase complete.');
