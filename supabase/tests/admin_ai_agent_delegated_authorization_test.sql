-- Rollback-only delegated authorization contract. No user JWT is stored.
begin;

insert into auth.users(id,email) values
  ('a7f00000-0000-4000-8000-000000000011','delegated-owner@test.local'),
  ('a7f00000-0000-4000-8000-000000000012','delegated-other@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
  ('a7f10000-0000-4000-8000-000000000011','a7f00000-0000-4000-8000-000000000011','active','Delegated Owner','delegated-owner@test.local'),
  ('a7f10000-0000-4000-8000-000000000012','a7f00000-0000-4000-8000-000000000012','active','Delegated Other','delegated-other@test.local');
insert into identity.roles(id,code,name_ar,name_en,is_system) values
  ('a7f20000-0000-4000-8000-000000000011','report_reader','قارئ التقارير','Report reader',false);
insert into identity.permissions(id,code,name_ar,name_en) values
  ('a7f30000-0000-4000-8000-000000000011','orders.read','قراءة الطلبات','Read orders'),
  ('a7f30000-0000-4000-8000-000000000012','payments.read','قراءة المدفوعات','Read payments')
on conflict (code) do nothing;
insert into identity.role_permissions(role_id,permission_id)
select 'a7f20000-0000-4000-8000-000000000011', permission.id
  from identity.permissions permission
 where permission.code in ('orders.read','payments.read');
insert into identity.staff_roles(staff_id,role_id,branch_id) values
  ('a7f10000-0000-4000-8000-000000000011','a7f20000-0000-4000-8000-000000000011','a7f50000-0000-4000-8000-000000000011');
insert into public.admin_ai_conversations(id,staff_user_id,title,messages) values
  ('delegated-run','a7f00000-0000-4000-8000-000000000011','Delegated run','[{"role":"user","text":"Show report"}]');
insert into public.admin_ai_agent_task_runs(
  id,staff_user_id,conversation_id,request_message_ordinal,request_message_hash,
  state,lease_generation,lease_owner_id,
  lease_token_hash,lease_expires_at
) values (
  'a7f60000-0000-4000-8000-000000000011',
  'a7f00000-0000-4000-8000-000000000011','delegated-run',1,
  encode(extensions.digest(convert_to('Show report','UTF8'),'sha256'),'hex'),
  'running',4,
  'a7f70000-0000-4000-8000-000000000011',
  encode(extensions.digest(convert_to('11111111-1111-4111-8111-111111111111','UTF8'),'sha256'),'hex'),
  now() + interval '5 minutes'
);
insert into public.admin_ai_agent_task_steps(
  task_run_id,step_key,tool_name,risk,depends_on,state
) values
 (
  'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
  'read_only','{}','planned'
 ),
 (
  'a7f60000-0000-4000-8000-000000000011','step_1_2','get_product_performance',
  'read_only',array['step_1_1'],'planned'
 ),
 (
  'a7f60000-0000-4000-8000-000000000011','step_1_3','get_payment_metrics',
  'read_only',array['step_1_2'],'planned'
 );
insert into core.brands(id,name_ar,name_en) values
  ('a7f40000-0000-4000-8000-000000000011','علامة الاختبار','Test Brand');
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings) values
  ('a7f50000-0000-4000-8000-000000000011','a7f40000-0000-4000-8000-000000000011','BR1','فرع مخول','Authorized Branch','Synthetic test address',true,'{}'),
  ('a7f50000-0000-4000-8000-000000000099','a7f40000-0000-4000-8000-000000000011','BR2','فرع آخر','Other Branch','Synthetic test address',true,'{}');
insert into catalog.products(id,sku,slug,name_ar,name_en,base_price) values
  ('a7fb0000-0000-4000-8000-000000000011','TEST-LATTE','delegated-test-latte','لاتيه','Latte',5),
  ('a7fb0000-0000-4000-8000-000000000099','TEST-MOCHA','delegated-test-mocha','موكا','Mocha',20);
