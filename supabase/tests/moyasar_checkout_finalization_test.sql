-- moyasar_checkout_finalization_test.sql
-- Rollback-only behavior contract for the customer payment finalizer.
-- It creates synthetic Auth/catalog/payment fixtures and verifies that repeat
-- finalization returns one paid order and one captured transaction.

\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email, phone, phone_confirmed_at)
values (
  '8f900000-0000-4000-8000-000000000001',
  'moyasar-finalize@test.local',
  '+966500000901',
  now()
);

insert into identity.profiles (id, full_name, email, phone, phone_verified_at)
values (
  '8f900000-0000-4000-8000-000000000001',
  'Moyasar Finalize Test',
  'moyasar-finalize@test.local',
  '+966500000901',
  now()
)
on conflict (id) do update
set full_name = excluded.full_name,
    email = excluded.email,
    phone = excluded.phone,
    phone_verified_at = excluded.phone_verified_at;

insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active, settings
)
values (
  '8f900000-0000-4000-8000-000000000002',
  '00000000-0000-4000-8000-000000000001',
  'MOYASAR_FINALIZE_TEST', 'اختبار الدفع', 'Payment Finalize Test',
  'TEST ONLY', true, '{}'::jsonb
);

insert into catalog.categories (id, name_ar, name_en, slug)
values (
  '8f900000-0000-4000-8000-000000000003',
  'اختبار فقط', 'Test Only', 'moyasar-finalize-test-only'
);

insert into catalog.products (
  id, category_id, sku, slug, name_ar, name_en, base_price, is_active
)
values (
  '8f900000-0000-4000-8000-000000000004',
  '8f900000-0000-4000-8000-000000000003',
  'MOYASAR-FINALIZE-1', 'moyasar-finalize-product',
  'منتج اختبار الدفع', 'Payment Finalize Product', 10.00, true
);

insert into inventory.branch_stock (
  branch_id, product_id, variant_key, quantity_on_hand, allow_negative
)
values (
  '8f900000-0000-4000-8000-000000000002',
  '8f900000-0000-4000-8000-000000000004',
  '00000000-0000-0000-0000-000000000000', 10, false
);

do $$
declare
  v_lines jsonb := jsonb_build_array(jsonb_build_object(
    'product_id', '8f900000-0000-4000-8000-000000000004',
    'quantity', 2,
    'note', '',
    'option_value_ids', '[]'::jsonb
  ));
  v_quote record;
  v_tax record;
  v_first jsonb;
  v_retry jsonb;
  v_checkout_payload jsonb;
  v_reservation jsonb;
  v_order_id uuid;
  v_payment_id uuid := '8f900000-0000-4000-8000-000000000005';
  v_revision bigint;
