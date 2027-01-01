begin;

create table hr.payroll_attendance_reviews (
  id uuid primary key default gen_random_uuid(),
  period_year integer not null check (period_year between 2000 and 2100),
  period_month integer not null check (period_month between 1 and 12),
  reviewed_by uuid not null,
  reviewed_at timestamptz not null default clock_timestamp(),
  review_note text not null check (length(btrim(review_note)) between 10 and 1000),
  attendance_fingerprint text not null check (attendance_fingerprint ~ '^[0-9a-f]{32}$')
);
create index payroll_attendance_reviews_period_idx
  on hr.payroll_attendance_reviews(period_year, period_month, reviewed_at desc);
alter table hr.payroll_attendance_reviews enable row level security;
revoke all on hr.payroll_attendance_reviews from public, anon, authenticated;

-- Keep the canonical calculation in a private helper so the approval trigger
-- can compare the same company-wide snapshot after the payroll approval RPC
-- has enforced its own independent permission and all-branch guards.
create or replace function hr.payroll_attendance_snapshot(
  p_period_year integer,
  p_period_month integer
)
returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_start date;
  v_end date;
  v_tz text;
  v_rows jsonb;
begin
  if p_period_year is null or p_period_year not between 2000 and 2100
     or p_period_month is null or p_period_month not between 1 and 12 then
    raise exception 'invalid payroll attendance period' using errcode = '22023';
  end if;
  v_start := make_date(p_period_year, p_period_month, 1);
  v_end := (v_start + interval '1 month')::date - 1;
  if v_start > current_date then
    raise exception 'this payroll attendance period has not started yet'
      using errcode = '22023';
  end if;
  select coalesce(nullif(business_time_zone, ''), 'Asia/Riyadh')
    into v_tz from hr.settings where id = 1;
  if not exists(select 1 from pg_catalog.pg_timezone_names z where z.name = v_tz) then
    raise exception 'business time zone is not configured' using errcode = '22023';
  end if;
  with session_days as (
    select a.id, a.staff_id,
      d.local_day::date as local_day,
      greatest(a.clock_in, d.local_day::date::timestamp at time zone v_tz) as segment_start,
      least(a.clock_out, (d.local_day::date + 1)::timestamp at time zone v_tz) as segment_end
    from hr.attendance_sessions a
    cross join lateral generate_series(
      (a.clock_in at time zone v_tz)::date,
      ((a.clock_out - interval '1 microsecond') at time zone v_tz)::date,
      interval '1 day'
    ) d(local_day)
    where a.clock_out is not null
      and (a.clock_in at time zone v_tz)::date <= v_end
      and (a.clock_out at time zone v_tz)::date >= v_start
  ), actual_days as (
    select sd.staff_id, sd.local_day,
      extract(epoch from (sd.segment_end - sd.segment_start)) / 60
      - coalesce((
        select sum(extract(epoch from (
          least(b.ended_at, sd.segment_end) - greatest(b.started_at, sd.segment_start)
        )) / 60)
        from hr.attendance_break_intervals b
        where b.session_id = sd.id and b.ended_at is not null
          and b.started_at < sd.segment_end and b.ended_at > sd.segment_start
      ), 0) as work_minutes
    from session_days sd
    where sd.local_day between v_start and v_end
  ), actual_totals as (
    select staff_id, ceil(sum(work_minutes))::integer as actual_work_minutes
      from actual_days group by staff_id
  ), open_totals as (
    select a.staff_id, count(*)::integer as open_sessions
      from hr.attendance_sessions a
     where a.clock_out is null
       and (a.clock_in at time zone v_tz)::date <= v_end
     group by a.staff_id
  ), employee_hours as (
    select sm.id as staff_id, sm.full_name,
      coalesce(metrics.scheduled_minutes, 0)::integer as scheduled_minutes,
      coalesce(a.actual_work_minutes, 0)::integer as actual_work_minutes,
      coalesce(o.open_sessions, 0)::integer as open_sessions
    from identity.staff_members sm
    join hr.employment_records e on e.staff_id = sm.id
    left join lateral hr.attendance_metrics_v2(sm.id, v_start, v_end) metrics on true
    left join actual_totals a on a.staff_id = sm.id
    left join open_totals o on o.staff_id = sm.id
    where sm.status = 'active'
      and coalesce(e.employment_status, 'active') <> 'terminated'
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'staff_id', h.staff_id, 'staff_name', h.full_name,
    'scheduled_minutes', h.scheduled_minutes,
    'actual_work_minutes', h.actual_work_minutes,
    'open_sessions', h.open_sessions
  ) order by h.full_name, h.staff_id), '[]'::jsonb)
    into v_rows from employee_hours h;
  return jsonb_build_object(
    'period_start', v_start, 'period_end', v_end, 'timezone', v_tz,
    'records_are_closed_only', true, 'employees', v_rows
  );
end;
$fn$;
revoke all on function hr.payroll_attendance_snapshot(integer,integer)
  from public, anon, authenticated;

create or replace function public.admin_hr_payroll_attendance_hours(
  p_period_year integer, p_period_month integer
)
returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
begin
  perform hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll attendance review requires all-branch scope'
      using errcode = '42501';
  end if;
  return hr.payroll_attendance_snapshot(p_period_year, p_period_month);
