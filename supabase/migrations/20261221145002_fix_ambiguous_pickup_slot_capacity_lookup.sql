-- The function's OUT parameter `slot_start` conflicts with the capacity table
-- column of the same name in PL/pgSQL. Keep the calculated slot in a local
-- variable and qualify every capacity table reference.
create or replace function public.available_pickup_slots(p_branch uuid,p_date date)
returns table(slot_start timestamptz,remaining integer)
language plpgsql stable security definer set search_path='' as $$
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
end $$;