begin
  perform set_config(
    'request.jwt.claim.sub',
    '8f900000-0000-4000-8000-000000000001',
    true
  );

  perform orders.replace_customer_cart(
    '8f900000-0000-4000-8000-000000000002',v_lines);
  select revision into v_revision from orders.carts
    where user_id='8f900000-0000-4000-8000-000000000001'
      and branch_id='8f900000-0000-4000-8000-000000000002'
      and status='active';

  select * into v_quote
    from public.quote_checkout(
      '8f900000-0000-4000-8000-000000000002',
      v_lines,
      'pickup',
      null,
      null,
      null
    );
  if v_quote.grand_total is null or v_quote.grand_total <= 0 then
    raise exception 'FAIL: synthetic checkout quote is not payable';
  end if;
  select * into v_tax from orders.calculate_vat_amounts(
    v_quote.subtotal, v_quote.discount_total, v_quote.delivery_fee,
    (select tax_rate from core.brands order by created_at limit 1),
    (select tax_included from core.brands order by created_at limit 1),
    (select delivery_fee_taxable from core.brands order by created_at limit 1)
  );
  -- The legacy quote overload refreshes its server cart; reserve with the
  -- revision that quote actually left behind, just as the production Edge flow does.
  select revision into v_revision from orders.carts
    where user_id='8f900000-0000-4000-8000-000000000001'
      and branch_id='8f900000-0000-4000-8000-000000000002'
      and status='active';

  v_checkout_payload := jsonb_build_object(
    'branch_id', '8f900000-0000-4000-8000-000000000002',
    'lines', v_lines,
    'cart_revision',v_revision,
    'idempotency_key', 'moyasar-finalize-contract-1',
    'fulfillment_type', 'pickup',
    'payment_method_code', 'card'
  );
  perform set_config('request.jwt.claim.role','service_role',true);
  execute 'set local role service_role';
  v_reservation := public.reserve_moyasar_checkout_intent(
    '8f900000-0000-4000-8000-000000000001', v_payment_id,
    'moyasar-finalize-contract-1', v_checkout_payload,
    v_quote.grand_total, v_quote.currency_code
  );
  if v_reservation->>'same_checkout' <> 'true' or
     not exists (select 1 from public.moyasar_checkout_intents
       where payment_id = v_payment_id and checkout_snapshot is not null
         and checkout_snapshot_version = 1
         and (checkout_snapshot->>'subtotal')::numeric = v_quote.subtotal
         and (checkout_snapshot->>'discount_total')::numeric = v_quote.discount_total
         and (checkout_snapshot->>'product_discount_total')::numeric = v_quote.product_discount_total
         and (checkout_snapshot->>'delivery_fee')::numeric = v_quote.delivery_fee
         and (checkout_snapshot->>'tax_total')::numeric = v_tax.tax_total
         and (checkout_snapshot->>'taxable_base')::numeric = v_tax.taxable_base
         and (checkout_snapshot->>'vat_amount')::numeric = v_tax.vat_amount
         and (checkout_snapshot->>'amount')::numeric = v_quote.grand_total
      and (checkout_snapshot->'refund_financials'->>'total_minor')::bigint = round(v_quote.grand_total*100)::bigint
         and jsonb_array_length(checkout_snapshot->'refund_financials'->'lines') = 1
         and checkout_snapshot->'refund_financials'->>'currency_code' = 'SAR'
         and (checkout_snapshot->'refund_financials'->>'rounding_adjustment_minor')::bigint = 0
         and checkout_snapshot->'pricing_context'->'tax_configuration' ? 'tax_configuration_version') then
    raise exception 'FAIL: payment reservation did not bind an immutable snapshot';
  end if;
  execute 'reset role';
  perform set_config('request.jwt.claim.role','authenticated',true);

  -- Simulate a second device changing the cart while the customer completes
  -- bank authentication. The older paid attempt must use its reserved lines.
  perform orders.replace_customer_cart(
    '8f900000-0000-4000-8000-000000000002',
    jsonb_build_array(jsonb_build_object(
      'product_id', '8f900000-0000-4000-8000-000000000004',
      'quantity', 3, 'note', '', 'option_value_ids', '[]'::jsonb
    ))
  );
  update public.moyasar_checkout_intents set status = 'captured'
   where payment_id = v_payment_id;

  execute 'set local role authenticated';
  v_first := public.finalize_moyasar_checkout(v_payment_id, null);
  v_retry := public.finalize_moyasar_checkout(v_payment_id, null);
  execute 'reset role';

  if v_first->>'order_id' is null
     or v_first->>'order_id' is distinct from v_retry->>'order_id' then
    raise exception 'FAIL: repeat finalization did not return the same order';
  end if;
  v_order_id := (v_first->>'order_id')::uuid;

  if (select count(*) from orders.orders
       where user_id = '8f900000-0000-4000-8000-000000000001'
         and idempotency_key = 'moyasar-finalize-contract-1') <> 1 then
    raise exception 'FAIL: finalization did not create exactly one order';
  end if;
  if (select count(*) from payments.payment_transactions
       where provider = 'moyasar'
         and provider_reference = v_payment_id::text
         and order_id = v_order_id
         and status = 'captured') <> 1 then
    raise exception 'FAIL: finalization did not create exactly one captured transaction';
  end if;
  if not exists (
    select 1 from public.moyasar_checkout_intents
     where payment_id = v_payment_id
       and status = 'finalized'
       and order_id = v_order_id
  ) then
    raise exception 'FAIL: payment intent is not finalized against the returned order';
  end if;
  if not exists (
    select 1 from orders.orders
     where id = v_order_id and payment_status = 'paid'
       and grand_total = v_quote.grand_total
  ) then
    raise exception 'FAIL: finalized order is not paid at the quoted total';
  end if;
  if not exists (
    select 1 from payments.moyasar_order_refund_snapshots s
      join payments.payment_transactions t on t.id=s.transaction_id
      join orders.order_items oi on oi.order_id=s.order_id
     where s.order_id=v_order_id and s.version=1 and s.currency_code='SAR'
       and s.sha256=encode(extensions.digest(convert_to(s.snapshot::text,'UTF8'),'sha256'),'hex')
       and (s.snapshot->>'final_paid_minor')::bigint=payments.to_minor(v_quote.grand_total,'SAR')
       and s.snapshot->>'points_earned' is not null
       and oi.source_cart_item_id=(s.snapshot->'lines'->0->>'cart_item_id')::uuid
       and s.snapshot->'lines'->0->>'order_item_id'=oi.id::text
  ) then raise exception 'FAIL: finalized order lost its immutable item refund snapshot or line binding'; end if;
  if not exists (
    select 1 from orders.order_items
     where order_id = v_order_id and product_id =
       '8f900000-0000-4000-8000-000000000004'::uuid and quantity = 2
  ) or not exists (
    select 1 from orders.carts c
      join orders.cart_items ci on ci.cart_id = c.id
     where c.user_id = '8f900000-0000-4000-8000-000000000001'
       and c.branch_id = '8f900000-0000-4000-8000-000000000002'
       and c.status = 'active' and ci.product_id =
         '8f900000-0000-4000-8000-000000000004'::uuid and ci.quantity = 3
  ) then
    raise exception 'FAIL: finalization lost the snapshot or the customer''s newer cart';
  end if;

  execute 'set local role service_role';
  insert into public.moyasar_checkout_intents (
    payment_id,user_id,checkout_payload,checkout_key,amount,currency_code,status
  ) values (
    '8f900000-0000-4000-8000-000000000006',
    '8f900000-0000-4000-8000-000000000001',
    jsonb_build_object('branch_id','8f900000-0000-4000-8000-000000000002'),
    'moyasar-legacy-no-snapshot',v_quote.grand_total,v_quote.currency_code,'captured'
  );
  execute 'reset role';
  begin
    perform public.finalize_moyasar_checkout(
      '8f900000-0000-4000-8000-000000000006', null
    );
    raise exception 'FAIL: legacy attempt without a snapshot was finalized';
  exception when check_violation then
    if sqlerrm not like '%manual review required%' then raise; end if;
  end;
  if not exists (select 1 from public.moyasar_checkout_intents
    where payment_id='8f900000-0000-4000-8000-000000000006'
      and status='captured' and checkout_snapshot is null) then
    raise exception 'FAIL: unresolved historical payment was not preserved';
  end if;

  execute 'set local role authenticated';
  begin
    perform checkout_snapshot from public.moyasar_checkout_intents
     where payment_id = v_payment_id;
    raise exception 'FAIL: customer read a private checkout snapshot';
  exception when insufficient_privilege then null;
  end;
  execute 'reset role';
  execute 'set local role service_role';
  begin
    update public.moyasar_checkout_intents
       set checkout_snapshot = checkout_snapshot || jsonb_build_object('amount',0)
     where payment_id = v_payment_id;
    raise exception 'FAIL: persisted checkout snapshot was mutable';
  exception when object_not_in_prerequisite_state then null;
  end;
  execute 'reset role';

  raise notice 'PASS: immutable snapshot finalization preserves payment and newer cart';
