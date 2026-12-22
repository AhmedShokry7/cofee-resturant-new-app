-- Preserve effective-dated employment term changes without changing the
-- current employee-file payload or the legacy RPC contract.
-- Future-dated changes are rejected until a scheduler/activation workflow is
-- available; historical corrections remain visible as append-only events.

create table if not exists hr.employment_change_history (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  effective_on date not null,
  recorded_at timestamptz not null default clock_timestamp(),
  actor_id uuid not null references identity.staff_members(id) on delete restrict,
  event_type text not null check (event_type = 'employment_terms_saved'),
  before_values jsonb,
  after_values jsonb not null,
  constraint hr_employment_history_before_object check (
    before_values is null or jsonb_typeof(before_values) = 'object'
  ),
  constraint hr_employment_history_after_object check (
    jsonb_typeof(after_values) = 'object'
  )
);

create index if not exists ix_hr_employment_history_staff_effective
  on hr.employment_change_history (staff_id, effective_on desc, recorded_at desc);

alter table hr.employment_change_history enable row level security;
revoke all on table hr.employment_change_history from public, anon, authenticated;

create or replace function hr.prevent_employment_history_mutation()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  raise exception 'employment history is append only' using errcode = '55000';
end;
$fn$;

drop trigger if exists tr_hr_employment_history_immutable
  on hr.employment_change_history;
create trigger tr_hr_employment_history_immutable
  before update or delete on hr.employment_change_history
  for each row execute function hr.prevent_employment_history_mutation();

-- Preserve the already deployed client signature as a wrapper below. The old
-- implementation is renamed only inside this forward migration and loses all
-- direct client execute privileges.
alter function public.admin_hr_save_employment(
  uuid, text, text, text, text, text, date, date, text, text, text, text
) rename to admin_hr_save_employment_legacy;
revoke all on function public.admin_hr_save_employment_legacy(
  uuid, text, text, text, text, text, date, date, text, text, text, text
) from public, anon, authenticated;

create or replace function public.admin_hr_save_employment_effective(
  p_staff_id                uuid,
  p_employee_number         text default null,
  p_department              text default null,
  p_job_title               text default null,
  p_employment_type         text default null,
  p_employment_status       text default null,
  p_hired_on                date default null,
  p_terminated_on           date default null,
  p_phone                   text default null,
  p_emergency_contact_name  text default null,
  p_emergency_contact_phone text default null,
  p_notes                   text default null,
  p_effective_on            date default current_date
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_actor uuid;
  v_before jsonb;
  v_after jsonb;
  v_saved jsonb;
begin
  v_actor := hr.require_permission('hr.employee.write');
  perform hr.assert_staff_access(p_staff_id);

  if p_effective_on is null then
    raise exception 'employment effective date is required' using errcode = '22023';
  end if;
  if p_effective_on > current_date then
    raise exception 'future employment changes need an activation workflow'
      using errcode = '22023';
  end if;

  -- Serialize the before/save/after snapshot as one operation, including the
  -- first save where the staff employment row already exists with defaults.
  perform pg_advisory_xact_lock(hashtextextended('hr.employment:' || p_staff_id::text, 0));
  perform 1 from hr.employment_records e where e.staff_id = p_staff_id for update;
  select jsonb_build_object(
    'employee_number', e.employee_number,
    'department', e.department,
    'job_title', e.job_title,
    'employment_type', e.employment_type,
    'employment_status', e.employment_status,
    'hired_on', e.hired_on,
    'terminated_on', e.terminated_on
  )
    into v_before
    from hr.employment_records e
   where e.staff_id = p_staff_id;

  v_saved := public.admin_hr_save_employment_legacy(
    p_staff_id, p_employee_number, p_department, p_job_title,
    p_employment_type, p_employment_status, p_hired_on, p_terminated_on,
    p_phone, p_emergency_contact_name, p_emergency_contact_phone, p_notes
  );
  v_after := jsonb_build_object(
    'employee_number', v_saved -> 'employee_number',
    'department', v_saved -> 'department',
    'job_title', v_saved -> 'job_title',
    'employment_type', v_saved -> 'employment_type',
    'employment_status', v_saved -> 'employment_status',
    'hired_on', v_saved -> 'hired_on',
    'terminated_on', v_saved -> 'terminated_on'
  );

  if v_before is distinct from v_after then
    insert into hr.employment_change_history (
      staff_id, effective_on, actor_id, event_type, before_values, after_values
    ) values (
      p_staff_id, p_effective_on, v_actor, 'employment_terms_saved',
      v_before, v_after
    );
  end if;

  return v_saved || jsonb_build_object('effective_on', p_effective_on);
end;
$fn$;

comment on function public.admin_hr_save_employment_effective(
  uuid, text, text, text, text, text, date, date, text, text, text, text, date
) is
  'Saves employment terms and records an append-only, actor-stamped effective-date event. Future dates are refused until activation is supported.';

create or replace function public.admin_hr_save_employment(
  p_staff_id                uuid,
  p_employee_number         text default null,
  p_department              text default null,
  p_job_title               text default null,
  p_employment_type         text default null,
  p_employment_status       text default null,
  p_hired_on                date default null,
  p_terminated_on           date default null,
  p_phone                   text default null,
  p_emergency_contact_name  text default null,
  p_emergency_contact_phone text default null,
  p_notes                   text default null
)
returns jsonb
language sql
security definer
set search_path = ''
as $fn$
  select public.admin_hr_save_employment_effective(
    p_staff_id, p_employee_number, p_department, p_job_title,
    p_employment_type, p_employment_status, p_hired_on, p_terminated_on,
    p_phone, p_emergency_contact_name, p_emergency_contact_phone, p_notes,
    current_date
  );
$fn$;

comment on function public.admin_hr_save_employment(
  uuid, text, text, text, text, text, date, date, text, text, text, text
) is
  'Compatibility wrapper for employment saves; records current_date as the effective date.';

revoke all on function public.admin_hr_save_employment_effective(
  uuid, text, text, text, text, text, date, date, text, text, text, text, date
) from public, anon;
grant execute on function public.admin_hr_save_employment_effective(
  uuid, text, text, text, text, text, date, date, text, text, text, text, date
) to authenticated;
revoke all on function public.admin_hr_save_employment(
  uuid, text, text, text, text, text, date, date, text, text, text, text
) from public, anon;
grant execute on function public.admin_hr_save_employment(
  uuid, text, text, text, text, text, date, date, text, text, text, text
) to authenticated;

create or replace function public.admin_hr_employment_history(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_rows jsonb;
begin
  v_me := hr.require_staff();
  if v_me <> p_staff_id then
    perform hr.require_permission('hr.employee.read');
    perform hr.assert_staff_access(p_staff_id);
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', h.id,
    'effective_on', h.effective_on,
    'recorded_at', h.recorded_at,
    'event_type', h.event_type,
    'before_values', h.before_values,
    'after_values', h.after_values,
    'actor_id', h.actor_id,
    'actor_name', actor.full_name
  ) order by h.effective_on desc, h.recorded_at desc, h.id desc), '[]'::jsonb)
    into v_rows
    from hr.employment_change_history h
    join identity.staff_members actor on actor.id = h.actor_id
   where h.staff_id = p_staff_id;

  return jsonb_build_object('history', v_rows);
end;
$fn$;

comment on function public.admin_hr_employment_history(uuid) is
  'Reads immutable employment term snapshots. Employees may read their own; HR readers require employee.read and branch scope.';
revoke all on function public.admin_hr_employment_history(uuid) from public, anon;
grant execute on function public.admin_hr_employment_history(uuid) to authenticated;

