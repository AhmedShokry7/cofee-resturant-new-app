begin;

-- One private source for availability and reservation. Only admin-configured
-- pickup windows/dated overrides are bookable. General branch hours are not
-- pickup windows; disabled/missing weekdays remain unavailable.
create or replace function core.pickup_windows_for_date(p_branch uuid, p_date date)
returns table(local_open timestamp, local_close timestamp, slot_minutes integer,
              capacity integer, prep_minutes integer)
language plpgsql stable security definer set search_path = '' as $$
declare b core.branches%rowtype; e core.branch_pickup_exceptions%rowtype; prep integer := 15;
begin
 select * into b from core.branches where id=p_branch and is_active;
 if not found or p_date is distinct from (now() at time zone b.time_zone)::date then return; end if;
 if coalesce(b.settings->>'prep_minutes','') ~ '^[0-9]{1,3}$' then
   prep := least((b.settings->>'prep_minutes')::integer,480);
 end if;
 select * into e from core.branch_pickup_exceptions where branch_id=p_branch and exception_date=p_date;
 if found then
   if e.closed then return; end if;
   return query select p_date+e.opens_at,p_date+e.closes_at,
      coalesce(e.slot_minutes,15)::integer,coalesce(e.capacity,8)::integer,prep;
 elsif exists(select 1 from core.branch_pickup_windows w where w.branch_id=p_branch) then
   return query select p_date+w.opens_at,p_date+w.closes_at,
     w.slot_minutes::integer,w.capacity::integer,w.prep_minutes::integer
   from core.branch_pickup_windows w
   where w.branch_id=p_branch and w.weekday=extract(dow from p_date)::integer and w.enabled;

 end if;
end $$;
revoke all on function core.pickup_windows_for_date(uuid,date) from public,anon,authenticated;

create or replace function public.available_pickup_slots(p_branch uuid, p_date date)
returns table(slot_start timestamptz, remaining integer)
language plpgsql stable security definer set search_path = '' as $$
declare tz text; w record; local_slot timestamp; instant timestamptz;
begin
 select b.time_zone into tz from core.branches b where b.id=p_branch and b.is_active;
 if tz is null or p_date is distinct from (now() at time zone tz)::date then return; end if;
 for w in select * from core.pickup_windows_for_date(p_branch,p_date) loop
   local_slot := w.local_open;
   while local_slot+make_interval(mins=>w.prep_minutes) <= w.local_close loop
     instant := local_slot at time zone tz;
     if local_slot::date=p_date and instant>=now()+make_interval(mins=>w.prep_minutes) then
       slot_start := instant;
       select greatest(w.capacity-coalesce(pc.occupied,0),0) into remaining
       from orders.pickup_slot_capacity pc where pc.branch_id=p_branch and pc.slot_start=instant;
       if not found then remaining:=w.capacity; end if;
       if remaining>0 then return next; end if;
     end if;
     local_slot := local_slot+make_interval(mins=>w.slot_minutes);
   end loop;
 end loop;
end $$;

create or replace function public.available_pickup_days(p_branch uuid,p_start date,p_days integer default 14)
returns table(service_date date)
language plpgsql stable security definer set search_path = '' as $$
declare today date;
begin
 if p_days is null or p_days<1 or p_days>31 then raise exception 'invalid pickup day range'; end if;
 select (now() at time zone b.time_zone)::date into today from core.branches b where b.id=p_branch and b.is_active;
 if today is not null and exists(select 1 from public.available_pickup_slots(p_branch,today)) then
   return query select today;
 end if;
end $$;

-- Calendar bounds and labels come from the branch timezone, independent of
-- the phone timezone. A single response cannot mix days across midnight.
create or replace function public.pickup_schedule_today(p_branch uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare tz text; today date;
begin
 select b.time_zone into tz from core.branches b where b.id=p_branch and b.is_active;
 if tz is null then raise exception 'branch unavailable'; end if;
 today := (now() at time zone tz)::date;
 return jsonb_build_object('service_date',today,
   'day_starts_at',today::timestamp at time zone tz,
   'day_ends_at',(today+1)::timestamp at time zone tz,
   'slots',coalesce((select jsonb_agg(jsonb_build_object(
       'slot_start',s.slot_start,'local_start',s.slot_start at time zone tz,'remaining',s.remaining)
       order by s.slot_start) from public.available_pickup_slots(p_branch,today) s),'[]'::jsonb));
end $$;
revoke all on function public.pickup_schedule_today(uuid) from public,anon,authenticated;
grant execute on function public.pickup_schedule_today(uuid) to authenticated,service_role;

create or replace function orders.reserve_pickup_capacity()
returns trigger language plpgsql security definer set search_path = '' as $$
declare tz text; local_slot timestamp; cap integer; used integer;
begin
 if tg_op='UPDATE' then
   if old.scheduled_pickup_at is not distinct from new.scheduled_pickup_at then return new; end if;
   if old.scheduled_pickup_at is not null then raise exception 'pickup schedule cannot be changed after order creation'; end if;
 end if;
 if new.fulfillment_type<>'pickup' or new.scheduled_pickup_at is null then return new; end if;
 select b.time_zone into tz from core.branches b where b.id=new.branch_id and b.is_active;
 if tz is null then raise exception 'branch unavailable'; end if;
 local_slot := new.scheduled_pickup_at at time zone tz;
 if local_slot::date <> (now() at time zone tz)::date then raise exception 'pickup must be scheduled for today'; end if;
 if new.scheduled_pickup_at<=now() then raise exception 'pickup slot is in the past'; end if;
 select w.capacity into cap from core.pickup_windows_for_date(new.branch_id,local_slot::date) w
 where local_slot>=w.local_open and local_slot<w.local_close
   and local_slot+make_interval(mins=>w.prep_minutes)<=w.local_close
   and mod(extract(epoch from (local_slot-w.local_open))::numeric,w.slot_minutes*60)=0
 order by w.local_open limit 1;
 if cap is null then raise exception 'invalid pickup slot'; end if;
 if not exists(select 1 from public.available_pickup_slots(new.branch_id,local_slot::date) s where s.slot_start=new.scheduled_pickup_at) then
   raise exception 'pickup slot unavailable';
 end if;
 insert into orders.pickup_slot_capacity(branch_id,slot_start,occupied) values(new.branch_id,new.scheduled_pickup_at,1)
 on conflict(branch_id,slot_start) do update set occupied=orders.pickup_slot_capacity.occupied+1
 where orders.pickup_slot_capacity.occupied<cap returning occupied into used;
 if used is null then raise exception 'pickup slot full'; end if;
 return new;
end $$;
notify pgrst,'reload schema';
commit;