end;
$$;

-- Synthetic end-to-end item refund: maker-checker approval, mocked provider
-- success through the service RPC, immutable adjustment, and remaining caps.
insert into auth.users(id,email) values
 ('8f900000-0000-4000-8000-000000000008','refund-requester@test.local'),
 ('8f900000-0000-4000-8000-000000000009','refund-approver@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
 ('8f900000-0000-4000-8000-000000000010','8f900000-0000-4000-8000-000000000008','active','Refund Requester','refund-requester@test.local'),
 ('8f900000-0000-4000-8000-000000000011','8f900000-0000-4000-8000-000000000009','active','Refund Approver','refund-approver@test.local');
insert into identity.roles(code,name_ar,name_en,is_system)
 values('moyasar_allocation_acceptance','اختبار الاسترداد','Refund Acceptance',false);
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select staff_id,r.id,'8f900000-0000-4000-8000-000000000002'
 from (values('8f900000-0000-4000-8000-000000000010'::uuid),
              ('8f900000-0000-4000-8000-000000000011'::uuid)) s(staff_id)
 cross join identity.roles r where r.code='moyasar_allocation_acceptance';
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r cross join identity.permissions p
 where r.code='moyasar_allocation_acceptance'
   and p.code in ('orders.cancel','payments.read','payments.refund.approve','payments.refund.configure');

set local "request.jwt.claim.role"='authenticated';
set local "request.jwt.claim.sub"='8f900000-0000-4000-8000-000000000008';
select public.admin_refund_policy('8f900000-0000-4000-8000-000000000002',
 '{"version":0,"allow_full":true,"allow_partial":true,"maximum_minor":100000,"approval_minor":1}'::jsonb);
select public.admin_refund_allocation_policy('8f900000-0000-4000-8000-000000000002',
 '{"version":0,"enabled":true,"allow_full":true,"allow_partial":true,
  "allow_product_level":true,"allow_quantity":true,"bundle_mode":"whole_bundle",
  "discount_treatment":"refund_actual_paid","coupon_treatment":"refund_as_paid",
  "delivery_refundable":false,"vat_treatment":"snapshot_exact",
  "loyalty_earned_treatment":"retain","loyalty_redeemed_treatment":"retain",
  "inventory_restoration":"no_restock","approval_minor":1,"required_reason":true}'::jsonb);
do $allocation_request$
declare v_order uuid; v_item uuid; v_key uuid:='8f900000-0000-4000-8000-000000000012';
        v_result jsonb; v_review uuid;
begin
 select id into strict v_order from orders.orders where idempotency_key='moyasar-finalize-contract-1';
 select id into strict v_item from orders.order_items where order_id=v_order;
 v_result:=public.admin_request_moyasar_refund_allocation(v_order,
   jsonb_build_array(jsonb_build_object('order_item_id',v_item,'quantity',1,'return_confirmed',false)),
   false,'synthetic partial item refund',v_key,1);
 if v_result->>'decision'<>'pending' or (v_result->>'amount_minor')::bigint<=0 then
   raise exception 'allocation request was not reserved for maker-checker approval'; end if;
 v_review:=(v_result->>'review_id')::uuid;
 if (public.admin_request_moyasar_refund_allocation(v_order,
   jsonb_build_array(jsonb_build_object('order_item_id',v_item,'quantity',1,'return_confirmed',false)),
   false,'synthetic partial item refund',v_key,1)->>'reused')<>'true' then
   raise exception 'duplicate allocation request was not idempotently reused'; end if;
 perform set_config('request.jwt.claim.sub','8f900000-0000-4000-8000-000000000009',true);
 perform public.admin_decide_refund(v_review,true);
 perform set_config('request.jwt.claim.sub','8f900000-0000-4000-8000-000000000008',true);
end;
$allocation_request$;
do $provider_success$
declare v_order uuid; v_tx uuid; v_item uuid; v_review uuid; v_review_failed uuid; v_review_unknown uuid;
        v_refund jsonb; v_refund_id uuid; v_failed_id uuid; v_unknown_id uuid;
        v_amount numeric; v_second numeric; v_result jsonb; v_preview jsonb; v_adjusted bigint;
        v_captured_minor bigint; v_confirmed_minor bigint; v_refund_rows jsonb; v_repeat jsonb;
        v_adjusted_vat bigint; v_snapshot_vat bigint; v_report jsonb;
begin
 select id into strict v_order from orders.orders where idempotency_key='moyasar-finalize-contract-1';
 select id into strict v_tx from payments.payment_transactions where order_id=v_order;
 select id into strict v_item from orders.order_items where order_id=v_order;
 select id into strict v_review from payments.refund_reviews
  where order_id=v_order and reason='synthetic partial item refund';
 select amount_minor/100.0 into strict v_amount from payments.refund_allocation_plans where review_id=v_review;
 perform set_config('request.jwt.claim.role','service_role',true);
 execute 'set local role service_role';
 v_refund:=public.claim_payment_refund(v_tx,v_amount,'synthetic acceptance',
   'admin-partial-'||v_review::text,'8f900000-0000-4000-8000-000000000008');
 v_refund_id:=(v_refund->>'refund_id')::uuid;
 if v_refund_id is null or v_refund->>'status'<>'pending' then raise exception 'refund reservation failed'; end if;
  -- The isolated service_role intentionally has no direct schema usage for
  -- private payment tables. Inspect fixture state as the harness owner, then
  -- re-enter service_role for the provider completion RPC.
  execute 'reset role';
 if (select state from payments.refund_allocation_units where review_id=v_review)<>'pending' then
   raise exception 'provider-pending state was not retained'; end if;
  execute 'set local role service_role';
 v_result:=public.complete_payment_refund(v_refund_id,'succeeded',v_amount,
   'mock-provider-refund-1','{"fixture":"synthetic_success"}'::jsonb);
 execute 'reset role';
 perform set_config('request.jwt.claim.role','authenticated',true);
 v_result:=public.admin_apply_moyasar_refund_effects(v_refund_id);
 if v_result->>'status'<>'complete' then raise exception 'refund effects did not complete: %',v_result; end if;
 select sum(amount_minor)::bigint into v_adjusted from payments.refund_financial_adjustments where refund_id=v_refund_id;
 if v_adjusted<>round(v_amount*100)::bigint or
    (select status from payments.payment_refunds where id=v_refund_id)<>'succeeded' or
    (select count(*) from payments.refund_financial_adjustments where refund_id=v_refund_id)<>1 then
   raise exception 'provider success did not create exactly one matching immutable adjustment'; end if;
 v_preview:=public.admin_moyasar_refund_preview(v_order);
 if (v_preview->>'remaining_minor')::bigint < 0 or
    (v_preview->>'remaining_minor')::bigint <>
      payments.to_minor((select amount from payments.payment_transactions where id=v_tx),'SAR')-v_adjusted or
    (v_preview->'lines'->0->>'available_units')::integer<>1 or
    (select count(*) from payments.refund_allocation_units where review_id=v_review and state='succeeded')<>1 then
   raise exception 'successful partial refund did not consume exactly one refundable unit'; end if;
 if (select state from payments.refund_allocation_inventory_effects where refund_id=v_refund_id)<>'not_required' or
    (select earned_state from payments.refund_allocation_loyalty_effects where refund_id=v_refund_id)<>'retained' or
    (select redeemed_state from payments.refund_allocation_loyalty_effects where refund_id=v_refund_id)<>'retained' then
   raise exception 'configured inventory/loyalty effects were not recorded idempotently'; end if;

 -- A definitive provider failure releases the second unit and permits a new
 -- request at the same confirmed-prior-refund amount.
 v_result:=public.admin_request_moyasar_refund_allocation(v_order,
   jsonb_build_array(jsonb_build_object('order_item_id',v_item,'quantity',1,'return_confirmed',false)),
   false,'synthetic definitive failure', '8f900000-0000-4000-8000-000000000013',1);
 v_review_failed:=(v_result->>'review_id')::uuid;
 perform set_config('request.jwt.claim.sub','8f900000-0000-4000-8000-000000000009',true);
 perform public.admin_decide_refund(v_review_failed,true);
 perform set_config('request.jwt.claim.sub','8f900000-0000-4000-8000-000000000008',true);
 select amount_minor/100.0 into strict v_second from payments.refund_allocation_plans where review_id=v_review_failed;
 perform set_config('request.jwt.claim.role','service_role',true);
 execute 'set local role service_role';
 v_refund:=public.claim_payment_refund(v_tx,v_second,'synthetic failure',
   'admin-partial-'||v_review_failed::text,'8f900000-0000-4000-8000-000000000008');
 v_failed_id:=(v_refund->>'refund_id')::uuid;
 perform public.complete_payment_refund(v_failed_id,'failed',null,'mock-provider-decline',
   '{"fixture":"definitive_failure"}'::jsonb);
 execute 'reset role';
 perform set_config('request.jwt.claim.role','authenticated',true);
 if (select state from payments.refund_allocation_units where review_id=v_review_failed)<>'released' or
    exists(select from payments.refund_financial_adjustments where refund_id=v_failed_id) then
   raise exception 'definitive provider failure did not release its reservation without adjustment'; end if;

 v_result:=public.admin_request_moyasar_refund_allocation(v_order,
   jsonb_build_array(jsonb_build_object('order_item_id',v_item,'quantity',1,'return_confirmed',false)),
   false,'synthetic unknown and recovery', '8f900000-0000-4000-8000-000000000014',1);
 v_review_unknown:=(v_result->>'review_id')::uuid;
 perform set_config('request.jwt.claim.sub','8f900000-0000-4000-8000-000000000009',true);
 perform public.admin_decide_refund(v_review_unknown,true);
 perform set_config('request.jwt.claim.sub','8f900000-0000-4000-8000-000000000008',true);
 select amount_minor/100.0 into strict v_second from payments.refund_allocation_plans where review_id=v_review_unknown;
 perform set_config('request.jwt.claim.role','service_role',true);
 execute 'set local role service_role';
 v_refund:=public.claim_payment_refund(v_tx,v_second,'synthetic unknown',
   'admin-partial-'||v_review_unknown::text,'8f900000-0000-4000-8000-000000000008');
 v_unknown_id:=(v_refund->>'refund_id')::uuid;
 perform public.complete_payment_refund(v_unknown_id,'unknown',null,null,
   '{"fixture":"provider_outcome_unknown"}'::jsonb);
 v_repeat:=public.complete_payment_refund(v_unknown_id,'unknown',null,null,
   '{"fixture":"provider_outcome_unknown_duplicate"}'::jsonb);
 if v_repeat->>'status'<>'unknown' then
   raise exception 'duplicate unknown provider callback changed the refund state'; end if;
 v_result:=public.claim_payment_refund(v_tx,v_second,'synthetic unknown',
   'admin-partial-'||v_review_unknown::text,'8f900000-0000-4000-8000-000000000008');
 if (v_result->>'reused')<>'true' or (v_result->>'refund_id')::uuid<>v_unknown_id then
   raise exception 'unknown provider outcome created a second financial submission'; end if;
 execute 'reset role';
 perform set_config('request.jwt.claim.role','authenticated',true);
 if (select state from payments.refund_allocation_units where review_id=v_review_unknown)<>'unknown' then
   raise exception 'unknown provider outcome released refundable units'; end if;
 begin
   perform public.admin_request_moyasar_refund_allocation(v_order,
     jsonb_build_array(jsonb_build_object('order_item_id',v_item,'quantity',1,'return_confirmed',false)),
     false,'must block while unknown', '8f900000-0000-4000-8000-000000000015',1);
   raise exception 'new allocation bypassed unresolved unknown refund';
 exception when sqlstate 'PT409' then null; end;
 perform set_config('request.jwt.claim.role','service_role',true);
 execute 'set local role service_role';
 v_result:=public.complete_payment_refund(v_unknown_id,'succeeded',v_second,
   'mock-provider-refund-3','{"fixture":"recovered_confirmed_success"}'::jsonb);
 v_repeat:=public.complete_payment_refund(v_unknown_id,'succeeded',v_second,
   'mock-provider-refund-3','{"fixture":"repeated_confirmed_success"}'::jsonb);
 if v_repeat->>'status'<>'succeeded' then
   raise exception 'duplicate success callback did not return the existing success'; end if;
 execute 'reset role';
 perform set_config('request.jwt.claim.role','authenticated',true);
 v_result:=public.admin_apply_moyasar_refund_effects(v_unknown_id);
 v_repeat:=public.admin_apply_moyasar_refund_effects(v_unknown_id);
 select payments.to_minor(t.amount,t.currency_code) into strict v_captured_minor
 from payments.payment_transactions t where t.id=v_tx;
 select coalesce(sum(payments.to_minor(f.confirmed_amount,f.currency_code)),0)::bigint
 into v_confirmed_minor from payments.payment_refunds f
 where f.payment_transaction_id=v_tx and f.status='succeeded';
 select coalesce(sum(a.amount_minor),0)::bigint into v_adjusted
 from payments.refund_financial_adjustments a where a.order_id=v_order;
 select coalesce(sum(a.vat_minor),0)::bigint into v_adjusted_vat
 from payments.refund_financial_adjustments a where a.order_id=v_order;
 select (s.snapshot->>'vat_minor')::bigint into strict v_snapshot_vat
 from payments.moyasar_order_refund_snapshots s where s.order_id=v_order;
 select coalesce(jsonb_agg(jsonb_build_object(
   'refund_id',f.id,'status',f.status,
   'requested_minor',payments.to_minor(f.requested_amount,f.currency_code),
   'confirmed_minor',case when f.confirmed_amount is null then null
     else payments.to_minor(f.confirmed_amount,f.currency_code) end,
   'adjustment_minor',coalesce(adjustments.amount_minor,0))), '[]'::jsonb)
 into v_refund_rows from payments.payment_refunds f
 left join lateral (select sum(x.amount_minor)::bigint amount_minor
   from payments.refund_financial_adjustments x where x.refund_id=f.id) adjustments on true
 where f.payment_transaction_id=v_tx;
 raise notice 'REFUND_DIAGNOSTIC effects_status=%, refund_status=%, captured_minor=%, confirmed_minor=%, adjustment_minor=%, refunds=%',
   v_result->>'status',(select status from payments.payment_refunds where id=v_unknown_id),
   v_captured_minor,v_confirmed_minor,v_adjusted,v_refund_rows;
 if v_result->>'status'<>'complete' or v_repeat->>'status'<>'complete' or
    v_repeat->>'reused'<>'true' or
    (select status from payments.payment_refunds where id=v_unknown_id)<>'succeeded' or
    (select count(*) from payments.payment_refunds where payment_transaction_id=v_tx and status='succeeded')<>2 or
    v_adjusted<>v_captured_minor or
    (select count(*) from payments.refund_financial_adjustments where refund_id=v_unknown_id)<>1 or
    (select count(*) from payments.refund_allocation_effects where refund_id=v_unknown_id)<>1 or
    (select count(*) from payments.refund_allocation_inventory_effects where refund_id=v_unknown_id)<>1 or
    (select count(*) from payments.refund_allocation_loyalty_effects where refund_id=v_unknown_id)<>1 then
   raise exception 'unknown recovery did not settle exactly once to the captured amount'; end if;
 v_preview:=public.admin_moyasar_refund_preview(v_order);
 v_report:=public.admin_payment_report(now()-interval '1 day',now()+interval '1 day',
   (select branch_id from orders.orders where id=v_order),null,null,v_tx::text,0);
 if (v_preview->>'remaining_minor')::bigint<>0 or
    (v_preview->'lines'->0->>'available_units')::integer<>0 or
    (select status from payments.payment_transactions where id=v_tx)<>'refunded' or
    v_adjusted_vat<>v_snapshot_vat or
    jsonb_array_length(v_report->'rows')<>1 or
    (v_report#>>'{rows,0,amount_minor}')::bigint<>v_captured_minor or
    (v_report#>>'{rows,0,refunded_minor}')::bigint<>v_captured_minor then
   raise exception 'final successful partials did not exhaust refundable amount and quantity'; end if;
 begin
   update payments.refund_financial_adjustments set amount_minor=amount_minor+1 where refund_id=v_refund_id;
   raise exception 'immutable financial adjustment accepted mutation';
 exception when object_not_in_prerequisite_state then null; end;
 raise notice 'PASS: item allocation, duplicate requests, maker-checker, pending/failed/unknown recovery, exact ledger and remaining limits';
end;
$provider_success$;

rollback;
