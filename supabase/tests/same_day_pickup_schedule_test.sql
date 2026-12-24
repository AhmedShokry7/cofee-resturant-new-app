-- Isolated rollback-only scheduling regression; never run against production.
\set ON_ERROR_STOP on
begin;
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,opens_at,closes_at,time_zone)
values('adc00000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001',
 'PICKUP_TODAY_TEST','اختبار','Pickup today test','TEST ONLY',true,'00:00','23:59','Asia/Riyadh');

create temporary table pickup_probe(branch_id uuid,fulfillment_type text,scheduled_pickup_at timestamptz);
create trigger pickup_probe_guard before insert or update on pickup_probe for each row execute function orders.reserve_pickup_capacity();

do $$
declare branch constant uuid := 'adc00000-0000-4000-8000-000000000001';
 today date := (now() at time zone 'Asia/Riyadh')::date;
 first_slot timestamptz; payload jsonb; count_slots integer; i integer;
begin
 -- General opening hours alone are not customer-bookable pickup windows.
 if exists(select 1 from public.available_pickup_slots(branch,today)) then raise exception 'FAIL: invented pickup windows'; end if;
 insert into core.branch_pickup_windows(branch_id,weekday,opens_at,closes_at,enabled) values(branch,extract(dow from today)::integer,'00:00','23:59',true);
 select count(*),min(slot_start) into count_slots,first_slot from public.available_pickup_slots(branch,today);
 if count_slots=0 then raise exception 'FAIL: configured pickup window produced no slots'; end if;
 if exists(select 1 from public.available_pickup_slots(branch,today+1)) then raise exception 'FAIL: tomorrow exposed'; end if;
 if exists(select 1 from public.available_pickup_slots(branch,today-1)) then raise exception 'FAIL: yesterday exposed'; end if;
 if exists(select 1 from public.available_pickup_days(branch,today+10,14) d where d.service_date<>today) then raise exception 'FAIL: future day exposed'; end if;
 payload:=public.pickup_schedule_today(branch);
 if (payload->>'service_date')::date<>today or jsonb_array_length(payload->'slots')<>count_slots then raise exception 'FAIL: inconsistent today response'; end if;
 -- Today's reservation succeeds, a fabricated future reservation is rejected.
 insert into pickup_probe values(branch,'pickup',first_slot);
 if (select occupied from orders.pickup_slot_capacity where branch_id=branch and slot_start=first_slot)<>1 then raise exception 'FAIL: not reserved'; end if;
 begin
   insert into pickup_probe values(branch,'pickup',first_slot+interval '1 day');
   raise exception 'FAIL: tomorrow reservation accepted';
 exception when raise_exception then
   if sqlerrm<>'pickup must be scheduled for today' then raise; end if;
 end;
 for i in 2..8 loop insert into pickup_probe values(branch,'pickup',first_slot); end loop;
 if exists(select 1 from public.available_pickup_slots(branch,today) s where s.slot_start=first_slot) then raise exception 'FAIL: full slot exposed'; end if;
 begin
   insert into pickup_probe values(branch,'pickup',first_slot);
   raise exception 'FAIL: full slot accepted';
 exception when raise_exception then
   if sqlerrm not in ('pickup slot unavailable','pickup slot full') then raise; end if;
 end;
 -- Explicit closures and weekly configuration override general opening hours.
 insert into core.branch_pickup_exceptions(branch_id,exception_date,closed) values(branch,today,true);
 if exists(select 1 from public.available_pickup_slots(branch,today)) then raise exception 'FAIL: closed exception ignored'; end if;
 delete from core.branch_pickup_exceptions where branch_id=branch;
 update core.branch_pickup_windows set enabled=false where branch_id=branch;
 if exists(select 1 from public.available_pickup_slots(branch,today)) then raise exception 'FAIL: disabled weekly day ignored'; end if;
 update core.branch_pickup_windows set enabled=true,capacity=1 where branch_id=branch;
 if not exists(select 1 from public.available_pickup_slots(branch,today)) then raise exception 'FAIL: explicit weekly schedule unavailable'; end if;
 update core.branch_pickup_windows set weekday=mod(extract(dow from today)::integer+1,7) where branch_id=branch;
 if exists(select 1 from public.available_pickup_slots(branch,today)) then raise exception 'FAIL: missing configured weekday fell back to branch hours'; end if;
 update core.branches set is_active=false where id=branch;
 if exists(select 1 from public.available_pickup_slots(branch,today)) then raise exception 'FAIL: inactive branch exposed'; end if;
 raise notice 'PASS: same-day configured windows, timezone payload, closures, weekly overrides and capacity';
end $$;
rollback;
