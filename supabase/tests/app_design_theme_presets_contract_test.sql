-- Read-only catalog checks. Run only against an isolated database after
-- applying 304_app_design_theme_presets.sql; this file does not modify data.
\set ON_ERROR_STOP on

select case
  when coalesce((
    select c.relrowsecurity
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'core'
       and c.relname = 'app_design_theme_presets'
  ), false)
   and not has_table_privilege(
     'authenticated', 'core.app_design_theme_presets', 'SELECT'
   )
   and not has_table_privilege(
     'anon', 'core.app_design_theme_presets', 'SELECT'
   )
  then 'PASS'
  else 'FAIL: theme preset table must have RLS and no direct client reads'
end as theme_preset_table_boundary;

select case
  when has_function_privilege(
         'authenticated',
         'public.admin_list_app_design_theme_presets()', 'EXECUTE'
       )
   and has_function_privilege(
         'authenticated',
         'public.admin_save_app_design_theme_preset(uuid,text,jsonb)', 'EXECUTE'
       )
   and has_function_privilege(
         'authenticated',
         'public.admin_delete_app_design_theme_preset(uuid)', 'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.admin_list_app_design_theme_presets()', 'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.admin_save_app_design_theme_preset(uuid,text,jsonb)', 'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.admin_delete_app_design_theme_preset(uuid)', 'EXECUTE'
       )
  then 'PASS'
  else 'FAIL: Theme Studio RPC execute grants are too broad or unavailable'
end as theme_preset_rpc_grants;

select case
  when (
    select count(*) = 3
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.proname in (
         'admin_list_app_design_theme_presets',
         'admin_save_app_design_theme_preset',
         'admin_delete_app_design_theme_preset'
       )
       and p.prosecdef
       and coalesce(array_to_string(p.proconfig, ','), '') ilike '%search_path=""%'
  )
   and pg_get_functiondef(
         'public.admin_save_app_design_theme_preset(uuid,text,jsonb)'::regprocedure
       ) ilike '%identity.has_permission(''design.edit'')%'
   and pg_get_functiondef(
         'public.admin_save_app_design_theme_preset(uuid,text,jsonb)'::regprocedure
       ) ilike '%core.app_design_is_valid%'
   and pg_get_functiondef(
         'public.admin_save_app_design_theme_preset(uuid,text,jsonb)'::regprocedure
       ) ilike '%identity.audit%'
  then 'PASS'
  else 'FAIL: RPCs must pin search_path, authorize, validate, and audit writes'
end as theme_preset_rpc_contract;
