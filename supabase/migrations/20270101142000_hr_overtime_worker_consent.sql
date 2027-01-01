-- Worker-written consent is required to reserve overtime above Article 22's
-- annual default. The employee-specific active file is retained as evidence.
create or replace function hr.guard_annual_overtime_hours()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_year_start date;
  v_year_end date;
  v_reserved numeric(12,2);
begin
  if new.kind <> 'overtime' or new.status not in ('pending','approved') then
    return new;
  end if;
  if new.quantity is null or new.quantity <= 0 then
    raise exception 'overtime adjustment must include positive hours'
      using errcode = '23514';
  end if;
  perform 1 from identity.staff_members s
   where s.id = new.staff_id
   for update;
  if not found then
    raise exception 'overtime worker was not found' using errcode = '23503';
  end if;

  v_year_start := make_date(extract(year from new.effective_date)::integer, 1, 1);
  v_year_end := (v_year_start + interval '1 year')::date;
  select coalesce(sum(a.quantity), 0)
    into v_reserved
    from hr.adjustments a
   where a.staff_id = new.staff_id
     and a.kind = 'overtime'
     and a.status in ('pending','approved')
     and a.effective_date >= v_year_start
     and a.effective_date < v_year_end
     and a.id is distinct from new.id;

  if v_reserved + new.quantity > 720 and not exists (
    select 1 from hr.employee_documents d
     where d.id = new.written_consent_document_id
       and d.staff_id = new.staff_id
       and d.document_key = 'overtime_consent'
       and d.status = 'active'
       and (d.expires_on is null or d.expires_on >= new.effective_date)
  ) then
    raise exception 'annual overtime above 720 hours requires active employee written consent'
      using errcode = '23514';
  end if;
  if new.written_consent_document_id is not null and not exists (
    select 1 from hr.employee_documents d
     where d.id = new.written_consent_document_id
       and d.staff_id = new.staff_id
       and d.document_key = 'overtime_consent'
       and d.status = 'active'
       and (d.expires_on is null or d.expires_on >= new.effective_date)
  ) then
    raise exception 'overtime consent must be active, worker-specific and valid on the overtime date'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;

drop trigger if exists tr_hr_annual_overtime_hours on hr.adjustments;
create trigger tr_hr_annual_overtime_hours
before insert or update of staff_id, kind, quantity, effective_date, status,
  written_consent_document_id
on hr.adjustments
for each row execute function hr.guard_annual_overtime_hours();

create or replace function public.admin_hr_overtime_annual_usage(
  p_staff_id uuid, p_year integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_used numeric(12,2);
begin
  perform hr.require_permission('hr.finance.adjust');
  if p_staff_id is null or p_year is null or p_year not between 2000 and 2200 then
    raise exception 'worker and valid year are required' using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  select coalesce(sum(a.quantity), 0) into v_used
    from hr.adjustments a
   where a.staff_id = p_staff_id and a.kind = 'overtime'
     and a.status in ('pending','approved')
     and a.effective_date >= make_date(p_year, 1, 1)
     and a.effective_date < make_date(p_year + 1, 1, 1);
  return jsonb_build_object(
    'staff_id', p_staff_id, 'year', p_year,
    'used_hours', v_used, 'annual_limit_hours', 720,
    'remaining_hours', greatest(0, 720 - v_used)
  );
end;
$fn$;
revoke all on function public.admin_hr_overtime_annual_usage(uuid,integer)
  from public, anon;
grant execute on function public.admin_hr_overtime_annual_usage(uuid,integer)
  to authenticated;

create or replace function public.admin_hr_overtime_consent_documents(
  p_staff_id uuid, p_effective_date date default current_date
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare v_result jsonb;
begin
  perform hr.require_permission('hr.finance.adjust');
  if p_staff_id is null or p_effective_date is null then
    raise exception 'worker and overtime date are required' using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', d.id, 'title', d.title, 'file_name', d.file_name,
    'expires_on', d.expires_on, 'uploaded_at', d.uploaded_at
  ) order by d.uploaded_at desc, d.id), '[]'::jsonb)
    into v_result
    from hr.employee_documents d
   where d.staff_id = p_staff_id and d.document_key = 'overtime_consent'
     and d.status = 'active'
     and (d.expires_on is null or d.expires_on >= p_effective_date);
  return v_result;
