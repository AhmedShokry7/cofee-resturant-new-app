begin;

-- Article 105 evidence only. It does not bypass the weekly-rest schedule guard.
create table hr.weekly_rest_accumulation_approvals (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  effective_from date not null,
  effective_until date not null,
  nearest_city_arrival_at timestamptz not null,
  nearest_city_return_at timestamptz not null,
  remote_locality text not null check (length(btrim(remote_locality)) between 3 and 200),
  continuous_work_confirmed boolean not null check (continuous_work_confirmed),
  worker_agreement_document_id uuid not null references hr.employee_documents(id) on delete restrict,
  ministry_approval_document_id uuid not null references hr.employee_documents(id) on delete restrict,
  ministry_reference text not null check (length(btrim(ministry_reference)) between 3 and 200),
  accumulated_rest_weeks smallint not null check (accumulated_rest_weeks between 1 and 8),
  recorded_by uuid not null references identity.staff_members(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  check (effective_until >= effective_from),
  check (effective_until - effective_from + 1 <= 56),
  check (nearest_city_return_at > nearest_city_arrival_at),
  check (nearest_city_return_at - nearest_city_arrival_at <= interval '56 days')
);
create index ix_hr_weekly_rest_accumulation_staff_period
  on hr.weekly_rest_accumulation_approvals(staff_id, effective_from desc);
alter table hr.weekly_rest_accumulation_approvals enable row level security;
revoke all on hr.weekly_rest_accumulation_approvals from public, anon, authenticated;
grant all on hr.weekly_rest_accumulation_approvals to service_role;

create or replace function public.admin_hr_weekly_rest_accumulation_approvals(
  p_from date,
  p_to date,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql stable security definer set search_path = ''
as $fn$
begin
  if p_from is null or p_to is null or p_from > p_to then
    raise exception 'a valid date range is required' using errcode = '22023';
  end if;
  if not (identity.has_permission('hr.schedule.read')
          or identity.has_permission('hr.schedule.manage')) then
    raise exception 'schedule read permission is required' using errcode = '42501';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch is outside the caller scope' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', a.id, 'staff_id', a.staff_id, 'staff_name', s.full_name,
      'branch_id', a.branch_id, 'effective_from', a.effective_from,
      'effective_until', a.effective_until, 'remote_locality', a.remote_locality,
      'nearest_city_arrival_at', a.nearest_city_arrival_at at time zone
        coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'),
      'nearest_city_return_at', a.nearest_city_return_at at time zone
        coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'),
      'ministry_reference', a.ministry_reference,
      'accumulated_rest_weeks', a.accumulated_rest_weeks,
      'recorded_at', a.recorded_at
    ) order by a.effective_from, s.full_name)
      from hr.weekly_rest_accumulation_approvals a
      join identity.staff_members s on s.id = a.staff_id and s.status = 'active'
     where a.effective_from <= p_to and a.effective_until >= p_from
       and (p_branch_id is null or a.branch_id = p_branch_id)
       and identity.can_manage_branch(a.branch_id)
       and hr.can_access_staff(a.staff_id)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_weekly_rest_accumulation_approvals(date,date,uuid)
  from public, anon;
grant execute on function public.admin_hr_weekly_rest_accumulation_approvals(date,date,uuid)
  to authenticated;

