-- Read-only catalog contract. Run with psql against an isolated database
-- after applying 20261206231944_modern_theme_owner_approval.sql.
\set ON_ERROR_STOP on

select case
  when exists (
    select 1
      from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'core'
       and c.relname = 'app_design_versions'
       and t.tgname = 'trg_app_design_modern_owner_approval'
       and not t.tgisinternal
  )
   and pg_get_functiondef(
         'core.enforce_modern_theme_owner_approval()'::regprocedure
       ) ilike '%modern_theme_owner_approval_required%'
   and pg_get_functiondef(
         'core.enforce_modern_theme_owner_approval()'::regprocedure
       ) ilike '%app_design_modern_approval%'
  then 'PASS'
  else 'FAIL: Modern publication is missing its database approval trigger'
end as publish_trigger;

select case
  when has_function_privilege(
         'authenticated',
         'public.admin_set_modern_theme_approval(boolean,text)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.admin_set_modern_theme_approval(boolean,text)',
         'EXECUTE'
       )
  then 'PASS'
  else 'FAIL: owner approval RPC execute grants are too broad or unavailable'
end as approval_rpc_grants;

select case
  when (select prosecdef
          from pg_proc
         where oid = 'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure)
   and pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%r.code = ''owner''%'
   and pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%sm.status = ''active''%'
   and pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%identity.audit%'
   and pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%explicit owner approval note is required%'
  then 'PASS'
  else 'FAIL: approval RPC lacks active-owner authorization, note, or audit'
end as owner_approval_boundary;

select case
  when (
    select count(*) = 3
      from pg_policy p
      join pg_class c on c.oid = p.polrelid
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'core'
       and c.relname = 'app_settings'
       and p.polname in (
         'app_design_protected_insert',
         'app_design_protected_update',
         'app_design_protected_delete'
       )
       and p.polpermissive = false
  )
   and (
    select count(*) = 3
      from pg_policy p
      join pg_class c on c.oid = p.polrelid
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'core'
       and c.relname = 'app_settings'
       and p.polname in (
         'app_design_protected_insert',
         'app_design_protected_update',
         'app_design_protected_delete'
       )
       and coalesce(pg_get_expr(p.polqual, p.polrelid), '') || coalesce(
         pg_get_expr(p.polwithcheck, p.polrelid), ''
       ) ilike '%app_design_published%'
       and coalesce(pg_get_expr(p.polqual, p.polrelid), '') || coalesce(
         pg_get_expr(p.polwithcheck, p.polrelid), ''
       ) ilike '%app_design_modern_approval%'
  )
  then 'PASS'
  else 'FAIL: direct settings writes can bypass the audited design RPCs'
end as protected_settings_policies;

select case
  when pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%where s.key = ''app_design_published''%for update%pg_advisory_xact_lock%hashtextextended(''core.app_design_modern_approval'', 0)%where s.key = ''app_design_published''%for update%if not p_approved%modern_theme_must_be_rolled_back_before_revoking_approval%'
   and pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%hashtextextended%'
   and pg_get_functiondef(
         'public.admin_set_modern_theme_approval(boolean,text)'::regprocedure
       ) ilike '%modern_theme_must_be_rolled_back_before_revoking_approval%'
   and pg_get_functiondef(
         'core.enforce_modern_theme_owner_approval()'::regprocedure
       ) ilike '%hashtextextended%'
  then 'PASS'
  else 'FAIL: active Modern publication can outlive owner approval revocation'
end as approval_revocation_safety;

select case
  when pg_get_functiondef(
         'public.admin_publish_app_design(jsonb,text,text)'::regprocedure
       ) ilike '%where s.key = ''app_design_published''%for update%'
   and pg_get_functiondef(
         'public.admin_publish_app_design(jsonb,text)'::regprocedure
       ) ilike '%return public.admin_publish_app_design(%'
   and pg_get_functiondef(
         'public.admin_publish_app_design(jsonb,text)'::regprocedure
       ) ilike '%p_document, ''Published version'', p_note%'
  then 'PASS'
  else 'FAIL: full-document publish overloads do not serialize before the Modern approval trigger'
end as publish_lock_order;
