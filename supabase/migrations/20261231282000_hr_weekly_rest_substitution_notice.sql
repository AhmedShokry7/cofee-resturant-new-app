begin;

-- Article 104 permits the employer to substitute Friday for some workers only
-- after notifying the competent Labour Office and enabling religious duties.
-- This evidence record does not waive the independent 24-hour weekly-rest rule.
create table hr.weekly_rest_substitution_notices (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  alternative_weekday smallint not null check (alternative_weekday between 1 and 7 and alternative_weekday <> 5),
  effective_from date not null,
  effective_until date,
  labour_office_notified_on date not null,
  labour_office_reference text not null check (length(btrim(labour_office_reference)) between 3 and 200),
  notice_document_id uuid not null references hr.employee_documents(id) on delete restrict,
  religious_duties_enabled boolean not null check (religious_duties_enabled),
  recorded_by uuid not null references identity.staff_members(id) on delete restrict,
  recorded_at timestamptz not null default now(),
  check (effective_until is null or effective_until >= effective_from),
  check (labour_office_notified_on <= effective_from)
);
create index ix_hr_weekly_rest_substitution_staff_period
  on hr.weekly_rest_substitution_notices(staff_id, effective_from desc);
alter table hr.weekly_rest_substitution_notices enable row level security;
revoke all on hr.weekly_rest_substitution_notices from public, anon, authenticated;
grant all on hr.weekly_rest_substitution_notices to service_role;

create or replace function public.admin_hr_weekly_rest_substitutions(
  p_from date,
  p_to date,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if p_from is null or p_to is null or p_from > p_to then
    raise exception 'a valid date range is required' using errcode = '22023';
  end if;
  if not (identity.has_permission('hr.schedule.read')
          or identity.has_permission('hr.schedule.manage')) then
    raise exception 'weekly rest substitution requires schedule read permission'
      using errcode = '42501';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch is outside the caller scope' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', n.id, 'staff_id', n.staff_id, 'staff_name', s.full_name,
      'branch_id', n.branch_id, 'alternative_weekday', n.alternative_weekday,
      'effective_from', n.effective_from, 'effective_until', n.effective_until,
      'labour_office_notified_on', n.labour_office_notified_on,
      'labour_office_reference', n.labour_office_reference,
      'religious_duties_enabled', n.religious_duties_enabled,
      'recorded_at', n.recorded_at
    ) order by n.effective_from, s.full_name)
      from hr.weekly_rest_substitution_notices n
      join identity.staff_members s on s.id = n.staff_id and s.status = 'active'
     where n.effective_from <= p_to
       and coalesce(n.effective_until, 'infinity'::date) >= p_from
       and (p_branch_id is null or n.branch_id = p_branch_id)
       and identity.can_manage_branch(n.branch_id)
       and hr.can_access_staff(n.staff_id)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_weekly_rest_substitutions(date,date,uuid)
  from public, anon;
grant execute on function public.admin_hr_weekly_rest_substitutions(date,date,uuid)
  to authenticated;

create or replace function public.admin_hr_record_weekly_rest_substitution(
  p_staff_id uuid,
  p_branch_id uuid,
  p_alternative_weekday smallint,
  p_effective_from date,
  p_effective_until date,
  p_labour_office_notified_on date,
  p_labour_office_reference text,
  p_notice_document_id uuid,
  p_religious_duties_enabled boolean
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_row hr.weekly_rest_substitution_notices%rowtype;
  v_reference text := btrim(coalesce(p_labour_office_reference, ''));
begin
  v_actor := hr.require_staff();
  if not identity.has_permission('hr.schedule.manage') then
    raise exception 'weekly rest substitution requires schedule manage permission'
      using errcode = '42501';
  end if;
  if p_staff_id is null or p_branch_id is null
     or p_alternative_weekday not between 1 and 7 or p_alternative_weekday = 5
     or p_effective_from is null or p_labour_office_notified_on is null
     or p_labour_office_notified_on > p_effective_from
     or (p_effective_until is not null and p_effective_until < p_effective_from)
     or length(v_reference) < 3 or length(v_reference) > 200
     or p_religious_duties_enabled is distinct from true then
    raise exception 'valid substitute day, notice evidence, dates and religious-duty arrangement are required'
      using errcode = '22023';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch is outside the caller scope' using errcode = '42501';
  end if;
  if not exists (
    select 1 from core.branches b where b.id = p_branch_id and b.is_active
  ) then
    raise exception 'branch not found or inactive' using errcode = 'P0002';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  if not exists (
    select 1 from identity.staff_members s
     where s.id = p_staff_id and s.status = 'active'
  ) then
    raise exception 'active employee not found' using errcode = 'P0002';
  end if;
  if not exists (
    select 1 from hr.employee_documents d
     where d.id = p_notice_document_id and d.staff_id = p_staff_id
       and d.document_key = 'weekly_rest_day_notice' and d.status = 'active'
  ) then
    raise exception 'active employee-linked Labour Office notice evidence is required'
      using errcode = '23514';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_staff_id::text, 0));
  if exists (
    select 1 from hr.weekly_rest_substitution_notices n
     where n.staff_id = p_staff_id
       and daterange(n.effective_from, n.effective_until, '[]')
           && daterange(p_effective_from, p_effective_until, '[]')
  ) then
    raise exception 'weekly rest substitution periods cannot overlap'
      using errcode = '23P01';
  end if;

  insert into hr.weekly_rest_substitution_notices(
    staff_id, branch_id, alternative_weekday, effective_from, effective_until,
    labour_office_notified_on, labour_office_reference, notice_document_id,
    religious_duties_enabled, recorded_by
  ) values (
    p_staff_id, p_branch_id, p_alternative_weekday, p_effective_from,
    p_effective_until, p_labour_office_notified_on, v_reference,
    p_notice_document_id, true, v_actor
  ) returning * into v_row;

  perform identity.audit(
    'hr.weekly_rest.substitution_notice', 'weekly_rest_substitution_notice',
    v_row.id, null,
    jsonb_build_object(
      'staff_id', v_row.staff_id, 'branch_id', v_row.branch_id,
      'alternative_weekday', v_row.alternative_weekday,
      'effective_from', v_row.effective_from,
      'effective_until', v_row.effective_until,
      'labour_office_notified_on', v_row.labour_office_notified_on,
      'labour_office_reference', v_row.labour_office_reference,
      'notice_document_id', v_row.notice_document_id,
      'religious_duties_enabled', v_row.religious_duties_enabled,
      'weekly_24_hour_rule_still_applies', true
    ), null
  );
  return jsonb_build_object(
    'id', v_row.id, 'staff_id', v_row.staff_id, 'branch_id', v_row.branch_id,
    'alternative_weekday', v_row.alternative_weekday,
    'effective_from', v_row.effective_from, 'effective_until', v_row.effective_until,
    'labour_office_notified_on', v_row.labour_office_notified_on,
    'labour_office_reference', v_row.labour_office_reference,
    'religious_duties_enabled', v_row.religious_duties_enabled,
    'recorded_at', v_row.recorded_at
  );
