-- Every newly recorded overtime payroll adjustment must be linked to the
-- employee-directed Article 29 assignment that states its day and hours.
begin;

alter table hr.adjustments
  add column if not exists overtime_assignment_id uuid
  references hr.overtime_assignment_orders(id) on delete restrict;
create unique index if not exists ux_hr_adjustment_overtime_assignment
  on hr.adjustments(overtime_assignment_id)
  where overtime_assignment_id is not null;

create or replace function hr.enforce_overtime_assignment_link()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_assignment hr.overtime_assignment_orders%rowtype;
begin
  if new.kind <> 'overtime' then
    if new.overtime_assignment_id is not null then
      raise exception 'only overtime adjustments may link an overtime assignment'
        using errcode = '23514';
    end if;
    return new;
  end if;
  if new.overtime_assignment_id is null then
    raise exception 'an employee-directed overtime assignment is required'
      using errcode = '23514';
  end if;
  select * into v_assignment from hr.overtime_assignment_orders a
   where a.id = new.overtime_assignment_id for share;
  if not found or v_assignment.staff_id <> new.staff_id
     or v_assignment.work_date <> new.effective_date
     or new.quantity is null or new.quantity <= 0
     or new.quantity > v_assignment.planned_hours then
    raise exception 'overtime adjustment must match its worker/date and stay within assigned hours'
      using errcode = '23514';
  end if;
  return new;
end;
$fn$;
revoke all on function hr.enforce_overtime_assignment_link()
  from public, anon, authenticated;
drop trigger if exists tr_hr_overtime_assignment_link on hr.adjustments;
create trigger tr_hr_overtime_assignment_link
before insert or update of overtime_assignment_id, staff_id, kind, effective_date, quantity
on hr.adjustments for each row execute function hr.enforce_overtime_assignment_link();

create or replace function public.admin_hr_overtime_assignments(
  p_staff_id uuid,
  p_effective_on date default current_date
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  perform hr.require_permission('hr.finance.adjust');
  if p_staff_id is null or p_effective_on is null then
    raise exception 'worker and effective date are required' using errcode = '22023';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', a.id, 'staff_id', a.staff_id, 'branch_id', a.branch_id,
      'work_date', a.work_date, 'planned_hours', a.planned_hours,
      'reason', a.reason, 'issued_at', a.issued_at,
      'received_at', r.received_at
    ) order by a.work_date desc, a.issued_at desc, a.id)
    from hr.overtime_assignment_orders a
    left join hr.overtime_assignment_receipts r
      on r.assignment_id = a.id and r.staff_id = a.staff_id
    where a.staff_id = p_staff_id and a.work_date = p_effective_on
      and identity.can_manage_branch(a.branch_id)
      and not exists (
        select 1 from hr.adjustments x
         where x.overtime_assignment_id = a.id
      )
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_hr_overtime_assignments(uuid, date)
  from public, anon;
grant execute on function public.admin_hr_overtime_assignments(uuid, date)
  to authenticated;

