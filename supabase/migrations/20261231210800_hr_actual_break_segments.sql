begin;

create table if not exists hr.attendance_break_intervals (
  id uuid primary key default extensions.gen_random_uuid(),
  session_id uuid not null references hr.attendance_sessions(id) on delete restrict,
  segment_no integer not null check (segment_no > 0),
  started_at timestamptz not null,
  ended_at timestamptz,
  started_by uuid not null references identity.staff_members(id) on delete restrict,
  ended_by uuid references identity.staff_members(id) on delete restrict,
  worker_free_attested boolean,
  worker_free_attested_at timestamptz,
  created_at timestamptz not null default now(),
  unique (session_id, segment_no),
  constraint ck_hr_break_interval_order check (ended_at is null or ended_at > started_at),
  constraint ck_hr_break_attestation check (
    (ended_at is null and ended_by is null
      and worker_free_attested is null and worker_free_attested_at is null)
    or (ended_at is not null and ended_by is not null
      and ((worker_free_attested is null and worker_free_attested_at is null)
        or (worker_free_attested is not null and worker_free_attested_at is not null)))
  )
);

create unique index if not exists uq_hr_attendance_open_break
  on hr.attendance_break_intervals(session_id) where ended_at is null;
create index if not exists ix_hr_attendance_break_session
  on hr.attendance_break_intervals(session_id, segment_no);
revoke all on hr.attendance_break_intervals from public, anon, authenticated;

insert into hr.attendance_break_intervals(
  session_id, segment_no, started_at, ended_at, started_by, ended_by
)
select a.id, 1, a.break_started_at, a.break_ended_at, a.created_by,
       case when a.break_ended_at is null then null else a.created_by end
  from hr.attendance_sessions a
 where a.break_started_at is not null
   and not exists (
     select 1 from hr.attendance_break_intervals b where b.session_id = a.id
   );

create or replace function hr.attendance_break_minutes(p_session_id uuid)
returns integer
language sql stable security definer set search_path = '' as $fn$
  select coalesce(floor(sum(extract(epoch from (b.ended_at - b.started_at))) / 60)::integer, 0)
    from hr.attendance_break_intervals b
   where b.session_id = p_session_id and b.ended_at is not null;
$fn$;
revoke all on function hr.attendance_break_minutes(uuid) from public, anon, authenticated;

create or replace function hr.attendance_is_on_break(p_session_id uuid)
returns boolean
language sql stable security definer set search_path = '' as $fn$
  select exists (
    select 1 from hr.attendance_break_intervals b
     where b.session_id = p_session_id and b.ended_at is null
  );
$fn$;
revoke all on function hr.attendance_is_on_break(uuid) from public, anon, authenticated;

create or replace function hr.attendance_break_segments(p_session_id uuid)
returns jsonb
language sql stable security definer set search_path = '' as $fn$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', b.id,
    'segment_no', b.segment_no,
    'started_at', b.started_at,
    'ended_at', b.ended_at,
    'started_at_local', hr.fmt_ts(b.started_at),
    'ended_at_local', case when b.ended_at is null then null else hr.fmt_ts(b.ended_at) end,
    'worker_free_attested', b.worker_free_attested,
    'worker_free_attested_at', b.worker_free_attested_at
  ) order by b.segment_no), '[]'::jsonb)
    from hr.attendance_break_intervals b
   where b.session_id = p_session_id;
$fn$;
revoke all on function hr.attendance_break_segments(uuid) from public, anon, authenticated;

create or replace function hr.validate_attendance_break_interval()
returns trigger
language plpgsql security definer set search_path = '' as $fn$
declare
  v_session hr.attendance_sessions%rowtype;
  v_previous_end timestamptz;
