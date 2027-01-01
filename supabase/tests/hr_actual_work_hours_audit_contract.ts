import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const branch = "00000000-0000-0000-0000-000000000011";
const otherBranch = "00000000-0000-0000-0000-000000000012";

try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema hr; create schema identity;
    create table identity.staff_members(id uuid primary key, full_name text not null);
    insert into identity.staff_members values
      ('${manager}','Manager'), ('${worker}','Worker');
    create table hr.settings(
      id integer primary key check(id=1),
      business_time_zone text not null default 'Asia/Riyadh',
      standard_work_hour_basis text,
      standard_work_hour_reference text,
      standard_work_hour_effective_on date
    );
    insert into hr.settings(id,standard_work_hour_basis,standard_work_hour_reference,
      standard_work_hour_effective_on)
      values(1,'daily','WORK-HOURS','2020-01-01');
    create table hr.attendance_sessions(
      id uuid primary key, staff_id uuid not null, branch_id uuid not null,
      clock_in timestamptz not null, clock_out timestamptz
    );
    create table hr.employment_records(
      staff_id uuid not null, job_title text not null, employment_status text not null
    );
    insert into hr.employment_records values ('${worker}','Barista','active');
    create table hr.attendance_break_intervals(
      id uuid primary key, session_id uuid not null, started_at timestamptz not null,
      ended_at timestamptz
    );
    create table hr.article99_employee_work_hour_policies(
      staff_id uuid not null, daily_work_limit_minutes integer not null,
      job_title_at_review text not null,
      status text not null, establishment_activity_verified boolean not null,
      employee_job_verified boolean not null, effective_from date not null,
      effective_to date
    );
    create function hr.require_staff() returns uuid language sql as $$select '${manager}'::uuid$$;
    create function identity.has_permission(text) returns boolean language sql stable
      as $$select current_setting('test.audit_permission',true)='true'$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable
      as $$select current_setting('test.branch_scope',true)='true'$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable
      as $$select true$$;
    set test.audit_permission='true'; set test.branch_scope='true';
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101120000_hr_actual_work_hours_audit.sql",
    import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101152000_hr_article99_actual_work_audit.sql",
    import.meta.url,
  )));

  await db.query(`insert into hr.attendance_sessions values
    ('10000000-0000-0000-0000-000000000001','${worker}','${branch}',
      '2027-02-01 09:00+03','2027-02-01 18:00+03'),
    ('10000000-0000-0000-0000-000000000002','${worker}','${branch}',
      '2027-02-02 23:00+03','2027-02-03 03:00+03')`);
  await db.query(`insert into hr.attendance_break_intervals values
    ('20000000-0000-0000-0000-000000000001',
      '10000000-0000-0000-0000-000000000001','2027-02-01 12:00+03','2027-02-01 12:30+03'),
    ('20000000-0000-0000-0000-000000000002',
      '10000000-0000-0000-0000-000000000001','2027-02-01 15:00+03','2027-02-01 15:15+03'),
    ('20000000-0000-0000-0000-000000000003',
      '10000000-0000-0000-0000-000000000002','2027-02-03 00:00+03','2027-02-03 00:30+03')`);

  const daily = await audit("2027-02-01", "2027-02-03");
  const dailyItems = daily.items as Array<Record<string, unknown>>;
  if (daily.basis !== "daily" || dailyItems.length !== 1 ||
      dailyItems[0].recorded_minutes !== 495 ||
      dailyItems[0].period_start !== "2027-02-01") {
    throw Error(`Daily actual-work aggregation/break subtraction failed: ${JSON.stringify(daily)}`);
  }

  await db.query(`insert into hr.article99_employee_work_hour_policies values
    ('${worker}',540,'Barista','active',true,true,'2027-02-01',null)`);
  const article99NineHours = await audit("2027-02-01", "2027-02-01");
  if ((article99NineHours.items as unknown[]).length !== 0) {
    throw Error(`A verified 9-hour Article 99 employee was flagged at 8h15m: ${JSON.stringify(article99NineHours)}`);
  }
  await db.query(`insert into hr.attendance_sessions values
    ('10000000-0000-0000-0000-000000000003','${worker}','${branch}',
      '2027-02-01 18:00+03','2027-02-01 18:46+03')`);
  const article99OverNineHours = await audit("2027-02-01", "2027-02-01");
  const article99Overages = article99OverNineHours.items as Array<Record<string, unknown>>;
  if (article99Overages.length !== 1 || article99Overages[0].recorded_minutes !== 541 ||
      article99Overages[0].limit_minutes !== 540) {
    throw Error(`Article 99 actual-work boundary failed: ${JSON.stringify(article99OverNineHours)}`);
  }

  const splitDays = await db.query<{ local_day: string; minutes: number }>(`
    select (x->>'period_start')::date::text as local_day,
      (x->>'recorded_minutes')::integer as minutes
      from jsonb_array_elements(
        public.admin_hr_actual_work_hours_audit('2027-02-02','2027-02-03',null)->'items'
      ) x`);
  if (splitDays.rows.length !== 0) {
    throw Error("Cross-midnight work was incorrectly combined into a daily overage");
  }

  await db.query(`update hr.settings set standard_work_hour_basis='weekly' where id=1`);
  await db.query(`delete from hr.attendance_sessions`);
  for (let day = 1; day <= 6; day++) {
    const date = `2027-02-${String(day).padStart(2, "0")}`;
    const id = `30000000-0000-0000-0000-${String(day).padStart(12, "0")}`;
    await db.query(`insert into hr.attendance_sessions values
      ('${id}','${worker}','${branch}','${date} 09:00+03','${date} 18:00+03')`);
    await db.query(`insert into hr.attendance_break_intervals values
      ('40000000-0000-0000-0000-${String(day).padStart(12, "0")}',
       '${id}','${date} 12:00+03','${date} 12:30+03')`);
  }
  const weekly = await audit("2027-02-01", "2027-02-07");
  const weeklyItems = weekly.items as Array<Record<string, unknown>>;
  if (weekly.basis !== "weekly" || weeklyItems.length !== 1 ||
      weeklyItems[0].recorded_minutes !== 3060 || weeklyItems[0].limit_minutes !== 2880) {
    throw Error(`Weekly actual-work aggregation failed: ${JSON.stringify(weekly)}`);
  }

  await db.exec("set test.audit_permission='false'");
  await denied(
    `select public.admin_hr_actual_work_hours_audit('2027-02-01','2027-02-07',null)`,
    "Missing attendance/schedule read permission",
  );
  await db.exec("set test.audit_permission='true'; set test.branch_scope='false'");
  await denied(
    `select public.admin_hr_actual_work_hours_audit('2027-02-01','2027-02-07','${otherBranch}')`,
    "Out-of-scope branch audit",
  );

  await db.exec("reset role; set role anon");
  const acl = await db.query<{ can_execute: boolean }>(`
    select has_function_privilege('anon',
      'public.admin_hr_actual_work_hours_audit(date,date,uuid)','execute') as can_execute`);
  if (acl.rows[0].can_execute) throw Error("Anonymous actual-work audit execution is enabled");
  console.log("Actual-work local-day/week split, Article 98/99 daily thresholds, multiple-break subtraction, permission, branch scope and anonymous ACL passed");
} finally {
  await db.close();
}

async function audit(from: string, to: string): Promise<Record<string, unknown>> {
  const result = await db.query<{ value: Record<string, unknown> }>(
    `select public.admin_hr_actual_work_hours_audit('${from}','${to}',null) as value`,
  );
  return result.rows[0].value;
}

async function denied(sql: string, label: string) {
  try {
    await db.query(sql);
  } catch {
    return;
  }
  throw Error(`${label} was accepted`);
}
