-- Keep app_settings read-only to API roles. Sensitive operational settings and
-- protected design values must be changed through purpose-specific RPCs.
-- Customer clients retain SELECT, with settings_public_read limiting rows to
-- is_public = true. SECURITY DEFINER RPCs continue to perform authorized
-- writes without granting broad direct table access to staff.

drop policy if exists settings_admin_write on core.app_settings;

revoke all privileges on table core.app_settings
  from public, anon, authenticated;
grant select on table core.app_settings to anon, authenticated;

-- Published customer designs are read through the public security-invoker
-- bridge while customers are signed in too; its base-table RLS still applies.
revoke all privileges on table public.app_settings
  from public, anon, authenticated;
grant select on table public.app_settings to authenticated;
grant select on table public.app_settings to anon;
