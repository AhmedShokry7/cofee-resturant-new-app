import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const outside = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";
const otherBranch = "00000000-0000-0000-0000-000000000012";
try {
  await db.exec(`create role anon; create role authenticated;
    create schema auth; create schema identity; create schema hr;
    create table hr.work_schedules(id uuid primary key default gen_random_uuid(),scheduled_start timestamptz not null,scheduled_end timestamptz not null,status text not null default 'draft');
    create table identity.staff_members(id uuid primary key,full_name text);
    create table hr.attendance_sessions(id uuid primary key default gen_random_uuid(),staff_id uuid not null,branch_id uuid not null,clock_in timestamptz not null,clock_out timestamptz,break_started_at timestamptz,break_ended_at timestamptz);
    create function hr.require_staff() returns uuid language sql stable as $$select '${manager}'::uuid$$;
    create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
    create function identity.has_permission(text) returns boolean language sql stable as $$select current_setting('test.allowed',true)='true'$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$select current_setting('test.branch',true)=$1::text$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable as $$select $1::text=any(string_to_array(coalesce(current_setting('test.staff_ids',true),''),','))$$;
    create function hr.enforce_schedule_break_and_span_limits() returns trigger
      language plpgsql as $$
      declare v_span numeric;
      begin
        if v_span <= 0 or v_span > 720 then
          raise exception 'scheduled workplace presence cannot exceed twelve hours';
        end if;
        return new;
      end
      $$;
    insert into identity.staff_members values('${manager}','Manager'),('${worker}','Worker'),('${outside}','Outside');
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out,break_started_at,break_ended_at) values
      ('${worker}','${branch}','2020-01-06 08:00+03','2020-01-06 17:00+03','2020-01-06 12:00+03','2020-01-06 12:30+03'),
      ('${worker}','${branch}','2020-01-07 08:00+03','2020-01-07 14:01+03',null,null),
      ('${worker}','${branch}','2020-01-08 08:00+03','2020-01-08 17:00+03','2020-01-08 13:00+03','2020-01-08 13:20+03'),
      ('${worker}','${branch}','2020-01-09 08:00+03','2020-01-09 17:00+03','2020-01-09 13:01+03','2020-01-09 13:31+03'),
      ('${worker}','${branch}','2020-01-10 08:00+03','2020-01-10 20:00+03','2020-01-10 13:00+03','2020-01-10 14:00+03'),
      ('${worker}','${branch}','2020-01-11 08:00+03','2020-01-11 20:01+03','2020-01-11 13:00+03','2020-01-11 14:00+03'),
      ('${worker}','${branch}','2020-01-12 08:00+03','2020-01-12 14:01+03','2020-01-12 12:00+03',null),
      ('${outside}','${otherBranch}','2020-01-07 08:00+03','2020-01-07 14:01+03',null,null),
      ('${worker}','${branch}','2020-01-13 08:00+03','2020-01-13 20:00+03','2020-01-13 13:00+03','2020-01-13 14:00+03'),
      ('${worker}','${branch}','2020-01-14 08:00+03','2020-01-14 20:01+03','2020-01-14 13:00+03','2020-01-14 14:00+03');
    set test.allowed='true';set test.branch='${branch}';set test.staff_ids='${worker}';`);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210700_hr_actual_break_compliance_audit.sql", import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101150000_hr_article101_eleven_hour_presence_cap.sql", import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101161000_hr_article101_twelve_hour_presence_correction.sql", import.meta.url,
  )));
  const result = await db.query<{ rows: Array<{ session_id: string; reason_code: string }> }>(
    `select public.admin_hr_actual_break_violations('2020-01-06','2020-01-12','${branch}') as rows`,
  );
  const reasons = result.rows[0].rows.map((row) => row.reason_code).sort();
  const expected = [
    "break_end_missing",
    "continuous_work_exceeds_five_hours",
    "continuous_work_exceeds_five_hours",
    "presence_over_twelve_hours",
    "required_break_missing",
    "required_break_under_thirty_minutes",
  ].sort();
  if (JSON.stringify(reasons) !== JSON.stringify(expected)) {
    throw Error(`Unexpected Article 101 audit reasons: ${JSON.stringify(reasons)}`);
  }
  const boundarySessions = await db.query<{ rows: Array<{ session_id: string; reason_code: string }> }>(
    `select public.admin_hr_actual_break_violations('2020-01-06','2020-01-14','${branch}') as rows`,
  );
  const exactTwelveHour = await db.query<{ id: string }>(
    `select id from hr.attendance_sessions where clock_in='2020-01-13 08:00+03'`,
  );
  const overTwelveHour = await db.query<{ id: string }>(
    `select id from hr.attendance_sessions where clock_in='2020-01-14 08:00+03'`,
  );
  if (boundarySessions.rows[0].rows.some((row) =>
    row.session_id === exactTwelveHour.rows[0].id && row.reason_code === 'presence_over_twelve_hours'
  )) throw Error("The exact 12-hour workplace-presence boundary was flagged as an overage");
  if (!boundarySessions.rows[0].rows.some((row) =>
    row.session_id === overTwelveHour.rows[0].id && row.reason_code === 'presence_over_twelve_hours'
  )) throw Error("Workplace presence above 12 hours was not flagged");
  let denied = false;
  try {
    await db.query(`select public.admin_hr_actual_break_violations('2020-01-06','2020-01-12','${otherBranch}')`);
  } catch { denied = true; }
  if (!denied) throw Error("Out-of-scope break audit was allowed");
  await db.exec("set test.allowed='false'");
  denied = false;
  try {
    await db.query("select public.admin_hr_actual_break_violations('2020-01-06','2020-01-12',null)");
  } catch { denied = true; }
  if (!denied) throw Error("Break audit without permission was allowed");
  console.log("Article 101 actual-break audit verifies the exact 12-hour presence boundary, >12-hour flags, incomplete breaks, and branch/permission scope");
} finally {
  await db.close();
}