insert into orders.orders(
  id,order_number,branch_id,status,fulfillment_type,payment_status,subtotal,
  grand_total,idempotency_key,currency_code,placed_at,completed_at,test_only
) values
  ('a7f90000-0000-4000-8000-000000000011','TEST-A7F-001','a7f50000-0000-4000-8000-000000000011','completed','pickup','paid',10,10,'delegated-test-001','SAR',now()-interval '2 days',now()-interval '2 days'+interval '20 minutes',false),
  ('a7f90000-0000-4000-8000-000000000012','TEST-A7F-002','a7f50000-0000-4000-8000-000000000011','cancelled','pickup','refunded',13,13,'delegated-test-002','SAR',now()-interval '1 day',null,false),
  ('a7f90000-0000-4000-8000-000000000099','TEST-A7F-099','a7f50000-0000-4000-8000-000000000099','completed','pickup','paid',80,80,'delegated-test-099','SAR',now()-interval '1 day',now()-interval '1 day'+interval '20 minutes',false);
insert into orders.order_items(id,order_id,product_id,product_name_ar,product_name_en,sku_snapshot,unit_price,quantity,line_total) values
  ('a7fa0000-0000-4000-8000-000000000011','a7f90000-0000-4000-8000-000000000011','a7fb0000-0000-4000-8000-000000000011','لاتيه','Latte','LATTE',5,2,10),
  ('a7fa0000-0000-4000-8000-000000000099','a7f90000-0000-4000-8000-000000000099','a7fb0000-0000-4000-8000-000000000099','موكا','Mocha','MOCHA',20,4,80);
insert into payments.payment_methods(id,code,name_ar,name_en) values
  ('a7fc0000-0000-4000-8000-000000000011','test_card','بطاقة اختبار','Test card');
insert into payments.payment_transactions(id,order_id,method_id,status,refund_status,amount,currency_code,created_at) values
  ('a7fd0000-0000-4000-8000-000000000011','a7f90000-0000-4000-8000-000000000011','a7fc0000-0000-4000-8000-000000000011','captured','none',10,'SAR',now()-interval '2 days'),
  ('a7fd0000-0000-4000-8000-000000000099','a7f90000-0000-4000-8000-000000000099','a7fc0000-0000-4000-8000-000000000011','captured','none',80,'SAR',now()-interval '1 day');