create or replace function public.admin_hr_create_overtime_adjustment_from_assignment(
  p_assignment_id uuid,
  p_amount numeric,
  p_hours numeric,
  p_reason text,
  p_consent_document_id uuid default null,
  p_overtime_worker_consent_event_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_assignment hr.overtime_assignment_orders%rowtype;
  v_amount numeric(12,2) := round(coalesce(p_amount, 0), 2);
  v_id uuid;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  if p_assignment_id is null or p_hours is null or p_hours <= 0
     or v_amount <= 0 or nullif(btrim(coalesce(p_reason, '')), '') is null then
    raise exception 'assignment, positive amount, hours and reason are required'
      using errcode = '22023';
  end if;
  select * into v_assignment from hr.overtime_assignment_orders a
   where a.id = p_assignment_id for update;
  if not found then
    raise exception 'overtime assignment was not found' using errcode = 'P0002';
  end if;
  perform hr.assert_staff_access(v_assignment.staff_id);
  if not identity.can_manage_branch(v_assignment.branch_id) then
    raise exception 'assignment branch out of scope' using errcode = '42501';
  end if;
  if v_assignment.work_date > (now() at time zone hr.business_time_zone())::date then
    raise exception 'future overtime cannot be entered into payroll before it is worked'
      using errcode = '23514';
  end if;
  if p_hours > v_assignment.planned_hours then
    raise exception 'recorded overtime cannot exceed the assigned hours'
      using errcode = '23514';
  end if;
  if p_consent_document_id is not null and not exists (
    select 1 from hr.employee_documents d
     where d.id = p_consent_document_id and d.staff_id = v_assignment.staff_id
       and d.document_key = 'overtime_consent' and d.status = 'active'
       and (d.expires_on is null or d.expires_on >= v_assignment.work_date)
  ) then
    raise exception 'overtime consent document must be active, worker-specific and valid on the overtime date'
      using errcode = '23514';
  end if;
  if p_overtime_worker_consent_event_id is not null and not exists (
    select 1 from hr.overtime_worker_consent_events c
     where c.id = p_overtime_worker_consent_event_id
       and c.staff_id = v_assignment.staff_id
       and c.calendar_year = extract(year from v_assignment.work_date)::integer
       and c.action = 'accepted'
       and c.id = (select latest.id
         from hr.overtime_worker_consent_events latest
         where latest.staff_id = v_assignment.staff_id
           and latest.calendar_year = c.calendar_year
         order by latest.event_at desc, latest.id desc limit 1)
  ) then
    raise exception 'latest worker overtime consent is not active for this worker and year'
      using errcode = '23514';
  end if;
  insert into hr.adjustments (
    staff_id, kind, amount, quantity, effective_date, reason, status,
    source_type, requested_by, written_consent_document_id,
    overtime_worker_consent_event_id, overtime_assignment_id
  ) values (
    v_assignment.staff_id, 'overtime', v_amount, p_hours,
    v_assignment.work_date, left(btrim(p_reason), 500), 'pending', 'manual',
    v_me, p_consent_document_id, p_overtime_worker_consent_event_id,
    v_assignment.id
  ) returning id into v_id;
  perform identity.audit('hr.adjustment.create', 'adjustment', v_id, null,
    jsonb_build_object(
      'staff_id', v_assignment.staff_id, 'kind', 'overtime',
      'amount', v_amount, 'quantity', p_hours,
      'effective_date', v_assignment.work_date,
      'overtime_assignment_id', v_assignment.id,
      'consent_document_id', p_consent_document_id,
      'overtime_worker_consent_event_id', p_overtime_worker_consent_event_id
    ), null);
  return jsonb_build_object(
    'id', v_id, 'staff_id', v_assignment.staff_id, 'kind', 'overtime',
    'amount', v_amount, 'quantity', p_hours, 'status', 'pending',
    'effective_date', v_assignment.work_date,
    'overtime_assignment_id', v_assignment.id,
    'written_consent_document_id', p_consent_document_id,
    'overtime_worker_consent_event_id', p_overtime_worker_consent_event_id
  );
end;
$fn$;
revoke all on function public.admin_hr_create_overtime_adjustment_from_assignment(
  uuid, numeric, numeric, text, uuid, uuid) from public, anon;
grant execute on function public.admin_hr_create_overtime_adjustment_from_assignment(
  uuid, numeric, numeric, text, uuid, uuid) to authenticated;

-- The older free-form RPC remains for compatibility but cannot create another
-- unassigned overtime row because the table trigger now rejects it.
do $migration$
declare v_definition text;
begin
  v_definition := pg_get_functiondef(
    'public.admin_hr_adjustments(text,uuid,text,integer)'::regprocedure);
  if position('''overtime_assignment_id'', a.overtime_assignment_id' in v_definition) > 0 then
    raise exception 'overtime assignment projection already exists';
  end if;
  if position('''review_note'', a.review_note,' in v_definition) = 0 then
    raise exception 'overtime assignment projection anchor changed';
  end if;
  execute replace(
    v_definition,
    E'''review_note'', a.review_note,',
    E'''overtime_assignment_id'', a.overtime_assignment_id,\n          ''overtime_assignment_work_date'', (select oa.work_date from hr.overtime_assignment_orders oa where oa.id = a.overtime_assignment_id and oa.staff_id = a.staff_id),\n          ''review_note'', a.review_note,'
  );
end;
$migration$;

commit;
