-- Rollback-only contract for serializing a checkout refund against order
-- finalization. An unresolved provider refund must remain non-finalizable.
\set ON_ERROR_STOP on
begin;

insert into auth.users (id, email)
values
  ('8f910000-0000-4000-8000-000000000001', 'moyasar-refund-claim@test.local');

insert into public.moyasar_checkout_intents (
  payment_id, user_id, checkout_payload, checkout_key, amount,
  currency_code, status
)
values
  (
    '8f910000-0000-4000-8000-000000000002',
    '8f910000-0000-4000-8000-000000000001',
    '{}'::jsonb, 'moyasar-refund-claim-1', 10, 'SAR', 'captured'
  ),
  (
    '8f910000-0000-4000-8000-000000000003',
    '8f910000-0000-4000-8000-000000000001',
    '{}'::jsonb, 'moyasar-refund-claim-2', 10, 'SAR', 'captured'
  );

set local role service_role;
select set_config(
  'request.jwt.claims',
  '{"role":"service_role","aud":"service_role"}',
  true
);
select set_config('request.jwt.claim.role', 'service_role', true);

do $service_claim$
begin
  if not public.claim_moyasar_checkout_refund(
       '8f910000-0000-4000-8000-000000000002'
     ) then
    raise exception 'FAIL: first refund claimant did not reserve the captured intent';
  end if;
  if public.claim_moyasar_checkout_refund(
       '8f910000-0000-4000-8000-000000000002'
     ) then
    raise exception 'FAIL: a second refund claimant acquired an existing claim';
  end if;
  if not public.claim_moyasar_checkout_refund(
       '8f910000-0000-4000-8000-000000000003'
     ) then
    raise exception 'FAIL: unresolved refund fixture was not reserved';
  end if;
end
$service_claim$;
reset role;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"8f910000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $finalizer_guard$
declare
  v_message text;
begin
  begin
    perform public.finalize_moyasar_checkout(
      '8f910000-0000-4000-8000-000000000002', null
    );
    raise exception 'FAIL: the finalizer accepted an intent reserved for refund';
  exception
    when SQLSTATE '42501' then
      get stacked diagnostics v_message = message_text;
      if v_message <> 'payment has not been verified' then
        raise exception 'FAIL: refund claim hit the wrong finalizer guard: %', v_message;
      end if;
  end;
  if has_function_privilege(
       'authenticated',
       'public.claim_moyasar_checkout_refund(uuid)',
       'EXECUTE'
     ) or has_function_privilege(
       'authenticated',
       'public.complete_moyasar_checkout_refund(uuid)',
       'EXECUTE'
     ) then
    raise exception 'FAIL: authenticated users can call service-only refund RPCs';
  end if;
end
$finalizer_guard$;
reset role;

do $refund_effects$
begin
  if exists (
    select 1 from orders.orders
     where user_id = '8f910000-0000-4000-8000-000000000001'
  ) or exists (
    select 1 from payments.payment_transactions
     where provider_reference in (
       '8f910000-0000-4000-8000-000000000002',
       '8f910000-0000-4000-8000-000000000003'
     )
  ) then
    raise exception 'FAIL: refund-reserved checkout created an order or transaction';
  end if;
  if (select count(*) from public.moyasar_checkout_intents
       where status = 'refunding'
         and payment_id in (
           '8f910000-0000-4000-8000-000000000002',
           '8f910000-0000-4000-8000-000000000003'
         )) <> 2 then
    raise exception 'FAIL: unresolved refund claims were not retained';
  end if;
end
$refund_effects$;

set local role service_role;
select set_config(
  'request.jwt.claims',
  '{"role":"service_role","aud":"service_role"}',
  true
);
select set_config('request.jwt.claim.role', 'service_role', true);
do $settle$
begin
  if not public.complete_moyasar_checkout_refund(
       '8f910000-0000-4000-8000-000000000002'
     ) or not public.complete_moyasar_checkout_refund(
       '8f910000-0000-4000-8000-000000000002'
     ) then
    raise exception 'FAIL: confirmed refund completion was not idempotent';
  end if;
  if public.claim_moyasar_checkout_refund(
       '8f910000-0000-4000-8000-000000000002'
     ) then
    raise exception 'FAIL: a fully refunded intent was claimable again';
  end if;
end
$settle$;
reset role;

do $settled_state$
begin
  if not exists (
    select 1 from public.moyasar_checkout_intents
     where payment_id = '8f910000-0000-4000-8000-000000000002'
       and status = 'refunded'
       and order_id is null
  ) then
    raise exception 'FAIL: confirmed refund state was not persisted';
  end if;
  if not exists (
    select 1 from public.moyasar_checkout_intents
     where payment_id = '8f910000-0000-4000-8000-000000000003'
       and status = 'refunding'
       and order_id is null
  ) then
    raise exception 'FAIL: uncertain refund state did not remain blocked';
  end if;
end
$settled_state$;

rollback;