end;
$fn$;
revoke all on function public.admin_hr_overtime_consent_documents(uuid,date)
  from public, anon;
grant execute on function public.admin_hr_overtime_consent_documents(uuid,date)
  to authenticated;

create or replace function public.admin_hr_create_overtime_adjustment(
  p_staff_id uuid,
  p_amount numeric,
  p_reason text,
  p_effective_date date,
  p_hours numeric,
  p_consent_document_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_amount numeric(12,2) := round(coalesce(p_amount, 0), 2);
  v_id uuid;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  if p_staff_id is null or p_effective_date is null
     or p_hours is null or p_hours <= 0 or v_amount <= 0
     or nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'worker, date, positive hours, positive amount and reason are required'
      using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  if p_consent_document_id is not null and not exists (
    select 1 from hr.employee_documents d
     where d.id = p_consent_document_id and d.staff_id = p_staff_id
       and d.document_key = 'overtime_consent' and d.status = 'active'
       and (d.expires_on is null or d.expires_on >= p_effective_date)
  ) then
    raise exception 'overtime consent must be active, worker-specific and valid on the overtime date'
      using errcode = '23514';
  end if;
  insert into hr.adjustments (
    staff_id, kind, amount, quantity, effective_date, reason,
    status, source_type, requested_by, written_consent_document_id
  ) values (
    p_staff_id, 'overtime', v_amount, p_hours, p_effective_date,
    left(btrim(p_reason), 500), 'pending', 'manual', v_me,
    p_consent_document_id
  ) returning id into v_id;
  perform identity.audit(
    'hr.adjustment.create', 'adjustment', v_id, null,
    jsonb_build_object(
      'staff_id', p_staff_id, 'kind', 'overtime', 'amount', v_amount,
      'quantity', p_hours, 'effective_date', p_effective_date,
      'consent_document_id', p_consent_document_id
    ), null
  );
  return jsonb_build_object(
    'id', v_id, 'staff_id', p_staff_id, 'kind', 'overtime',
    'amount', v_amount, 'quantity', p_hours, 'status', 'pending',
    'effective_date', p_effective_date,
    'written_consent_document_id', p_consent_document_id
  );
end;
$fn$;
revoke all on function public.admin_hr_create_overtime_adjustment(
  uuid,numeric,text,date,numeric,uuid) from public, anon;
grant execute on function public.admin_hr_create_overtime_adjustment(
  uuid,numeric,text,date,numeric,uuid) to authenticated;

comment on function public.admin_hr_create_overtime_adjustment(
  uuid,numeric,text,date,numeric,uuid
) is 'Creates a pending overtime adjustment with numeric hours. Annual hours above 720 require active worker-specific written consent; pay calculation and eligibility are not inferred from attendance.';

-- Keep the existing adjustment query contract while showing the linked file's
-- title for both deduction consent and overtime consent evidence.
do $migration$
declare
  v_definition text;
  v_old text := E'and d.document_key = ''deduction_consent''';
  v_new text := E'and d.document_key = case when a.kind = ''deduction'' then ''deduction_consent'' when a.kind = ''overtime'' then ''overtime_consent'' else null end';
begin
  v_definition := pg_get_functiondef(
    'public.admin_hr_adjustments(text,uuid,text,integer)'::regprocedure);
  if length(v_definition) - length(replace(v_definition, v_old, '')) <> length(v_old) then
    raise exception 'overtime consent: adjustment evidence projection changed';
  end if;
  execute replace(v_definition, v_old, v_new);
end;
$migration$;
