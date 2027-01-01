import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const branch = "00000000-0000-0000-0000-000000000011";
const otherBranch = "00000000-0000-0000-0000-000000000012";

try {
  await db.exec(`create role anon; create role authenticated;
    create schema auth; create schema identity; create schema hr; create schema core; create schema extensions;
    create function extensions.gen_random_uuid() returns uuid language sql volatile as $$select gen_random_uuid()$$;
    create table identity.staff_members(id uuid primary key,full_name text);
    create table core.branches(id uuid primary key,name_ar text,name_en text);
    create table hr.attendance_sessions(
      id uuid primary key default gen_random_uuid(),staff_id uuid not null,branch_id uuid not null,
      clock_in timestamptz not null,clock_out timestamptz,break_started_at timestamptz,break_ended_at timestamptz,
      note text not null default '',clock_out_note text not null default '',created_by uuid not null
    );
    create table hr.settings(id integer primary key,late_grace_minutes integer);
    create table hr.work_schedules(id uuid,staff_id uuid,scheduled_start timestamptz,scheduled_end timestamptz,break_minutes integer,status text);
    create table hr.leave_requests(staff_id uuid,status text,starts_on date,ends_on date);
    create function auth.uid() returns uuid language sql stable as $$select null::uuid$$;
    create function hr.require_staff() returns uuid language sql stable as $$select current_setting('test.staff')::uuid$$;
    create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
    create function hr.fmt_ts(timestamptz) returns text language sql stable as $$select to_char($1 at time zone 'Asia/Riyadh','YYYY-MM-DD HH24:MI')$$;
    create function identity.has_permission(text) returns boolean language sql stable as $$select current_setting('test.allowed',true)='true'$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$select current_setting('test.branch',true)=$1::text$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable as $$select $1::text=any(string_to_array(coalesce(current_setting('test.staff_ids',true),''),','))$$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql as $$begin if not hr.can_access_staff($1) then raise exception 'outside'; end if; end$$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language plpgsql as $$begin return; end$$;
    create function hr.require_permission(text) returns uuid language sql stable as $$select hr.require_staff()$$;
    create function public.hr_my_attendance(date,date) returns jsonb language sql stable as $$
      select jsonb_build_object('open_session',null,'sessions',coalesce(jsonb_agg(jsonb_build_object(
        'id',s.id,'clock_in',s.clock_in,'clock_out',s.clock_out,
        'worked_minutes',floor(extract(epoch from (coalesce(s.clock_out,now())-s.clock_in))/60)::int
          - coalesce(floor(extract(epoch from (s.break_ended_at-s.break_started_at))/60)::int,0)
      )),'[]'::jsonb),'metrics',jsonb_build_object('worked_minutes',900))
        from hr.attendance_sessions s$$;
    create function public.admin_hr_attendance(date,date,uuid,uuid) returns jsonb language sql stable as $$
      select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'clock_in',s.clock_in,'clock_out',s.clock_out,
        'worked_minutes',floor(extract(epoch from (coalesce(s.clock_out,now())-s.clock_in))/60)::int
          - coalesce(floor(extract(epoch from (s.break_ended_at-s.break_started_at))/60)::int,0))), '[]'::jsonb)
        from hr.attendance_sessions s$$;
    create function public.admin_hr_dashboard(p_branch_id uuid) returns jsonb
      language plpgsql stable as $$
      begin
        if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
          raise exception 'branch out of scope' using errcode='42501';
        end if;
        return jsonb_build_object(
          'headcount', case when identity.has_permission('hr.employee.read')
            then jsonb_build_object('total',2) else null end,
          'me',jsonb_build_object('open_session',null,'worked_minutes_today',0)
        );
      end
      $$;
    create function hr.attendance_metrics_v2(uuid,date,date) returns table(
      scheduled_shifts integer,scheduled_minutes integer,absence_days integer,late_minutes integer,early_minutes integer,
      worked_minutes integer,present_shifts integer,paid_leave_days integer,unpaid_leave_days integer)
      language sql stable as $$select 0,0,0,0,0,0,0,0,0$$;
    insert into identity.staff_members values('${manager}','Manager'),('${worker}','Worker');
    insert into core.branches values('${branch}','الفرع','Branch');
    set test.staff='${worker}';set test.allowed='true';set test.branch='${branch}';set test.staff_ids='${worker}';`);

  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231210700_hr_actual_break_compliance_audit.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231210800_hr_actual_break_segments.sql",
        import.meta.url,
      ),
    ),
  );

  const session = "00000000-0000-0000-0000-000000000101";
  await db.exec(
    `insert into hr.attendance_sessions(id,staff_id,branch_id,clock_in,clock_out,created_by)
    values('${session}','${worker}','${branch}',now()-interval '12 hours',now(),'${worker}');
    insert into hr.attendance_break_intervals(session_id,segment_no,started_at,ended_at,started_by,ended_by,worker_free_attested,worker_free_attested_at)
    values
      ('${session}',1,now()-interval '9 hours',now()-interval '8 hours 30 minutes','${worker}','${worker}',true,now()-interval '8 hours 30 minutes'),
      ('${session}',2,now()-interval '5 hours',now()-interval '4 hours 30 minutes','${worker}','${worker}',true,now()-interval '4 hours 30 minutes');`,
  );

  const mins = await db.query<{ minutes: number }>(
    `select hr.attendance_break_minutes('${session}') as minutes`,
  );
  if (mins.rows[0].minutes !== 60) {
    throw Error(`Expected 60 break minutes, got ${mins.rows[0].minutes}`);
  }
  const json = await db.query<
    {
      row: {
        worked_minutes: number;
        is_on_break: boolean;
        break_segments: unknown[];
      };
    }
  >(
    `select hr.attendance_json('${session}') as row`,
  );
  if (
    json.rows[0].row.worked_minutes !== 660 || json.rows[0].row.is_on_break ||
    json.rows[0].row.break_segments.length !== 2
  ) {
    throw Error(
      `Attendance JSON did not preserve both break intervals and paid work minutes: ${
        JSON.stringify(json.rows[0].row)
      }`,
    );
  }

  const startResponse = await db.query<
    { row: { is_on_break: boolean; break_segments: unknown[] } }
  >(
    `insert into hr.attendance_sessions(staff_id,branch_id,clock_in,created_by)
      values('${worker}','${branch}',now()-interval '9 hours','${worker}') returning hr.attendance_json(id) as row`,
  );
  const startSession = await db.query<{ id: string }>(
    `select id from hr.attendance_sessions where clock_out is null`,
  );
  await db.query(`select public.hr_break_start()`);
  const open = await db.query<
    {
      row: {
        is_on_break: boolean;
        break_segments: Array<{ segment_no: number }>;
      };
    }
  >(
    `select hr.attendance_json('${startSession.rows[0].id}') as row`,
  );
  if (
    !open.rows[0].row.is_on_break ||
    open.rows[0].row.break_segments.length !== 1
  ) {
    throw Error("The first actual break was not returned as open");
  }
  await db.query(`select public.hr_break_end(true)`);
  await db.query(`select public.hr_break_start()`);
  await db.query(`select public.hr_break_end(false)`);
  const closed = await db.query<
    {
      row: {
        is_on_break: boolean;
        break_segments: Array<
          { segment_no: number; worker_free_attested: boolean }
        >;
      };
    }
  >(
    `select hr.attendance_json('${startSession.rows[0].id}') as row`,
  );
  if (
    closed.rows[0].row.is_on_break ||
    closed.rows[0].row.break_segments.length !== 2 ||
    closed.rows[0].row.break_segments[1].segment_no !== 2 ||
    closed.rows[0].row.break_segments[1].worker_free_attested !== false
  ) {
    throw Error(
      `Repeated actual break or employee report was lost: ${
        JSON.stringify(closed.rows[0].row)
      }`,
    );
  }
  await db.query("select public.hr_clock_out(null)");

  await db.exec(
    `insert into hr.attendance_sessions(staff_id,branch_id,clock_in,created_by)
    values('${worker}','${branch}',now()-interval '2 hours','${worker}')`,
  );
  const legacySession = await db.query<{ id: string }>(
    `select id from hr.attendance_sessions where clock_out is null`,
  );
  await db.query(`select public.hr_break_start()`);
  await db.query(`select public.hr_break_end()`);
  await db.query(`select public.hr_clock_out(null)`);
  const legacyAttestation = await db.query<
    { worker_free_attested: boolean | null }
  >(
    `select worker_free_attested from hr.attendance_break_intervals where session_id='${
      legacySession.rows[0].id
    }'`,
  );
  if (legacyAttestation.rows[0].worker_free_attested !== null) {
    throw Error(
      "The legacy no-argument RPC invented an employee freedom response",
    );
  }

  const range = await db.query<
    { rows: Array<{ session_id: string; reason_code: string }> }
  >(
    `select public.admin_hr_actual_break_violations((now() at time zone 'Asia/Riyadh')::date-7,(now() at time zone 'Asia/Riyadh')::date,null) as rows`,
  );
  if (
    !range.rows[0].rows.some((row) =>
      row.session_id === startSession.rows[0].id &&
      row.reason_code === "worker_reported_not_free"
    )
  ) {
    throw Error(
      `Worker report was not surfaced in the review audit: ${
        JSON.stringify(range.rows[0].rows)
      }`,
    );
  }

  const myAttendance = await db.query<
    { data: { sessions: Array<{ actual_break_segments: unknown[] }> } }
  >(
    `select public.hr_my_attendance(null,null) as data`,
  );
  const ownSessions = myAttendance.rows[0].data.sessions as Array<
    { id: string; actual_break_segments: unknown[]; worked_minutes: number }
  >;
  const ownLongSession = ownSessions.find((row) => row.id === session);
  if (
    ownLongSession?.actual_break_segments.length !== 2 ||
    ownLongSession.worked_minutes !== 660
  ) {
    throw Error(
      "Employee attendance response did not include the actual break history",
    );
  }
  const adminAttendance = await db.query<
    {
      rows: Array<
        { id: string; actual_break_segments: unknown[]; worked_minutes: number }
      >;
    }
  >(
    `select public.admin_hr_attendance(null,null,'${branch}','${worker}') as rows`,
  );
  const adminLongSession = adminAttendance.rows[0].rows.find((row) =>
    row.id === session
  );
  if (
    adminLongSession?.actual_break_segments.length !== 2 ||
    adminLongSession.worked_minutes !== 660
  ) {
    throw Error(
      "Admin attendance response did not include correct multi-break paid minutes",
    );
  }
  const metric = await db.query<{ worked_minutes: number }>(
    `select worked_minutes from hr.attendance_metrics_v2('${worker}',
      (now() at time zone 'Asia/Riyadh')::date-1,(now() at time zone 'Asia/Riyadh')::date)`,
  );
  const expectedMetric = await db.query<{ minutes: number }>(
    `select coalesce(sum(greatest(0,floor(extract(epoch from (coalesce(clock_out,now())-clock_in))/60)::integer
      - hr.attendance_break_minutes(id))),0)::integer as minutes
      from hr.attendance_sessions where staff_id='${worker}'
        and (clock_in at time zone 'Asia/Riyadh')::date between (now() at time zone 'Asia/Riyadh')::date-1 and (now() at time zone 'Asia/Riyadh')::date`,
  );
  if (metric.rows[0].worked_minutes !== expectedMetric.rows[0].minutes) {
    throw Error(
      "Payroll attendance metrics did not deduct every actual break segment",
    );
  }
  const dashboard = await db.query<
    { data: { me: { worked_minutes_today: number } } }
  >(
    `select public.admin_hr_dashboard('${branch}') as data`,
  );
  const expectedToday = await db.query<{ minutes: number }>(
    `select coalesce(sum(greatest(0,floor(extract(epoch from (coalesce(clock_out,now())-clock_in))/60)::integer
      - hr.attendance_break_minutes(id))),0)::integer as minutes
      from hr.attendance_sessions where staff_id='${worker}'
        and (clock_in at time zone 'Asia/Riyadh')::date=(now() at time zone 'Asia/Riyadh')::date`,
  );
  if (
    dashboard.rows[0].data.me.worked_minutes_today !==
      expectedToday.rows[0].minutes
  ) {
    throw Error(
      "HR dashboard daily worked minutes did not deduct every break segment",
    );
  }
  await db.exec("set test.allowed='false'");
  const selfOnlyDashboard = await db.query<{
    data: { headcount: unknown; me: { worked_minutes_today: number } };
  }>(`select public.admin_hr_dashboard('${branch}') as data`);
  if (
    selfOnlyDashboard.rows[0].data.headcount !== null ||
    selfOnlyDashboard.rows[0].data.me.worked_minutes_today !==
      expectedToday.rows[0].minutes
  ) {
    throw Error(
      "Dashboard break wrapper changed the headcount permission gate or self metrics",
    );
  }
  try {
    await db.query(`select public.admin_hr_dashboard('${otherBranch}')`);
    throw Error("Dashboard break wrapper bypassed the branch scope check");
  } catch (error) {
    if (
      !(error instanceof Error) || !("code" in error) || error.code !== "42501"
    ) throw error;
  }
  const grants = await db.query<
    {
      table_access: boolean;
      employee_rpc: boolean;
      anon_rpc: boolean;
      legacy_rpc: boolean;
    }
  >(
    `select has_table_privilege('authenticated','hr.attendance_break_intervals','select') as table_access,
      has_function_privilege('authenticated','public.hr_break_end(boolean)','execute') as employee_rpc,
      has_function_privilege('anon','public.hr_break_end(boolean)','execute') as anon_rpc,
      has_function_privilege('authenticated','public.hr_break_end()','execute') as legacy_rpc`,
  );
  if (
    grants.rows[0].table_access || !grants.rows[0].employee_rpc ||
    grants.rows[0].anon_rpc || !grants.rows[0].legacy_rpc
  ) {
    throw Error(
      `Break interval ACLs are not least-privilege: ${
        JSON.stringify(grants.rows[0])
      }`,
    );
  }
  console.log(
    "Attendance supports ordered multiple break intervals, calculates all unpaid break minutes, returns segment history, and audits the employee's freedom response while preserving scoped HR permissions",
  );
} finally {
  await db.close();
}