begin
  if tg_op = 'UPDATE' then
    if old.session_id is distinct from new.session_id
       or old.segment_no is distinct from new.segment_no
       or old.started_at is distinct from new.started_at
       or old.started_by is distinct from new.started_by
       or old.ended_at is not null then
      raise exception 'recorded break intervals are immutable after they end'
        using errcode = '23514';
    end if;
    if new.ended_at is null then
      raise exception 'an open break can only be closed once' using errcode = '23514';
    end if;
  end if;
  select * into v_session from hr.attendance_sessions where id = new.session_id for update;
  if not found then raise exception 'attendance session not found' using errcode = '23503'; end if;
  if new.started_at < v_session.clock_in
     or (v_session.clock_out is not null and new.started_at >= v_session.clock_out)
     or (new.ended_at is not null and v_session.clock_out is not null
         and new.ended_at > v_session.clock_out) then
    raise exception 'break interval must stay inside its attendance session' using errcode = '23514';
  end if;
  select b.ended_at into v_previous_end
    from hr.attendance_break_intervals b
   where b.session_id = new.session_id and b.segment_no < new.segment_no
   order by b.segment_no desc limit 1;
  if found and (v_previous_end is null or new.started_at < v_previous_end) then
    raise exception 'break intervals must be ordered and cannot overlap' using errcode = '23514';
  end if;
  if exists (
    select 1 from hr.attendance_break_intervals b
     where b.session_id = new.session_id and b.segment_no > new.segment_no
       and (new.ended_at is null or new.ended_at > b.started_at)
  ) then
    raise exception 'break intervals must be ordered and cannot overlap' using errcode = '23514';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.validate_attendance_break_interval() from public, anon, authenticated;
drop trigger if exists tr_hr_attendance_break_interval_guard on hr.attendance_break_intervals;
create trigger tr_hr_attendance_break_interval_guard
  before insert or update of session_id, segment_no, started_at, ended_at
  on hr.attendance_break_intervals for each row
  execute function hr.validate_attendance_break_interval();

create or replace function hr.prevent_attendance_break_outside_corrected_session()
returns trigger
language plpgsql security definer set search_path = '' as $fn$
begin
  if (new.clock_in, new.clock_out) is distinct from (old.clock_in, old.clock_out)
     and exists (
       select 1 from hr.attendance_break_intervals b
        where b.session_id = new.id
          and (b.started_at < new.clock_in
            or (new.clock_out is not null and b.started_at >= new.clock_out)
            or (b.ended_at is not null and new.clock_out is not null and b.ended_at > new.clock_out))
     ) then
    raise exception 'corrected attendance window would exclude a recorded break; review the break record first'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.prevent_attendance_break_outside_corrected_session() from public, anon, authenticated;
drop trigger if exists tr_hr_attendance_break_session_window on hr.attendance_sessions;
create trigger tr_hr_attendance_break_session_window
  before update of clock_in, clock_out on hr.attendance_sessions
  for each row execute function hr.prevent_attendance_break_outside_corrected_session();

create or replace function hr.attendance_json(p_session_id uuid)
returns jsonb language sql stable security definer set search_path = '' as $fn$
  select jsonb_build_object(
    'id', a.id,
    'staff_id', a.staff_id,
    'branch_id', a.branch_id,
    'branch_name_ar', b.name_ar,
    'branch_name_en', b.name_en,
    'clock_in', a.clock_in,
    'clock_out', a.clock_out,
    'clock_in_local', hr.fmt_ts(a.clock_in),
    'clock_out_local', case when a.clock_out is null then null else hr.fmt_ts(a.clock_out) end,
    'break_started_at', a.break_started_at,
    'break_ended_at', a.break_ended_at,
    'break_segments', hr.attendance_break_segments(a.id),
    'is_open', a.clock_out is null,
    'is_on_break', hr.attendance_is_on_break(a.id),
    'note', a.note,
    'clock_out_note', a.clock_out_note,
    'worked_minutes', greatest(
      0, floor(extract(epoch from (coalesce(a.clock_out, now()) - a.clock_in)) / 60)::integer
         - hr.attendance_break_minutes(a.id)
    )
  )
    from hr.attendance_sessions a
    left join core.branches b on b.id = a.branch_id
   where a.id = p_session_id;
$fn$;
revoke all on function hr.attendance_json(uuid) from public, anon, authenticated;

