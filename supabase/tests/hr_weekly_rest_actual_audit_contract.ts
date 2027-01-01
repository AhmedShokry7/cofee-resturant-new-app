import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const noRest = "00000000-0000-0000-0000-000000000002";
const rested = "00000000-0000-0000-0000-000000000003";
const outside = "00000000-0000-0000-0000-000000000004";
const branch = "00000000-0000-0000-0000-000000000011";
const otherBranch = "00000000-0000-0000-0000-000000000012";
try {
  await db.exec(`create role anon; create role authenticated;
    create schema auth; create schema identity; create schema hr; create schema core;
    create table identity.staff_members(id uuid primary key,full_name text);
    create table hr.attendance_sessions(id uuid primary key default gen_random_uuid(),staff_id uuid not null,branch_id uuid not null,clock_in timestamptz not null,clock_out timestamptz);
    create function auth.uid() returns uuid language sql stable as $$select null::uuid$$;
    create function hr.require_staff() returns uuid language sql stable as $$select '${manager}'::uuid$$;
    create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
    create function identity.has_permission(text) returns boolean language sql stable as $$select current_setting('test.allowed',true)='true'$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$select current_setting('test.branch',true)=$1::text$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable as $$select $1::text=any(string_to_array(coalesce(current_setting('test.staff_ids',true),''),','))$$;
    insert into identity.staff_members values
      ('${manager}','Manager'),('${noRest}','No Rest'),('${rested}','Rested'),('${outside}','Outside');
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out)
      select '${noRest}','${branch}',('2020-01-06'::date+d+time '00:00') at time zone 'Asia/Riyadh',('2020-01-06'::date+d+time '12:00') at time zone 'Asia/Riyadh'
        from generate_series(0,5) d;
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out) values
      ('${noRest}','${branch}','2020-01-12 11:00+03',null);
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out) values
      ('${rested}','${branch}','2020-01-06 09:00+03','2020-01-06 17:00+03');
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out)
      select '${outside}','${otherBranch}',('2020-01-06'::date+d+time '00:00') at time zone 'Asia/Riyadh',('2020-01-06'::date+d+time '12:00') at time zone 'Asia/Riyadh'
        from generate_series(0,6) d;
    set test.allowed='true';
    set test.branch='${branch}';
    set test.staff_ids='${noRest},${rested}';`);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210500_hr_weekly_rest_actual_audit.sql", import.meta.url,
  )));
  const result = await db.query<{ rows: Array<{ staff_id: string; week_start: string }> }>(
    `select public.admin_hr_weekly_rest_violations('2020-01-06','2020-01-12','${branch}') as rows`,
  );
  const rows = result.rows[0].rows;
  if (rows.length !== 1 || rows[0].staff_id !== noRest || !rows[0].week_start.startsWith("2020-01-06")) {
    throw Error(`Expected only the in-scope employee without 24-hour actual rest, got ${JSON.stringify(rows)}`);
  }
  let denied = false;
  try {
    await db.query(`select public.admin_hr_weekly_rest_violations('2020-01-06','2020-01-12','${otherBranch}')`);
  } catch { denied = true; }
  if (!denied) throw Error("Out-of-scope branch audit was allowed");
  await db.exec("set test.allowed='false'");
  denied = false;
  try {
    await db.query(`select public.admin_hr_weekly_rest_violations('2020-01-06','2020-01-12',null)`);
  } catch { denied = true; }
  if (!denied) throw Error("Audit without schedule or attendance read permission was allowed");
  console.log("Weekly rest actual audit reports only completed in-scope weeks without a 24-hour attendance gap and enforces branch/permission scope");
} finally {
  await db.close();
}
