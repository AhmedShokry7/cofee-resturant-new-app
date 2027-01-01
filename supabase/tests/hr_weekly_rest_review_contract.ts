import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const noRest = "00000000-0000-0000-0000-000000000002";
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
    create function identity.has_permission(text) returns boolean language sql stable as $$
      select current_setting('test.allowed',true)='true'
        or (current_setting('test.manage',true)='true' and $1 like 'hr.%.manage')$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$select current_setting('test.branch',true)=$1::text$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable as $$select $1::text=any(string_to_array(coalesce(current_setting('test.staff_ids',true),''),','))$$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql stable as $$
      begin if not hr.can_access_staff($1) then raise exception 'staff out of scope' using errcode='42501'; end if; end$$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
    insert into identity.staff_members values
      ('${manager}','Manager'),('${noRest}','No Rest'),('${outside}','Outside');
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out)
      select '${noRest}','${branch}',('2020-01-06'::date+d+time '00:00') at time zone 'Asia/Riyadh',('2020-01-06'::date+d+time '12:00') at time zone 'Asia/Riyadh'
        from generate_series(0,5) d;
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out)
      values ('${noRest}','${branch}','2020-01-12 11:00+03',null);
    insert into hr.attendance_sessions(staff_id,branch_id,clock_in,clock_out)
      select '${outside}','${otherBranch}',('2020-01-06'::date+d+time '00:00') at time zone 'Asia/Riyadh',('2020-01-06'::date+d+time '12:00') at time zone 'Asia/Riyadh'
        from generate_series(0,6) d;
    set test.allowed='true'; set test.manage='true';
    set test.branch='${branch}'; set test.staff_ids='${noRest}';`);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210500_hr_weekly_rest_actual_audit.sql", import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210900_hr_weekly_rest_review_acknowledgement.sql", import.meta.url,
  )));

  const before = await db.query<{ rows: Array<Record<string, unknown>> }>(
    `select public.admin_hr_weekly_rest_violations('2020-01-06','2020-01-12','${branch}') as rows`,
  );
  if (before.rows[0].rows.length !== 1) throw Error("Missing branch-scoped audit item");
  const reviewed = await db.query<{ result: Record<string, unknown> }>(
    `select public.admin_hr_review_weekly_rest('${noRest}','2020-01-06','Reviewed attendance and contacted the branch manager.') as result`,
  );
  if (
    reviewed.rows[0].result.staff_id !== noRest ||
    reviewed.rows[0].result.review_note !== "Reviewed attendance and contacted the branch manager."
  ) throw Error("Review record did not preserve the reviewer response");
  const after = await db.query<{ rows: Array<Record<string, unknown>> }>(
    `select public.admin_hr_weekly_rest_violations('2020-01-06','2020-01-12','${branch}') as rows`,
  );
  if (
    after.rows[0].rows[0].review_note !== reviewed.rows[0].result.review_note ||
    after.rows[0].rows[0].reviewed_by_name !== "Manager"
  ) throw Error("Audit did not return its persisted review acknowledgement");

  async function denied(query: string) {
    let blocked = false;
    try { await db.query(query); } catch { blocked = true; }
    if (!blocked) throw Error("Unexpected success");
  }
  await db.exec("set test.manage='false'; set test.allowed='false'");
  await denied(`select public.admin_hr_review_weekly_rest('${noRest}','2020-01-06','Denied without manage permission')`);
  await db.exec(`set test.manage='true'; set test.allowed='true'; set test.staff_ids='${outside}'`);
  await denied(`select public.admin_hr_review_weekly_rest('${noRest}','2020-01-06','Denied outside staff scope')`);
  await db.exec(`set test.staff_ids='${noRest}'`);
  try {
    await db.query(`select public.admin_hr_review_weekly_rest('${noRest}','2020-01-06','short')`);
    throw Error("Short review note was accepted");
  } catch (error) {
    if (!(error instanceof Error) || !("code" in error) || error.code !== "22023") throw error;
  }
  const repeat = await db.query<{ result: Record<string, unknown>; count: number }>(
    `select public.admin_hr_review_weekly_rest('${noRest}','2020-01-06','A second review documents follow up.') as result,
      (select count(*)::int from hr.weekly_rest_reviews) as count`,
  );
  if (repeat.rows[0].count !== 1) throw Error("Repeated acknowledgement created a duplicate row");
  const acl = await db.query<{
    anon: boolean;
    authenticated: boolean;
    dashboard_anon: boolean;
    dashboard_authenticated: boolean;
  }>(
    `select has_function_privilege('anon','public.admin_hr_review_weekly_rest(uuid,date,text)','execute') as anon,
      has_function_privilege('authenticated','public.admin_hr_review_weekly_rest(uuid,date,text)','execute') as authenticated,
      has_function_privilege('anon','public.admin_hr_weekly_rest_dashboard(uuid)','execute') as dashboard_anon,
      has_function_privilege('authenticated','public.admin_hr_weekly_rest_dashboard(uuid)','execute') as dashboard_authenticated`,
  );
  if (
    acl.rows[0].anon || !acl.rows[0].authenticated ||
    acl.rows[0].dashboard_anon || !acl.rows[0].dashboard_authenticated
  ) throw Error("Unexpected review/dashboard RPC ACL");
  console.log("Weekly rest acknowledgement persistence, deduplication, ACL, manage permission and staff scope passed");
} finally {
  await db.close();
}
