-- Runtime boundary contract for trusted customer quotas.
-- Uses synthetic identities/counters and rolls every fixture back.
\set ON_ERROR_STOP on

begin;

insert into auth.users (id, email, email_confirmed_at, phone, phone_confirmed_at)
values (
  'd6100000-0000-4000-8000-000000000001',
  'trusted-rate-limit-runtime@example.invalid',
  now(),
  '+966500000099',now()
);

insert into identity.profiles (id, full_name, email, phone, phone_verified_at, contact_phone)
values (
  'd6100000-0000-4000-8000-000000000001',
  'Rate Limit Runtime Test',
  'trusted-rate-limit-runtime@example.invalid',
  '+966500000099',
  now(),
  '+966500000099'
)
on conflict (id) do update
  set phone = excluded.phone,
      phone_verified_at = excluded.phone_verified_at,
      contact_phone = excluded.contact_phone;

insert into core.branches (id, brand_id, code, name_ar, name_en, address)
values (
  'd6100000-0000-4000-8000-000000000002',
  '00000000-0000-4000-8000-000000000001',
  'RATE_LIMIT_RUNTIME',
  'فرع اختبار الحد',
  'Rate Limit Runtime',
  'Synthetic fixture'
);

insert into public.rate_limit_counters
  (user_id, endpoint, count, window_start, expires_at)
values
  ('d6100000-0000-4000-8000-000000000001', 'db:place_order', 10, now(), now() + interval '1 hour'),
  ('d6100000-0000-4000-8000-000000000001', 'db:replace_cart', 60, now(), now() + interval '1 hour'),
  ('d6100000-0000-4000-8000-000000000001', 'db:coupon_validation', 28, now(), now() + interval '1 hour');

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d6100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $test$
declare
  v_denied boolean;
  v_reason text;
begin
  select reason_code into v_reason
    from public.validate_coupon('SYNTHETIC-NOT-FOUND', 1, null);
  if v_reason <> 'not_found' then
    raise exception 'FAIL: validate_coupon caller contract returned %, expected not_found', v_reason;
  end if;

  select reason_code into v_reason
    from public.validate_coupon_for_cart(
      'd6100000-0000-4000-8000-000000000002',
      'SYNTHETIC-NOT-FOUND',
      '[]'::jsonb, 0
    );
  if v_reason <> 'not_found' then
    raise exception 'FAIL: validate_coupon_for_cart caller contract returned %, expected not_found', v_reason;
  end if;

  v_denied := false;
  begin
    perform * from orders.replace_customer_cart(null, '[]'::jsonb);
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'rate_limit_exceeded' then raise; end if;
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: replace_cart accepted a request beyond its trusted quota';
  end if;

  v_denied := false;
  begin
    perform * from orders.place_order(
      null, 'trusted-rate-limit-old-order', 'pickup', null, null, null, null
    );
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'rate_limit_exceeded' then raise; end if;
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: place_order accepted a request beyond its trusted quota';
  end if;

  v_denied := false;
  begin
    perform * from orders.place_order_with_lines(
      null, '[]'::jsonb, 'trusted-rate-limit-lines-order', 'pickup',
      null, null, null, null
    );
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'rate_limit_exceeded' then raise; end if;
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: place_order_with_lines accepted a request beyond its trusted quota';
  end if;

  v_denied := false;
  begin
    perform * from public.validate_coupon('SYNTHETIC', 1, null);
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'rate_limit_exceeded' then raise; end if;
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: validate_coupon accepted a request beyond its trusted quota';
  end if;

  v_denied := false;
  begin
    perform * from public.validate_coupon_for_cart(null, 'SYNTHETIC', '[]'::jsonb, 0);
  exception when sqlstate 'P0001' then
    if sqlerrm <> 'rate_limit_exceeded' then raise; end if;
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: validate_coupon_for_cart accepted a request beyond its trusted quota';
  end if;
end;
$test$;

-- Anonymous PostgREST callers cannot invoke the public coupon boundary.
set local role anon;
select set_config('request.jwt.claims', '{"role":"anon","aud":"anon"}', true);
select set_config('request.jwt.claim.role', 'anon', true);

do $test$
declare
  v_denied boolean := false;
begin
  begin
    perform * from public.validate_coupon('SYNTHETIC', 1, null);
  exception when insufficient_privilege then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: anonymous caller invoked coupon validation';
  end if;
end;
$test$;

reset role;

do $assert$
declare
  v_count bigint;
begin
  select count into v_count
    from public.rate_limit_counters
   where user_id = 'd6100000-0000-4000-8000-000000000001'
     and endpoint = 'db:place_order';
  if v_count <> 10 then
    raise exception 'FAIL: rejected order attempts changed the counter; expected 10, got %', v_count;
  end if;

  select count into v_count
    from public.rate_limit_counters
   where user_id = 'd6100000-0000-4000-8000-000000000001'
     and endpoint = 'db:replace_cart';
  if v_count <> 60 then
    raise exception 'FAIL: cart quota did not include the allowed coupon-cart update; expected 60, got %', v_count;
  end if;

  select count into v_count
    from public.rate_limit_counters
   where user_id = 'd6100000-0000-4000-8000-000000000001'
     and endpoint = 'db:coupon_validation';
  if v_count <> 30 then
    raise exception 'FAIL: coupon quota did not count allowed validation calls or rolled back rejected ones; expected 30, got %', v_count;
  end if;
end;
$assert$;

rollback;
