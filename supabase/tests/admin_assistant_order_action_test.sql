-- Rollback-only verification of the assistant's status/cancel approval flow.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values
  ('97f10000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'AI-ORDER-275-A', 'فرع اختبار أ', 'Assistant Test A', 'test', true, '{}'::jsonb),
  ('97f10000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001', 'AI-ORDER-275-B', 'فرع اختبار ب', 'Assistant Test B', 'test', true, '{}'::jsonb);

insert into auth.users (id, email) values
  ('97f20000-0000-4000-8000-000000000001', 'assistant-order-admin-275@test.local'),
  ('97f20000-0000-4000-8000-000000000002', 'assistant-order-reader-275@test.local'),
  ('97f20000-0000-4000-8000-000000000003', 'assistant-order-customer-275@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('97f30000-0000-4000-8000-000000000001', '97f20000-0000-4000-8000-000000000001', 'active', 'Order Admin', 'assistant-order-admin-275@test.local'),
  ('97f30000-0000-4000-8000-000000000002', '97f20000-0000-4000-8000-000000000002', 'active', 'Order Reader', 'assistant-order-reader-275@test.local');

insert into identity.roles (code, name_ar, name_en, is_system)
values
  ('assistant_order_admin', 'مسؤول طلبات اختبار', 'Assistant Order Admin 275', false),
  ('assistant_order_reader', 'قارئ طلبات اختبار', 'Assistant Order Reader 275', false);

insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000001', id, '97f10000-0000-4000-8000-000000000001'
from identity.roles where code = 'assistant_order_admin';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000002', id, '97f10000-0000-4000-8000-000000000001'
from identity.roles where code = 'assistant_order_reader';

insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
from identity.roles r cross join identity.permissions p
where (r.code = 'assistant_order_admin' and p.code in ('orders.read','orders.status.update','orders.cancel'))
   or (r.code = 'assistant_order_reader' and p.code = 'orders.read')
on conflict do nothing;

insert into orders.orders (
  id, order_number, user_id, branch_id, fulfillment_type, status, payment_status,
  subtotal, discount_total, delivery_fee, tax_total, grand_total, currency_code,
  customer_note, placed_at, loyalty_points_earned, idempotency_key, order_source,
  test_only
) values
  ('97f40000-0000-4000-8000-000000000001', 'AI-ORDER-275-STATUS', '97f20000-0000-4000-8000-000000000003', '97f10000-0000-4000-8000-000000000001', 'pickup', 'confirmed', 'unpaid', 20, 0, 0, 0, 20, 'SAR', '', now(), 0, 'ai-order-275-status', 'online', false),
  ('97f40000-0000-4000-8000-000000000002', 'AI-ORDER-275-CANCEL', '97f20000-0000-4000-8000-000000000003', '97f10000-0000-4000-8000-000000000001', 'pickup', 'preparing', 'unpaid', 20, 0, 0, 0, 20, 'SAR', '', now(), 0, 'ai-order-275-cancel', 'online', false),
  ('97f40000-0000-4000-8000-000000000003', 'AI-ORDER-275-PAID', '97f20000-0000-4000-8000-000000000003', '97f10000-0000-4000-8000-000000000001', 'pickup', 'confirmed', 'paid', 20, 0, 0, 0, 20, 'SAR', '', now(), 0, 'ai-order-275-paid', 'online', false),
  ('97f40000-0000-4000-8000-000000000004', 'AI-ORDER-275-OTHER-BRANCH', '97f20000-0000-4000-8000-000000000003', '97f10000-0000-4000-8000-000000000002', 'pickup', 'confirmed', 'unpaid', 20, 0, 0, 0, 20, 'SAR', '', now(), 0, 'ai-order-275-other-branch', 'online', false);

create function pg_temp.assistant_order_event_count(p_order uuid, p_event text)
returns integer language sql security definer set search_path = ''
as $$ select count(*)::integer from orders.order_events where order_id = p_order and event_type = p_event $$;
create function pg_temp.assistant_order_audit_count(p_order uuid, p_action text)
returns integer language sql security definer set search_path = ''
as $$ select count(*)::integer from identity.audit_log where entity_id = p_order and action = p_action $$;

set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"97f20000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated","session_id":"97f50000-0000-4000-8000-000000000001"}', true);

do $$
declare
  v_preview jsonb;
  v_result jsonb;
  v_token text;
  v_receipt jsonb;
  v_receipt_replay jsonb;
  v_task jsonb;
  v_recovery jsonb;
  v_cancel_task jsonb;
  v_cancel_recovery jsonb;
  v_events_before integer;
  v_audits_before integer;
  v_events_after integer;
  v_audits_after integer;
begin
  perform public.admin_ai_conversation_save('order-receipt-test', 'Order receipt',
    '[{"role":"user","text":"Update order"}]'::jsonb);
  v_preview := public.admin_assistant_order_action_preview('AI-ORDER-275-STATUS', 'status', 'preparing', null);
  if v_preview->>'old_status' <> 'confirmed' or v_preview->>'new_status' <> 'preparing' then
    raise exception 'FAIL: status preview did not include the expected before/after values: %', v_preview;
  end if;
  v_token := v_preview->>'approval_token';
  v_task := public.admin_ai_execution_task_begin(
    'order-receipt-test', 'order_status', null, v_token);
  if v_task->>'state' <> 'pending_confirmation'
     or v_task->>'provenance' <> 'server_action_lifecycle' then
    raise exception 'order lifecycle checkpoint was not created: %', v_task;
  end if;
  perform set_config('request.jwt.claims', '{"sub":"97f20000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated","session_id":"different-session"}', true);
  begin
    perform public.admin_assistant_order_action_execute(v_token);
    raise exception 'FAIL: approval was accepted from a different auth session';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;
  perform set_config('request.jwt.claims', '{"sub":"97f20000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated","session_id":"97f50000-0000-4000-8000-000000000001"}', true);
  v_result := public.admin_assistant_order_action_execute(v_token);
  if v_result->>'new_status' <> 'preparing' or not (v_result->>'ok')::boolean then
    raise exception 'FAIL: approved status update did not complete: %', v_result;
  end if;
  v_recovery := public.admin_ai_execution_task_recover((v_task->>'task_id')::uuid);
  if v_recovery->>'state' <> 'completed'
     or v_recovery->>'receipt_verified' <> 'true'
     or v_recovery#>>'{receipt,record}' <> 'AI-ORDER-275-STATUS' then
    raise exception 'consumed order task was not safely recovered: %', v_recovery;
  end if;
  v_receipt := public.admin_ai_order_execution_receipt_capture(
    'order-receipt-test', 'order_status', v_token);
  if v_receipt->>'record' <> 'AI-ORDER-275-STATUS'
     or v_receipt->>'status' <> 'preparing'
     or v_receipt->>'task_id' is null then
    raise exception 'FAIL: saved order receipt is incorrect: %', v_receipt;
  end if;
  v_receipt_replay := public.admin_ai_order_execution_receipt_capture(
    'order-receipt-test', 'order_status', v_token);
  if v_receipt_replay->>'id' is distinct from v_receipt->>'id'
     or v_receipt_replay->>'task_id' is distinct from v_receipt->>'task_id' then
    raise exception 'FAIL: order receipt and task capture were not replay safe';
  end if;
  v_events_before := pg_temp.assistant_order_event_count('97f40000-0000-4000-8000-000000000001', 'assistant.order.status');
  v_audits_before := pg_temp.assistant_order_audit_count('97f40000-0000-4000-8000-000000000001', 'order.status.update');
  if v_events_before <> 1 or v_audits_before <> 1 then
    raise exception 'FAIL: first status execution should write one assistant event and one lifecycle audit';
  end if;
  v_result := public.admin_assistant_order_action_execute(v_token);
  if v_result->>'new_status' <> 'preparing' or not (v_result->>'ok')::boolean then
    raise exception 'FAIL: replay returned an unexpected result: %', v_result;
  end if;
  v_events_after := pg_temp.assistant_order_event_count('97f40000-0000-4000-8000-000000000001', 'assistant.order.status');
  v_audits_after := pg_temp.assistant_order_audit_count('97f40000-0000-4000-8000-000000000001', 'order.status.update');
  if v_events_after <> v_events_before or v_audits_after <> v_audits_before then
    raise exception 'FAIL: replay duplicated an event or audit record';
  end if;

  v_preview := public.admin_assistant_order_action_preview('AI-ORDER-275-STATUS', 'status', 'ready', null);
  v_token := v_preview->>'approval_token';
  perform orders.update_order_status('97f40000-0000-4000-8000-000000000001', 'ready', 'test changed after preview');
  begin
    perform public.admin_assistant_order_action_execute(v_token);
    raise exception 'FAIL: stale preview was executed';
  exception when others then
    if sqlstate <> '40001' then raise; end if;
  end;

  v_preview := public.admin_assistant_order_action_preview('AI-ORDER-275-STATUS', 'status', 'completed', null);
  perform set_config('test.assistant_order_expiry_token', v_preview->>'approval_token', true);

  v_preview := public.admin_assistant_order_action_preview('AI-ORDER-275-CANCEL', 'cancel', null, 'customer requested');
  v_token := v_preview->>'approval_token';
  v_cancel_task := public.admin_ai_execution_task_begin(
    'order-receipt-test', 'order_cancel', null, v_token);
  v_result := public.admin_assistant_order_action_execute(v_token);
  if v_result->>'new_status' <> 'cancelled' then
    raise exception 'FAIL: cancellation did not complete: %', v_result;
  end if;
  v_cancel_recovery := public.admin_ai_execution_task_recover(
    (v_cancel_task->>'task_id')::uuid);
  if v_cancel_recovery->>'state' <> 'completed'
     or v_cancel_recovery->>'receipt_verified' <> 'true'
     or v_cancel_recovery#>>'{receipt,status}' <> 'cancelled' then
    raise exception 'consumed order cancellation task did not recover: %',
      v_cancel_recovery;
  end if;
  v_receipt := public.admin_ai_order_execution_receipt_capture(
    'order-receipt-test', 'order_cancel', v_token);
  if v_receipt->>'record' <> 'AI-ORDER-275-CANCEL'
     or v_receipt->>'status' <> 'cancelled'
     or v_receipt->>'task_id' is null then
    raise exception 'FAIL: saved cancellation receipt is incorrect: %', v_receipt;
  end if;
  perform set_config('test.assistant_order_capture_token', v_token, true);

  begin
    perform public.admin_assistant_order_action_preview('AI-ORDER-275-PAID', 'cancel', null, 'customer requested');
    raise exception 'FAIL: paid order cancellation preview was allowed';
  exception when others then
    if sqlstate <> '23514' then raise; end if;
  end;

  begin
    perform public.admin_assistant_order_action_preview('AI-ORDER-275-OTHER-BRANCH', 'status', 'preparing', null);
    raise exception 'FAIL: branch-scoped user previewed an order in another branch';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;
end $$;

-- Expire a fresh approval as the test owner, then confirm the authenticated
-- caller cannot execute it. The real client never receives table access.
reset role;
update orders.admin_assistant_order_action_previews
   set expires_at = now() - interval '1 second'
 where token_hash = encode(
   extensions.digest(
     convert_to(current_setting('test.assistant_order_expiry_token'), 'UTF8'),
     'sha256'
   ),
   'hex'
 );
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"97f20000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated","session_id":"97f50000-0000-4000-8000-000000000001"}', true);
do $$ begin
  begin
    perform public.admin_assistant_order_action_execute(current_setting('test.assistant_order_expiry_token'));
    raise exception 'FAIL: expired approval was executed';
  exception when others then
    if sqlstate <> '40001' then raise; end if;
  end;
