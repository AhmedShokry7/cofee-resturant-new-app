-- Regression for the deployed pickup-slot ambiguity that also made
-- available_pickup_days return HTTP 400 from Checkout.
-- Uses a synthetic branch and rolls all fixture rows back.
\set ON_ERROR_STOP on
begin;

do $$
declare
  v_branch uuid := 'd51f0000-0000-4000-8000-000000000001';
  v_service_date date := (now() at time zone 'Asia/Riyadh')::date + 1;
  v_weekday smallint;
  v_day_count integer;
  v_slot_count integer;
begin
  v_weekday := extract(dow from v_service_date)::smallint;

  insert into core.branches (
    id, brand_id, code, name_ar, name_en, address, is_active, settings, time_zone
  ) values (
    v_branch, '00000000-0000-4000-8000-000000000001',
    'PICKUP-SLOTS-REGRESSION-TEST', 'فرع اختبار الجدولة',
    'Pickup Scheduling Regression Test', 'TEST ONLY', true, '{}'::jsonb,
    'Asia/Riyadh'
  );

  insert into core.branch_pickup_windows (
    branch_id, weekday, opens_at, closes_at, slot_minutes, capacity,
    prep_minutes, enabled
  ) values (
    v_branch, v_weekday, '00:00', '01:00', 15, 4, 0, true
  );

  select count(*) into v_slot_count
    from public.available_pickup_slots(v_branch, v_service_date);
  if v_slot_count = 0 then
    raise exception 'FAIL: expected an available slot for the test branch';
  end if;

  select count(*) into v_day_count
    from public.available_pickup_days(v_branch, v_service_date, 1);
  if v_day_count <> 1 then
    raise exception 'FAIL: expected one pickup day, got %', v_day_count;
  end if;
end;
$$;

select 'PASS: pickup days and slots resolve without ambiguous slot_start' as result;
rollback;