create function public.test_admin_ai_delegation_mutate(p_action text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_action = 'remove_permission' then
    delete from identity.role_permissions
     where role_id='a7f20000-0000-4000-8000-000000000011';
  elsif p_action = 'restore_permission' then
    insert into identity.role_permissions(role_id,permission_id)
    select 'a7f20000-0000-4000-8000-000000000011', permission.id
      from identity.permissions permission
     where permission.code in ('orders.read','payments.read')
      on conflict do nothing;
  elsif p_action = 'expire' then
    update public.admin_ai_agent_task_delegations
       set expires_at=now()-interval '1 second'
     where task_run_id='a7f60000-0000-4000-8000-000000000011';
  elsif p_action = 'restore_delegation' then
    update public.admin_ai_agent_task_delegations
       set expires_at=now()+interval '5 minutes', revoked_at=null
     where task_run_id='a7f60000-0000-4000-8000-000000000011';
  elsif p_action = 'task_expire' then
    update public.admin_ai_agent_task_runs
       set task_expires_at=now()-interval '1 second'
     where id='a7f60000-0000-4000-8000-000000000011';
  elsif p_action = 'task_restore' then
    update public.admin_ai_agent_task_runs
       set task_expires_at=now()+interval '5 minutes'
     where id='a7f60000-0000-4000-8000-000000000011';
  elsif p_action = 'expire_lease' then
    update public.admin_ai_agent_task_runs
       set lease_expires_at=now()-interval '1 second'
     where id='a7f60000-0000-4000-8000-000000000011';
  elsif p_action = 'suspend_staff' then
    update identity.staff_members set status='suspended'
     where user_id='a7f00000-0000-4000-8000-000000000011';
  elsif p_action = 'activate_staff' then
    update identity.staff_members set status='active'
     where user_id='a7f00000-0000-4000-8000-000000000011';
  elsif p_action = 'cancel' then
    update public.admin_ai_agent_task_delegations
       set expires_at=now()+interval '5 minutes'
     where task_run_id='a7f60000-0000-4000-8000-000000000011';
    update public.admin_ai_agent_task_runs set state='cancelled'
     where id='a7f60000-0000-4000-8000-000000000011';
  elsif p_action = 'complete_steps' then
    update public.admin_ai_agent_task_steps set state='completed'
     where task_run_id='a7f60000-0000-4000-8000-000000000011';
  else
    raise exception 'unsupported test mutation';
  end if;
end;
$$;
create function public.test_admin_ai_delegation_is_revoked()
returns boolean language sql security definer set search_path = '' as $$
  select revoked_at is not null from public.admin_ai_agent_task_delegations
   where task_run_id='a7f60000-0000-4000-8000-000000000011'
$$;

set local role authenticated;
select set_config('request.jwt.claims','{"sub":"a7f00000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}',true);
select set_config('request.jwt.claim.role','authenticated',true);
do $$
declare v_result jsonb; v_denied boolean := false;
begin
  if has_table_privilege('service_role',
       'public.admin_ai_agent_task_delegations','select')
     or has_table_privilege('authenticated',
       'public.admin_ai_agent_task_delegations','select') then
    raise exception 'task delegation rows are directly readable';
  end if;
  if not has_function_privilege('authenticated',
       'public.admin_ai_agent_task_delegate_issue(uuid,text[],uuid[],integer)',
       'execute')
     or has_function_privilege('service_role',
       'public.admin_ai_agent_task_delegate_issue(uuid,text[],uuid[],integer)',
       'execute')
     or not has_function_privilege('service_role',
       'public.admin_ai_agent_task_delegate_authorize(uuid,text,text,uuid,uuid,text,bigint)',
       'execute')
     or has_function_privilege('authenticated',
       'public.admin_ai_agent_task_delegate_authorize(uuid,text,text,uuid,uuid,text,bigint)',
       'execute') then
    raise exception 'delegation RPC grants are not least-privileged';
  end if;
  v_result := public.admin_ai_agent_task_delegate_issue_current_scope(
    'a7f60000-0000-4000-8000-000000000011',
    array['get_order_metrics','get_product_performance','get_payment_metrics'], 300);
  if v_result->>'provenance' <> 'staff_scoped_agent_delegation'
     or v_result->>'allowed_tool_count' <> '3' then
    raise exception 'scoped staff delegation was not issued';
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_issue(
      'a7f60000-0000-4000-8000-000000000011',
      array['get_inventory_metrics'], '{}'::uuid[], 300);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'tool outside saved plan was delegated'; end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_issue(
      'a7f60000-0000-4000-8000-000000000011',
      array['get_order_metrics'],
      array['a7f50000-0000-4000-8000-000000000099']::uuid[], 300);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'out-of-scope branch was delegated'; end if;
  perform set_config('request.jwt.claims','{"sub":"a7f00000-0000-4000-8000-000000000012","role":"authenticated","aud":"authenticated"}',true);
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_issue(
      'a7f60000-0000-4000-8000-000000000011',
      array['get_order_metrics'],
      array['a7f50000-0000-4000-8000-000000000011']::uuid[], 300);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'another employee delegated the task'; end if;
end;
$$;

reset role;
set local role service_role;
select set_config('request.jwt.claims','{"role":"service_role","aud":"service_role"}',true);
select set_config('request.jwt.claim.role','service_role',true);
do $$
declare v_result jsonb; v_claim jsonb; v_denied boolean := false;
  v_token text; v_generation bigint;
begin
  perform public.test_admin_ai_delegation_mutate('expire_lease');
  v_claim := public.admin_ai_agent_task_worker_claim(
    'a7f80000-0000-4000-8000-000000000011');
  if v_claim->>'task_run_id' <> 'a7f60000-0000-4000-8000-000000000011'
     or v_claim->>'staff_user_id' <> 'a7f00000-0000-4000-8000-000000000011'
     or jsonb_array_length(v_claim->'steps') <> 3
     or v_claim#>>'{steps,0,tool}' <> 'get_order_metrics'
     or v_claim ? 'request_text'
     or v_claim->>'lease_generation' <> '5'
     or length(v_claim->>'lease_token') <> 36
     or v_claim->>'provenance' <> 'staff_scoped_agent_delegation' then
    raise exception 'durable worker did not claim exact scoped task';
  end if;
  v_token := v_claim->>'lease_token';
  v_generation := (v_claim->>'lease_generation')::bigint;
  v_result := public.admin_ai_agent_task_delegate_order_metrics(
    'a7f60000-0000-4000-8000-000000000011','step_1_1',null,null,null,
    'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  if (v_result->>'orders')::integer <> 2
     or (v_result->>'completed_orders')::integer <> 1
     or (v_result#>>'{order_totals_by_currency,0,order_total}')::numeric <> 10
     or jsonb_array_length(v_result->'branch_comparison') <> 1
     or v_result#>>'{branch_comparison,0,branch_name_en}' <> 'Authorized Branch'
     or v_result->>'authorization' <> 'staff_scoped_agent_delegation' then
    raise exception 'delegated read returned unexpected synthetic metrics: %', v_result;
  end if;
  v_result := public.admin_ai_agent_task_delegate_product_performance(
    'a7f60000-0000-4000-8000-000000000011','step_1_2',null,null,null,20,
    'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  if jsonb_array_length(v_result->'products') <> 1
     or v_result#>>'{products,0,name_en}' <> 'Latte'
     or (v_result#>>'{products,0,units_sold}')::bigint <> 2
     or v_result->>'authorization' <> 'staff_scoped_agent_delegation' then
    raise exception 'delegated product metrics escaped or missed branch scope';
  end if;
  v_result := public.admin_ai_agent_task_delegate_payment_metrics(
    'a7f60000-0000-4000-8000-000000000011','step_1_3',null,null,null,
    'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  if (v_result->>'transactions')::integer <> 1
     or (v_result#>>'{captured_by_currency,0,captured_transaction_amount}')::numeric <> 10
     or v_result->>'authorization' <> 'staff_scoped_agent_delegation' then
    raise exception 'delegated payment metrics escaped branch scope';
  end if;
  v_result := public.admin_ai_agent_task_delegate_authorize(
    'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
    'a7f50000-0000-4000-8000-000000000011',
    'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  if v_result->>'authorized' <> 'true'
     or v_result->>'staff_user_id' <> 'a7f00000-0000-4000-8000-000000000011' then
    raise exception 'valid delegated read was not authorized';
  end if;

  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_authorize(
      'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
      'a7f50000-0000-4000-8000-000000000099',
      'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'branch outside delegation was authorized'; end if;

  perform public.test_admin_ai_delegation_mutate('remove_permission');
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_authorize(
      'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
      'a7f50000-0000-4000-8000-000000000011',
      'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'revoked current permission was authorized'; end if;
  perform public.test_admin_ai_delegation_mutate('restore_permission');
  perform public.test_admin_ai_delegation_mutate('expire');
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_authorize(
      'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
      'a7f50000-0000-4000-8000-000000000011',
      'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'expired delegation was authorized'; end if;

  perform public.test_admin_ai_delegation_mutate('task_expire');
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_authorize(
      'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
      'a7f50000-0000-4000-8000-000000000011',
      'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then raise exception 'expired task remained executable'; end if;
  perform public.test_admin_ai_delegation_mutate('task_restore');

  perform public.test_admin_ai_delegation_mutate('suspend_staff');
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_authorize(
      'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
      'a7f50000-0000-4000-8000-000000000011',
      'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'inactive staff remained executable'; end if;
  perform public.test_admin_ai_delegation_mutate('activate_staff');
  perform public.test_admin_ai_delegation_mutate('restore_delegation');

  perform public.test_admin_ai_delegation_mutate('complete_steps');
  v_result := public.admin_ai_agent_task_delegate_result_checkpoint(
    'a7f60000-0000-4000-8000-000000000011',
    'a7f80000-0000-4000-8000-000000000011',v_token,v_generation,'completed',
    'Synthetic delegated report saved.',
    '[{"step_key":"step_1_1","tool":"get_order_metrics","result":{"orders":2}},{"step_key":"step_1_2","tool":"get_product_performance","result":{"products":1}},{"step_key":"step_1_3","tool":"get_payment_metrics","result":{"transactions":1}}]');
  if v_result->>'state' <> 'completed'
     or v_result->>'provenance' <> 'server_agent_task_execution'
     or jsonb_array_length(v_result->'result_cards') <> 3 then
    raise exception 'delegated worker did not checkpoint final result';
  end if;

  perform public.test_admin_ai_delegation_mutate('cancel');
  if not public.test_admin_ai_delegation_is_revoked() then
    raise exception 'cancel did not revoke delegated authority';
  end if;
  v_denied := false;
  begin
    perform public.admin_ai_agent_task_delegate_authorize(
      'a7f60000-0000-4000-8000-000000000011','step_1_1','get_order_metrics',
      'a7f50000-0000-4000-8000-000000000011',
      'a7f80000-0000-4000-8000-000000000011',v_token,v_generation);
  exception when sqlstate '40001' then v_denied := true;
  end;
  if not v_denied then raise exception 'cancelled task remained executable'; end if;
end;
$$;

rollback;
