-- Rollback-only verification for bounded, permission-checked aggregate output.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_branch.sql

insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000097', 'assistant-finance@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000097', '97f20000-0000-4000-8000-000000000097', 'active', 'Finance Reader', 'assistant-finance@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_finance_test', 'اختبار تقرير المالية', 'Assistant Finance Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000097', r.id, :'assistant_branch_id'::uuid
from identity.roles r where r.code = 'assistant_finance_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
  on p.code = 'payments.read'
where r.code = 'assistant_finance_test' on conflict do nothing;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000097","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000097"}', true);

do $$
declare
  v_result jsonb;
  v_long_range_rejected boolean := false;
begin
  v_result := public.admin_assistant_financial_reconciliation(
    now() - interval '30 days', now(), null);
  if v_result->>'from' is null or v_result->>'until' is null
     or not (v_result ? 'orders') or not (v_result ? 'net_sales')
     or (v_result->'orders') ? 'missing_invoice_order_ids'
     or v_result ? 'payment_invoice_mismatches'
     or v_result ? 'duplicate_invoice_orders' then
    raise exception 'financial wrapper returned an invalid or unprojected result: %', v_result;
  end if;
  begin
    perform public.admin_assistant_financial_reconciliation(
      now() - interval '367 days', now(), null);
  exception when sqlstate '22023' then v_long_range_rejected := true;
  end;
  if not v_long_range_rejected then raise exception 'financial range over 366 days was accepted'; end if;
end;
$$;

rollback;
