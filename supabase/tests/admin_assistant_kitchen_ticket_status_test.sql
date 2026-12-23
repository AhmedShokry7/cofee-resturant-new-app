-- Rollback-only forward kitchen action scenario. Requires the additive migration
-- and an existing queued kitchen ticket in an isolated development database.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_kitchen.sql
create temporary table kitchen_action_fixture on commit drop as
select t.id ticket_id, t.branch_id, o.order_number
from kitchen.tickets t join orders.orders o on o.id = t.order_id
where t.status = 'queued' and o.status in ('pending', 'confirmed')
   and o.id = :'assistant_order_id'
order by t.placed_at, t.id limit 1;
grant select on kitchen_action_fixture to authenticated;
do $$ begin
  if not exists (select 1 from kitchen_action_fixture) then
    raise exception 'queued kitchen ticket required';
  end if;
end $$;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000100', 'assistant-kitchen-ticket@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000100',
        '97f20000-0000-4000-8000-000000000100',
        'active', 'Kitchen Ticket Test', 'assistant-kitchen-ticket@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_kitchen_ticket_test', 'اختبار تذكرة المطبخ',
        'Kitchen Ticket Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000100', r.id, f.branch_id
from identity.roles r cross join kitchen_action_fixture f
where r.code = 'assistant_kitchen_ticket_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
  on p.code in ('kitchen.read', 'kitchen.manage')
where r.code = 'assistant_kitchen_ticket_test' on conflict do nothing;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000100","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000100"}', true);
do $$
declare v_fixture record; v_preview jsonb; v_result jsonb; v_stale jsonb;
  v_capture jsonb; v_list jsonb;
  v_rejected boolean := false;
begin
  select * into v_fixture from kitchen_action_fixture;
  perform public.admin_ai_conversation_save('kitchen-ticket-test', 'Kitchen ticket',
    '[{"role":"user","text":"Start preparing the order"}]'::jsonb);
  v_preview := public.admin_assistant_prepare_kitchen_ticket_status(
    v_fixture.order_number, 'preparing');
  if v_preview->'before'->>'ticket_status' <> 'queued'
     or v_preview->>'target_status' <> 'preparing'
     or v_preview->>'expected_order_status' <> 'preparing' then
    raise exception 'kitchen preview is wrong: %', v_preview;
  end if;
  perform set_config('request.jwt.claims',
    '{"sub":"97f20000-0000-4000-8000-000000000100","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000101"}', true);
  begin
    perform public.admin_assistant_execute_kitchen_ticket_status(
      (v_preview->>'preview_id')::uuid);
  exception when sqlstate '42501' then v_rejected := true;
  end;
  if not v_rejected then raise exception 'another session executed kitchen preview'; end if;
  perform set_config('request.jwt.claims',
    '{"sub":"97f20000-0000-4000-8000-000000000100","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000100"}', true);
  v_rejected := false;
  v_result := public.admin_assistant_execute_kitchen_ticket_status(
    (v_preview->>'preview_id')::uuid);
  if v_result->>'ok' <> 'true' or v_result->>'verified' <> 'true'
     or v_result->>'order_number' <> v_fixture.order_number
     or v_result->>'ticket_status' <> 'preparing'
     or v_result->>'order_status' <> 'preparing' then
    raise exception 'kitchen execution was not verified: %', v_result;
  end if;
  if public.admin_assistant_execute_kitchen_ticket_status(
       (v_preview->>'preview_id')::uuid) is distinct from v_result then
    raise exception 'kitchen execution replay changed receipt';
  end if;
  v_capture := public.admin_ai_execution_receipt_capture(
    'kitchen-ticket-test', 'kitchen_ticket_status',
    (v_preview->>'preview_id')::uuid);
  if v_capture->>'operation' <> 'kitchen_ticket_status'
     or v_capture->>'record' <> v_fixture.order_number
     or v_capture->>'status' <> 'preparing'
     or v_capture->>'task_id' is null then
    raise exception 'kitchen durable receipt is incorrect: %', v_capture;
  end if;
  v_list := public.admin_ai_execution_receipts_list('kitchen-ticket-test');
  if jsonb_array_length(v_list) <> 1
     or v_list->0->>'id' <> v_capture->>'id' then
    raise exception 'kitchen receipt was not restored: %', v_list;
  end if;
  v_stale := public.admin_assistant_prepare_kitchen_ticket_status(
    v_fixture.order_number, 'ready');
  perform public.admin_kitchen_set_ticket_status(v_fixture.ticket_id, 'ready');
  begin
    perform public.admin_assistant_execute_kitchen_ticket_status(
      (v_stale->>'preview_id')::uuid);
  exception when sqlstate '40001' then v_rejected := true;
  end;
  if not v_rejected then
    raise exception 'stale kitchen preview was accepted';
  end if;
end $$;
rollback;
