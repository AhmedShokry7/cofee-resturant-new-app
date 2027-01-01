begin;

-- Article 106 evidence only. No schedule limit is relaxed by this record.
create table hr.article106_exception_evidence (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  case_type text not null check (case_type in (
    'annual_operations', 'prevent_accident_or_loss', 'unusual_workload', 'seasonal_event'
  )),
  effective_from date not null,
  effective_until date not null,
  exception_days smallint not null check (exception_days between 1 and 366),
  evidence_document_id uuid not null references hr.employee_documents(id) on delete restrict,
  case_reference text not null check (length(btrim(case_reference)) between 3 and 200),
  case_reason text not null check (length(btrim(case_reason)) between 10 and 1000),
  recorded_by uuid not null references identity.staff_members(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  check (effective_until >= effective_from),
  check (exception_days <= effective_until - effective_from + 1),
  check (case_type <> 'annual_operations' or (
    extract(year from effective_from) = extract(year from effective_until)
    and exception_days <= 30
  ))
);
create index ix_hr_article106_staff_period
  on hr.article106_exception_evidence(staff_id, effective_from desc);
alter table hr.article106_exception_evidence enable row level security;
revoke all on hr.article106_exception_evidence from public, anon, authenticated;
grant all on hr.article106_exception_evidence to service_role;

create or replace function public.admin_hr_article106_evidence(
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
      'id', e.id, 'staff_id', e.staff_id, 'staff_name', s.full_name,
      'branch_id', e.branch_id, 'case_type', e.case_type,
      'effective_from', e.effective_from, 'effective_until', e.effective_until,
      'exception_days', e.exception_days, 'case_reference', e.case_reference,
      'case_reason', e.case_reason, 'recorded_at', e.recorded_at
    ) order by e.effective_from, s.full_name)
      from hr.article106_exception_evidence e
      join identity.staff_members s on s.id = e.staff_id and s.status = 'active'
     where e.effective_from <= p_to and e.effective_until >= p_from
       and (p_branch_id is null or e.branch_id = p_branch_id)
       and identity.can_manage_branch(e.branch_id)
       and hr.can_access_staff(e.staff_id)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_article106_evidence(date,date,uuid)
  from public, anon;
grant execute on function public.admin_hr_article106_evidence(date,date,uuid)
  to authenticated;

create or replace function public.admin_hr_record_article106_evidence(
  p_staff_id uuid,
  p_branch_id uuid,
  p_case_type text,
  p_effective_from date,
  p_effective_until date,
  p_exception_days smallint,
  p_evidence_document_id uuid,
  p_case_reference text,
  p_case_reason text
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_row hr.article106_exception_evidence%rowtype;
  v_reference text := btrim(coalesce(p_case_reference, ''));
  v_reason text := btrim(coalesce(p_case_reason, ''));
  v_expected_document_key text;
begin
  v_actor := hr.require_staff();
  if not identity.has_permission('hr.schedule.manage') then
    raise exception 'schedule manage permission is required' using errcode = '42501';
  end if;
  if p_staff_id is null or p_branch_id is null or p_effective_from is null
     or p_effective_until is null or p_effective_until < p_effective_from
     or p_exception_days is null or p_exception_days not between 1 and 366
     or p_exception_days > p_effective_until - p_effective_from + 1
     or p_case_type is null or p_case_type not in (
       'annual_operations', 'prevent_accident_or_loss', 'unusual_workload', 'seasonal_event'
     ) or length(v_reference) not between 3 and 200
     or length(v_reason) not between 10 and 1000 then
    raise exception 'valid Article 106 case, evidence, dates and reason are required'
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
  v_expected_document_key := 'article106_' || p_case_type;
  if not exists (
    select 1 from hr.employee_documents d
     where d.id = p_evidence_document_id and d.staff_id = p_staff_id
       and d.document_key = v_expected_document_key and d.status = 'active'
  ) then
    raise exception 'active employee-linked case evidence is required' using errcode = '23514';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_staff_id::text, 0));
  if exists (
    select 1 from hr.article106_exception_evidence e
     where e.staff_id = p_staff_id and e.case_type = p_case_type
       and daterange(e.effective_from, e.effective_until, '[]')
           && daterange(p_effective_from, p_effective_until, '[]')
  ) then
    raise exception 'Article 106 evidence periods cannot overlap' using errcode = '23P01';
  end if;
  if p_case_type = 'annual_operations' and (
    extract(year from p_effective_from) <> extract(year from p_effective_until)
    or (select coalesce(sum(e.exception_days), 0)
          from hr.article106_exception_evidence e
         where e.staff_id = p_staff_id and e.case_type = p_case_type
           and extract(year from e.effective_from) = extract(year from p_effective_from))
       + p_exception_days > 30
  ) then
    raise exception 'annual Article 106 operations cannot exceed thirty days per year'
      using errcode = '23514';
  end if;
  insert into hr.article106_exception_evidence(
    staff_id, branch_id, case_type, effective_from, effective_until,
    exception_days, evidence_document_id, case_reference, case_reason, recorded_by
  ) values (
    p_staff_id, p_branch_id, p_case_type, p_effective_from, p_effective_until,
    p_exception_days, p_evidence_document_id, v_reference, v_reason, v_actor
  ) returning * into v_row;
  perform identity.audit(
    'hr.weekly_rest.article106_evidence', 'article106_exception_evidence',
    v_row.id, null,
    jsonb_build_object(
      'staff_id', v_row.staff_id, 'branch_id', v_row.branch_id,
      'case_type', v_row.case_type, 'effective_from', v_row.effective_from,
      'effective_until', v_row.effective_until, 'exception_days', v_row.exception_days,
      'evidence_document_id', v_row.evidence_document_id,
      'case_reference', v_row.case_reference,
      'ten_hour_daily_and_sixty_hour_weekly_caps_still_apply', true,
      'twenty_four_hour_weekly_rest_still_applies', true,
      'schedule_guard_still_applies', true
    ), null
  );
  return jsonb_build_object(
    'id', v_row.id, 'staff_id', v_row.staff_id, 'branch_id', v_row.branch_id,
    'case_type', v_row.case_type, 'effective_from', v_row.effective_from,
    'effective_until', v_row.effective_until, 'exception_days', v_row.exception_days,
    'case_reference', v_row.case_reference, 'case_reason', v_row.case_reason,
    'ten_hour_daily_and_sixty_hour_weekly_caps_still_apply', true,
    'twenty_four_hour_weekly_rest_still_applies', true,
    'schedule_guard_still_applies', true
  );
end;
$fn$;
revoke all on function public.admin_hr_record_article106_evidence(
  uuid,uuid,text,date,date,smallint,uuid,text,text
) from public, anon;
grant execute on function public.admin_hr_record_article106_evidence(
  uuid,uuid,text,date,date,smallint,uuid,text,text
) to authenticated;

commit;
