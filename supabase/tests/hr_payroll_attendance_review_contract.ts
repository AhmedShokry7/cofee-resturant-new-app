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
    insert into identity.staff_members values ('${worker}','Worker','active');
    create table hr.employment_records(staff_id uuid primary key, employment_status text);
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
    create table hr.payroll_runs(
      id uuid primary key default gen_random_uuid(), period_year integer not null,
      period_month integer not null, status text not null
    );
    create function hr.require_permission(text) returns uuid language plpgsql as $$begin
      if current_setting('test.payroll_manage',true)<>'true' then raise insufficient_privilege; end if;
      return '${manager}'; end$$;
    create function identity.manages_all_branches() returns boolean language sql stable
      as $$select current_setting('test.all_branches',true)='true'$$;
    create function identity.has_permission(text) returns boolean language sql stable
      as $$select case $1
        when 'hr.payroll.manage' then current_setting('test.payroll_manage',true)='true'
        when 'hr.payroll.approve' then current_setting('test.payroll_approve',true)='true'
        else false end$$;
    create function hr.attendance_metrics_v2(uuid,date,date)
      returns table(scheduled_minutes integer) language sql stable
      as $$select 240$$;
    set test.payroll_manage='true'; set test.payroll_approve='true'; set test.all_branches='true';
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101130000_hr_payroll_attendance_hours.sql",
    import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101140000_hr_payroll_attendance_review.sql",
    import.meta.url,
  )));

  await db.query(`insert into hr.payroll_runs values
    ('40000000-0000-0000-0000-000000000001',2020,1,'calculated')`);
  await denied(
    `update hr.payroll_runs set status='approved' where period_year=2020 and period_month=1`,
    "Approval without an attendance review",
  );
  await denied(
    `select public.admin_hr_record_payroll_attendance_review(2020,1,'short')`,
    "Short review note",
  );
  await db.query(`select public.admin_hr_record_payroll_attendance_review(
    2020,1,'Reviewed attendance totals and outstanding sessions')`);
  let status = await db.query<{ value: Record<string, unknown> }>(`
    select public.admin_hr_payroll_attendance_review_status(2020,1) value`);
  if (status.rows[0].value.current !== true || status.rows[0].value.reviewed !== true) {
    throw Error(`Current review status failed: ${JSON.stringify(status.rows[0].value)}`);
  }
  await db.exec("set test.payroll_manage='false'");
  status = await db.query<{ value: Record<string, unknown> }>(`
    select public.admin_hr_payroll_attendance_review_status(2020,1) value`);
  if (status.rows[0].value.current !== true) {
    throw Error("An independently authorized approver could not inspect the current review");
  }
  await db.query(`update hr.payroll_runs set status='approved'
    where period_year=2020 and period_month=1`);
  await db.exec("set test.payroll_manage='true'");

  await db.query(`insert into hr.payroll_runs values
    ('40000000-0000-0000-0000-000000000002',2020,2,'calculated')`);
  await db.query(`select public.admin_hr_record_payroll_attendance_review(
    2020,2,'Reviewed February attendance before approval')`);
  await db.query(`insert into hr.attendance_sessions values
    ('10000000-0000-0000-0000-000000000003','${worker}',
     '20000000-0000-0000-0000-000000000001','2020-02-04 09:00+03','2020-02-04 17:00+03')`);
  status = await db.query<{ value: Record<string, unknown> }>(`
    select public.admin_hr_payroll_attendance_review_status(2020,2) value`);
  if (status.rows[0].value.current !== false) {
    throw Error("Attendance changes did not invalidate the prior review");
  }
  await denied(
    `update hr.payroll_runs set status='approved' where period_year=2020 and period_month=2`,
    "Approval against a stale attendance snapshot",
  );
  await db.query(`select public.admin_hr_record_payroll_attendance_review(
    2020,2,'Reviewed the updated February attendance totals')`);
  await db.query(`update hr.payroll_runs set status='approved'
    where period_year=2020 and period_month=2`);

  await db.exec("set test.all_branches='false'");
  await denied(
    `select public.admin_hr_record_payroll_attendance_review(2020,3,'Review note with sufficient detail')`,
    "Review without all-branch scope",
  );
  await db.exec("set test.all_branches='true'; set test.payroll_manage='false'; set test.payroll_approve='false'");
  await denied(
    `select public.admin_hr_payroll_attendance_review_status(2020,1)`,
    "Review status without payroll manage permission",
  );
  await db.exec("reset role; set role anon");
  const acl = await db.query<{ can_record: boolean; can_read: boolean }>(`
    select has_function_privilege('anon',
      'public.admin_hr_record_payroll_attendance_review(integer,integer,text)','execute') can_record,
      has_function_privilege('anon',
      'public.admin_hr_payroll_attendance_review_status(integer,integer)','execute') can_read`);
  if (acl.rows[0].can_record || acl.rows[0].can_read) {
    throw Error("Anonymous attendance review execution is enabled");
  }
  await db.exec("reset role");
  const grants = await db.query<{
    can_record: boolean;
    can_read: boolean;
    can_select_table: boolean;
    can_insert_table: boolean;
  }>(`
    select has_function_privilege('authenticated',
      'public.admin_hr_record_payroll_attendance_review(integer,integer,text)','execute') can_record,
      has_function_privilege('authenticated',
      'public.admin_hr_payroll_attendance_review_status(integer,integer)','execute') can_read,
      has_table_privilege('authenticated','hr.payroll_attendance_reviews','select') can_select_table,
      has_table_privilege('authenticated','hr.payroll_attendance_reviews','insert') can_insert_table`);
  if (!grants.rows[0].can_record || !grants.rows[0].can_read ||
      grants.rows[0].can_select_table || grants.rows[0].can_insert_table) {
    throw Error(`Unexpected review grants: ${JSON.stringify(grants.rows[0])}`);
  }
  console.log("Payroll attendance review, note validation, snapshot invalidation, approval guard, permission and anonymous ACL passed");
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
