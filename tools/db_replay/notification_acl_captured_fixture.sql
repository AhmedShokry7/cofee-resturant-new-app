-- Isolated replay only: captured hosted RPC ACLs expected by 20261208115335.
-- The historical clean-install sequence leaves these service grants absent.
grant execute on function public.admin_push_health() to service_role;
grant execute on function public.admin_notification_metrics() to service_role;
grant execute on function public.admin_notifications_filtered(
  text,text,boolean,text,integer,integer,text,timestamptz,timestamptz)
  to service_role;
revoke all on function public.admin_push_health() from anon;
grant execute on function public.admin_push_health() to authenticated;
