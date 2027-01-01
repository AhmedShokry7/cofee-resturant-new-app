import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema hr;
    create table hr.work_schedules (
      id uuid primary key default gen_random_uuid(),
      scheduled_start timestamptz not null,
      scheduled_end timestamptz not null,
      break_minutes integer not null default 0,
      status text not null default 'draft',
      break_segments jsonb not null default '[]'::jsonb
    );
    create function public.admin_hr_schedules(date,date,uuid,uuid)
      returns jsonb language sql as $$
        select coalesce(jsonb_agg(jsonb_build_object(
          'id',id,'scheduled_start',scheduled_start
        )),'[]'::jsonb) from hr.work_schedules
      $$;
    create function public.admin_hr_actual_break_violations(date,date,uuid)
      returns jsonb language plpgsql as $$
      declare presence_minutes numeric := 720;
      begin
        if presence_minutes > 720 then
          return '[{"reason_code":"presence_over_twelve_hours"}]'::jsonb;
        end if;
        return '[]'::jsonb;
      end
      $$;
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231200000_hr_schedule_break_span_limits.sql",
    import.meta.url,
  )));
  await db.exec(`insert into hr.work_schedules(scheduled_start,scheduled_end,break_minutes)
    values ('2026-02-01 08:00Z','2026-02-01 16:00Z',30);`);
  const prior = await db.query<{ id: string }>(
    "select id from hr.work_schedules limit 1",
  );
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231210600_hr_schedule_break_interval_plan.sql",
    import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101150000_hr_article101_eleven_hour_presence_cap.sql",
    import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101161000_hr_article101_twelve_hour_presence_correction.sql",
    import.meta.url,
  )));
  const triggerDefinition = await db.query<{ definition: string }>(
    `select pg_get_functiondef('hr.enforce_schedule_break_and_span_limits()'::regprocedure) as definition`,
  );
  if (!triggerDefinition.rows[0].definition.includes('v_span > 720')) {
    throw Error("The schedule trigger did not retain Article 101's 12-hour cap");
  }
  const actualDefinition = await db.query<{ definition: string }>(
    `select pg_get_functiondef('public.admin_hr_actual_break_violations(date,date,uuid)'::regprocedure) as definition`,
  );
  if (
    !actualDefinition.rows[0].definition.includes('presence_minutes > 720') ||
    !actualDefinition.rows[0].definition.includes('presence_over_twelve_hours')
  ) throw Error("The actual-attendance audit did not retain Article 101's 12-hour cap");
  const backfilled = await db.query<{ break_segments: Array<Record<string, unknown>> }>(
    "select break_segments from hr.work_schedules where id=$1::uuid",
    [prior.rows[0].id],
  );
  if (
    backfilled.rows[0].break_segments.length !== 1 ||
    backfilled.rows[0].break_segments[0].offset_minutes !== 300
  ) throw Error("Existing schedule break intervals were not backfilled");

  await db.exec(`
    insert into hr.work_schedules(scheduled_start,scheduled_end,break_minutes)
    values ('2026-02-01 08:00Z','2026-02-01 13:00Z',0),
           ('2026-02-01 08:00Z','2026-02-01 14:00Z',30),
           ('2026-02-01 08:00Z','2026-02-01 18:00Z',30),
           ('2026-02-01 08:00Z','2026-02-01 18:30Z',60),
           ('2026-02-01 08:00Z','2026-02-01 19:00Z',60),
           ('2026-02-01 08:00Z','2026-02-01 19:00Z',90),
           ('2026-02-01 08:00Z','2026-02-01 18:30Z',30);
  `);
  const planned = await db.query<{
    id: string;
    scheduled_end: string;
    break_minutes: number;
    break_segments: Array<{ offset_minutes: number; duration_minutes: number }>;
  }>(`select id,scheduled_end,break_minutes,break_segments from hr.work_schedules order by scheduled_end,break_minutes`);
  const tenHourThirtyBreak = planned.rows.find((row) =>
    new Date(row.scheduled_end).toISOString().startsWith("2026-02-01T18:00") &&
    row.break_minutes === 30
  );
  if (
    !tenHourThirtyBreak ||
    tenHourThirtyBreak.break_segments.length !== 1 ||
    tenHourThirtyBreak.break_segments[0].offset_minutes !== 300 ||
    tenHourThirtyBreak.break_segments[0].duration_minutes !== 30
  ) throw Error("A break was not planned after five consecutive work hours");
  const twelveHour = planned.rows.find((row) =>
    new Date(row.scheduled_end).toISOString().startsWith("2026-02-01T19:00") &&
    row.break_minutes === 60
  );
  if (
    !twelveHour || twelveHour.break_segments.length !== 1 ||
    twelveHour.break_segments[0].offset_minutes !== 300 ||
    twelveHour.break_segments[0].duration_minutes !== 60
  ) throw Error("A 12-hour presence shift did not preserve the exact legal boundary and break plan");
  const longerFirstBreak = planned.rows.find((row) =>
    new Date(row.scheduled_end).toISOString().startsWith("2026-02-01T19:00") &&
    row.break_minutes === 90
  );
  if (!longerFirstBreak || longerFirstBreak.break_segments[0].duration_minutes !== 90) {
    throw Error("The full configured break duration was not preserved at the 12-hour boundary");
  }
  const listed = await db.query<{ rows: Array<Record<string, unknown>> }>(
    `select public.admin_hr_schedules('2026-02-01','2026-02-01',null,null) as rows`,
  );
  const returned = listed.rows[0].rows.find((row) => row.id === twelveHour.id);
  if (
    !returned || !Array.isArray(returned.break_segments) ||
    (returned.break_segments[0] as Record<string, unknown>).offset_minutes !== 300
  ) throw Error("Schedule list RPC did not return the planned break intervals");
  const acl = await db.query<{ authenticated: boolean; anon: boolean }>(
    `select has_function_privilege('authenticated','public.admin_hr_schedules(date,date,uuid,uuid)','execute') as authenticated,
            has_function_privilege('anon','public.admin_hr_schedules(date,date,uuid,uuid)','execute') as anon`,
  );
  if (!acl.rows[0].authenticated || acl.rows[0].anon) {
    throw Error("Break-plan schedule RPC ACL does not preserve authenticated-only access");
  }
  for (const [start, end, breakMinutes] of [
    ["2026-02-01 08:00Z", "2026-02-01 14:00Z", 29],
    ["2026-02-01 08:00Z", "2026-02-01 18:30Z", 29],
    ["2026-02-01 08:00Z", "2026-02-01 20:01Z", 60],
    ["2026-02-01 08:00Z", "2026-02-01 20:01Z", 90],
  ] as const) {
    try {
      await db.query(
        "insert into hr.work_schedules(scheduled_start,scheduled_end,break_minutes) values ($1,$2,$3)",
        [start, end, breakMinutes],
      );
      throw Error("An under-rested or overlong shift was accepted");
    } catch (error) {
      if (error instanceof Error && error.message === "An under-rested or overlong shift was accepted") throw error;
    }
  }
  console.log("Article 101 schedule contract passed: 12-hour presence cap, exact boundary, break timing, 30-minute minimum per required interval, and authenticated-only ACL");
} finally {
  await db.close();
}
