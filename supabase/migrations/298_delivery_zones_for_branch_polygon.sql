-- Customer bridge: expose the drawn polygon so the app can tell a polygon zone
-- from the legacy catch-all zone (no geometry at all). Coverage decisions still
-- happen server-side in public.resolve_delivery_zone; this only lists zones.
begin;

drop function if exists public.delivery_zones_for_branch(uuid);

create function public.delivery_zones_for_branch(p_branch_id uuid)
returns table (
  id uuid,
  name_ar text,
  name_en text,
  delivery_fee numeric,
  min_order_amount numeric,
  estimated_minutes integer,
  center_latitude numeric,
  center_longitude numeric,
  radius_km numeric,
  fee_method text,
  fee_per_km numeric,
  max_delivery_fee numeric,
  free_delivery_over numeric,
  polygon jsonb
)
language sql
stable
set search_path = ''
as $fn$
  select dz.id, dz.name_ar, dz.name_en, dz.delivery_fee,
         dz.min_order_amount, dz.estimated_minutes,
         dz.center_latitude, dz.center_longitude, dz.radius_km,
         dz.fee_method, dz.fee_per_km, dz.max_delivery_fee,
         dz.free_delivery_over, dz.polygon
    from core.delivery_zones dz
    join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
   where dzb.branch_id = p_branch_id
     and dz.is_active
   order by dz.delivery_fee, dz.name_en;
$fn$;

revoke all on function public.delivery_zones_for_branch(uuid) from public;
grant execute on function public.delivery_zones_for_branch(uuid)
  to anon, authenticated, service_role;

notify pgrst, 'reload schema';

commit;
