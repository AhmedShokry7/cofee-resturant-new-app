-- Run with psql against an isolated database after applying
-- 20261206100000_customer_product_subscription_admin_scope.sql.
-- Runtime role fixtures belong in the database integration suite; these
-- catalog assertions keep the definer boundary and row-scope contract explicit.
\set ON_ERROR_STOP on

select case
  when has_function_privilege(
         'authenticated',
         'public.admin_list_customer_product_subscriptions(text,integer,integer)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.admin_list_customer_product_subscriptions(text,integer,integer)',
         'EXECUTE'
       )
   and has_function_privilege(
         'authenticated',
         'public.admin_set_customer_product_subscription_status(uuid,text)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.admin_set_customer_product_subscription_status(uuid,text)',
         'EXECUTE'
       )
  then 'PASS'
  else 'FAIL: subscription RPC execute grants are broader than authenticated staff'
end as rpc_execute_grants;

select case
  when (select prosecdef
          from pg_proc
         where oid = 'public.admin_list_customer_product_subscriptions(text,integer,integer)'::regprocedure)
   and (select prosecdef
          from pg_proc
         where oid = 'public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
   and pg_get_functiondef('public.admin_list_customer_product_subscriptions(text,integer,integer)'::regprocedure)
       ilike '%identity.has_permission(''subscriptions.manage'')%'
   and pg_get_functiondef('public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
       ilike '%identity.has_permission(''subscriptions.manage'')%'
   and pg_get_functiondef('public.admin_list_customer_product_subscriptions(text,integer,integer)'::regprocedure)
       ilike '%sm.status = ''active''%'
   and pg_get_functiondef('public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
       ilike '%sm.status = ''active''%'
  then 'PASS'
  else 'FAIL: subscription admin RPC lacks its staff permission boundary'
end as permission_contract;

select case
  when pg_get_functiondef('public.admin_list_customer_product_subscriptions(text,integer,integer)'::regprocedure)
       ilike '%sr.branch_id = s.branch_id%'
   and pg_get_functiondef('public.admin_list_customer_product_subscriptions(text,integer,integer)'::regprocedure)
       ilike '%rp.role_id = r.id%'
   and pg_get_functiondef('public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
       ilike '%sr.branch_id = v_branch_id%'
   and pg_get_functiondef('public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
       ilike '%rp.role_id = r.id%'
   and pg_get_functiondef('public.admin_list_customer_product_subscriptions(text,integer,integer)'::regprocedure)
       ilike '%sr.branch_id is null%'
  then 'PASS'
  else 'FAIL: permission and branch scope are not joined through the same staff role'
end as same_role_branch_scope;

select case
  when pg_get_functiondef('public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
       ilike '%for update%'
   and pg_get_functiondef('public.admin_set_customer_product_subscription_status(uuid,text)'::regprocedure)
       ilike '%and branch_id = v_branch_id%'
  then 'PASS'
  else 'FAIL: status mutation is not row-locked and branch-bound'
end as mutation_scope;

select case
  when (select prosecdef
          from pg_proc
         where oid = 'identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure)
   and has_function_privilege(
         'authenticated',
         'identity.can_manage_customer_product_subscription_branch(uuid)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'identity.can_manage_customer_product_subscription_branch(uuid)',
         'EXECUTE'
       )
   and pg_get_functiondef('identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure)
       ilike '%rp.role_id = r.id%'
   and pg_get_functiondef('identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure)
       ilike '%sr.branch_id = p_branch_id%'
   and pg_get_functiondef('identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure)
       ilike '%sm.status = ''active''%'
   and pg_get_functiondef('identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure)
       ilike '%p.code = ''subscriptions.manage''%'
   and pg_get_functiondef('identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure)
       ilike '%r.code = ''owner''%'
  then 'PASS'
  else 'FAIL: RLS helper is not a same-role branch-scoped definer'
end as rls_helper_scope;

select case
  when (select qual from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscriptions'
           and policyname = 'cps_select_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
   and (select qual from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscriptions'
           and policyname = 'cps_update_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
   and (select with_check from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscriptions'
           and policyname = 'cps_update_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
   and (select qual from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscription_items'
           and policyname = 'cpsi_select_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
   and (select qual from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscription_runs'
           and policyname = 'cpsr_select_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
   and (select qual from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscription_items'
           and policyname = 'cpsi_update_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
   and (select with_check from pg_policies
         where schemaname = 'subscriptions'
           and tablename = 'customer_product_subscription_items'
           and policyname = 'cpsi_update_own')
       ilike '%identity.can_manage_customer_product_subscription_branch%'
  then 'PASS'
  else 'FAIL: direct subscription RLS policy bypasses scoped manager authorization'
end as rls_policy_scope;

select case
  when not has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscriptions',
         'INSERT'
       )
   and not has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscriptions',
         'UPDATE'
       )
   and not has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscriptions',
         'DELETE'
       )
   and not has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscription_items',
         'INSERT'
       )
   and not has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscription_items',
         'UPDATE'
       )
   and not has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscription_items',
         'DELETE'
       )
   and has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscriptions',
         'SELECT'
       )
   and has_table_privilege(
         'authenticated',
         'subscriptions.customer_product_subscription_items',
         'SELECT'
       )
   and not has_table_privilege(
         'anon',
         'subscriptions.customer_product_subscriptions',
         'SELECT'
       )
   and not has_table_privilege(
         'anon',
         'subscriptions.customer_product_subscription_items',
         'SELECT'
       )
  then 'PASS'
  else 'FAIL: clients can bypass subscription validation using table writes'
end as direct_write_privileges;
