import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
try {
  await db.exec(`
    create schema hr;
    create table hr.work_schedules(
      id uuid primary key default gen_random_uuid(),
      scheduled_start timestamptz not null,
      scheduled_end timestamptz not null,
      break_minutes integer not null default 0,
      status text not null default 'draft',
      break_segments jsonb not null default '[]'::jsonb
    );
    create function hr.enforce_schedule_break_and_span_limits()
      returns trigger language plpgsql as $$
      declare v_span numeric;
      begin
        v_span := extract(epoch from (new.scheduled_end-new.scheduled_start))/60;
        if v_span <= 0 or v_span > 720 then
          raise exception 'scheduled workplace presence cannot exceed twelve hours';
        end if;
        return new;
      end
      $$;
    create function public.admin_hr_actual_break_violations(date,date,uuid)
      returns jsonb language plpgsql as $$
      declare presence_minutes numeric := 721;
      begin
        if presence_minutes > 720 then
          return '[{"reason_code":"presence_over_twelve_hours"}]'::jsonb;
        end if;
        return '[]'::jsonb;
      end
      $$;
    insert into hr.work_schedules(scheduled_start,scheduled_end,status)
      values(now()+interval '2 days',now()+interval '2 days 12 hours', 'published');
  `);
  const migration = await Deno.readTextFile(new URL(
    "../migrations/20270101150000_hr_article101_eleven_hour_presence_cap.sql",
    import.meta.url,
  ));
  let refused = false;
  try {
    await db.exec(migration);
  } catch (error) {
    const message = (error as { message?: string }).message ?? String(error);
    refused = message.includes("future published schedule exceeds");
    await db.exec("rollback");
  }
  if (!refused) {
    throw Error("The migration did not stop on a future published 12-hour shift");
  }
  const stillOld = await db.query<{ definition: string }>(
    `select pg_get_functiondef('hr.enforce_schedule_break_and_span_limits()'::regprocedure) as definition`,
  );
  if (!stillOld.rows[0].definition.includes("v_span > 720")) {
    throw Error("The refused migration partly changed the schedule trigger");
  }
  await db.exec(`update hr.work_schedules set status='cancelled'`);
  await db.exec(migration);
  const correction = await Deno.readTextFile(new URL(
    "../migrations/20270101161000_hr_article101_twelve_hour_presence_correction.sql",
    import.meta.url,
  ));
  await db.exec(correction);
  const newTrigger = await db.query<{ definition: string }>(
    `select pg_get_functiondef('hr.enforce_schedule_break_and_span_limits()'::regprocedure) as definition`,
  );
  if (!newTrigger.rows[0].definition.includes("v_span > 720")) {
    throw Error("The forward correction did not restore Article 101's 12-hour limit");
  }
  console.log("Article 101 history contract verifies the prior rollout gate then the forward 12-hour legal correction");
} finally {
  await db.close();
}
