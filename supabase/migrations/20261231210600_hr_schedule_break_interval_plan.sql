begin;

alter table hr.work_schedules
  add column if not exists break_segments jsonb not null default '[]'::jsonb;
alter table hr.work_schedules
  drop constraint if exists ck_work_schedules_break_segments_array;
alter table hr.work_schedules
  add constraint ck_work_schedules_break_segments_array
  check (jsonb_typeof(break_segments)='array');

create or replace function hr.enforce_schedule_break_and_span_limits()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_span numeric;
  v_work numeric;
  v_breaks integer;
  v_first_break integer;
  v_offset integer;
  v_duration integer;
  v_prior_break_minutes integer := 0;
  v_segments jsonb := '[]'::jsonb;
  v_index integer;
begin
  if new.status = 'cancelled' then return new; end if;
  v_span := extract(epoch from (new.scheduled_end-new.scheduled_start))/60;
  if v_span <= 0 or v_span > 720 then
    raise exception 'scheduled workplace presence cannot exceed twelve hours'
      using errcode='22023';
  end if;
  if new.break_minutes < 0 or new.break_minutes >= v_span then
    raise exception 'break duration must be non-negative and shorter than the shift'
      using errcode='22023';
  end if;
  v_work := v_span-new.break_minutes;
  v_breaks := greatest(0,ceil(v_work/300)::integer-1);
  if v_breaks > 0 and new.break_minutes < v_breaks*30 then
    raise exception 'a shift needs at least thirty minutes for every break after five consecutive work hours'
      using errcode='22023';
  end if;

  if v_breaks=0 then
    if new.break_minutes > 0 then
      v_segments := jsonb_build_array(jsonb_build_object(
        'offset_minutes',floor(v_work/2)::integer,
        'duration_minutes',new.break_minutes
      ));
    end if;
  else
    v_first_break := new.break_minutes-((v_breaks-1)*30);
    for v_index in 1..v_breaks loop
      v_duration := case when v_index=1 then v_first_break else 30 end;
      v_offset := v_index*300 + v_prior_break_minutes;
      v_segments := v_segments || jsonb_build_array(jsonb_build_object(
        'offset_minutes',v_offset,
        'duration_minutes',v_duration
      ));
      v_prior_break_minutes := v_prior_break_minutes + v_duration;
    end loop;
  end if;
  new.break_segments := v_segments;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_schedule_break_span_limits on hr.work_schedules;
create trigger tr_hr_schedule_break_span_limits
before insert or update of scheduled_start,scheduled_end,break_minutes,status
on hr.work_schedules for each row
execute function hr.enforce_schedule_break_and_span_limits();

-- Backfill the interval plan without firing the weekly-rest publication guard.
update hr.work_schedules
   set break_minutes=break_minutes
 where status<>'cancelled';

comment on column hr.work_schedules.break_segments is
  'Server-generated, ordered break offsets and durations. Each segment is scheduled after no more than five consecutive actual work hours.';
comment on function hr.enforce_schedule_break_and_span_limits() is
  'Limits scheduled workplace presence to 12 hours, requires at least 30 minutes per needed break, and derives explicit break intervals so no planned continuous work block exceeds five hours.';

alter function public.admin_hr_schedules(date,date,uuid,uuid)
  rename to admin_hr_schedules_legacy_break_intervals;
revoke all on function public.admin_hr_schedules_legacy_break_intervals(date,date,uuid,uuid)
  from public,anon,authenticated;
create or replace function public.admin_hr_schedules(
  p_from date,p_to date,p_branch_id uuid default null,p_staff_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_rows jsonb;
begin
  v_rows := public.admin_hr_schedules_legacy_break_intervals(
    p_from,p_to,p_branch_id,p_staff_id
  );
  return coalesce((
    select jsonb_agg(e.value || jsonb_build_object(
      'break_segments',s.break_segments
    ) order by (e.value->>'scheduled_start')::timestamptz)
      from jsonb_array_elements(coalesce(v_rows,'[]'::jsonb)) e(value)
      join hr.work_schedules s on s.id=(e.value->>'id')::uuid
  ),'[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_schedules(date,date,uuid,uuid)
  from public,anon;
grant execute on function public.admin_hr_schedules(date,date,uuid,uuid)
  to authenticated;
comment on function public.admin_hr_schedules(date,date,uuid,uuid) is
  'Returns the permission-scoped schedule list with leave diagnostics and server-generated break intervals.';

notify pgrst,'reload schema';
commit;
