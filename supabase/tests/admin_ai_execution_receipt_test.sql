-- Rollback-only scenario for a server-derived, staff-owned execution receipt.
\set ON_ERROR_STOP on
begin;

do $$
begin
  if has_function_privilege(
    'anon',
    'public.admin_ai_execution_task_cancel(uuid)'::regprocedure,
    'EXECUTE'
  ) then
    raise exception 'anonymous cancellation must not have EXECUTE';
  end if;
  if not has_function_privilege(
    'authenticated',
    'public.admin_ai_execution_task_cancel(uuid)'::regprocedure,
    'EXECUTE'
  ) then
    raise exception 'authenticated cancellation must remain available';
  end if;
end;
$$;

insert into auth.users (id, email) values
  ('97f20000-0000-4000-8000-000000000097', 'assistant-receipt-owner@test.local'),
  ('97f20000-0000-4000-8000-000000000098', 'assistant-receipt-other@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('97f30000-0000-4000-8000-000000000097', '97f20000-0000-4000-8000-000000000097', 'active', 'Receipt Owner', 'assistant-receipt-owner@test.local'),
  ('97f30000-0000-4000-8000-000000000098', '97f20000-0000-4000-8000-000000000098', 'active', 'Other Staff', 'assistant-receipt-other@test.local');
-- These scenarios create global (null-branch) catalogue previews. Use the
-- seeded global manager role; a custom role must always carry a branch scope.
insert into identity.staff_roles (staff_id, role_id)
select sm.id, r.id from identity.staff_members sm cross join identity.roles r
 where sm.user_id in ('97f20000-0000-4000-8000-000000000097', '97f20000-0000-4000-8000-000000000098')
   and r.code = 'manager';
insert into marketing.banners (title_ar, title_en, image_url, target_type, target_id, is_published)
values
  ('إيصال تجريبي', 'Receipt fixture', 'https://example.invalid/receipt.png', 'none', null, false),
  ('إلغاء تجريبي', 'Cancellation fixture', 'https://example.invalid/cancel.png', 'none', null, false);
insert into marketing.coupons (code, title_ar, title_en, discount_type, discount_value, is_active)
values ('RECEIPT10', 'خصم تجريبي', 'Receipt coupon', 'percentage', 10, false);

create function pg_temp.admin_ai_test_expire_banner_preview(p_preview_id uuid)
returns void language sql security definer set search_path = '' as $$
  update _ops.admin_assistant_banner_state_previews
     set expires_at = now() - interval '1 second'
   where id = p_preview_id
$$;
create function pg_temp.admin_ai_test_delete_banner_preview(p_preview_id uuid)
returns void language sql security definer set search_path = '' as $$
  delete from _ops.admin_assistant_banner_state_previews where id = p_preview_id
$$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000097","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000097"}', true);

do $$
declare
  v_banner_id uuid;
  v_preview jsonb;
  v_receipt jsonb;
  v_replay jsonb;
  v_list jsonb;
  v_task jsonb;
  v_task_replay jsonb;
  v_recovery jsonb;
  v_task_list jsonb;
  v_missing_preview jsonb;
  v_missing_task jsonb;
  v_cancel_preview jsonb;
  v_cancel_task jsonb;
  v_expiring_preview jsonb;
  v_expiring_task jsonb;
  v_expired_task jsonb;
  v_category_preview jsonb;
  v_category_result jsonb;
  v_coupon_preview jsonb;
  v_coupon_id uuid;
  v_product_preview jsonb;
  v_product_result jsonb;
  v_coupon_draft_preview jsonb;
  v_coupon_draft_result jsonb;
  v_denied boolean := false;
begin
  perform public.admin_ai_conversation_save('receipt-test', 'Receipt test',
    '[{"role":"user","text":"Publish banner"}]'::jsonb);
  select id into v_banner_id from marketing.banners where title_en = 'Receipt fixture';
  v_preview := public.admin_assistant_prepare_banner_state(v_banner_id, true);
  v_task := public.admin_ai_execution_task_begin(
    'receipt-test', 'banner_state', (v_preview->>'preview_id')::uuid, null);
  v_task_replay := public.admin_ai_execution_task_begin(
    'receipt-test', 'banner_state', (v_preview->>'preview_id')::uuid, null);
  if v_task->>'state' <> 'pending_confirmation'
     or v_task->>'task_id' is null
     or v_task->>'provenance' <> 'server_action_lifecycle'
     or v_task_replay->>'task_id' is distinct from v_task->>'task_id' then
    raise exception 'server task was not durably started and replay safe: % / %',
      v_task, v_task_replay;
  end if;
  v_recovery := public.admin_ai_execution_task_recover(
    (v_task->>'task_id')::uuid);
  if v_recovery->>'state' <> 'pending_confirmation'
     or v_recovery->>'source_consumed' <> 'false'
     or v_recovery->>'receipt_verified' <> 'false' then
    raise exception 'unconsumed task recovery changed its state: %', v_recovery;
  end if;
  begin
    perform public.admin_ai_execution_receipt_capture('receipt-test', 'banner_state',
      (v_preview->>'preview_id')::uuid);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'unconsumed preview produced a receipt'; end if;

  perform public.admin_assistant_execute_banner_state((v_preview->>'preview_id')::uuid);
  v_denied := false;
  begin
    perform public.admin_ai_execution_task_cancel((v_task->>'task_id')::uuid);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then
    raise exception 'consumed operation could be falsely marked cancelled before receipt recovery';
  end if;
  v_recovery := public.admin_ai_execution_task_recover(
    (v_task->>'task_id')::uuid);
  if v_recovery->>'state' <> 'completed'
     or v_recovery->>'receipt_verified' <> 'true' then
    raise exception 'consumed operation was not recovered into a verified receipt: %',
      v_recovery;
  end if;
  v_receipt := public.admin_ai_execution_receipt_capture('receipt-test', 'banner_state',
    (v_preview->>'preview_id')::uuid);
  if v_receipt->>'operation' <> 'banner_state'
     or v_receipt->>'status' <> 'published'
     or v_receipt->>'task_id' is null
     or (v_receipt->>'record')::uuid <> v_banner_id then
    raise exception 'server-derived receipt is incorrect: %', v_receipt;
  end if;
  v_replay := public.admin_ai_execution_receipt_capture('receipt-test', 'banner_state',
    (v_preview->>'preview_id')::uuid);
  if v_replay->>'id' is distinct from v_receipt->>'id'
     or v_replay->>'task_id' is distinct from v_receipt->>'task_id' then
    raise exception 'receipt and task capture were not replay safe';
  end if;
  v_list := public.admin_ai_execution_receipts_list('receipt-test');
  if jsonb_array_length(v_list) <> 1
     or v_list->0->>'id' is distinct from v_receipt->>'id'
     or v_list->0->>'task_id' is distinct from v_receipt->>'task_id' then
    raise exception 'owner receipt history is incorrect: %', v_list;
  end if;
  v_task_list := public.admin_ai_execution_tasks_list('receipt-test');
  if not exists (
    select 1 from jsonb_array_elements(v_task_list) task
     where task->>'task_id' = v_task->>'task_id'
       and task->>'state' = 'completed'
       and task->>'receipt_verified' = 'true'
       and task->>'provenance' = 'server_action_lifecycle'
  ) then
    raise exception 'server task did not checkpoint the verified receipt: %',
      v_task_list;
  end if;

  v_missing_preview := public.admin_assistant_prepare_banner_state(v_banner_id, false);
  v_missing_task := public.admin_ai_execution_task_begin(
    'receipt-test', 'banner_state',
    (v_missing_preview->>'preview_id')::uuid, null);
  perform pg_temp.admin_ai_test_delete_banner_preview(
    (v_missing_preview->>'preview_id')::uuid);
  v_denied := false;
  begin
    perform public.admin_ai_execution_task_cancel(
      (v_missing_task->>'task_id')::uuid);
  exception when sqlstate '40001' then v_denied := true;
  end;
  v_task_list := public.admin_ai_execution_tasks_list('receipt-test');
  if not v_denied or not exists (
    select 1 from jsonb_array_elements(v_task_list) task
     where task->>'task_id' = v_missing_task->>'task_id'
       and task->>'state' = 'pending_confirmation'
  ) then
    raise exception 'missing preview state was not kept in receipt-recovery state';
  end if;

  select id into v_banner_id from marketing.banners
   where title_en = 'Cancellation fixture';
  v_cancel_preview := public.admin_assistant_prepare_banner_state(v_banner_id, true);
  v_cancel_task := public.admin_ai_execution_task_begin(
    'receipt-test', 'banner_state', (v_cancel_preview->>'preview_id')::uuid, null);
  v_cancel_task := public.admin_ai_execution_task_cancel(
    (v_cancel_task->>'task_id')::uuid);
  if v_cancel_task->>'state' <> 'cancelled' then
    raise exception 'server task cancellation was not persisted: %', v_cancel_task;
  end if;
  v_denied := false;
  begin
    perform public.admin_assistant_execute_banner_state(
      (v_cancel_preview->>'preview_id')::uuid);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied or (select is_published from marketing.banners
      where id = v_banner_id) then
    raise exception 'cancelled server task still allowed its business action';
  end if;

  v_expiring_preview := public.admin_assistant_prepare_banner_state(v_banner_id, true);
  v_expiring_task := public.admin_ai_execution_task_begin(
    'receipt-test', 'banner_state',
    (v_expiring_preview->>'preview_id')::uuid, null);
  perform pg_temp.admin_ai_test_expire_banner_preview(
    (v_expiring_preview->>'preview_id')::uuid);
  v_expired_task := public.admin_ai_execution_task_recover(
    (v_expiring_task->>'task_id')::uuid);
  if v_expired_task->>'state' <> 'expired'
     or v_expired_task->>'receipt_verified' <> 'false' then
    raise exception 'expired preview was not safely removed and checkpointed: %',
      v_expired_task;
  end if;
  v_denied := false;
  begin
    perform public.admin_assistant_execute_banner_state(
      (v_expiring_preview->>'preview_id')::uuid);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied or (select is_published from marketing.banners
      where id = v_banner_id) then
    raise exception 'expired server task still allowed its business action';
  end if;

  v_category_preview := public.admin_assistant_prepare_category(null,
    '{"name_ar":"تصنيف الإيصال","name_en":"Receipt category","description_ar":null,"description_en":null}'::jsonb);
  v_category_result := public.admin_assistant_execute_catalog_action(
    (v_category_preview->>'preview_id')::uuid);
  if v_category_result ? 'ok' then
    raise exception 'category RPC shape unexpectedly includes an ok flag';
  end if;
  v_receipt := public.admin_ai_execution_receipt_capture('receipt-test',
    'catalog_category_save', (v_category_preview->>'preview_id')::uuid);
  if v_receipt->>'operation' <> 'category_creation'
     or v_receipt->>'record' is distinct from v_category_result->>'id' then
    raise exception 'category receipt did not use the saved category row: %', v_receipt;
  end if;

  v_product_preview := public.admin_assistant_prepare_product(null,
    '{"name_ar":"منتج الإيصال","name_en":"Receipt product","base_price":10,"is_active":true}'::jsonb,
    null);
  v_product_result := public.admin_assistant_execute_catalog_action(
    (v_product_preview->>'preview_id')::uuid);
  v_receipt := public.admin_ai_execution_receipt_capture('receipt-test',
    'catalog_product_save', (v_product_preview->>'preview_id')::uuid);
  if v_receipt->>'operation' <> 'product_creation'
     or v_receipt->>'record' is distinct from v_product_result->>'id' then
    raise exception 'product receipt did not use the saved product row: %', v_receipt;
  end if;

  v_coupon_draft_preview := public.admin_assistant_prepare_coupon(
    '{"code":"RECEIPT20","title_ar":"مسودة تجريبية","title_en":"Receipt draft","discount_type":"percentage","discount_value":20,"applies_to":"all"}'::jsonb);
  v_coupon_draft_result := public.admin_assistant_execute_catalog_action(
    (v_coupon_draft_preview->>'preview_id')::uuid);
  v_receipt := public.admin_ai_execution_receipt_capture('receipt-test',
    'coupon_draft', (v_coupon_draft_preview->>'preview_id')::uuid);
  if v_receipt->>'operation' <> 'coupon_draft'
     or v_receipt->>'status' <> 'draft'
     or v_receipt->>'record' is distinct from v_coupon_draft_result->>'id' then
    raise exception 'coupon draft receipt is incorrect: %', v_receipt;
  end if;

  select id into v_coupon_id from marketing.coupons where code = 'RECEIPT10';
  v_coupon_preview := public.admin_assistant_prepare_coupon_activation(v_coupon_id, true);
  perform public.admin_assistant_execute_catalog_action(
    (v_coupon_preview->>'preview_id')::uuid);
  v_receipt := public.admin_ai_execution_receipt_capture('receipt-test',
    'coupon_state', (v_coupon_preview->>'preview_id')::uuid);
  if v_receipt->>'operation' <> 'coupon_state'
     or v_receipt->>'status' <> 'active'
     or (v_receipt->>'record')::uuid <> v_coupon_id then
    raise exception 'coupon receipt is incorrect: %', v_receipt;
  end if;

  perform set_config('request.jwt.claims',
    '{"sub":"97f20000-0000-4000-8000-000000000098","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000098"}', true);
  perform public.admin_ai_conversation_save('other-chat', 'Other',
    '[{"role":"user","text":"Hello"}]'::jsonb);
  v_denied := false;
  begin
    perform public.admin_ai_execution_receipt_capture('other-chat', 'banner_state',
      (v_preview->>'preview_id')::uuid);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'another staff member captured the receipt'; end if;
  v_denied := false;
  begin
    perform public.admin_ai_execution_tasks_list('receipt-test');
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'another staff member listed task history'; end if;
end;
$$;

reset role;
do $$
begin
  if exists (
    select 1
      from public.admin_ai_execution_receipts r
      left join public.admin_ai_tasks t on t.id = r.task_id
     where r.conversation_id = 'receipt-test'
       and (t.staff_user_id is distinct from r.staff_user_id
         or t.conversation_id is distinct from r.conversation_id
         or t.source_operation is distinct from r.source_operation
         or t.state is distinct from 'completed')
  ) then
    raise exception 'receipt and durable task ownership diverged';
  end if;
end;
$$;

rollback;
