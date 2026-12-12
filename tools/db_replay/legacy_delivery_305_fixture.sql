-- Isolated replay only: migration 305 captured a hosted two-argument RPC
-- that migration 301 does not create on a clean install. This service-only
-- compatibility wrapper models that captured object for the 305 postflight.
create function public.admin_delivery_set_status(uuid,text)
returns jsonb language sql security definer set search_path = ''
as $fn$
  select public.admin_delivery_set_status($1,$2,null::text)
$fn$;
revoke all on function public.admin_delivery_set_status(uuid,text)
  from public,anon,authenticated;
grant execute on function public.admin_delivery_set_status(uuid,text)
  to service_role;
