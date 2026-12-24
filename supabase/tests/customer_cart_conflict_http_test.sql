-- A stale cart must return once to PostgREST, never native 40001, which
-- PostgREST 14 interprets as an indefinitely retryable transaction.
\set ON_ERROR_STOP on
begin;

insert into auth.users(id,email,email_confirmed_at) values
 ('1f100000-0000-4000-8000-000000000001','http-conflict@test.local',now());
insert into identity.profiles(id,full_name,email,contact_phone) values
 ('1f100000-0000-4000-8000-000000000001','HTTP Conflict Test',
  'http-conflict@test.local','+966500000001')
 on conflict(id) do update set full_name=excluded.full_name,
  contact_phone=excluded.contact_phone;
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active) values
 ('1f100000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001',
  'HTTP_CONFLICT_TEST','اختبار','HTTP Conflict','TEST ONLY',true);
insert into orders.carts(id,user_id,branch_id) values
 ('1f100000-0000-4000-8000-000000000003','1f100000-0000-4000-8000-000000000001',
  '1f100000-0000-4000-8000-000000000002');
select set_config('request.jwt.claim.sub','1f100000-0000-4000-8000-000000000001',true);

create function pg_temp.expect_http_conflict(statement text) returns void
language plpgsql as $$
declare response_message text; response_detail text;
begin
  begin
    execute statement;
    raise exception 'FAIL: conflicting operation was accepted: %',statement;
  exception when sqlstate 'PGRST' then
    get stacked diagnostics response_message=message_text, response_detail=pg_exception_detail;
    if response_message::jsonb->>'code' is distinct from '40001'
       or response_detail::jsonb->>'status' is distinct from '409'
       or response_message::jsonb->>'message' not in
          ('cart_revision_conflict','cart_revision_required') then
      raise exception 'FAIL: unexpected conflict envelope: % / %',response_message,response_detail;
    end if;
  end;
end;
$$;

do $$
declare
  branch constant uuid := '1f100000-0000-4000-8000-000000000002';
  changed constant jsonb := '[{"product_id":"1f100000-0000-4000-8000-000000000004","quantity":1,"note":"","option_value_ids":[]}]';
  target text;
begin
  perform pg_temp.expect_http_conflict(format(
    'select * from public.validate_coupon_for_cart(%L,''WELCOME'',''[]'',null)',branch));
  perform pg_temp.expect_http_conflict(format(
    'select * from public.validate_coupon_for_cart(%L,''WELCOME'',''[]'',999)',branch));
  perform pg_temp.expect_http_conflict(format(
    'select * from public.quote_checkout(%L,%L::jsonb,''pickup'',null,null,null,null)',branch,changed));
  perform pg_temp.expect_http_conflict(format(
    'select * from public.quote_checkout(%L,%L::jsonb,''pickup'',null,null,null)',branch,changed));
  perform pg_temp.expect_http_conflict(format(
    'select * from public.quote_checkout_legacy(%L,%L::jsonb,''pickup'',null,null,null)',branch,changed));
  perform pg_temp.expect_http_conflict(format(
    'select * from public.place_order_with_quote(%L,%L::jsonb,''http-conflict'',''pickup'',1,null,null,null,null,null)',branch,changed));
  perform pg_temp.expect_http_conflict(format(
    'select * from public.place_order_with_quote(%L,%L::jsonb,''http-conflict'',''pickup'',1,null,null,null,null,null,null)',branch,changed));
  if exists(select 1 from orders.orders where user_id='1f100000-0000-4000-8000-000000000001') then
    raise exception 'FAIL: a rejected conflict created an order';
  end if;
  if (select revision from orders.carts where id='1f100000-0000-4000-8000-000000000003')<>0 then
    raise exception 'FAIL: a rejected conflict changed the cart';
  end if;
end;
$$;

select 'PASS: customer conflicts return HTTP 409 once without cart/order changes' as result;
rollback;
