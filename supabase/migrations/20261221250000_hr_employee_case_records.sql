-- Secure performance/employee-relations records inside the existing employee
-- file. Records are immutable after creation except for independent closure.
begin;

create table if not exists hr.employee_case_records (
  id uuid primary key default extensions.gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  record_type text not null check (record_type in ('performance', 'disciplinary')),
  recorded_on date not null,
  title text not null check (btrim(title) <> '' and char_length(title) <= 160),
  details text not null check (btrim(details) <> '' and char_length(details) <= 4000),
  source_reference text not null default '' check (char_length(source_reference) <= 500),
  status text not null default 'open'
    check (status in ('open', 'resolved', 'dismissed')),
  resolution_note text not null default '' check (char_length(resolution_note) <= 2000),
  created_by uuid not null references identity.staff_members(id) on delete restrict,
  created_at timestamptz not null default now(),
  closed_by uuid references identity.staff_members(id) on delete restrict,
  closed_at timestamptz,
  constraint ck_hr_employee_case_closure check (
    (status = 'open' and closed_by is null and closed_at is null
      and resolution_note = '')
    or (status in ('resolved', 'dismissed') and closed_by is not null
      and closed_at is not null and closed_by <> created_by
      and btrim(resolution_note) <> '')
  )
);

create index if not exists ix_hr_employee_case_staff_date
  on hr.employee_case_records (staff_id, recorded_on desc, created_at desc);
alter table hr.employee_case_records enable row level security;
revoke all on table hr.employee_case_records from public, anon, authenticated;

create or replace function hr.guard_employee_case_update()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.id is distinct from old.id
     or new.staff_id is distinct from old.staff_id
     or new.record_type is distinct from old.record_type
     or new.recorded_on is distinct from old.recorded_on
     or new.title is distinct from old.title
     or new.details is distinct from old.details
     or new.source_reference is distinct from old.source_reference
     or new.created_by is distinct from old.created_by
     or new.created_at is distinct from old.created_at
     or old.status <> 'open'
     or new.status not in ('resolved', 'dismissed') then
    raise exception 'employee case record is immutable except for first closure'
      using errcode = '23514';
  end if;
  if new.closed_by = old.created_by then
    raise exception 'the record preparer cannot close the record'
      using errcode = '42501';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.guard_employee_case_update() from public, anon, authenticated;
drop trigger if exists tr_hr_employee_case_update on hr.employee_case_records;
create trigger tr_hr_employee_case_update
  before update on hr.employee_case_records
  for each row execute function hr.guard_employee_case_update();

create or replace function hr.reject_employee_case_delete()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  raise exception 'employee case records cannot be deleted' using errcode = '23514';
end;
$fn$;
revoke all on function hr.reject_employee_case_delete() from public, anon, authenticated;
drop trigger if exists tr_hr_employee_case_no_delete on hr.employee_case_records;
create trigger tr_hr_employee_case_no_delete
  before delete on hr.employee_case_records
  for each row execute function hr.reject_employee_case_delete();

create or replace function public.admin_hr_employee_case_records(p_staff_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
begin
  v_me := hr.require_permission('hr.employee.read');
  perform hr.assert_staff_access(p_staff_id);
  return jsonb_build_object(
    'requested_by', v_me,
    'records', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', r.id, 'staff_id', r.staff_id, 'record_type', r.record_type,
        'recorded_on', r.recorded_on, 'title', r.title, 'details', r.details,
        'source_reference', r.source_reference, 'status', r.status,
        'resolution_note', r.resolution_note,
        'created_by', r.created_by, 'created_by_name', maker.full_name,
        'created_at', r.created_at, 'closed_by', r.closed_by,
        'closed_by_name', checker.full_name, 'closed_at', r.closed_at
      ) order by r.recorded_on desc, r.created_at desc)
        from hr.employee_case_records r
        join identity.staff_members maker on maker.id = r.created_by
        left join identity.staff_members checker on checker.id = r.closed_by
       where r.staff_id = p_staff_id
    ), '[]'::jsonb)
  );
end;
$fn$;

create or replace function public.admin_hr_create_employee_case(
  p_staff_id uuid,
  p_record_type text,
  p_recorded_on date,
  p_title text,
  p_details text,
  p_source_reference text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_record hr.employee_case_records%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  perform hr.assert_staff_access(p_staff_id);
  if p_record_type is null or p_record_type not in ('performance', 'disciplinary') then
    raise exception 'unsupported employee record type' using errcode = '22023';
  end if;
  if p_recorded_on is null then
    raise exception 'employee record date is required' using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_title, '')), '') is null
     or char_length(p_title) > 160
     or nullif(btrim(coalesce(p_details, '')), '') is null
     or char_length(p_details) > 4000
     or char_length(coalesce(p_source_reference, '')) > 500 then
    raise exception 'employee record title, details or source is invalid'
      using errcode = '22023';
  end if;
  insert into hr.employee_case_records (
    staff_id, record_type, recorded_on, title, details, source_reference, created_by
  ) values (
    p_staff_id, p_record_type, p_recorded_on, btrim(p_title), btrim(p_details),
    btrim(coalesce(p_source_reference, '')), v_me
  ) returning * into v_record;
  perform identity.audit('hr.employee.case.create', 'employee_case_record',
    v_record.id, null, jsonb_build_object(
      'staff_id', v_record.staff_id, 'record_type', v_record.record_type,
      'recorded_on', v_record.recorded_on,
      'source_reference', v_record.source_reference), null);
  return jsonb_build_object('id', v_record.id, 'status', v_record.status);
end;
$fn$;

create or replace function public.admin_hr_resolve_employee_case(
  p_record_id uuid,
  p_outcome text,
  p_resolution_note text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_record hr.employee_case_records%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_record from hr.employee_case_records r
   where r.id = p_record_id for update;
  if not found then raise exception 'employee record not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_record.staff_id);
  if v_record.status <> 'open' then
    raise exception 'employee record is already closed' using errcode = '23514';
  end if;
  if v_record.created_by = v_me then
    raise exception 'the record preparer cannot close the record' using errcode = '42501';
  end if;
  if p_outcome is null or p_outcome not in ('resolved', 'dismissed')
     or nullif(btrim(coalesce(p_resolution_note, '')), '') is null
     or char_length(p_resolution_note) > 2000 then
    raise exception 'a valid outcome and resolution note are required'
      using errcode = '22023';
  end if;
  update hr.employee_case_records r
     set status = p_outcome, resolution_note = btrim(p_resolution_note),
         closed_by = v_me, closed_at = now()
   where r.id = p_record_id returning * into v_record;
  perform identity.audit('hr.employee.case.close', 'employee_case_record',
    v_record.id, jsonb_build_object('status', 'open'),
    jsonb_build_object('status', v_record.status,
      'resolution_note', v_record.resolution_note), null);
  return jsonb_build_object('id', v_record.id, 'status', v_record.status);
end;
$fn$;

revoke all on function public.admin_hr_employee_case_records(uuid) from public, anon;
grant execute on function public.admin_hr_employee_case_records(uuid) to authenticated;
revoke all on function public.admin_hr_create_employee_case(uuid, text, date, text, text, text)
  from public, anon;
grant execute on function public.admin_hr_create_employee_case(uuid, text, date, text, text, text)
  to authenticated;
revoke all on function public.admin_hr_resolve_employee_case(uuid, text, text)
  from public, anon;
grant execute on function public.admin_hr_resolve_employee_case(uuid, text, text)
  to authenticated;

comment on table hr.employee_case_records is
  'Private performance and employee-relations records; immutable facts, independently reviewed closure.';
notify pgrst, 'reload schema';
commit;
