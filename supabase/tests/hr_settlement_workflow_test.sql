-- Company-source policy, itemized statement, maker/checker and payment evidence.
-- No legal formula is assumed; all fixtures roll back.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('4f100000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'EOS-A', 'فرع التسوية أ', 'Settlement A', 'addr', true, '{}'::jsonb),
  ('4f200000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'EOS-B', 'فرع التسوية ب', 'Settlement B', 'addr', true, '{}'::jsonb);
insert into auth.users (id,email) values
  ('5f100000-0000-4000-8000-000000000001','settlement-maker@test.local'),
  ('5f100000-0000-4000-8000-000000000002','settlement-checker@test.local'),
  ('5f100000-0000-4000-8000-000000000003','settlement-finance@test.local'),
  ('5f100000-0000-4000-8000-000000000004','settlement-outsider@test.local'),
  ('5f100000-0000-4000-8000-000000000005','settlement-employee@test.local');
insert into identity.staff_members (id,user_id,status,full_name,email) values
  ('6f100000-0000-4000-8000-000000000001','5f100000-0000-4000-8000-000000000001','active','Settlement Maker','settlement-maker@test.local'),
  ('6f100000-0000-4000-8000-000000000002','5f100000-0000-4000-8000-000000000002','active','Settlement Checker','settlement-checker@test.local'),
  ('6f100000-0000-4000-8000-000000000003','5f100000-0000-4000-8000-000000000003','active','Settlement Finance','settlement-finance@test.local'),
  ('6f100000-0000-4000-8000-000000000004','5f100000-0000-4000-8000-000000000004','active','Settlement Outsider','settlement-outsider@test.local'),
  ('6f100000-0000-4000-8000-000000000005','5f100000-0000-4000-8000-000000000005','active','Settlement Employee','settlement-employee@test.local');
insert into identity.staff_roles (staff_id,role_id,branch_id)
select x.staff_id,r.id,x.branch_id from (values
  ('6f100000-0000-4000-8000-000000000001'::uuid,'4f100000-0000-4000-8000-000000000001'::uuid),
  ('6f100000-0000-4000-8000-000000000003'::uuid,'4f100000-0000-4000-8000-000000000001'::uuid),
  ('6f100000-0000-4000-8000-000000000004'::uuid,'4f200000-0000-4000-8000-000000000002'::uuid),
  ('6f100000-0000-4000-8000-000000000005'::uuid,'4f100000-0000-4000-8000-000000000001'::uuid)
) x(staff_id,branch_id) cross join identity.roles r where r.code='branch_manager';
insert into identity.staff_roles (staff_id,role_id,branch_id)
select '6f100000-0000-4000-8000-000000000001',r.id,null
from identity.roles r where r.code='owner';
insert into identity.staff_roles (staff_id,role_id,branch_id)
select '6f100000-0000-4000-8000-000000000002',r.id,null from identity.roles r where r.code='manager';
insert into identity.staff_roles (staff_id,role_id,branch_id)
select '6f100000-0000-4000-8000-000000000005',r.id,'4f100000-0000-4000-8000-000000000001'
from identity.roles r where r.code='cashier';
update hr.employment_records set employment_status='active',hired_on=date '2020-01-01',employee_number='EOS-5'
 where staff_id='6f100000-0000-4000-8000-000000000005';

do $$
declare v_policy jsonb; v_case jsonb; v_statement jsonb; v_result jsonb; v_statement_id uuid;
begin
  if has_table_privilege('authenticated','hr.settlement_policy_versions','select')
     or has_table_privilege('authenticated','hr.employee_settlements','select')
     or has_function_privilege('anon','public.admin_hr_prepare_employee_settlement(uuid,uuid,jsonb,text)','execute')
     or has_function_privilege('anon','public.admin_hr_finalize_offboarding(uuid,date,text)','execute') then
    raise exception 'FAIL settlement: direct table or anon RPC access is granted';
  end if;
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  v_policy := public.admin_hr_save_settlement_policy_draft(
    null,date '2026-01-01',null,'USD',
    'Manual itemized review against the company offboarding policy; no automated formula.',
    'Company Offboarding Policy EOS-2026 section 7');
  begin
    perform public.admin_hr_approve_settlement_policy((v_policy->>'id')::uuid);
    raise exception 'FAIL settlement: policy preparer approved own rule';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
  v_result := public.admin_hr_approve_settlement_policy((v_policy->>'id')::uuid);
  if v_result->>'status' is distinct from 'approved' then
    raise exception 'FAIL settlement: independent policy approval failed: %',v_result; end if;

  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  v_case := public.admin_hr_start_offboarding('6f100000-0000-4000-8000-000000000005',date '2026-12-20','Fixture');
  -- The employee is a real branch manager with write and finance permissions,
  -- but cannot prepare or operate their own final settlement.
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000005","role":"authenticated","aud":"authenticated"}',true);
  begin
    perform public.admin_hr_prepare_employee_settlement((v_case->>'case_id')::uuid,
      (v_policy->>'id')::uuid,
      jsonb_build_array(jsonb_build_object('kind','credit','description','Self prepared','amount',1)),
      'Self preparation attempt');
    raise exception 'FAIL settlement: employee prepared their own statement';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  begin
    perform public.admin_hr_finalize_offboarding((v_case->>'case_id')::uuid,date '2026-12-20','before settlement');
    raise exception 'FAIL settlement: offboarding finalized without approved statement';
  exception when check_violation then null; end;
  perform public.admin_hr_set_offboarding_step((v_case->>'case_id')::uuid,'manager_review','done','Manager review complete');
  perform public.admin_hr_set_offboarding_step((v_case->>'case_id')::uuid,'hr_review','done','HR review complete');
  perform public.admin_hr_set_offboarding_step((v_case->>'case_id')::uuid,'finance_review','done','Finance review complete');
  perform public.admin_hr_set_offboarding_step((v_case->>'case_id')::uuid,'obligations','done','Obligations checked');
  v_result := public.admin_hr_settlement_policies_for_case((v_case->>'case_id')::uuid);
  if jsonb_array_length(v_result->'policies') is distinct from 1 then
    raise exception 'FAIL settlement: effective approved policy not listed: %',v_result; end if;
  v_statement := public.admin_hr_prepare_employee_settlement(
    (v_case->>'case_id')::uuid,(v_policy->>'id')::uuid,
    jsonb_build_array(jsonb_build_object('kind','credit','description','Company benefit item','amount',1250.00),
      jsonb_build_object('kind','deduction','description','Documented deduction','amount',50.00)),
    'Prepared from approved company rule');
  v_statement_id := (v_statement->>'id')::uuid;
  if (v_statement->>'net_amount')::numeric is distinct from 1200.00
     or (v_statement->>'total_credits')::numeric is distinct from 1250.00
     or (v_statement->>'total_deductions')::numeric is distinct from 50.00 then
    raise exception 'FAIL settlement: exact item totals differ: %',v_statement; end if;
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000005","role":"authenticated","aud":"authenticated"}',true);
  begin
    perform public.admin_hr_review_employee_settlement(v_statement_id,true,'Employee self review');
    raise exception 'FAIL settlement: employee reviewed their own statement';
  exception when insufficient_privilege then null; end;
  begin
    perform public.admin_hr_pay_employee_settlement(v_statement_id,date '2026-12-20','SELF-PAY');
    raise exception 'FAIL settlement: employee recorded their own payment';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  begin
    perform public.admin_hr_pay_employee_settlement(v_statement_id,date '2026-12-20','PAY-1');
    raise exception 'FAIL settlement: unapproved statement was paid';
  exception when check_violation then null; end;
  begin
    perform public.admin_hr_review_employee_settlement(v_statement_id,true,'Self review');
    raise exception 'FAIL settlement: preparer approved own statement';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000004","role":"authenticated","aud":"authenticated"}',true);
  begin
    perform public.admin_hr_settlement_policies_for_case((v_case->>'case_id')::uuid);
    raise exception 'FAIL settlement: foreign branch policy lookup succeeded';
  exception when insufficient_privilege then null; end;
  begin
    perform public.admin_hr_review_employee_settlement(v_statement_id,true,'Foreign review');
    raise exception 'FAIL settlement: foreign branch review succeeded';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
  v_result := public.admin_hr_review_employee_settlement(v_statement_id,true,'Independent finance review');
  if v_result->>'status' is distinct from 'approved' then
    raise exception 'FAIL settlement: checker approval did not persist: %',v_result; end if;
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  v_result := public.admin_hr_finalize_offboarding((v_case->>'case_id')::uuid,date '2026-12-20','Termination recorded');
  if v_result->>'status' is distinct from 'closed'
     or v_result#>>'{steps,4,status}' is distinct from 'done' then
    raise exception 'FAIL settlement: approved statement did not satisfy finalization gate: %',v_result; end if;
  begin
    perform public.admin_hr_pay_employee_settlement(v_statement_id,date '2026-12-20','PAY-1');
    raise exception 'FAIL settlement: preparer recorded payment';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims','{"sub":"5f100000-0000-4000-8000-000000000003","role":"authenticated","aud":"authenticated"}',true);
  v_result := public.admin_hr_pay_employee_settlement(v_statement_id,date '2026-12-21','BANK-REF-2026-004');
  if v_result->>'status' is distinct from 'paid'
     or v_result->>'paid_by' is distinct from '6f100000-0000-4000-8000-000000000003'
     or (select count(*) from identity.audit_log where action in (
       'hr.settlement.prepare','hr.settlement.review','hr.settlement.payment.record')
       and entity_id=v_statement_id) is distinct from 3 then
    raise exception 'FAIL settlement: payment evidence/audit did not persist: %',v_result; end if;
  begin
    perform public.admin_hr_pay_employee_settlement(v_statement_id,date '2026-12-21','BANK-REF-2026-004');
    raise exception 'FAIL settlement: duplicate payment evidence was accepted';
  exception when check_violation then null; end;
end $$;

rollback;
