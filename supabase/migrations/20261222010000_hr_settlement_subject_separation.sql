-- Prevent an employee who is the subject of an offboarding case from
-- preparing, reviewing, paying, or probing the case's finalization gates.
-- Existing workflows remain delegated to their preserved implementations.
begin;

alter function public.admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text)
  rename to admin_hr_prepare_employee_settlement_legacy_subject_guard;
revoke all on function public.admin_hr_prepare_employee_settlement_legacy_subject_guard(uuid,uuid,jsonb,text)
  from public, anon, authenticated;
create or replace function public.admin_hr_prepare_employee_settlement(
  p_case_id uuid, p_policy_id uuid, p_items jsonb, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_staff_id uuid;
begin
  v_me := hr.require_permission('hr.employee.write');
  select c.staff_id into v_staff_id from hr.offboarding_cases c where c.id = p_case_id;
  if not found then raise exception 'offboarding case not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_staff_id);
  if v_me = v_staff_id then
    raise exception 'the employee cannot prepare their own settlement' using errcode = '42501';
  end if;
  return public.admin_hr_prepare_employee_settlement_legacy_subject_guard(
    p_case_id, p_policy_id, p_items, p_note);
end;
$fn$;
revoke all on function public.admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text) from public, anon;
grant execute on function public.admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text) to authenticated;

alter function public.admin_hr_review_employee_settlement(uuid,boolean,text)
  rename to admin_hr_review_employee_settlement_legacy_subject_guard;
revoke all on function public.admin_hr_review_employee_settlement_legacy_subject_guard(uuid,boolean,text)
  from public, anon, authenticated;
create or replace function public.admin_hr_review_employee_settlement(
  p_settlement_id uuid, p_approve boolean, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_staff_id uuid;
begin
  v_me := hr.require_permission('hr.employee.write');
  select c.staff_id into v_staff_id
    from hr.employee_settlements s join hr.offboarding_cases c on c.id = s.case_id
   where s.id = p_settlement_id;
  if not found then raise exception 'settlement statement not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_staff_id);
  if v_me = v_staff_id then
    raise exception 'the employee cannot review their own settlement' using errcode = '42501';
  end if;
  return public.admin_hr_review_employee_settlement_legacy_subject_guard(
    p_settlement_id, p_approve, p_note);
end;
$fn$;
revoke all on function public.admin_hr_review_employee_settlement(uuid,boolean,text) from public, anon;
grant execute on function public.admin_hr_review_employee_settlement(uuid,boolean,text) to authenticated;

alter function public.admin_hr_pay_employee_settlement(uuid,date,text)
  rename to admin_hr_pay_employee_settlement_legacy_subject_guard;
revoke all on function public.admin_hr_pay_employee_settlement_legacy_subject_guard(uuid,date,text)
  from public, anon, authenticated;
create or replace function public.admin_hr_pay_employee_settlement(
  p_settlement_id uuid, p_paid_on date, p_payment_reference text
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_staff_id uuid;
begin
  v_me := hr.require_permission('hr.finance.adjust');
  select c.staff_id into v_staff_id
    from hr.employee_settlements s join hr.offboarding_cases c on c.id = s.case_id
   where s.id = p_settlement_id;
  if not found then raise exception 'settlement statement not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_staff_id);
  if v_me = v_staff_id then
    raise exception 'the employee cannot record their own settlement payment' using errcode = '42501';
  end if;
  return public.admin_hr_pay_employee_settlement_legacy_subject_guard(
    p_settlement_id, p_paid_on, p_payment_reference);
end;
$fn$;
revoke all on function public.admin_hr_pay_employee_settlement(uuid,date,text) from public, anon;
grant execute on function public.admin_hr_pay_employee_settlement(uuid,date,text) to authenticated;

create or replace function public.admin_hr_finalize_offboarding(
  p_case_id uuid, p_terminated_on date default null, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_me uuid; v_case hr.offboarding_cases%rowtype; v_statement hr.employee_settlements%rowtype;
begin
  v_me := hr.require_permission('hr.employee.write');
  select * into v_case from hr.offboarding_cases c where c.id = p_case_id for update;
  if not found then raise exception 'offboarding case not found' using errcode = 'P0002'; end if;
  perform hr.assert_staff_access(v_case.staff_id);
  if v_case.staff_id = v_me and not hr.is_owner() then
    raise exception 'you cannot finalize your own offboarding' using errcode = '42501';
  end if;
  if v_case.status <> 'open' then
    raise exception 'only an open offboarding case can be finalized' using errcode = '23514';
  end if;
  select * into v_statement from hr.employee_settlements s where s.case_id = p_case_id
    and s.status in ('approved','paid') order by s.version desc limit 1;
  if not found then
    raise exception 'an independently approved settlement statement is required' using errcode = '23514';
  end if;
  if exists(select 1 from hr.offboarding_steps s where s.case_id = p_case_id
    and s.code in ('manager_review','hr_review','finance_review','obligations') and s.status = 'pending') then
    raise exception 'the offboarding checklist still has pending steps' using errcode = '23514';
  end if;
  perform public.admin_hr_set_offboarding_step(p_case_id, 'final_settlement', 'done',
    'Settlement statement v' || v_statement.version || ' approved.');
  return public.admin_hr_finalize_offboarding_legacy_settlement(p_case_id, p_terminated_on, p_note);
end;
$fn$;
revoke all on function public.admin_hr_finalize_offboarding(uuid,date,text) from public, anon;
grant execute on function public.admin_hr_finalize_offboarding(uuid,date,text) to authenticated;

notify pgrst, 'reload schema';
commit;
