-- Run after 20261230220000_recurring_product_orders_workspace.sql.
-- These catalog/function assertions are safe to run in a rollback transaction.
begin;

do $test$
declare
  v_quote text;
  v_edit text;
  v_scheduler text;
  v_admin text;
  v_create text;
  v_staff_scope text;
  v_notify text;
  v_lock text;
  v_complete text;
  v_skip text;
begin
  if to_regprocedure('public.quote_customer_product_order(uuid,jsonb,text,uuid)') is null
     or to_regprocedure('public.customer_recurring_product_catalog(uuid)') is null
     or to_regprocedure('public.update_my_customer_product_subscription(jsonb)') is null
     or to_regprocedure('subscriptions.customer_product_subscription_option_ids(jsonb)') is null
     or to_regprocedure('subscriptions.customer_product_subscription_resolved_price(uuid,uuid,jsonb)') is null
     or to_regprocedure('public.admin_list_customer_product_subscription_workspace(text,uuid,text,timestamptz,timestamptz,integer,integer)') is null then
    raise exception 'Recurring product order workspace RPC is missing';
  end if;
  if to_regprocedure('subscriptions.enqueue_due_customer_product_subscription_runs()') is null
     or not exists (
       select 1 from pg_trigger t
        where t.tgname = 'tr_customer_product_schedule_notifications'
          and not t.tgisinternal
     ) then
    raise exception 'Recurring scheduler or lifecycle notification trigger is missing';
  end if;

  v_quote := pg_get_functiondef(
    'public.quote_customer_product_order(uuid,jsonb,text,uuid)'::regprocedure
  );
  if v_quote not ilike '%catalog.resolve_effective_price%'
     or v_quote not ilike '%customer_product_subscription_option_ids%'
     or v_quote ilike '%orders.replace_customer_cart%'
     or v_quote ilike '%orders.place_order%'
     or v_quote ilike '%payments.%' then
    raise exception 'Recurring quote must use server branch pricing without cart, order or payment writes';
  end if;

  v_edit := pg_get_functiondef(
    'public.update_my_customer_product_subscription(jsonb)'::regprocedure
  );
  if v_edit not ilike '%s.user_id = v_uid%'
     or v_edit not ilike '%r.status = ''pending''%'
     or v_edit not ilike '%for update%' then
    raise exception 'Recurring schedule edit lost owner, occurrence or concurrency guards';
  end if;

  v_scheduler := pg_get_functiondef(
    'subscriptions.enqueue_due_customer_product_subscription_runs()'::regprocedure
  );
  if v_scheduler not ilike '%interval ''24 hours''%'
     or v_scheduler not ilike '%status = ''skipped''%'
     or v_scheduler not ilike '%customer_product_subscription_resolved_price%'
     or v_scheduler not ilike '%unavailable%'
     or v_scheduler not ilike '%customer-product-subscription-run:%'
     or v_scheduler ilike '%orders.place_order%'
     or v_scheduler ilike '%payments.%' then
    raise exception 'Recurring scheduler must expire stale confirmations without creating orders or charges';
  end if;

  v_admin := pg_get_functiondef(
    'public.admin_list_customer_product_subscription_workspace(text,uuid,text,timestamptz,timestamptz,integer,integer)'::regprocedure
  );
  if v_admin not ilike '%identity.can_manage_customer_product_subscription_branch%'
     or v_admin not ilike '%p_branch_id%'
     or v_admin not ilike '%p_search%'
     or v_admin not ilike '%customer_product_subscription_resolved_price%'
     or v_admin not ilike '%orders.calculate_vat_amounts%' then
    raise exception 'Recurring admin directory lost branch scoped search or filters';
  end if;

  v_staff_scope := pg_get_functiondef(
    'identity.can_manage_customer_product_subscription_branch(uuid)'::regprocedure
  );
  if v_staff_scope not ilike '%subscriptions.manage%'
     or v_staff_scope not ilike '%sr.branch_id = p_branch_id%'
     or v_staff_scope not ilike '%branch_manager%' then
    raise exception 'Recurring employee permission is not branch scoped';
  end if;

  v_notify := pg_get_functiondef(
    'subscriptions.notify_customer_product_schedule(uuid,text)'::regprocedure
  );
  if v_notify not ilike '%identity.staff_roles%'
     or v_notify not ilike '%identity.role_permissions%'
     or v_notify not ilike '%v_schedule.branch_id%'
     or v_notify not ilike '%on conflict%'
     or v_notify not ilike '%dedupe_key%' then
    raise exception 'Recurring notifications lost branch authorization or deduplication';
  end if;

  v_create := pg_get_functiondef(
    'public.create_customer_product_subscription(jsonb)'::regprocedure
  );
  if v_create not ilike '%pg_advisory_xact_lock%'
     or v_create not ilike '%request_fingerprint%'
     or v_create ilike '%orders.place_order%'
     or v_create ilike '%payments.%' then
    raise exception 'Schedule creation lost idempotency or began financial work';
  end if;

  v_lock := pg_get_functiondef(
    'subscriptions.lock_customer_product_subscription_run(uuid)'::regprocedure
  );
  v_complete := pg_get_functiondef(
    'subscriptions.complete_customer_product_subscription_run(uuid,uuid)'::regprocedure
  );
  v_skip := pg_get_functiondef(
    'public.skip_my_customer_product_subscription_run(uuid)'::regprocedure
  );
  if v_lock not ilike '%for update%'
     or v_lock not ilike '%r.user_id = v_uid%'
     or v_complete not ilike '%for update%'
     or v_complete not ilike '%where id = v_run.id and status = ''pending''%'
     or v_skip not ilike '%where id = p_run_id and user_id = v_uid%' then
    raise exception 'Occurrence ownership, locking, or single-completion guard is missing';
  end if;

  if not exists (
    select 1 from pg_catalog.pg_class c
      join pg_catalog.pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'subscriptions'
       and c.relname in (
         'customer_product_subscriptions',
         'customer_product_subscription_items',
         'customer_product_subscription_runs'
       )
       and c.relrowsecurity
     group by n.nspname
    having count(*) = 3
  ) then
    raise exception 'Recurring schedule, item, or run RLS is disabled';
  end if;

  if not exists (
    select 1 from pg_catalog.pg_indexes
     where schemaname = 'subscriptions'
       and tablename = 'customer_product_subscription_runs'
       and indexdef ilike '%unique%'
       and indexdef ilike '%idempotency_key%'
  ) then
    raise exception 'Recurring occurrence idempotency index is missing';
  end if;

  if not has_function_privilege(
       'authenticated', 'public.quote_customer_product_order(uuid,jsonb,text,uuid)', 'EXECUTE'
     ) or has_function_privilege(
       'anon', 'public.quote_customer_product_order(uuid,jsonb,text,uuid)', 'EXECUTE'
     ) then
    raise exception 'Recurring quote RPC grants are not customer authenticated-only';
  end if;

  if has_function_privilege(
       'anon', 'public.admin_list_customer_product_subscription_workspace(text,uuid,text,timestamptz,timestamptz,integer,integer)', 'EXECUTE'
     ) then
    raise exception 'Anonymous role can read recurring admin schedule details';
  end if;
end;
$test$;

rollback;
