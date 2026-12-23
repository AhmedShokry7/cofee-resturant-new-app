-- Exact repository-to-database contract for the 22 HR RPC names absent from
-- the connected catalog. This verifies the isolated forward implementations.
begin;

do $test$
declare
  v_signature text;
  v_oid regprocedure;
  v_count integer := 0;
  v_config text[];
begin
  for v_signature in
    select expected.signature
      from (values
        ('admin_hr_apply_leave_accrual(uuid,integer)'),
        ('admin_hr_approve_leave_policy(uuid)'),
        ('admin_hr_approve_payroll_proration_policy(uuid)'),
        ('admin_hr_approve_settlement_policy(uuid)'),
        ('admin_hr_create_employee_case(uuid,text,date,text,text,text)'),
        ('admin_hr_employee_case_records(uuid)'),
        ('admin_hr_employment_history(uuid)'),
        ('admin_hr_leave_policy_history()'),
        ('admin_hr_pay_employee_settlement(uuid,date,text)'),
        ('admin_hr_payroll_proration_policies()'),
        ('admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text)'),
        ('admin_hr_resolve_employee_case(uuid,text,text)'),
        ('admin_hr_review_employee_settlement(uuid,boolean,text)'),
        ('admin_hr_save_employment_effective(uuid,text,text,text,text,text,date,date,text,text,text,text,date)'),
        ('admin_hr_save_leave_policy_draft(uuid,uuid,date,date,numeric,text,numeric,text,text,text)'),
        ('admin_hr_save_payroll_proration_draft(uuid,date,date,text,text,text)'),
        ('admin_hr_save_settlement_policy_draft(uuid,date,date,text,text,text)'),
        ('admin_hr_settlement_policies_for_case(uuid)'),
        ('admin_hr_settlement_policy_history()'),
        ('hr_my_attendance_branches()'),
        ('hr_request_missing_attendance(uuid,timestamptz,timestamptz,text)'),
        ('hr_my_requests()')
      ) as expected(signature)
     order by expected.signature
  loop
    v_count := v_count + 1;
    v_oid := to_regprocedure('public.' || v_signature);
    if v_oid is null then
      raise exception 'FAIL: missing exact repository RPC contract public.%', v_signature;
    end if;
    if not coalesce((
      select p.prosecdef from pg_proc p where p.oid = v_oid
    ), false) then
      raise exception 'FAIL: public.% is not SECURITY DEFINER', v_signature;
    end if;
    select p.proconfig into v_config from pg_proc p where p.oid = v_oid;
    if not coalesce(v_config @> array['search_path=""'], false) then
      raise exception 'FAIL: public.% has no empty search_path', v_signature;
    end if;
    if not has_function_privilege('authenticated', v_oid, 'EXECUTE') then
      raise exception 'FAIL: authenticated cannot invoke public.%', v_signature;
    end if;
    if has_function_privilege('anon', v_oid, 'EXECUTE') then
      raise exception 'FAIL: anon can invoke public.%', v_signature;
    end if;
  end loop;

  if v_count <> 22 then
    raise exception 'FAIL: expected 22 HR RPC contracts, checked %', v_count;
  end if;
end
$test$;

rollback;