create or replace function public.admin_hr_record_weekly_rest_accumulation_approval(
  p_staff_id uuid,
  p_branch_id uuid,
  p_effective_from date,
  p_effective_until date,
  p_nearest_city_arrival_at timestamp without time zone,
  p_nearest_city_return_at timestamp without time zone,
  p_remote_locality text,
  p_worker_agreement_document_id uuid,
  p_ministry_approval_document_id uuid,
  p_ministry_reference text,
  p_accumulated_rest_weeks smallint,
  p_continuous_work_confirmed boolean
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_row hr.weekly_rest_accumulation_approvals%rowtype;
  v_tz text := coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh');
  v_locality text := btrim(coalesce(p_remote_locality, ''));
  v_reference text := btrim(coalesce(p_ministry_reference, ''));
begin
  v_actor := hr.require_staff();
  if not identity.has_permission('hr.schedule.manage') then
    raise exception 'schedule manage permission is required' using errcode = '42501';
  end if;
  if not exists (select 1 from pg_catalog.pg_timezone_names z where z.name = v_tz) then
    raise exception 'business time zone is not configured' using errcode = '22023';
  end if;
  if p_staff_id is null or p_branch_id is null or p_effective_from is null
     or p_effective_until is null or p_effective_until < p_effective_from
     or p_effective_until - p_effective_from + 1 > 56
     or p_nearest_city_arrival_at is null or p_nearest_city_return_at is null
     or (p_nearest_city_return_at at time zone v_tz)
          <= (p_nearest_city_arrival_at at time zone v_tz)
     or (p_nearest_city_return_at at time zone v_tz)
          - (p_nearest_city_arrival_at at time zone v_tz) > interval '56 days'
     or p_nearest_city_arrival_at::date < p_effective_from
     or p_nearest_city_return_at::date > p_effective_until
     or p_accumulated_rest_weeks is null or p_accumulated_rest_weeks not between 1 and 8
     or p_continuous_work_confirmed is distinct from true
     or length(v_locality) not between 3 and 200
     or length(v_reference) not between 3 and 200 then
    raise exception 'valid locality, approval evidence and a maximum eight-week period are required'
      using errcode = '22023';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch is outside the caller scope' using errcode = '42501';
  end if;
  if not exists (select 1 from core.branches b where b.id = p_branch_id and b.is_active) then
    raise exception 'branch not found or inactive' using errcode = 'P0002';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  if not exists (select 1 from identity.staff_members s where s.id = p_staff_id and s.status = 'active') then
    raise exception 'active employee not found' using errcode = 'P0002';
  end if;
  if p_worker_agreement_document_id = p_ministry_approval_document_id
     or not exists (
       select 1 from hr.employee_documents d
        where d.id = p_worker_agreement_document_id and d.staff_id = p_staff_id
          and d.document_key = 'weekly_rest_accumulation_worker_agreement' and d.status = 'active'
     ) or not exists (
       select 1 from hr.employee_documents d
        where d.id = p_ministry_approval_document_id and d.staff_id = p_staff_id
          and d.document_key = 'weekly_rest_accumulation_ministry_approval' and d.status = 'active'
     ) then
    raise exception 'active same-employee agreement and Ministry approval files are required'
      using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_staff_id::text, 0));
  if exists (
    select 1 from hr.weekly_rest_accumulation_approvals a
     where a.staff_id = p_staff_id
       and daterange(a.effective_from, a.effective_until, '[]')
           && daterange(p_effective_from, p_effective_until, '[]')
  ) then
    raise exception 'Article 105 approval periods cannot overlap' using errcode = '23P01';
  end if;
  insert into hr.weekly_rest_accumulation_approvals(
    staff_id, branch_id, effective_from, effective_until,
    nearest_city_arrival_at, nearest_city_return_at, remote_locality,
    continuous_work_confirmed, worker_agreement_document_id,
    ministry_approval_document_id, ministry_reference, accumulated_rest_weeks, recorded_by
  ) values (
    p_staff_id, p_branch_id, p_effective_from, p_effective_until,
    p_nearest_city_arrival_at at time zone v_tz,
    p_nearest_city_return_at at time zone v_tz, v_locality,
    p_continuous_work_confirmed, p_worker_agreement_document_id, p_ministry_approval_document_id,
    v_reference, p_accumulated_rest_weeks, v_actor
  ) returning * into v_row;
  perform identity.audit(
    'hr.weekly_rest.article105_approval', 'weekly_rest_accumulation_approval',
    v_row.id, null,
    jsonb_build_object(
      'staff_id', v_row.staff_id, 'branch_id', v_row.branch_id,
      'effective_from', v_row.effective_from, 'effective_until', v_row.effective_until,
      'nearest_city_arrival_at', v_row.nearest_city_arrival_at at time zone v_tz,
      'nearest_city_return_at', v_row.nearest_city_return_at at time zone v_tz,
      'remote_locality', v_row.remote_locality,
      'worker_agreement_document_id', v_row.worker_agreement_document_id,
      'ministry_approval_document_id', v_row.ministry_approval_document_id,
      'ministry_reference', v_row.ministry_reference,
      'accumulated_rest_weeks', v_row.accumulated_rest_weeks,
      'weekly_rest_schedule_guard_still_applies', true
    ), null
  );
  return jsonb_build_object(
    'id', v_row.id, 'staff_id', v_row.staff_id, 'branch_id', v_row.branch_id,
    'effective_from', v_row.effective_from, 'effective_until', v_row.effective_until,
    'nearest_city_arrival_at', v_row.nearest_city_arrival_at at time zone v_tz,
    'nearest_city_return_at', v_row.nearest_city_return_at at time zone v_tz,
    'remote_locality', v_row.remote_locality, 'ministry_reference', v_row.ministry_reference,
    'accumulated_rest_weeks', v_row.accumulated_rest_weeks,
    'weekly_rest_schedule_guard_still_applies', true
  );
end;
$fn$;
revoke all on function public.admin_hr_record_weekly_rest_accumulation_approval(
  uuid,uuid,date,date,timestamp without time zone,timestamp without time zone,text,uuid,uuid,text,smallint,boolean
) from public, anon;
grant execute on function public.admin_hr_record_weekly_rest_accumulation_approval(
  uuid,uuid,date,date,timestamp without time zone,timestamp without time zone,text,uuid,uuid,text,smallint,boolean
) to authenticated;

commit;
