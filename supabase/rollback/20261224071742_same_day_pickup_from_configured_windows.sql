begin;
CREATE OR REPLACE FUNCTION public.available_pickup_slots(p_branch uuid, p_date date)
 RETURNS TABLE(slot_start timestamp with time zone, remaining integer)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_branch core.branches%rowtype;
 v_tz text;
 v_local timestamp;
 v_day smallint;
 v_exc core.branch_pickup_exceptions%rowtype;
 v_open time;
 v_close time;
 v_step integer;
 v_capacity integer;
 v_prep integer;
 v_slot_start timestamptz;
begin
 select * into v_branch
 from core.branches
 where id=p_branch and is_active;
 if not found or p_date < (now() at time zone v_branch.time_zone)::date then
  return;
 end if;

 v_tz:=v_branch.time_zone;
 v_day:=extract(dow from p_date);
 select * into v_exc
 from core.branch_pickup_exceptions
 where branch_id=p_branch and exception_date=p_date;

 if found then
  if v_exc.closed then return; end if;
  v_open:=v_exc.opens_at;
  v_close:=v_exc.closes_at;
  v_step:=coalesce(v_exc.slot_minutes,15);
  v_capacity:=coalesce(v_exc.capacity,8);
  v_prep:=coalesce(nullif(v_branch.settings->>'prep_minutes','')::int,15);
 else
  for v_open,v_close,v_step,v_capacity,v_prep in
   select w.opens_at,w.closes_at,w.slot_minutes,w.capacity,w.prep_minutes
   from core.branch_pickup_windows w
   where w.branch_id=p_branch and w.weekday=v_day and w.enabled
  loop
   v_local:=p_date+v_open;
   while v_local+make_interval(mins=>v_prep)<=p_date+v_close loop
    v_slot_start:=v_local at time zone v_tz;
    if v_slot_start>=now()+make_interval(mins=>v_prep) then
     slot_start:=v_slot_start;
     select greatest(v_capacity-coalesce(pc.occupied,0),0)
       into remaining
       from orders.pickup_slot_capacity pc
      where pc.branch_id=p_branch and pc.slot_start=v_slot_start;
     if not found then remaining:=v_capacity; end if;
     if remaining>0 then return next; end if;
    end if;
    v_local:=v_local+make_interval(mins=>v_step);
   end loop;
  end loop;
  return;
 end if;

 v_local:=p_date+v_open;
 while v_local+make_interval(mins=>v_prep)<=p_date+v_close loop
  v_slot_start:=v_local at time zone v_tz;
  if v_slot_start>=now()+make_interval(mins=>v_prep) then
   slot_start:=v_slot_start;
   select greatest(v_capacity-coalesce(pc.occupied,0),0)
     into remaining
     from orders.pickup_slot_capacity pc
    where pc.branch_id=p_branch and pc.slot_start=v_slot_start;
   if not found then remaining:=v_capacity; end if;
   if remaining>0 then return next; end if;
  end if;
  v_local:=v_local+make_interval(mins=>v_step);
 end loop;
end $function$;
CREATE OR REPLACE FUNCTION public.available_pickup_days(p_branch uuid, p_start date, p_days integer DEFAULT 14)
 RETURNS TABLE(service_date date)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_start date;
begin
 if p_days<1 or p_days>31 then raise exception 'invalid pickup day range'; end if;
 select greatest(p_start,(now() at time zone b.time_zone)::date) into v_start from core.branches b where b.id=p_branch and b.is_active;
 if v_start is null then return; end if;
 return query select day::date from generate_series(v_start,v_start+(p_days-1),interval '1 day') as days(day)
 where exists(select 1 from public.available_pickup_slots(p_branch,day::date));
end $function$;
CREATE OR REPLACE FUNCTION orders.reserve_pickup_capacity()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_tz text; v_local timestamp; v_cap integer; v_prep integer; v_step integer; v_open time; v_close time; v_exception core.branch_pickup_exceptions%rowtype; v_count integer;
begin
 if tg_op='UPDATE' then
  if old.scheduled_pickup_at is not distinct from new.scheduled_pickup_at then return new; end if;
  if old.scheduled_pickup_at is not null then raise exception 'pickup schedule cannot be changed after order creation'; end if;
 end if;
 if new.fulfillment_type<>'pickup' or new.scheduled_pickup_at is null then return new; end if;
 select time_zone into v_tz from core.branches where id=new.branch_id and is_active;
 if v_tz is null then raise exception 'branch unavailable'; end if;
 v_local:=new.scheduled_pickup_at at time zone v_tz;
 if new.scheduled_pickup_at<=now() then raise exception 'pickup slot is in the past'; end if;
 select * into v_exception from core.branch_pickup_exceptions where branch_id=new.branch_id and exception_date=v_local::date;
 if found then
  v_open:=v_exception.opens_at; v_close:=v_exception.closes_at; v_step:=coalesce(v_exception.slot_minutes,15); v_prep:=coalesce((select nullif(settings->>'prep_minutes','')::int from core.branches where id=new.branch_id),15);
  v_cap:=coalesce(v_exception.capacity,8);
 else
  select capacity,slot_minutes,prep_minutes,opens_at,closes_at into v_cap,v_step,v_prep,v_open,v_close from core.branch_pickup_windows where branch_id=new.branch_id and weekday=extract(dow from v_local)::int and enabled and v_local::time>=opens_at and v_local::time<closes_at order by opens_at limit 1;
 end if;
 if v_exception.closed or v_cap is null or v_local::time<v_open or v_local::time>=v_close or v_local::time+make_interval(mins=>v_prep)>v_close or mod(extract(epoch from (v_local::time-v_open))::int,v_step)<>0 then raise exception 'invalid pickup slot'; end if;
 if not exists(select 1 from public.available_pickup_slots(new.branch_id,v_local::date) s where s.slot_start=new.scheduled_pickup_at) then raise exception 'pickup slot unavailable'; end if;
 insert into orders.pickup_slot_capacity(branch_id,slot_start,occupied) values(new.branch_id,new.scheduled_pickup_at,1)
 on conflict(branch_id,slot_start) do update set occupied=orders.pickup_slot_capacity.occupied+1
 where orders.pickup_slot_capacity.occupied<v_cap returning occupied into v_count;
 if v_count is null then raise exception 'pickup slot full'; end if;
 return new;
end $function$;
drop function if exists public.pickup_schedule_today(uuid);
drop function if exists core.pickup_windows_for_date(uuid,date);
notify pgrst,'reload schema';
commit;