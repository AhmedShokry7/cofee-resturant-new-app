begin;

-- Article 99 exceptions are employee-specific. A company activity or job title
-- alone never changes the baseline; HR must record a dated, reviewed mapping.
create table if not exists hr.article99_employee_work_hour_policies (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  daily_work_limit_minutes integer not null check (daily_work_limit_minutes in (420, 480, 540)),
  job_title_at_review text not null check (length(btrim(job_title_at_review)) between 2 and 160),
  establishment_activity_at_review text not null check (length(btrim(establishment_activity_at_review)) between 2 and 200),
  source_reference text not null check (length(btrim(source_reference)) between 3 and 300),
  establishment_activity_verified boolean not null check (establishment_activity_verified),
  employee_job_verified boolean not null check (employee_job_verified),
  effective_from date not null,
  effective_to date,
  status text not null default 'active' check (status in ('active', 'ended')),
  reviewed_by uuid not null references identity.staff_members(id) on delete restrict,
  reviewed_at timestamptz not null default clock_timestamp(),
  created_at timestamptz not null default clock_timestamp(),
  constraint hr_article99_effective_range check (effective_to is null or effective_to >= effective_from),
  constraint hr_article99_end_state check ((status = 'active' and effective_to is null) or (status = 'ended' and effective_to is not null))
);
create unique index if not exists uq_hr_article99_active_employee
  on hr.article99_employee_work_hour_policies(staff_id) where status = 'active';
create index if not exists ix_hr_article99_employee_history
  on hr.article99_employee_work_hour_policies(staff_id, effective_from desc);

alter table hr.article99_employee_work_hour_policies enable row level security;
revoke all on hr.article99_employee_work_hour_policies from public, anon, authenticated;
grant all on hr.article99_employee_work_hour_policies to service_role;

create or replace function public.admin_hr_article99_employee_work_hour_policies()
returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
begin
  perform hr.require_permission('hr.settings.manage');
  perform hr.require_permission('hr.employee.read');
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', p.id,
      'staff_id', p.staff_id,
      'staff_name', sm.full_name,
      'job_title', p.job_title_at_review,
      'establishment_activity', p.establishment_activity_at_review,
      'daily_work_limit_minutes', p.daily_work_limit_minutes,
      'source_reference', p.source_reference,
      'effective_from', p.effective_from,
      'effective_to', p.effective_to,
      'status', p.status,
      'currently_applies', p.status = 'active' and exists (
        select 1 from hr.employment_records e
         where e.staff_id = p.staff_id
           and e.employment_status in ('active','probation','on_leave')
           and btrim(e.job_title) = p.job_title_at_review
      ),
      'reviewed_by', p.reviewed_by,
      'reviewed_at', p.reviewed_at
    ) order by sm.full_name, p.effective_from desc)
    from hr.article99_employee_work_hour_policies p
    join identity.staff_members sm on sm.id = p.staff_id
    where hr.can_access_staff(p.staff_id)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_article99_employee_work_hour_policies() from public, anon;
grant execute on function public.admin_hr_article99_employee_work_hour_policies() to authenticated;

create or replace function public.admin_hr_save_article99_employee_work_hour_policy(
  p_staff_id uuid,
  p_daily_work_limit_minutes integer,
  p_job_title text,
  p_establishment_activity text,
  p_source_reference text,
  p_effective_from date,
  p_establishment_activity_verified boolean,
  p_employee_job_verified boolean
)
returns uuid language plpgsql security definer set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_id uuid;
  v_old jsonb;
  v_new jsonb;
  v_job text := btrim(coalesce(p_job_title, ''));
  v_activity text := btrim(coalesce(p_establishment_activity, ''));
  v_reference text := btrim(coalesce(p_source_reference, ''));
begin
  v_actor := hr.require_permission('hr.settings.manage');
  perform hr.require_permission('hr.employee.read');
  perform hr.assert_staff_access(p_staff_id);
  if p_daily_work_limit_minutes not in (420, 480, 540)
     or length(v_job) not between 2 and 160
     or length(v_activity) not between 2 and 200
     or length(v_reference) not between 3 and 300
     or p_effective_from is null
     or p_effective_from > (clock_timestamp() at time zone hr.business_time_zone())::date
     or p_establishment_activity_verified is distinct from true
     or p_employee_job_verified is distinct from true then
    raise exception 'Article 99 needs a supported daily limit, current activity and job review, source reference, effective date, and both confirmations'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from hr.employment_records e
     where e.staff_id = p_staff_id
       and e.employment_status in ('active', 'probation', 'on_leave')
       and btrim(e.job_title) = v_job
  ) then
    raise exception 'the reviewed job title must match the employee current employment record'
      using errcode = '23514';
  end if;
  if not exists (
    select 1 from hr.settings s where s.id = 1 and s.standard_work_hour_basis = 'daily'
  ) then
    raise exception 'Article 99 daily categories require the establishment daily work-hour basis'
      using errcode = '23514';
  end if;
  if exists (
    select 1 from hr.work_schedules s
     where s.staff_id = p_staff_id and s.status = 'published'
       and s.scheduled_end > clock_timestamp()
       and (s.scheduled_start at time zone hr.business_time_zone())::date >= p_effective_from
       and (s.scheduled_end - s.scheduled_start - s.break_minutes * interval '1 minute')
           > p_daily_work_limit_minutes * interval '1 minute'
  ) then
    raise exception 'a future published schedule exceeds the employee Article 99 daily limit'
      using errcode = '23514';
  end if;
  select to_jsonb(p) into v_old
    from hr.article99_employee_work_hour_policies p
   where p.staff_id = p_staff_id and p.status = 'active'
   for update;
  if v_old is not null then
    if p_effective_from <= (v_old ->> 'effective_from')::date then
      raise exception 'a replacement Article 99 review must take effect after the existing review begins'
        using errcode = '23514';
    end if;
    update hr.article99_employee_work_hour_policies
       set status = 'ended', effective_to = p_effective_from - 1
     where staff_id = p_staff_id and status = 'active';
  end if;
  insert into hr.article99_employee_work_hour_policies(
    staff_id, daily_work_limit_minutes, job_title_at_review,
    establishment_activity_at_review, source_reference,
    establishment_activity_verified, employee_job_verified,
    effective_from, reviewed_by
  ) values (
    p_staff_id, p_daily_work_limit_minutes, v_job, v_activity, v_reference,
    true, true, p_effective_from, v_actor
  ) returning id, to_jsonb(hr.article99_employee_work_hour_policies.*)
    into v_id, v_new;
  perform identity.audit(
    'hr.article99.employee_work_hour_policy',
    'hr.article99_employee_work_hour_policies', v_id,
    coalesce(v_old, '{}'::jsonb), v_new, p_staff_id
  );
  return v_id;
