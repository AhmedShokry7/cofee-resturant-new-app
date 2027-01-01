import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const otherWorker = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";

try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema hr; create schema identity;
    create table identity.staff_members(id uuid primary key);
    insert into identity.staff_members values ('${manager}'),('${worker}'),('${otherWorker}');
    create table hr.settings(
      id integer primary key check(id=1),
      business_time_zone text not null default 'Asia/Riyadh',
      updated_by uuid
    );
    insert into hr.settings(id) values(1);
    create table hr.work_schedules(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      branch_id uuid not null, scheduled_start timestamptz not null,
      scheduled_end timestamptz not null, break_minutes integer not null default 0,
      status text not null default 'draft',
      check(scheduled_end>scheduled_start),
      check(break_minutes>=0 and break_minutes*interval '1 minute'<scheduled_end-scheduled_start)
    );
    insert into hr.work_schedules(
      staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status
    ) values ('${otherWorker}','${branch}','2027-02-01 09:00+03','2027-02-01 18:00+03',0,'published');
    create function hr.business_time_zone() returns text language sql stable
      as $$select 'Asia/Riyadh'::text$$;
    create function hr.require_permission(text) returns uuid language plpgsql as $$begin
      if current_setting('test.settings_manage',true)<>'true' then raise insufficient_privilege; end if;
      return '${manager}'; end$$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid)
      returns void language sql as $$select$$;
    set test.settings_manage='true';
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101110000_hr_standard_schedule_hours.sql",
    import.meta.url,
  )));

  await db.query(`insert into hr.work_schedules(
      staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status
    ) values ('${worker}','${branch}','2027-02-01 09:00+03','2027-02-01 17:30+03',30,'draft')`);
  await denied(
    `update hr.work_schedules set status='published' where staff_id='${worker}'`,
    "Publishing before the establishment policy is configured",
  );
  await denied(
    `select public.admin_hr_save_schedule_work_hour_policy(
      'daily','HR-WORK-HOURS-2027','2020-01-01')`,
    "Adopting a policy while a prior published shift exceeds it",
  );
  await db.query(`update hr.work_schedules set status='cancelled' where staff_id='${otherWorker}'`);
  await db.exec("set test.settings_manage='false'");
  await denied(
    `select public.admin_hr_save_schedule_work_hour_policy(
      'daily','HR-WORK-HOURS-2027','2020-01-01')`,
    "Saving without HR settings permission",
  );
  await db.exec("set test.settings_manage='true'");
  await denied(
    `select public.admin_hr_save_schedule_work_hour_policy(
      'daily','HR-WORK-HOURS-2027','9999-12-31')`,
    "Setting a future policy without a versioned policy workflow",
  );

  await db.query(`select public.admin_hr_save_schedule_work_hour_policy(
    'daily','WORK-REGS-2027','2020-01-01')`);
  const policy = await db.query<{ policy: Record<string, unknown> }>(
    `select public.admin_hr_schedule_work_hour_policy() as policy`,
  );
  if (policy.rows[0].policy.standard_work_hour_basis !== "daily") {
    throw Error("The daily establishment policy was not persisted");
  }
  await db.query(`update hr.work_schedules set status='published' where staff_id='${worker}'`);
  await db.query(`insert into hr.work_schedules(
      staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status
    ) values ('${otherWorker}','${branch}','2027-02-01 09:00+03','2027-02-01 17:30+03',30,'published')`);

  await denied(`insert into hr.work_schedules(
      staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status
    ) values ('${worker}','${branch}','2027-02-01 18:00+03','2027-02-01 18:31+03',0,'draft')`,
    "Publishing over eight actual hours in the same local day",
  );
  await denied(
    `insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status)
      values ('${worker}','${branch}','2027-02-02 22:00+03','2027-02-03 03:00+03',0,'published')`,
    "Publishing a cross-local-day shift on the daily basis",
  );
  await db.query(`update hr.work_schedules set status='cancelled'
    where scheduled_start='2027-02-01 18:00+03'`);

  await db.query(`select public.admin_hr_save_schedule_work_hour_policy(
    'weekly','WORK-REGS-2027','2020-01-01')`);
  await db.query(`insert into hr.work_schedules(
      staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status
    ) values
      ('${worker}','${branch}','2027-02-02 09:00+03','2027-02-02 17:30+03',30,'draft'),
      ('${worker}','${branch}','2027-02-03 09:00+03','2027-02-03 17:30+03',30,'draft'),
      ('${worker}','${branch}','2027-02-04 09:00+03','2027-02-04 17:30+03',30,'draft'),
      ('${worker}','${branch}','2027-02-05 09:00+03','2027-02-05 17:30+03',30,'draft'),
      ('${worker}','${branch}','2027-02-06 09:00+03','2027-02-06 17:30+03',30,'draft')`);
  await denied(
    `insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status)
      values ('${worker}','${branch}','2027-02-07 09:00+03','2027-02-07 10:00+03',0,'published')`,
    "Publishing over forty-eight actual hours in a week",
  );

  await db.exec("reset role; set role anon");
  const acl = await db.query<{ can_save: boolean; can_read: boolean }>(`
    select has_function_privilege('anon',
      'public.admin_hr_save_schedule_work_hour_policy(text,text,date)','execute') as can_save,
      has_function_privilege('anon','public.admin_hr_schedule_work_hour_policy()','execute') as can_read`);
  if (acl.rows[0].can_save || acl.rows[0].can_read) {
    throw Error("Anonymous schedule-policy access is available");
  }
  console.log(
    "Standard work-hour policy, effective date, explicit setup gate, daily/weekly actual-hour caps, cross-boundary shifts, audit path and ACL passed",
  );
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
