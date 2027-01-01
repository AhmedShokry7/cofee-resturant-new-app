import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";

try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema hr; create schema identity;
    create table identity.staff_members(
      id uuid primary key, full_name text not null, status text not null
    );
    insert into identity.staff_members values
      ('${manager}','Manager','active'),('${worker}','Worker','active');
    create table hr.employment_records(
      staff_id uuid primary key, employment_status text
    );
    insert into hr.employment_records values ('${worker}','active');
    create table hr.settings(id integer primary key, business_time_zone text not null);
    insert into hr.settings values(1,'Asia/Riyadh');
    create table hr.attendance_sessions(
      id uuid primary key, staff_id uuid not null, branch_id uuid not null,
      clock_in timestamptz not null, clock_out timestamptz
    );
    create table hr.attendance_break_intervals(
      id uuid primary key, session_id uuid not null, started_at timestamptz not null,
      ended_at timestamptz
    );
    create function hr.require_permission(text) returns uuid language plpgsql as $$begin
      if current_setting('test.payroll_manage',true)<>'true' then raise insufficient_privilege; end if;
      return '${manager}'; end$$;
    create function identity.manages_all_branches() returns boolean language sql stable
      as $$select current_setting('test.all_branches',true)='true'$$;
    create function hr.attendance_metrics_v2(uuid,date,date)
      returns table(scheduled_minutes integer) language sql stable
      as $$select 240$$;
    set test.payroll_manage='true'; set test.all_branches='true';
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101130000_hr_payroll_attendance_hours.sql",
    import.meta.url,
  )));
  await db.query(`insert into hr.attendance_sessions values
    ('10000000-0000-0000-0000-000000000001','${worker}',
     '20000000-0000-0000-0000-000000000001','2020-01-01 23:00+03','2020-01-02 03:00+03'),
    ('10000000-0000-0000-0000-000000000002','${worker}',
     '20000000-0000-0000-0000-000000000001','2019-12-31 23:00+03',null)`);
  await db.query(`insert into hr.attendance_break_intervals values
    ('30000000-0000-0000-0000-000000000001',
     '10000000-0000-0000-0000-000000000001','2020-01-02 00:00+03','2020-01-02 00:30+03')`);
  const result = await db.query<{ value: Record<string, unknown> }>(`
    select public.admin_hr_payroll_attendance_hours(2020,1) as value`);
  const report = result.rows[0].value;
  const employees = report.employees as Array<Record<string, unknown>>;
  const row = employees.find((employee) => employee.staff_id === worker);
  if (!row || row.actual_work_minutes !== 210 || row.scheduled_minutes !== 240 ||
      row.open_sessions !== 1 || report.records_are_closed_only !== true) {
    throw Error(`Payroll hours report failed: ${JSON.stringify(report)}`);
  }

  await db.exec("set test.all_branches='false'");
  await denied(
    `select public.admin_hr_payroll_attendance_hours(2020,1)`,
    "Payroll preview without all-branch scope",
  );
  await db.exec("set test.all_branches='true'; set test.payroll_manage='false'");
  await denied(
    `select public.admin_hr_payroll_attendance_hours(2020,1)`,
    "Payroll preview without manage permission",
  );
  await db.exec("reset role; set role anon");
  const acl = await db.query<{ can_execute: boolean }>(`
    select has_function_privilege('anon',
      'public.admin_hr_payroll_attendance_hours(integer,integer)','execute') as can_execute`);
  if (acl.rows[0].can_execute) throw Error("Anonymous payroll hours report execution is enabled");
  console.log("Monthly payroll actual/scheduled minutes, local midnight split, breaks, open sessions, all-branch permission and anonymous ACL passed");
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
