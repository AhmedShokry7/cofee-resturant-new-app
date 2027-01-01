import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const branchA = "00000000-0000-0000-0000-000000000031";
const branchB = "00000000-0000-0000-0000-000000000032";
const manager = "00000000-0000-0000-0000-000000000041";
const workerA = "00000000-0000-0000-0000-000000000042";
const workerB = "00000000-0000-0000-0000-000000000043";
const branchInactive = "00000000-0000-0000-0000-000000000034";
const workerInactive = "00000000-0000-0000-0000-000000000044";

try {
  await db.exec(`create role anon; create role authenticated;
create schema auth; create schema hr; create schema identity; create schema core;
create table identity.permissions(code text primary key,description text);
insert into identity.permissions values('hr.attendance.manage','old');
create table identity.staff_members(id uuid primary key,user_id uuid,status text,full_name text);
create table identity.staff_roles(staff_id uuid,branch_id uuid);
create table core.branches(id uuid primary key,name_ar text,name_en text,is_active boolean);
create table hr.employment_records(staff_id uuid,employee_number text,employment_status text);
create table hr.attendance_sessions(staff_id uuid,clock_in timestamptz,clock_out timestamptz);
create table hr.attendance_corrections(
 id uuid primary key default gen_random_uuid(),staff_id uuid,branch_id uuid,session_id uuid,
 proposed_clock_in timestamptz,proposed_clock_out timestamptz,reason text,requested_by uuid,
 status text not null default 'pending');
create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('test.user_id',true),'')::uuid$$;
create function hr.require_permission(text) returns uuid language plpgsql stable as $$
begin if current_setting('test.permission',true) <> 'yes' then raise exception 'permission denied' using errcode='42501'; end if;
return auth.uid(); end$$;
create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
create function hr.is_owner() returns boolean language sql stable as $$select false$$;
create function identity.manages_all_branches() returns boolean language sql stable as $$select false$$;
create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$
 select exists(select 1 from identity.staff_roles r join core.branches b on b.id=r.branch_id
 where r.staff_id=auth.uid() and r.branch_id=$1 and b.is_active)$$;
create function hr.can_access_staff(uuid) returns boolean language sql stable as $$
 select $1=auth.uid() or exists(select 1 from identity.staff_roles mine join identity.staff_roles target using(branch_id)
 where mine.staff_id=auth.uid() and target.staff_id=$1)$$;
create function hr.assert_staff_access(uuid) returns void language plpgsql stable as $$
begin if not hr.can_access_staff($1) then raise exception 'staff out of scope' using errcode='42501'; end if; end$$;
create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
insert into core.branches values
 ('${branchA}','فرع أ','Branch A',true),('${branchB}','فرع ب','Branch B',true);
insert into identity.staff_members values
 ('${manager}','00000000-0000-0000-0000-000000000051','active','Manager'),
 ('${workerA}','00000000-0000-0000-0000-000000000052','active','Worker A'),
 ('${workerB}','00000000-0000-0000-0000-000000000053','active','Worker B'),
 ('${workerInactive}','00000000-0000-0000-0000-000000000054','active','Inactive Branch Worker');
insert into core.branches values ('${branchInactive}','فرع مغلق','Inactive Branch',false);
insert into identity.staff_roles values
 ('${manager}','${branchA}'),('${workerA}','${branchA}'),('${workerB}','${branchB}'),
 ('${manager}','${branchInactive}'),('${workerInactive}','${branchInactive}');
insert into hr.employment_records values
 ('${workerA}','A-1','active'),('${workerB}','B-1','active'),('${workerInactive}','I-1','active');
grant usage on schema auth,hr,identity,core to authenticated;
`);
  const migration = await Deno.readTextFile(
    new URL(
      "../migrations/313_admin_hr_attendance_manual_entries.sql",
      import.meta.url,
    ),
  );
  await db.exec(migration);
  await db.exec(`set test.user_id='${manager}'; set test.permission='yes'`);

  const employees = await db.query<{ employees: Array<{ staff_id: string }> }>(
    "select (public.admin_hr_attendance_staff()->'employees')::jsonb as employees",
  );
  const visible = employees.rows[0].employees.map((row) => row.staff_id);
  if (
    !visible.includes(workerA) ||
    visible.includes(workerB) ||
    visible.includes(workerInactive)
  ) {
    throw new Error(
      "313 attendance list did not enforce active managed branches",
    );
  }

  const inserted = await db.query<{ status: string; branch_id: string }>(
    `select result->>'status' as status,result->>'branch_id' as branch_id
       from (select public.admin_hr_request_attendance_record(
         $1,$2,'2026-12-30','08:00','16:00','Approved historical attendance correction') as result) q`,
    [workerA, branchA],
  );
  if (
    inserted.rows[0].status !== "pending" ||
    inserted.rows[0].branch_id !== branchA
  ) {
    throw new Error("313 request did not remain pending in the managed branch");
  }
  const sessions = await db.query<{ count: number }>(
    "select count(*)::int as count from hr.attendance_sessions",
  );
  if (sessions.rows[0].count !== 0) {
    throw new Error("313 directly created a session before review");
  }

  try {
    await db.query(
      `select public.admin_hr_request_attendance_record($1,$2,'2026-12-30','08:00','16:00','Out of scope')`,
      [workerB, branchB],
    );
    throw new Error("313 accepted a branch outside the manager's scope");
  } catch (error) {
    if (
      !(error instanceof Error) ||
      !/staff out of scope|employee branch is not available/.test(error.message)
    ) {
      throw error;
    }
  }
  try {
    await db.query(
      `select public.admin_hr_request_attendance_record($1,$2,'2026-12-30','08:00','16:00','Inactive branch')`,
      [workerInactive, branchInactive],
    );
    throw new Error("313 accepted an inactive branch");
  } catch (error) {
    if (
      !(error instanceof Error) ||
      !/employee branch is not available/.test(error.message)
    ) {
      throw error;
    }
  }
  const acl = await db.query<{
    anon_execute: boolean;
    authenticated_execute: boolean;
  }>(`
    select
      has_function_privilege('anon',
        'public.admin_hr_request_attendance_record(uuid,uuid,date,time without time zone,time without time zone,text)',
        'execute') as anon_execute,
      has_function_privilege('authenticated',
        'public.admin_hr_request_attendance_record(uuid,uuid,date,time without time zone,time without time zone,text)',
        'execute') as authenticated_execute
  `);
  if (acl.rows[0].anon_execute || !acl.rows[0].authenticated_execute) {
    throw new Error("313 attendance request ACL is not authenticated-only");
  }
  console.log(
    "313 active-branch scope, inactive-branch denial, pending-only behavior, and authenticated ACL passed",
  );
} finally {
  await db.close();
}
