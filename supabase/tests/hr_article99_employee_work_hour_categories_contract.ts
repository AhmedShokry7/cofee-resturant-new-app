import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const otherWorker = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";
try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema hr; create schema identity; create schema extensions;
    create function extensions.gen_random_uuid() returns uuid language sql as $$select gen_random_uuid()$$;
    create table identity.staff_members(id uuid primary key, full_name text not null);
    insert into identity.staff_members values
      ('${manager}','Manager'),('${worker}','Worker'),('${otherWorker}','Other worker');
    create table hr.employment_records(
      staff_id uuid primary key references identity.staff_members(id),
      job_title text not null, employment_status text not null
    );
    insert into hr.employment_records values
      ('${worker}','Barista','active'),('${otherWorker}','Cook','active');
    create table hr.settings(
      id integer primary key check(id=1), business_time_zone text not null default 'Asia/Riyadh',
      updated_by uuid
    );
    insert into hr.settings(id) values(1);
    create table hr.work_schedules(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      branch_id uuid not null, scheduled_start timestamptz not null,
      scheduled_end timestamptz not null, break_minutes integer not null default 0,
      status text not null default 'draft'
    );
    create function hr.business_time_zone() returns text language sql stable
      as $$select 'Asia/Riyadh'::text$$;
    create function hr.require_permission(text) returns uuid language plpgsql as $$begin
      if current_setting('test.settings_manage',true)<>'true'
        or current_setting('test.employee_read',true)<>'true' then raise insufficient_privilege; end if;
      return '${manager}'; end$$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql as $$begin
      if $1 <> '${worker}'::uuid then raise insufficient_privilege; end if;
    end$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable
      as $$select $1='${worker}'::uuid$$;
    create table identity.audit_rows(kind text, object_id uuid, old_value jsonb, new_value jsonb, staff_id uuid);
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid)
      returns void language plpgsql as $$begin
        insert into identity.audit_rows values ($1,$3,$4,$5,$6);
      end$$;
    set test.settings_manage='true'; set test.employee_read='true';
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101110000_hr_standard_schedule_hours.sql", import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101151000_hr_article99_employee_work_hour_categories.sql", import.meta.url,
  )));
  await db.query(`select public.admin_hr_save_schedule_work_hour_policy(
    'daily','Article 98 establishment policy','2020-01-01')`);

  await db.query(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status)
    values ('${worker}','${branch}','2027-02-01 09:00+03','2027-02-01 17:00+03','published')`);
  await denied(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status)
    values ('${worker}','${branch}','2027-02-01 17:00+03','2027-02-01 17:01+03','published')`,
    "the baseline eight-hour cap");

  await denied(`select public.admin_hr_save_article99_employee_work_hour_policy(
    '${worker}',540,'Barista','Cafe','NCAR 1/836','2027-01-01',false,true)`,
    "unconfirmed establishment activity");
  await denied(`select public.admin_hr_save_article99_employee_work_hour_policy(
    '${worker}',540,'Cook','Cafe','NCAR 1/836','2027-01-01',true,true)`,
    "a reviewed job title that differs from the current employment record");
  await denied(`select public.admin_hr_save_article99_employee_work_hour_policy(
    '${otherWorker}',540,'Cook','Cafe','NCAR 1/836','2027-01-01',true,true)`,
    "an employee outside branch/staff scope");
  await denied(`select public.admin_hr_save_article99_employee_work_hour_policy(
    '${worker}',420,'Barista','Cafe','NCAR 1/836','2027-01-01',true,true)`,
    "a new seven-hour limit that conflicts with a future published eight-hour shift");
  await db.exec("set test.employee_read='false'");
  await denied(`select public.admin_hr_article99_employee_work_hour_policies()`,
    "employee policy history without employee-read permission");
  await db.exec("set test.employee_read='true'");

  const policyId = await db.query<{ id: string }>(`select public.admin_hr_save_article99_employee_work_hour_policy(
    '${worker}',540,'Barista','Cafe','NCAR Decision 1/836, license review HR-42','2027-01-01',true,true) as id`);
  await db.query(`update hr.work_schedules set status='cancelled' where staff_id='${worker}'`);
  await db.query(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status)
    values ('${worker}','${branch}','2027-02-01 09:00+03','2027-02-01 18:00+03','published')`);
  await denied(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status)
    values ('${worker}','${branch}','2027-02-01 18:00+03','2027-02-01 18:01+03','published')`,
    "employee-specific nine-hour daily cap");
  await db.query(`update hr.employment_records set job_title='Shift lead' where staff_id='${worker}'`);
  await denied(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status)
    values ('${worker}','${branch}','2027-02-02 09:00+03','2027-02-02 18:00+03','published')`,
    "using an old Article 99 review after the employee job title changes");
  const visible = await db.query<{ policy: Record<string, unknown>[] }>(
    `select public.admin_hr_article99_employee_work_hour_policies() as policy`,
  );
  if (visible.rows[0].policy.length !== 1 || visible.rows[0].policy[0].staff_id !== worker ||
      visible.rows[0].policy[0].currently_applies !== false) {
    throw Error("Article 99 policy listing leaked or omitted the scoped employee");
  }
  if (policyId.rows[0].id.length < 30) throw Error("Article 99 review ID was not returned");
  const audit = await db.query<{ count: number }>(`select count(*)::int as count from identity.audit_rows
    where kind='hr.article99.employee_work_hour_policy' and staff_id='${worker}'`);
  if (audit.rows[0].count !== 1) throw Error("Employee Article 99 policy save was not audited");

  await db.exec("reset role; set role anon");
  const acl = await db.query<{ can_list: boolean; can_save: boolean }>(`
    select has_function_privilege('anon','public.admin_hr_article99_employee_work_hour_policies()','execute') as can_list,
      has_function_privilege('anon','public.admin_hr_save_article99_employee_work_hour_policy(uuid,integer,text,text,text,date,boolean,boolean)','execute') as can_save`);
  if (acl.rows[0].can_list || acl.rows[0].can_save) throw Error("Anonymous Article 99 policy access is available");
  console.log("Article 99 per-employee daily limit, evidence confirmations, current job validation, branch/employee scope, audit and ACL passed");
} finally {
  await db.close();
}

async function denied(sql: string, label: string) {
  try {
    await db.query(sql);
  } catch {
    return;
  }
  throw Error(`${label} was accepted`);
}