end;
$fn$;
revoke all on function public.admin_hr_payroll_attendance_hours(integer,integer)
  from public, anon;
grant execute on function public.admin_hr_payroll_attendance_hours(integer,integer)
  to authenticated;

create or replace function public.admin_hr_record_payroll_attendance_review(
  p_period_year integer,
  p_period_month integer,
  p_review_note text
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_snapshot jsonb;
  v_fingerprint text;
  v_review hr.payroll_attendance_reviews%rowtype;
begin
  v_actor := hr.require_permission('hr.payroll.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll attendance review requires all-branch scope'
      using errcode = '42501';
  end if;
  if p_review_note is null or length(btrim(p_review_note)) not between 10 and 1000 then
    raise exception 'review note must contain 10 to 1000 characters'
      using errcode = '22023';
  end if;
  if exists (
    select 1 from hr.payroll_runs r
     where r.period_year = p_period_year and r.period_month = p_period_month
       and r.status in ('approved', 'paid')
  ) then
    raise exception 'approved or paid payroll cannot receive a new attendance review'
      using errcode = '55000';
  end if;

  v_snapshot := hr.payroll_attendance_snapshot(p_period_year, p_period_month);
  v_fingerprint := md5(v_snapshot::text);
  insert into hr.payroll_attendance_reviews(
    period_year, period_month, reviewed_by, review_note, attendance_fingerprint
  ) values (
    p_period_year, p_period_month, v_actor, btrim(p_review_note), v_fingerprint
  ) returning * into v_review;
  return jsonb_build_object(
    'reviewed', true,
    'current', true,
    'review_id', v_review.id,
    'reviewed_at', v_review.reviewed_at,
    'reviewed_by', v_review.reviewed_by,
    'review_note', v_review.review_note
  );
end;
$fn$;

create or replace function public.admin_hr_payroll_attendance_review_status(
  p_period_year integer,
  p_period_month integer
)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_snapshot jsonb;
  v_fingerprint text;
  v_review hr.payroll_attendance_reviews%rowtype;
begin
  if not identity.has_permission('hr.payroll.manage')
     and not identity.has_permission('hr.payroll.approve') then
    raise exception 'payroll attendance review status denied' using errcode = '42501';
  end if;
  if not identity.manages_all_branches() then
    raise exception 'payroll attendance review requires all-branch scope'
      using errcode = '42501';
  end if;
  v_snapshot := hr.payroll_attendance_snapshot(p_period_year, p_period_month);
  v_fingerprint := md5(v_snapshot::text);
  select * into v_review
    from hr.payroll_attendance_reviews r
   where r.period_year = p_period_year and r.period_month = p_period_month
   order by r.reviewed_at desc, r.id desc limit 1;
  return jsonb_build_object(
    'reviewed', found,
    'current', found and v_review.attendance_fingerprint = v_fingerprint,
    'review_id', case when found then v_review.id else null end,
    'reviewed_at', case when found then v_review.reviewed_at else null end,
    'reviewed_by', case when found then v_review.reviewed_by else null end,
    'review_note', case when found then v_review.review_note else null end
  );
end;
$fn$;

create or replace function hr.enforce_payroll_attendance_review()
returns trigger language plpgsql security definer set search_path = ''
as $fn$
declare
  v_snapshot jsonb;
  v_fingerprint text;
  v_review hr.payroll_attendance_reviews%rowtype;
begin
  if new.status <> 'approved' or
     (tg_op = 'UPDATE' and old.status is not distinct from new.status) then
    return new;
  end if;
  v_snapshot := hr.payroll_attendance_snapshot(
    new.period_year, new.period_month
  );
  v_fingerprint := md5(v_snapshot::text);
  select * into v_review
    from hr.payroll_attendance_reviews r
   where r.period_year = new.period_year and r.period_month = new.period_month
   order by r.reviewed_at desc, r.id desc limit 1;
  if not found or v_review.attendance_fingerprint <> v_fingerprint then
    raise exception 'a current recorded attendance review is required before payroll approval'
      using errcode = '40001';
  end if;
  return new;
end;
$fn$;

drop trigger if exists payroll_attendance_review_guard on hr.payroll_runs;
create trigger payroll_attendance_review_guard
  before insert or update of status on hr.payroll_runs
  for each row execute function hr.enforce_payroll_attendance_review();

revoke all on function public.admin_hr_record_payroll_attendance_review(integer,integer,text)
  from public, anon;
grant execute on function public.admin_hr_record_payroll_attendance_review(integer,integer,text)
  to authenticated;
revoke all on function public.admin_hr_payroll_attendance_review_status(integer,integer)
  from public, anon;
grant execute on function public.admin_hr_payroll_attendance_review_status(integer,integer)
  to authenticated;
revoke all on function hr.enforce_payroll_attendance_review() from public, anon, authenticated;
comment on function public.admin_hr_record_payroll_attendance_review(integer,integer,text) is
  'Append a payroll manager note against the current all-branch attendance-hours snapshot. Any later attendance or schedule change invalidates the snapshot for payroll approval.';
comment on function public.admin_hr_payroll_attendance_review_status(integer,integer) is
  'Return whether the latest recorded all-branch attendance review still matches the current payroll attendance snapshot.';
notify pgrst, 'reload schema';
commit;