end;
$fn$;
revoke all on function public.admin_hr_save_article99_employee_work_hour_policy(uuid,integer,text,text,text,date,boolean,boolean) from public, anon;
grant execute on function public.admin_hr_save_article99_employee_work_hour_policy(uuid,integer,text,text,text,date,boolean,boolean) to authenticated;

-- Refuse to apply a new category while its new cap would strand a future
-- published shift. Historical and noneligible employees remain unchanged.
do $article99_rollout_gate$
begin
  if exists (
    select 1
      from hr.article99_employee_work_hour_policies p
      join hr.work_schedules s on s.staff_id = p.staff_id
     where p.status = 'active'
       and s.status = 'published'
       and s.scheduled_end > clock_timestamp()
       and (s.scheduled_end - s.scheduled_start - s.break_minutes * interval '1 minute')
           > p.daily_work_limit_minutes * interval '1 minute'
  ) then
    raise exception 'a future published schedule exceeds an active Article 99 employee limit; review the shift before migration'
      using errcode = '23514';
  end if;
end;
$article99_rollout_gate$;

do $patch_schedule_guard$
declare
  v_definition text;
  v_patched text;
begin
  v_definition := pg_catalog.pg_get_functiondef('hr.enforce_standard_schedule_hours()'::regprocedure);
  v_patched := replace(v_definition,
    '  v_existing_minutes numeric;',
    '  v_existing_minutes numeric;' || E'\n' || '  v_daily_limit integer := 480;'
  );
  if v_patched = v_definition and position('v_daily_limit integer' in v_definition) = 0 then
    raise exception 'expected daily standard schedule declaration was not found';
  end if;
  v_definition := v_patched;
  v_patched := replace(v_definition,
    '  if v_basis = ''daily'' then',
    E'  if v_basis = ''daily'' then\n' ||
    '    select coalesce((' || E'\n' ||
    '      select p.daily_work_limit_minutes from hr.article99_employee_work_hour_policies p' || E'\n' ||
    '       where p.staff_id = new.staff_id and p.status = ''active''' || E'\n' ||
    '         and p.establishment_activity_verified and p.employee_job_verified' || E'\n' ||
    '         and p.effective_from <= v_local_start::date' || E'\n' ||
    '         and (p.effective_to is null or p.effective_to >= v_local_start::date)' || E'\n' ||
    '         and exists (select 1 from hr.employment_records e' || E'\n' ||
    '           where e.staff_id = p.staff_id and e.employment_status in (''active'',''probation'',''on_leave'')' || E'\n' ||
    '             and btrim(e.job_title) = p.job_title_at_review)' || E'\n' ||
    '    ), 480) into v_daily_limit;'
  );
  if v_patched = v_definition then
    if position('select p.daily_work_limit_minutes from hr.article99_employee_work_hour_policies' in v_definition) = 0 then
      raise exception 'expected daily standard schedule branch was not found';
    end if;
  end if;
  v_definition := v_patched;
  v_patched := replace(v_definition,
    'v_existing_minutes + v_work_minutes > 480',
    'v_existing_minutes + v_work_minutes > v_daily_limit'
  );
  if v_patched = v_definition and position('v_existing_minutes + v_work_minutes > v_daily_limit' in v_definition) = 0 then
    raise exception 'expected eight-hour daily schedule limit was not found';
  end if;
  v_patched := replace(v_patched,
    'actual scheduled work cannot exceed eight hours in a local day under the selected policy',
    'actual scheduled work cannot exceed the employee daily limit in a local day under the selected policy'
  );
  if v_patched <> pg_catalog.pg_get_functiondef('hr.enforce_standard_schedule_hours()'::regprocedure) then
    execute v_patched;
  end if;
end;
$patch_schedule_guard$;

comment on table hr.article99_employee_work_hour_policies is
  'Audited, employee-specific Article 99 daily work-hour mapping. It records HR review inputs and source references; it is not an independent legal determination.';
comment on function hr.enforce_standard_schedule_hours() is
  'Requires an explicit establishment Article 98 basis and enforces the per-employee reviewed Article 99 daily limit only where dated, verified activity/job evidence exists; weekly basis remains 48 hours.';

notify pgrst, 'reload schema';
commit;
