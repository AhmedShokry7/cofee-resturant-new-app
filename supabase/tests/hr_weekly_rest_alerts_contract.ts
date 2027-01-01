import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const branchA = "00000000-0000-0000-0000-000000000010";
const branchB = "00000000-0000-0000-0000-000000000011";
const worker = "00000000-0000-0000-0000-000000000020";
const normalWorker = "00000000-0000-0000-0000-000000000021";
const managerA = "00000000-0000-0000-0000-000000000030";
const managerB = "00000000-0000-0000-0000-000000000031";
const owner = "00000000-0000-0000-0000-000000000032";
const userA = "00000000-0000-0000-0000-000000000040";
const userB = "00000000-0000-0000-0000-000000000041";
const userOwner = "00000000-0000-0000-0000-000000000042";
const userAttendanceOnly = "00000000-0000-0000-0000-000000000043";
const attendanceOnlyStaff = "00000000-0000-0000-0000-000000000033";
try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema auth; create schema identity; create schema hr; create schema core;
    create table auth.users(id uuid primary key);
    create table identity.staff_members(
      id uuid primary key, user_id uuid not null unique references auth.users,
      status text not null, full_name text not null
    );
    create table identity.roles(id uuid primary key, code text not null);
    create table identity.permissions(id uuid primary key, code text not null);
    create table identity.role_permissions(role_id uuid, permission_id uuid);
    create table identity.staff_roles(staff_id uuid, role_id uuid, branch_id uuid);
    create table core.branches(id uuid primary key);
    create table hr.attendance_sessions(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      branch_id uuid not null, clock_in timestamptz not null,
      clock_out timestamptz
    );
    create function auth.uid() returns uuid language sql stable security definer as $$
      select nullif(current_setting('test.user_id', true), '')::uuid
    $$;
    create function identity.is_staff() returns boolean language sql stable security definer as $$
      select exists(select 1 from identity.staff_members
        where user_id = auth.uid() and status = 'active')
    $$;
    create function identity.has_permission(p_code text) returns boolean language sql stable security definer as $$
      select exists (
        select 1 from identity.staff_members sm
        join identity.staff_roles sr on sr.staff_id = sm.id
        join identity.role_permissions rp on rp.role_id = sr.role_id
        join identity.permissions p on p.id = rp.permission_id
        where sm.user_id = auth.uid() and p.code = p_code
          and ((sr.branch_id is null and coalesce(current_setting('test.manage_all', true)='true', false))
            or (sr.branch_id is not null and (sr.branch_id::text = any(string_to_array(coalesce(current_setting('test.branch_ids', true), ''), ','))
              or coalesce(current_setting('test.manage_all', true)='true', false))))
      ) or exists (
        select 1 from identity.staff_members sm
        join identity.staff_roles sr on sr.staff_id = sm.id
        join identity.roles r on r.id = sr.role_id
        where sm.user_id = auth.uid() and r.code = 'owner'
          and coalesce(current_setting('test.manage_all', true)='true', false)
      )
    $$;
    create function identity.manages_all_branches() returns boolean language sql stable security definer as $$
      select coalesce(current_setting('test.manage_all', true) = 'true', false)
    $$;
    create function identity.can_manage_branch(p_branch_id uuid) returns boolean language sql stable security definer as $$
      select p_branch_id::text = any(string_to_array(coalesce(current_setting('test.branch_ids', true), ''), ','))
        or identity.manages_all_branches()
    $$;
    create function hr.require_staff() returns uuid language sql stable as $$
      select id from identity.staff_members where user_id = auth.uid() and status = 'active'
    $$;
    create function hr.business_time_zone() returns text language sql stable as $$
      select 'Asia/Riyadh'::text
    $$;
    insert into auth.users values ('${userA}'),('${userB}'),('${userOwner}'),('${userAttendanceOnly}'),('00000000-0000-0000-0000-000000000050'),('00000000-0000-0000-0000-000000000051');
    insert into identity.staff_members values
      ('${worker}','00000000-0000-0000-0000-000000000050','active','Worker'),
      ('${normalWorker}','00000000-0000-0000-0000-000000000051','active','Normal worker'),
      ('${managerA}','${userA}','active','Branch A manager'),
      ('${managerB}','${userB}','active','Branch B manager'),
      ('${owner}','${userOwner}','active','Owner'),
      ('${attendanceOnlyStaff}','${userAttendanceOnly}','active','Attendance-only reader');
    insert into identity.roles values
      ('00000000-0000-0000-0000-000000000060','branch_manager'),
      ('00000000-0000-0000-0000-000000000061','owner'),
      ('00000000-0000-0000-0000-000000000062','attendance_reader');
    insert into identity.permissions values
      ('00000000-0000-0000-0000-000000000070','hr.schedule.read'),
      ('00000000-0000-0000-0000-000000000071','hr.attendance.read');
    insert into identity.role_permissions values
      ('00000000-0000-0000-0000-000000000060','00000000-0000-0000-0000-000000000070'),
      ('00000000-0000-0000-0000-000000000062','00000000-0000-0000-0000-000000000071');
    insert into identity.staff_roles values
      ('${managerA}','00000000-0000-0000-0000-000000000060','${branchA}'),
      ('${managerB}','00000000-0000-0000-0000-000000000060','${branchB}'),
      ('${owner}','00000000-0000-0000-0000-000000000061',null),
      ('${attendanceOnlyStaff}','00000000-0000-0000-0000-000000000062','${branchA}');
    insert into core.branches values ('${branchA}'),('${branchB}');
    with prior_week as (
      select (date_trunc('week', now() at time zone 'Asia/Riyadh')::date - 7) as monday
    )
    insert into hr.attendance_sessions(staff_id, branch_id, clock_in, clock_out)
    select '${worker}', '${branchA}',
      ((monday + d)::timestamp + time '00:00') at time zone 'Asia/Riyadh',
      ((monday + d)::timestamp + time '12:00') at time zone 'Asia/Riyadh'
    from prior_week cross join generate_series(0, 6) d;
    with prior_week as (
      select (date_trunc('week', now() at time zone 'Asia/Riyadh')::date - 7) as monday
    )
    insert into hr.attendance_sessions(staff_id, branch_id, clock_in, clock_out)
    select '${normalWorker}', '${branchB}',
      (monday::timestamp + time '08:00') at time zone 'Asia/Riyadh',
      (monday::timestamp + time '16:00') at time zone 'Asia/Riyadh'
    from prior_week;
  `);

  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231281000_hr_weekly_rest_alert_inbox.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(`grant usage on schema auth, identity, public to authenticated;
    grant execute on function auth.uid() to authenticated;
    grant execute on function identity.is_staff() to authenticated;
    grant execute on function identity.has_permission(text) to authenticated;
    grant execute on function identity.manages_all_branches() to authenticated;
    grant execute on function identity.can_manage_branch(uuid) to authenticated;`);

  const tableSecurity = await db.query<{
    rls: boolean;
    select_granted: boolean;
    insert_granted: boolean;
    update_granted: boolean;
  }>(`select c.relrowsecurity as rls,
      has_table_privilege('authenticated','public.hr_staff_alerts','select') as select_granted,
      has_table_privilege('authenticated','public.hr_staff_alerts','insert') as insert_granted,
      has_table_privilege('authenticated','public.hr_staff_alerts','update') as update_granted
    from pg_class c where c.oid='public.hr_staff_alerts'::regclass`);
  if (
    !tableSecurity.rows[0].rls || !tableSecurity.rows[0].select_granted ||
    tableSecurity.rows[0].insert_granted || tableSecurity.rows[0].update_granted
  ) {
    throw Error(
      `Unexpected alert table privileges/RLS: ${
        JSON.stringify(tableSecurity.rows[0])
      }`,
    );
  }

  const inserted = await db.query<{ count: number }>(
    `select hr.enqueue_weekly_rest_alerts() as count`,
  );
  if (inserted.rows[0].count !== 2) {
    throw Error(
      `Expected one alert for the branch manager and owner, got ${
        inserted.rows[0].count
      }`,
    );
  }
  await db.exec(
    `set test.user_id='${userAttendanceOnly}'; set test.allowed='true'; set test.branch_ids='${branchA}'; set test.manage_all='false'`,
  );
  let attendanceOnlyDenied = false;
  try {
    await db.query(`select public.admin_hr_staff_alerts(true, 10) as alerts`);
  } catch {
    attendanceOnlyDenied = true;
  }
  if (!attendanceOnlyDenied) {
    throw Error("Attendance-only reader accessed the schedules inbox");
  }
  const repeated = await db.query<{ count: number }>(
    `select hr.enqueue_weekly_rest_alerts() as count`,
  );
  if (repeated.rows[0].count !== 0) {
    throw Error("Repeated scheduler run was not idempotent");
  }

  await db.exec(
    `set test.user_id='${userA}'; set test.allowed='true'; set test.branch_ids='${branchA}'; set test.manage_all='false'`,
  );
  await db.exec("set role authenticated");
  const directBranchRead = await db.query<{ count: number }>(
    `select count(*)::integer as count from public.hr_staff_alerts`,
  );
  await db.exec("reset role");
  if (directBranchRead.rows[0].count !== 1) {
    throw Error(
      "Direct public-schema alert read did not obey branch-scoped RLS",
    );
  }
  await db.exec(
    `set test.user_id='${userB}'; set test.branch_ids='${branchB}'; set test.manage_all='false'; set role authenticated`,
  );
  const directOtherBranchRead = await db.query<{ count: number }>(
    `select count(*)::integer as count from public.hr_staff_alerts`,
  );
  await db.exec("reset role");
  if (directOtherBranchRead.rows[0].count !== 0) {
    throw Error("Public-schema alert table leaked an alert to another branch");
  }
  await db.exec(
    `set test.user_id='${userA}'; set test.branch_ids='${branchA}'; set test.manage_all='false'`,
  );
  const branchInbox = await db.query<
    { alerts: Array<Record<string, unknown>> }
  >(
    `select public.admin_hr_staff_alerts(true, 10) as alerts`,
  );
  const alert = branchInbox.rows[0].alerts[0];
  if (
    branchInbox.rows[0].alerts.length !== 1 ||
    alert.staff_id !== worker || alert.branch_id !== branchA ||
    alert.alert_type !== "weekly_rest" ||
    !String(alert.body_en).includes("operational alert, not a legal finding")
  ) {
    throw Error(
      "Branch-scoped inbox did not return the expected non-legal alert",
    );
  }

  await db.exec(
    `set test.user_id='${userB}'; set test.allowed='true'; set test.branch_ids='${branchB}'`,
  );
  const otherInbox = await db.query<{ alerts: Array<unknown> }>(
    `select public.admin_hr_staff_alerts(true, 10) as alerts`,
  );
  if (otherInbox.rows[0].alerts.length !== 0) {
    throw Error("Alert leaked to another branch manager");
  }
  const deniedMark = await db.query<{ changed: boolean }>(
    `select public.admin_hr_mark_staff_alert_read('${alert.id}', true) as changed`,
  );
  if (deniedMark.rows[0].changed) {
    throw Error("A different recipient changed another user's alert");
  }

  await db.exec(
    `set test.user_id='${userA}'; set test.allowed='true'; set test.branch_ids='${branchA}'`,
  );
  const marked = await db.query<{ changed: boolean }>(
    `select public.admin_hr_mark_staff_alert_read('${alert.id}', true) as changed`,
  );
  const readState = await db.query<{ unread: number; all: number }>(
    `select jsonb_array_length(public.admin_hr_staff_alerts(true, 10)) as unread,
      jsonb_array_length(public.admin_hr_staff_alerts(false, 10)) as all`,
  );
  if (
    !marked.rows[0].changed || readState.rows[0].unread !== 0 ||
    readState.rows[0].all !== 1
  ) {
    throw Error("Recipient read state did not persist");
  }

  const acl = await db.query<
    { anon: boolean; authenticated: boolean; service: boolean }
  >(
    `select has_function_privilege('anon','hr.enqueue_weekly_rest_alerts()','execute') as anon,
      has_function_privilege('authenticated','hr.enqueue_weekly_rest_alerts()','execute') as authenticated,
      has_function_privilege('service_role','hr.enqueue_weekly_rest_alerts()','execute') as service`,
  );
  if (acl.rows[0].anon || acl.rows[0].authenticated || !acl.rows[0].service) {
    throw Error("Scheduler function ACL is not service-only");
  }
  await db.exec(
    `set test.user_id='${userAttendanceOnly}'; set test.branch_ids='${branchA}'; set test.manage_all='false'`,
  );
  let permissionDenied = false;
  try {
    await db.query(`select public.admin_hr_staff_alerts(true, 10)`);
  } catch (error) {
    permissionDenied = String(error).includes("42501") ||
      String(error).toLowerCase().includes("permission");
  }
  if (!permissionDenied) {
    throw Error("A staff member without HR read permission accessed the inbox");
  }
  console.log(
    "Weekly-rest alerts route idempotently to current branch managers, preserve staff scope and read state, and stay out of legal-finding language",
  );
} finally {
  await db.close();
}
