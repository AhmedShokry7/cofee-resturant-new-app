import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const staff = "00000000-0000-0000-0000-000000000041";
const gapStaff = "00000000-0000-0000-0000-000000000042";
const noGapStaff = "00000000-0000-0000-0000-000000000043";
const branch = "00000000-0000-0000-0000-000000000051";
try {
  await db.exec(`create role anon; create role authenticated;
    create schema hr; create schema identity; create schema core;
    create table identity.staff_members(id uuid primary key);
    create table core.branches(id uuid primary key,time_zone text not null);
    create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
    create table hr.work_schedules(id uuid primary key default gen_random_uuid(),staff_id uuid not null,branch_id uuid not null,scheduled_start timestamptz not null,scheduled_end timestamptz not null,status text not null,check(scheduled_end>scheduled_start));
    create table hr.attendance_sessions(id uuid primary key default gen_random_uuid(),staff_id uuid not null,clock_in timestamptz not null,clock_out timestamptz);
    insert into identity.staff_members values('${staff}'),('${gapStaff}'),('${noGapStaff}');
    insert into core.branches values('${branch}','Asia/Riyadh');`);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210300_hr_weekly_rest_day_guard.sql", import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210400_hr_weekly_rest_interval_guard.sql", import.meta.url,
  )));
  const acl = await db.query<{ anon_exec: boolean; authenticated_exec: boolean }>(`
    select has_function_privilege('anon','hr.enforce_weekly_rest_day()','execute') as anon_exec,
           has_function_privilege('authenticated','hr.enforce_weekly_rest_day()','execute') as authenticated_exec`);
  if (acl.rows[0].anon_exec || acl.rows[0].authenticated_exec) {
    throw Error("Weekly-rest trigger helper is directly executable by API roles");
  }
  await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status)
    select '${staff}','${branch}',('2026-12-28'::date + d + time '09:00') at time zone 'Asia/Riyadh',('2026-12-28'::date + d + time '17:00') at time zone 'Asia/Riyadh','published'
      from generate_series(0,5) d;`);
  let denied = false;
  try {
    await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status) values
      ('${staff}','${branch}','2027-01-03 09:00+03','2027-01-03 17:00+03','published')`);
  } catch { denied = true; }
  if (!denied) throw Error("Seventh working day was published");
  await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status) values
    ('${staff}','${branch}','2027-01-04 09:00+03','2027-01-04 17:00+03','published');
    insert into hr.attendance_sessions(staff_id,clock_in,clock_out) values('${staff}','2027-01-03 09:00+03','2027-01-03 17:00+03');`);
  denied = false;
  try {
    await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status) values
      ('${staff}','${branch}','2027-01-03 09:00+03','2027-01-03 17:00+03','published')`);
  } catch { denied = true; }
  if (!denied) throw Error("Attendance workday was ignored by weekly rest guard");
  await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status) values
    ('${staff}','${branch}','2027-01-03 09:00+03','2027-01-03 17:00+03','draft');`);
  await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status) values
    ('${gapStaff}','${branch}','2026-12-28 00:00+03','2026-12-28 01:00+03','published'),
    ('${gapStaff}','${branch}','2026-12-29 01:00+03','2026-12-29 02:00+03','published'),
    ('${gapStaff}','${branch}','2026-12-30 10:00+03','2026-12-30 11:00+03','published'),
    ('${gapStaff}','${branch}','2026-12-31 10:00+03','2026-12-31 11:00+03','published'),
    ('${gapStaff}','${branch}','2027-01-01 10:00+03','2027-01-01 11:00+03','published'),
    ('${gapStaff}','${branch}','2027-01-02 10:00+03','2027-01-02 11:00+03','published'),
    ('${gapStaff}','${branch}','2027-01-03 10:00+03','2027-01-03 11:00+03','published');`);
  denied = false;
  try {
    await db.exec(`insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,status) values
      ('${noGapStaff}','${branch}','2026-12-28 00:00+03','2026-12-28 12:00+03','published'),
      ('${noGapStaff}','${branch}','2026-12-29 00:00+03','2026-12-29 12:00+03','published'),
      ('${noGapStaff}','${branch}','2026-12-30 00:00+03','2026-12-30 12:00+03','published'),
      ('${noGapStaff}','${branch}','2026-12-31 00:00+03','2026-12-31 12:00+03','published'),
      ('${noGapStaff}','${branch}','2027-01-01 00:00+03','2027-01-01 12:00+03','published'),
      ('${noGapStaff}','${branch}','2027-01-02 00:00+03','2027-01-02 12:00+03','published'),
      ('${noGapStaff}','${branch}','2027-01-03 00:00+03','2027-01-03 12:00+03','published');`);
  } catch { denied = true; }
  if (!denied) throw Error("Seven work days without a 24-hour gap were published");
  console.log("Weekly rest interval guard allows seven dates when a full 24-hour gap exists and denies seven days without a gap");
} finally { await db.close(); }
