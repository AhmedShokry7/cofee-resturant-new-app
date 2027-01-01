import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const branch = "00000000-0000-0000-0000-000000000031";
const staff = "00000000-0000-0000-0000-000000000041";

try {
  await db.exec(`create role anon; create role authenticated;
create schema hr; create schema identity; create schema core;
grant usage on schema hr, identity, core, public to authenticated;
create table identity.staff_members(id uuid primary key, full_name text);
create table core.branches(id uuid primary key, time_zone text);
create table hr.work_schedules(
 id uuid primary key default gen_random_uuid(), staff_id uuid not null,
 branch_id uuid not null, scheduled_start timestamptz not null,
 scheduled_end timestamptz not null, break_minutes int not null default 0,
 status text not null default 'draft', note text not null default '',
 constraint ck_schedule_window check(scheduled_end > scheduled_start),
 constraint ck_schedule_break check(break_minutes * interval '1 minute' < scheduled_end - scheduled_start));
create table hr.leave_requests(staff_id uuid,status text,starts_on date,ends_on date);
insert into core.branches values('${branch}','Asia/Riyadh');
insert into identity.staff_members values('${staff}','Synthetic worker');
create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
create function hr.require_permission(text) returns uuid language plpgsql as $$begin
 if current_setting('hr.schedule.manage',true)<>'true' then raise insufficient_privilege; end if;
 return '${staff}'; end$$;
create function hr.assert_staff_access(uuid) returns void language plpgsql as $$begin
 if $1<>'${staff}'::uuid then raise insufficient_privilege; end if; end$$;
create function identity.can_manage_branch(uuid) returns boolean language sql as $$select $1='${branch}'::uuid$$;
create function public.admin_hr_save_schedule(uuid,uuid,timestamptz,timestamptz,integer,text,text,uuid)
 returns jsonb language plpgsql security definer set search_path='' as $$declare v_id uuid; begin
 insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status,note)
 values($1,$2,$3,$4,$5,coalesce($6,'draft'),coalesce($7,'')) returning id into v_id;
 return jsonb_build_object('id',v_id); end$$;
create function public.admin_hr_assign_shift_template(uuid,uuid[],uuid,date,date,text,text)
 returns jsonb language plpgsql security definer set search_path='' as $$declare v_count int; begin
 with inserted as (insert into hr.work_schedules(staff_id,branch_id,scheduled_start,scheduled_end,break_minutes,status,note)
 select worker,$3,(day::timestamp + interval '8 hours') at time zone 'Asia/Riyadh',
        (day::timestamp + interval '14 hours') at time zone 'Asia/Riyadh',0,coalesce($6,'draft'),coalesce($7,'')
 from unnest($2) worker cross join generate_series($4::timestamp,$5::timestamp,interval '1 day') day
 returning 1) select count(*) into v_count from inserted;
 return jsonb_build_object('created_count',coalesce(v_count,0)); end$$;
create function public.admin_hr_schedules_legacy_leave_conflict(date,date,uuid,uuid)
 returns jsonb language sql stable security definer set search_path='' as $$select coalesce(jsonb_agg(jsonb_build_object(
 'id',id,'staff_id',staff_id,'status',status,'date_local',(scheduled_start at time zone 'Asia/Riyadh')::date,
 'scheduled_start',scheduled_start)), '[]'::jsonb) from hr.work_schedules$$;`);

  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231194000_hr_ramadan_schedule_limits.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec("set role authenticated; set hr.schedule.manage='true'");

  const save = async (
    start: string,
    end: string,
    standard = "daily",
    id: string | null = null,
  ) =>
    await db.query(
      "select public.admin_hr_save_schedule_with_ramadan_limit($1::uuid,$2::uuid,$3::timestamptz,$4::timestamptz,0,'draft',null,$5::uuid,$6::text)",
      [staff, branch, start, end, id, standard],
    );
  const mustReject = async (work: () => Promise<unknown>, message: string) => {
    try {
      await work();
      throw Error(message);
    } catch (error) {
      if (error instanceof Error && error.message === message) throw error;
    }
  };

  await save("2026-03-10T08:00:00+03:00", "2026-03-10T12:00:00+03:00");
  await save("2026-03-10T13:00:00+03:00", "2026-03-10T15:00:00+03:00");
  await mustReject(
    () => save("2026-03-10T16:00:00+03:00", "2026-03-10T17:00:00+03:00"),
    "The daily Ramadan work-hour limit was exceeded",
  );
  await mustReject(
    () => save("2026-03-11T08:00:00+03:00", "2026-03-11T15:00:00+03:00"),
    "A single shift exceeded six actual working hours",
  );
  await mustReject(
    () => save("2026-03-11T22:00:00+03:00", "2026-03-12T02:00:00+03:00"),
    "A Ramadan-limited shift crossed its local day boundary",
  );
  await db.query(
    "select public.admin_hr_save_schedule($1::uuid,$2::uuid,$3::timestamptz,$4::timestamptz,0,'draft',null,null)",
    [staff, branch, "2026-03-12T08:00:00+03:00", "2026-03-12T09:00:00+03:00"],
  );
  await mustReject(
    () => save("2026-03-12T09:00:00+03:00", "2026-03-12T15:00:00+03:00"),
    "An untagged shift was omitted from the daily Ramadan total",
  );
  await mustReject(
    () =>
      save("2026-03-11T08:00:00+03:00", "2026-03-11T10:00:00+03:00", "weekly"),
    "One employee week mixed the daily and weekly standards",
  );

  await save(
    "2026-03-26T08:00:00+03:00",
    "2026-03-26T16:00:00+03:00",
    "weekly",
  );
  await db.query(
    "select public.admin_hr_save_schedule($1::uuid,$2::uuid,$3::timestamptz,$4::timestamptz,0,'draft',null,null)",
    [staff, branch, "2026-03-26T16:00:00+03:00", "2026-03-26T17:00:00+03:00"],
  );
  for (let offset = 0; offset < 6; offset++) {
    const day = new Date(Date.UTC(2026, 2, 16 + offset)).toISOString().slice(
      0,
      10,
    );
    await save(`${day}T08:00:00+03:00`, `${day}T14:00:00+03:00`, "weekly");
  }
  await mustReject(
    () =>
      db.query(
        "select public.admin_hr_assign_shift_template_with_ramadan_limit($1::uuid,$2::uuid[],$3::uuid,$4::date,$5::date,'draft',null,'weekly')",
        [
          "00000000-0000-0000-0000-000000000051",
          [staff],
          branch,
          "2026-03-22",
          "2026-03-22",
        ],
      ),
    "The weekly Ramadan work-hour limit was exceeded by a recurring assignment",
  );
  await mustReject(
    () =>
      db.query(
        "select public.admin_hr_save_schedule($1::uuid,$2::uuid,$3::timestamptz,$4::timestamptz,0,'draft',null,null)",
        [
          staff,
          branch,
          "2026-03-22T08:00:00+03:00",
          "2026-03-22T14:00:00+03:00",
        ],
      ),
    "A legacy save bypassed an existing weekly Ramadan standard",
  );

  await db.exec("reset role");
  const tagged = await db.query<{ any_tagged: boolean; tags_valid: boolean }>(
    `select bool_or(ramadan_limit_applies) as any_tagged,
            bool_and(not ramadan_limit_applies or ramadan_work_hour_standard in ('daily','weekly')) as tags_valid
       from hr.work_schedules`,
  );
  if (!tagged.rows[0].any_tagged || !tagged.rows[0].tags_valid) {
    throw Error("Saved Ramadan shifts were not tagged");
  }
  await db.exec("set role authenticated; set hr.schedule.manage='true'");
  const loaded = await db.query<{ count: number; weekly: boolean }>(
    `select count(*)::int as count,
            bool_and(value->>'ramadan_work_hour_standard'='weekly') as weekly
       from jsonb_array_elements(public.admin_hr_schedules('2026-03-02','2026-03-29')) item(value)
      where value->>'ramadan_limit_applies'='true'`,
  );
  if (loaded.rows[0].count !== 11 || loaded.rows[0].weekly !== false) {
    throw Error(
      `Unexpected mixed schedule list: ${JSON.stringify(loaded.rows[0])}`,
    );
  }

  await db.exec("reset role; set role anon");
  const grants = await db.query<{ can_call: boolean }>(
    "select has_function_privilege('anon','public.admin_hr_save_schedule_with_ramadan_limit(uuid,uuid,timestamp with time zone,timestamp with time zone,integer,text,text,uuid,text)','execute') as can_call",
  );
  if (grants.rows[0].can_call) {
    throw Error("Anonymous Ramadan schedule access was granted");
  }
  console.log(
    "Ramadan daily/weekly bases, mixed-standard denial, full shift totals, overnight handling, list marker, tagging and anonymous denial passed",
  );
} finally {
  await db.close();
}