end;
$fn$;
revoke all on function public.admin_hr_record_weekly_rest_substitution(
  uuid,uuid,smallint,date,date,date,text,uuid,boolean
) from public, anon;
grant execute on function public.admin_hr_record_weekly_rest_substitution(
  uuid,uuid,smallint,date,date,date,text,uuid,boolean
) to authenticated;

create or replace function public.admin_hr_end_weekly_rest_substitution(
  p_notice_id uuid,
  p_effective_until date
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_before hr.weekly_rest_substitution_notices%rowtype;
  v_after hr.weekly_rest_substitution_notices%rowtype;
begin
  v_actor := hr.require_staff();
  if not identity.has_permission('hr.schedule.manage') then
    raise exception 'weekly rest substitution requires schedule manage permission'
      using errcode = '42501';
  end if;
  if p_notice_id is null or p_effective_until is null then
    raise exception 'notice and end date are required' using errcode = '22023';
  end if;
  select * into v_before
    from hr.weekly_rest_substitution_notices
   where id = p_notice_id
   for update;
  if not found then
    raise exception 'weekly rest substitution notice not found' using errcode = 'P0002';
  end if;
  if not identity.can_manage_branch(v_before.branch_id) then
    raise exception 'branch is outside the caller scope' using errcode = '42501';
  end if;
  perform hr.assert_staff_access(v_before.staff_id);
  if v_before.effective_until is not null then
    raise exception 'weekly rest substitution period is already closed'
      using errcode = '55000';
  end if;
  if p_effective_until < v_before.effective_from then
    raise exception 'end date cannot precede the effective date'
      using errcode = '22023';
  end if;

  update hr.weekly_rest_substitution_notices
     set effective_until = p_effective_until
   where id = v_before.id
  returning * into v_after;
  perform identity.audit(
    'hr.weekly_rest.substitution_end', 'weekly_rest_substitution_notice',
    v_after.id,
    jsonb_build_object('effective_until', v_before.effective_until),
    jsonb_build_object(
      'staff_id', v_after.staff_id,
      'branch_id', v_after.branch_id,
      'effective_from', v_after.effective_from,
      'effective_until', v_after.effective_until
    ),
    v_after.branch_id
  );
  return jsonb_build_object(
    'id', v_after.id, 'staff_id', v_after.staff_id,
    'branch_id', v_after.branch_id,
    'alternative_weekday', v_after.alternative_weekday,
    'effective_from', v_after.effective_from,
    'effective_until', v_after.effective_until,
    'labour_office_notified_on', v_after.labour_office_notified_on,
    'labour_office_reference', v_after.labour_office_reference,
    'religious_duties_enabled', v_after.religious_duties_enabled
  );
end;
$fn$;
revoke all on function public.admin_hr_end_weekly_rest_substitution(uuid,date)
  from public, anon;
grant execute on function public.admin_hr_end_weekly_rest_substitution(uuid,date)
  to authenticated;

comment on table hr.weekly_rest_substitution_notices is
  'Audited evidence that a branch-scoped manager recorded Labour Office notification before substituting Friday for an employee, with an active employee-file notice and religious-duty arrangement. This does not waive the 24-hour weekly-rest rule or determine legal compliance.';
notify pgrst, 'reload schema';
commit;
