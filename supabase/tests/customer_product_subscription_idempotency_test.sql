-- Idempotent customer recurring schedule creation is owner scoped and atomic.
-- All synthetic data rolls back; never use this contract against linked Supabase.
\set ON_ERROR_STOP on
begin;
insert into auth.users(id, email) values
  ('ab140000-0000-4000-8000-000000000001', 'schedule-idempotency@test.local');
insert into catalog.categories(id,name_ar,name_en,slug) values
  ('ab140000-0000-4000-8000-000000000010','اختبار','Schedule test','schedule-idem-test');
insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,base_price,is_active) values
  ('ab140000-0000-4000-8000-000000000011','ab140000-0000-4000-8000-000000000010','SCHEDULE-IDEM','schedule-idem-product','منتج','Test product',10,true);
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active) values
  ('ab140000-0000-4000-8000-000000000020','00000000-0000-4000-8000-000000000001','SCHEDULE_IDEM','فرع اختبار','Schedule test branch','Fixture',true);
set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub','ab140000-0000-4000-8000-000000000001','role','authenticated','aud','authenticated')::text,true);
select set_config('request.jwt.claim.sub','ab140000-0000-4000-8000-000000000001',true);
do $$
declare
  v_payload jsonb := jsonb_build_object(
    'name','Weekly test','branch_id','ab140000-0000-4000-8000-000000000020',
    'recurrence_type','daily','interval_value',1,'start_date',current_date::text,
    'first_run_at',(now()+interval '2 days')::text,'fulfillment_type','pickup',
    'items',jsonb_build_array(jsonb_build_object('product_id','ab140000-0000-4000-8000-000000000011','quantity',2)));
  v_first uuid;
  v_retry uuid;
  v_count integer;
  v_rejected boolean := false;
begin
  v_payload := v_payload || jsonb_build_object('idempotency_key','customer-schedule-intent-1');
  v_first := public.create_customer_product_subscription(v_payload);
  v_retry := public.create_customer_product_subscription(v_payload);
  if v_first <> v_retry then raise exception 'FAIL: retry created a second schedule'; end if;
  select count(*) into v_count from subscriptions.customer_product_subscriptions
   where user_id = auth.uid() and idempotency_key = 'customer-schedule-intent-1';
  if v_count <> 1 then raise exception 'FAIL: idempotency key was not unique per customer'; end if;
  if (select count(*) from subscriptions.customer_product_subscription_items where subscription_id = v_first) <> 1 then
    raise exception 'FAIL: retry duplicated schedule items';
  end if;
  begin
    perform public.create_customer_product_subscription(
      jsonb_set(v_payload,'{name}','"Changed schedule"'::jsonb));
  exception when unique_violation then v_rejected := true;
  end;
  if not v_rejected then raise exception 'FAIL: payload changed under an existing idempotency key'; end if;
  if (select name from subscriptions.customer_product_subscriptions where id = v_first) <> 'Weekly test' then
    raise exception 'FAIL: conflicting retry altered the original schedule';
  end if;
end
$$;
reset role;
rollback;