create or replace function public.hr_clock_out(p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_session hr.attendance_sessions%rowtype; v_now timestamptz := now();
begin
  v_me := hr.require_staff();
  select * into v_session from hr.attendance_sessions s
   where s.staff_id = v_me and s.clock_out is null for update;
  if not found then raise exception 'no open attendance session' using errcode = '23514'; end if;

  update hr.attendance_break_intervals
     set ended_at = v_now, ended_by = v_me
   where session_id = v_session.id and ended_at is null;
  update hr.attendance_sessions
     set clock_out = v_now,
         clock_out_note = left(btrim(coalesce(p_note, '')), 240),
         break_started_at = (select min(b.started_at) from hr.attendance_break_intervals b where b.session_id = v_session.id),
         break_ended_at = (
           select min(b.started_at) + make_interval(secs => coalesce(sum(extract(epoch from b.ended_at-b.started_at)),0)::double precision)
             from hr.attendance_break_intervals b where b.session_id = v_session.id and b.ended_at is not null
         )
   where id = v_session.id;
  perform identity.audit('hr.attendance.clock_out','attendance_session',v_session.id,
    jsonb_build_object('clock_out',null),jsonb_build_object('clock_out',v_now),v_session.branch_id);
  return hr.attendance_json(v_session.id);
end;
$fn$;
revoke all on function public.hr_clock_out(text) from public, anon;
grant execute on function public.hr_clock_out(text) to authenticated;

create or replace function public.hr_break_start()
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_session hr.attendance_sessions%rowtype; v_segment integer; v_now timestamptz := now();
begin
  v_me := hr.require_staff();
  select * into v_session from hr.attendance_sessions s
   where s.staff_id = v_me and s.clock_out is null for update;
  if not found then raise exception 'no open attendance session' using errcode = '23514'; end if;
  if exists (select 1 from hr.attendance_break_intervals b where b.session_id=v_session.id and b.ended_at is null) then
    raise exception 'a break is already open' using errcode = '23514';
  end if;
  select coalesce(max(b.segment_no),0)+1 into v_segment
    from hr.attendance_break_intervals b where b.session_id=v_session.id;
  insert into hr.attendance_break_intervals(session_id,segment_no,started_at,started_by)
    values(v_session.id,v_segment,v_now,v_me);
  update hr.attendance_sessions
     set break_started_at = (select min(b.started_at) from hr.attendance_break_intervals b where b.session_id=v_session.id),
         break_ended_at = case
           when exists(select 1 from hr.attendance_break_intervals b where b.session_id=v_session.id and b.ended_at is not null)
           then (select min(b.started_at)+make_interval(secs=>coalesce(sum(extract(epoch from b.ended_at-b.started_at)),0)::double precision)
                   from hr.attendance_break_intervals b where b.session_id=v_session.id and b.ended_at is not null)
           else null end
   where id=v_session.id;
  perform identity.audit('hr.attendance.break_start','attendance_session',v_session.id,null,
    jsonb_build_object('segment_no',v_segment,'started_at',v_now),v_session.branch_id);
  return hr.attendance_json(v_session.id);
end;
$fn$;
revoke all on function public.hr_break_start() from public, anon;
grant execute on function public.hr_break_start() to authenticated;

drop function if exists public.hr_break_end();
create or replace function hr.end_attendance_break(p_worker_free boolean)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_session hr.attendance_sessions%rowtype; v_segment hr.attendance_break_intervals%rowtype; v_now timestamptz := now();
begin
  v_me := hr.require_staff();
  select * into v_session from hr.attendance_sessions s
   where s.staff_id=v_me and s.clock_out is null for update;
  if not found then raise exception 'no open attendance session' using errcode='23514'; end if;
  select * into v_segment from hr.attendance_break_intervals b
   where b.session_id=v_session.id and b.ended_at is null for update;
  if not found then raise exception 'no open break' using errcode='23514'; end if;
  update hr.attendance_break_intervals
     set ended_at=v_now, ended_by=v_me, worker_free_attested=p_worker_free,
         worker_free_attested_at=case when p_worker_free is null then null else v_now end
   where id=v_segment.id;
  update hr.attendance_sessions
     set break_started_at=(select min(b.started_at) from hr.attendance_break_intervals b where b.session_id=v_session.id),
         break_ended_at=(select min(b.started_at)+make_interval(secs=>coalesce(sum(extract(epoch from b.ended_at-b.started_at)),0)::double precision)
                           from hr.attendance_break_intervals b where b.session_id=v_session.id and b.ended_at is not null)
   where id=v_session.id;
  perform identity.audit('hr.attendance.break_end','attendance_session',v_session.id,null,
    jsonb_build_object('segment_no',v_segment.segment_no,'ended_at',v_now,'worker_free_attested',p_worker_free),v_session.branch_id);
  return hr.attendance_json(v_session.id);
end;
$fn$;
revoke all on function hr.end_attendance_break(boolean) from public,anon,authenticated;
create or replace function public.hr_break_end(p_worker_free boolean)
returns jsonb language sql volatile security definer set search_path = '' as $fn$
  select hr.end_attendance_break(p_worker_free);
$fn$;
revoke all on function public.hr_break_end(boolean) from public, anon;
grant execute on function public.hr_break_end(boolean) to authenticated;
create or replace function public.hr_break_end()
returns jsonb language sql volatile security definer set search_path = '' as $fn$
  select hr.end_attendance_break(null);
$fn$;
revoke all on function public.hr_break_end() from public,anon;
grant execute on function public.hr_break_end() to authenticated;

alter function public.hr_my_attendance(date,date)
  rename to hr_my_attendance_legacy_break_segments;
revoke all on function public.hr_my_attendance_legacy_break_segments(date,date) from public, anon, authenticated;
create or replace function public.hr_my_attendance(p_from date default null,p_to date default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_data jsonb; v_sessions jsonb; v_worked integer;
begin
  v_data := public.hr_my_attendance_legacy_break_segments(p_from,p_to);
  select coalesce(jsonb_agg(s.value || jsonb_build_object(
    'actual_break_segments',hr.attendance_break_segments((s.value->>'id')::uuid),
    'worked_minutes',greatest(0,
      floor(extract(epoch from (coalesce(nullif(s.value->>'clock_out','')::timestamptz,now())
        - (s.value->>'clock_in')::timestamptz))/60)::integer
      - hr.attendance_break_minutes((s.value->>'id')::uuid)
    )) order by s.ordinality),'[]'::jsonb),
    coalesce(sum(greatest(0,
      floor(extract(epoch from (coalesce(nullif(s.value->>'clock_out','')::timestamptz,now())
        - (s.value->>'clock_in')::timestamptz))/60)::integer
      - hr.attendance_break_minutes((s.value->>'id')::uuid)
    )),0)::integer
    into v_sessions,v_worked
    from jsonb_array_elements(coalesce(v_data->'sessions','[]'::jsonb)) with ordinality s(value,ordinality);
  v_data := jsonb_set(v_data,'{sessions}',coalesce(v_sessions,'[]'::jsonb),true);
  if jsonb_typeof(v_data->'metrics')='object' then
    v_data := jsonb_set(v_data,'{metrics}',(v_data->'metrics') || jsonb_build_object('worked_minutes',coalesce(v_worked,0)),true);
  end if;
  return v_data;
end;
$fn$;
revoke all on function public.hr_my_attendance(date,date) from public,anon;
grant execute on function public.hr_my_attendance(date,date) to authenticated;

alter function public.admin_hr_attendance(date,date,uuid,uuid)
  rename to admin_hr_attendance_legacy_break_segments;
revoke all on function public.admin_hr_attendance_legacy_break_segments(date,date,uuid,uuid) from public,anon,authenticated;
create or replace function public.admin_hr_attendance(p_from date default null,p_to date default null,p_branch_id uuid default null,p_staff_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_rows jsonb;
begin
  select coalesce(jsonb_agg(r.value || jsonb_build_object(
    'actual_break_segments',hr.attendance_break_segments((r.value->>'id')::uuid),
    'is_on_break',hr.attendance_is_on_break((r.value->>'id')::uuid),
    'worked_minutes',greatest(0,
      floor(extract(epoch from (coalesce(nullif(r.value->>'clock_out','')::timestamptz,now())
        - (r.value->>'clock_in')::timestamptz))/60)::integer
      - hr.attendance_break_minutes((r.value->>'id')::uuid)
    )) order by r.ordinality),'[]'::jsonb)
    into v_rows
    from jsonb_array_elements(coalesce(public.admin_hr_attendance_legacy_break_segments(p_from,p_to,p_branch_id,p_staff_id),'[]'::jsonb))
      with ordinality r(value,ordinality);
  return coalesce(v_rows,'[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_attendance(date,date,uuid,uuid) from public,anon;
grant execute on function public.admin_hr_attendance(date,date,uuid,uuid) to authenticated;

alter function public.admin_hr_dashboard(uuid) rename to admin_hr_dashboard_legacy_break_segments;
revoke all on function public.admin_hr_dashboard_legacy_break_segments(uuid) from public,anon,authenticated;
create or replace function public.admin_hr_dashboard(p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_data jsonb; v_open jsonb; v_worked integer; v_me uuid;
begin
  v_me:=hr.require_staff();
  v_data:=public.admin_hr_dashboard_legacy_break_segments(p_branch_id);
  select hr.attendance_json(s.id) into v_open from hr.attendance_sessions s
   where s.staff_id=v_me and s.clock_out is null order by s.clock_in desc limit 1;
  select coalesce(sum(greatest(0,floor(extract(epoch from (coalesce(s.clock_out,now())-s.clock_in))/60)::integer-hr.attendance_break_minutes(s.id))),0)::integer
    into v_worked from hr.attendance_sessions s
   where s.staff_id=v_me and (s.clock_in at time zone hr.business_time_zone())::date=(now() at time zone hr.business_time_zone())::date;
  v_data:=jsonb_set(v_data,'{me,open_session}',coalesce(v_open,'null'::jsonb),true);
  v_data:=jsonb_set(v_data,'{me,worked_minutes_today}',to_jsonb(coalesce(v_worked,0)),true);
  return v_data;
end;
$fn$;
revoke all on function public.admin_hr_dashboard(uuid) from public,anon;
grant execute on function public.admin_hr_dashboard(uuid) to authenticated;

alter function hr.attendance_metrics_v2(uuid,date,date)
  rename to attendance_metrics_v2_legacy_break_segments;
revoke all on function hr.attendance_metrics_v2_legacy_break_segments(uuid,date,date) from public,anon,authenticated;
create or replace function hr.attendance_metrics_v2(p_staff_id uuid,p_start date,p_end date)
returns table(scheduled_shifts integer,scheduled_minutes integer,absence_days integer,late_minutes integer,early_minutes integer,worked_minutes integer,present_shifts integer,paid_leave_days integer,unpaid_leave_days integer)
language plpgsql stable security definer set search_path = '' as $fn$
declare v_row record; v_worked integer;
begin
  select * into v_row from hr.attendance_metrics_v2_legacy_break_segments(p_staff_id,p_start,p_end);
  select coalesce(sum(greatest(0,floor(extract(epoch from (coalesce(s.clock_out,now())-s.clock_in))/60)::integer-hr.attendance_break_minutes(s.id))),0)::integer
    into v_worked from hr.attendance_sessions s
   where s.staff_id=p_staff_id and (s.clock_in at time zone hr.business_time_zone())::date between p_start and p_end;
  return query select v_row.scheduled_shifts,v_row.scheduled_minutes,v_row.absence_days,v_row.late_minutes,v_row.early_minutes,
    v_worked,v_row.present_shifts,v_row.paid_leave_days,v_row.unpaid_leave_days;
end;
$fn$;
revoke all on function hr.attendance_metrics_v2(uuid,date,date) from public,anon,authenticated;

alter function public.admin_hr_actual_break_violations(date,date,uuid)
  rename to admin_hr_actual_break_violations_legacy_single_break;
revoke all on function public.admin_hr_actual_break_violations_legacy_single_break(date,date,uuid)
  from public,anon,authenticated;
create or replace function public.admin_hr_actual_break_violations(p_from date,p_to date,p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_tz text:=coalesce(nullif(hr.business_time_zone(),''),'Asia/Riyadh'); v_rows jsonb;
begin
  perform hr.require_staff();
  if not (identity.has_permission('hr.schedule.read') or identity.has_permission('hr.schedule.manage')
      or identity.has_permission('hr.attendance.read') or identity.has_permission('hr.attendance.manage')) then
    raise exception 'missing permission: hr.schedule.read or hr.attendance.read' using errcode='42501';
  end if;
  if p_to<p_from or p_to-p_from>62 then raise exception 'invalid actual break audit range' using errcode='22023'; end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then raise exception 'branch out of scope' using errcode='42501'; end if;
  if not exists(select 1 from pg_catalog.pg_timezone_names z where z.name=v_tz) then raise exception 'business time zone is not configured' using errcode='22023'; end if;
  with sessions as (
    select a.id,a.staff_id,a.branch_id,a.clock_in,a.clock_out,
      extract(epoch from (a.clock_out-a.clock_in))/60 as presence_minutes,
      coalesce(sum(extract(epoch from (b.ended_at-b.started_at))) filter(where b.ended_at is not null),0)/60 as break_minutes,
      count(b.id) filter(where b.ended_at is not null) as break_count,
      count(b.id) filter(where b.ended_at is not null and extract(epoch from (b.ended_at-b.started_at))<1800) as short_count,
      count(b.id) filter(where b.ended_at is not null and b.worker_free_attested is null) as unverified_count,
      count(b.id) filter(where b.ended_at is not null and b.worker_free_attested=false) as not_free_count,
      count(b.id) filter(where b.ended_at is null) as open_break_count,
      max(b.ended_at) filter(where b.ended_at is not null) as last_break_end,
      min(b.started_at) filter(where b.ended_at is not null) as first_break_start,
      max(b.ended_at) filter(where b.ended_at is not null) as final_break_end,
      (a.clock_in at time zone v_tz)::date as local_date
      from hr.attendance_sessions a left join hr.attendance_break_intervals b on b.session_id=a.id
     where a.clock_out is not null and (a.clock_in at time zone v_tz)::date between p_from-7 and p_to
       and (p_branch_id is null or a.branch_id=p_branch_id) and hr.can_access_staff(a.staff_id)
     group by a.id
  ), gaps as (
    select s.id, greatest(
      coalesce(extract(epoch from (s.first_break_start-s.clock_in))/60,extract(epoch from (s.clock_out-s.clock_in))/60),
      coalesce((select max(extract(epoch from (b2.started_at-b1.ended_at))/60)
        from hr.attendance_break_intervals b1 join hr.attendance_break_intervals b2
          on b2.session_id=b1.session_id and b2.segment_no=b1.segment_no+1
        where b1.session_id=s.id and b1.ended_at is not null and b2.ended_at is not null),0),
      coalesce(extract(epoch from (s.clock_out-s.final_break_end))/60,0)
    ) as max_work_block
      from sessions s
  ), flags as (
    select s.*,g.max_work_block,
      floor((greatest(s.presence_minutes-s.break_minutes,0.01)-0.01)/300)::integer as required_break_count
      from sessions s join gaps g on g.id=s.id
     where (s.clock_out at time zone v_tz)::date between p_from-7 and p_to
  ), issues as (
    select f.id,f.staff_id,f.local_date,'presence_over_twelve_hours'::text as reason_code from flags f where f.presence_minutes>720
    union all select f.id,f.staff_id,f.local_date,'break_end_missing' from flags f where f.open_break_count>0
    union all select f.id,f.staff_id,f.local_date,'required_break_missing' from flags f where f.break_count<f.required_break_count
    union all select f.id,f.staff_id,f.local_date,'required_break_under_thirty_minutes' from flags f where f.short_count>0 and f.required_break_count>0
    union all select f.id,f.staff_id,f.local_date,'continuous_work_exceeds_five_hours' from flags f where f.max_work_block>300
    union all select f.id,f.staff_id,f.local_date,'worker_freedom_unverified' from flags f where f.required_break_count>0 and f.unverified_count>0
    union all select f.id,f.staff_id,f.local_date,'worker_reported_not_free' from flags f where f.not_free_count>0
  )
  select coalesce(jsonb_agg(jsonb_build_object('session_id',i.id,'staff_id',i.staff_id,'staff_name',sm.full_name,'local_date',i.local_date,'reason_code',i.reason_code)
    order by i.local_date,sm.full_name,i.reason_code),'[]'::jsonb) into v_rows
    from issues i join identity.staff_members sm on sm.id=i.staff_id;
  return coalesce(v_rows,'[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_actual_break_violations(date,date,uuid) from public,anon;
grant execute on function public.admin_hr_actual_break_violations(date,date,uuid) to authenticated;

comment on table hr.attendance_break_intervals is
  'Ordered employee-reported break intervals for an attendance session. A recorded attestation is evidence of the worker response, not independent proof of freedom from employer control.';
comment on function public.hr_break_end(boolean) is
  'Ends the caller''s current break using server time and records the worker''s explicit report about freedom from work duties during the interval.';
notify pgrst,'reload schema';
commit;
