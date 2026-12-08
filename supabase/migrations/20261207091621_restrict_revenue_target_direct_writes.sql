-- Keep company-wide revenue target changes behind the scope-checking RPC.
-- `core` is exposed by the recorded PostgREST gateway check in 031, and
-- authenticated has direct DML grants from 030. This restrictive policy
-- composes with settings_admin_write without changing access to other keys.
-- SECURITY DEFINER public.admin_set_revenue_target retains the checked path.
drop policy if exists revenue_target_rpc_only on core.app_settings;
create policy revenue_target_rpc_only on core.app_settings
  as restrictive for all to authenticated
  using (key <> 'monthly_revenue_target')
  with check (key <> 'monthly_revenue_target');