end $$;

select set_config('request.jwt.claims', '{"sub":"97f20000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
do $$ begin
  perform public.admin_ai_conversation_save('other-order-receipt-test', 'Other receipt',
    '[{"role":"user","text":"Hello"}]'::jsonb);
  begin
    perform public.admin_ai_order_execution_receipt_capture(
      'other-order-receipt-test', 'order_cancel',
      current_setting('test.assistant_order_capture_token'));
    raise exception 'FAIL: another user captured an order receipt';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;
  begin
    perform public.admin_assistant_order_action_preview('AI-ORDER-275-STATUS', 'status', 'preparing', null);
    raise exception 'FAIL: read-only role created a status preview';
  exception when others then
    if sqlstate <> '42501' then raise; end if;
  end;
end $$;

reset role;
do $$
begin
  if exists (select 1 from public.admin_ai_execution_receipts r
    where r.source_token_hash = current_setting('test.assistant_order_capture_token')) then
    raise exception 'FAIL: approval token was stored without hashing';
  end if;
  if (select count(*) from public.admin_ai_execution_receipts r
      where r.source_operation in ('order_status', 'order_cancel')) <> 2 then
    raise exception 'FAIL: expected two durable order receipts';
  end if;
end $$;

delete from identity.role_permissions rp
using identity.roles r, identity.permissions p
where rp.role_id = r.id and rp.permission_id = p.id
  and r.code = 'assistant_order_admin' and p.code = 'orders.status.update';
set local role authenticated;
select set_config('request.jwt.claims', '{"sub":"97f20000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated","session_id":"97f50000-0000-4000-8000-000000000001"}', true);
do $$
declare v_receipts jsonb;
begin
  v_receipts := public.admin_ai_execution_receipts_list('order-receipt-test');
  if jsonb_array_length(v_receipts) <> 1
     or v_receipts->0->>'status' <> 'cancelled' then
    raise exception 'FAIL: revoked status permission still exposed its receipt: %', v_receipts;
  end if;
end $$;

rollback;
