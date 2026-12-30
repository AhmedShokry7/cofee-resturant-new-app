-- More delegated, aggregate-only business reads and a fenced final result.
-- Every adapter rechecks the grant in the same transaction as its query.
begin;

create or replace function public.admin_ai_agent_task_delegate_product_performance(
  p_task_run_id uuid,
  p_step_key text,
  p_branch_id uuid,
  p_from timestamptz,
  p_until timestamptz,
  p_limit integer,
  p_worker_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_authorization jsonb;
  v_delegation public.admin_ai_agent_task_delegations%rowtype;
  v_from timestamptz := coalesce(p_from, now() - interval '60 days');
  v_until timestamptz := coalesce(p_until, now());
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 50));
begin
  v_authorization := public.admin_ai_agent_task_delegate_authorize(
    p_task_run_id, p_step_key, 'get_product_performance', p_branch_id,
    p_worker_id, p_lease_token, p_lease_generation);
  if v_from >= v_until or v_until - v_from > interval '366 days' then
    raise exception 'invalid delegated product report window' using errcode = '22023';
  end if;
  select delegation.* into v_delegation
    from public.admin_ai_agent_task_delegations delegation
   where delegation.task_run_id = p_task_run_id
     and delegation.staff_user_id = (v_authorization->>'staff_user_id')::uuid
     and delegation.revoked_at is null
     and delegation.expires_at > now()
     and delegation.lease_generation = p_lease_generation
   for share;
  if not found or cardinality(v_delegation.allowed_branch_ids) = 0 then
    raise exception 'delegated branch set unavailable' using errcode = '42501';
  end if;
  return (
    with product_lines as materialized (
      select item.product_id, item.product_name_ar, item.product_name_en,
             item.sku_snapshot, item.quantity, item.line_total,
             order_row.currency_code, order_row.id as order_id
        from orders.order_items item
        join orders.orders order_row on order_row.id = item.order_id
       where order_row.branch_id = any(v_delegation.allowed_branch_ids)
         and (p_branch_id is null or order_row.branch_id = p_branch_id)
         and order_row.test_only is not true
         and order_row.status <> 'cancelled'
         and order_row.placed_at >= v_from
         and order_row.placed_at < v_until
    ), aggregated as (
      select product_id, product_name_ar, product_name_en, sku_snapshot,
             currency_code, sum(quantity)::bigint as units_sold,
             count(distinct order_id)::integer as orders,
             sum(line_total)::numeric as line_sales
        from product_lines
       group by product_id, product_name_ar, product_name_en,
                sku_snapshot, currency_code
    ), totals as (
      select currency_code, sum(line_sales)::numeric as line_sales,
             sum(units_sold)::bigint as units_sold,
             count(*)::integer as product_rows
        from aggregated group by currency_code
    )
    select jsonb_build_object(
      'from', v_from, 'until', v_until,
      'products', coalesce((
        select jsonb_agg(jsonb_build_object(
          'product_id', product_id, 'name_ar', product_name_ar,
          'name_en', product_name_en, 'sku', sku_snapshot,
          'currency_code', currency_code, 'units_sold', units_sold,
          'orders', orders, 'line_sales', line_sales
        ) order by line_sales desc, units_sold desc, product_name_ar)
          from (select * from aggregated
                 order by line_sales desc, units_sold desc, product_name_ar
                 limit v_limit) ranked
      ), '[]'::jsonb),
      'totals_by_currency', coalesce((
        select jsonb_agg(jsonb_build_object(
          'currency_code', currency_code, 'line_sales', line_sales,
          'units_sold', units_sold, 'product_rows', product_rows
        ) order by currency_code) from totals
      ), '[]'::jsonb),
      'authorization', 'staff_scoped_agent_delegation'
    )
  );
end;
$function$;

create or replace function public.admin_ai_agent_task_delegate_payment_metrics(
  p_task_run_id uuid,
  p_step_key text,
  p_branch_id uuid,
  p_from timestamptz,
  p_until timestamptz,
  p_worker_id uuid,
  p_lease_token text,
  p_lease_generation bigint
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_authorization jsonb;
  v_delegation public.admin_ai_agent_task_delegations%rowtype;
  v_from timestamptz := coalesce(p_from, now() - interval '30 days');
  v_until timestamptz := coalesce(p_until, now());
begin
  v_authorization := public.admin_ai_agent_task_delegate_authorize(
    p_task_run_id, p_step_key, 'get_payment_metrics', p_branch_id,
    p_worker_id, p_lease_token, p_lease_generation);
  if v_from >= v_until or v_until - v_from > interval '366 days' then
    raise exception 'invalid delegated payment report window' using errcode = '22023';
  end if;
  select delegation.* into v_delegation
    from public.admin_ai_agent_task_delegations delegation
   where delegation.task_run_id = p_task_run_id
     and delegation.staff_user_id = (v_authorization->>'staff_user_id')::uuid
     and delegation.revoked_at is null
     and delegation.expires_at > now()
     and delegation.lease_generation = p_lease_generation
   for share;
  if not found or cardinality(v_delegation.allowed_branch_ids) = 0 then
    raise exception 'delegated branch set unavailable' using errcode = '42501';
  end if;
  return (
    with scoped as materialized (
      select transaction.status, transaction.refund_status,
             transaction.amount, transaction.currency_code,
             coalesce(method.code, 'unknown') as method_code,
             coalesce(method.name_ar, '') as method_name_ar,
             coalesce(method.name_en, '') as method_name_en
        from payments.payment_transactions transaction
        join orders.orders order_row on order_row.id = transaction.order_id
        left join payments.payment_methods method
          on method.id = transaction.method_id
       where order_row.branch_id = any(v_delegation.allowed_branch_ids)
         and (p_branch_id is null or order_row.branch_id = p_branch_id)
         and order_row.test_only is not true
         and transaction.created_at >= v_from
         and transaction.created_at < v_until
    ), status_rows as (
      select status, currency_code, count(*)::integer as transactions,
             coalesce(sum(amount), 0)::numeric as recorded_amount
        from scoped group by status, currency_code
    ), refund_rows as (
      select refund_status, count(*)::integer as transactions
        from scoped group by refund_status
    ), currency_rows as (
      select currency_code,
             count(*) filter (where status = 'captured')::integer as captured_transactions,
             coalesce(sum(amount) filter (where status = 'captured'), 0)::numeric
               as captured_transaction_amount
        from scoped group by currency_code
    ), method_rows as (
      select method_code, method_name_ar, method_name_en,
             count(*)::integer as transactions,
             count(*) filter (where status = 'captured')::integer as captured_transactions
        from scoped group by method_code, method_name_ar, method_name_en
    )
    select jsonb_build_object(
      'from', v_from, 'until', v_until,
      'transactions', (select count(*)::integer from scoped),
      'status_counts', coalesce((select jsonb_agg(jsonb_build_object(
        'status', status, 'currency_code', currency_code,
        'transactions', transactions, 'recorded_amount', recorded_amount
      ) order by status, currency_code) from status_rows), '[]'::jsonb),
      'refund_status_counts', coalesce((select jsonb_agg(jsonb_build_object(
        'refund_status', refund_status, 'transactions', transactions
      ) order by refund_status) from refund_rows), '[]'::jsonb),
      'captured_by_currency', coalesce((select jsonb_agg(jsonb_build_object(
        'currency_code', currency_code,
        'captured_transactions', captured_transactions,
        'captured_transaction_amount', captured_transaction_amount
      ) order by currency_code) from currency_rows), '[]'::jsonb),
      'methods', coalesce((select jsonb_agg(jsonb_build_object(
        'method_code', method_code, 'method_name_ar', method_name_ar,
        'method_name_en', method_name_en, 'transactions', transactions,
        'captured_transactions', captured_transactions
      ) order by method_code) from method_rows), '[]'::jsonb),
      'authorization', 'staff_scoped_agent_delegation'
    )
  );
end;
$function$;

-- The ordinary foreground result RPC is preserved. This service-only wrapper
-- adds the worker's current lease, cancellation, expiry, grant, permission,
-- branch and terminal-step checks before saving the durable answer.
create or replace function public.admin_ai_agent_task_delegate_result_checkpoint(
  p_task_run_id uuid,
  p_worker_id uuid,
  p_lease_token text,
  p_lease_generation bigint,
  p_state text,
  p_text text,
  p_result_cards jsonb
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_run public.admin_ai_agent_task_runs%rowtype;
  v_grant public.admin_ai_agent_task_delegations%rowtype;
  v_tool text;
  v_permission text;
begin
  if auth.role() is distinct from 'service_role' then
    raise exception 'server task authority required' using errcode = '42501';
  end if;
  if p_state not in ('completed', 'partially_completed', 'blocked')
     or p_text is null or length(p_text) > 4000
     or jsonb_typeof(p_result_cards) is distinct from 'array'
     or jsonb_array_length(p_result_cards) > 6
     or pg_column_size(p_result_cards) > 24576 then
    raise exception 'invalid delegated task result' using errcode = '22023';
  end if;
  select run.* into v_run
    from public.admin_ai_agent_task_runs run
   where run.id = p_task_run_id
   for update;
  if not found or v_run.state = 'cancelled'
     or v_run.state = 'pending_confirmation'
     or v_run.task_expires_at <= now()
     or v_run.lease_expires_at <= now()
     or v_run.lease_owner_id is distinct from p_worker_id
     or v_run.lease_generation is distinct from p_lease_generation
     or v_run.lease_token_hash is distinct from encode(extensions.digest(
       convert_to(p_lease_token, 'UTF8'), 'sha256'), 'hex') then
    raise exception 'delegated result lease is expired, cancelled, or superseded'
      using errcode = '40001';
  end if;
  if not exists (select 1 from identity.staff_members staff
      where staff.user_id = v_run.staff_user_id and staff.status = 'active') then
    raise exception 'delegated staff account is no longer active'
      using errcode = '42501';
  end if;
  select delegation.* into v_grant
    from public.admin_ai_agent_task_delegations delegation
   where delegation.task_run_id = v_run.id
     and delegation.staff_user_id = v_run.staff_user_id
   for share;
  if not found or v_grant.revoked_at is not null
     or v_grant.expires_at <= now()
     or v_grant.lease_generation is distinct from p_lease_generation then
    raise exception 'delegated result grant is expired or revoked'
      using errcode = '42501';
  end if;
  foreach v_tool in array v_grant.allowed_tools loop
    v_permission := public.admin_ai_agent_delegated_tool_permission(v_tool);
    if v_permission is null
       or not identity.admin_ai_staff_has_permission(v_run.staff_user_id, v_permission) then
      raise exception 'delegated result permission was revoked'
        using errcode = '42501';
    end if;
  end loop;
  if exists (select 1 from unnest(v_grant.allowed_branch_ids) branch_id
      where not identity.admin_ai_staff_can_manage_branch(v_run.staff_user_id, branch_id))
     or exists (select 1 from public.admin_ai_agent_task_steps step
      where step.task_run_id = v_run.id and step.state in ('planned', 'running')) then
    raise exception 'delegated result has stale branch scope or unfinished steps'
      using errcode = '42501';
  end if;
  if p_state = 'completed' and exists (
      select 1 from public.admin_ai_agent_task_steps step
       where step.task_run_id = v_run.id and step.state <> 'completed') then
    raise exception 'incomplete delegated steps cannot be completed'
      using errcode = '22023';
  end if;
  return public.admin_ai_agent_task_result_checkpoint(
    p_task_run_id, v_run.staff_user_id, p_lease_generation,
    p_state, p_text, p_result_cards);
end;
$function$;

revoke all on function public.admin_ai_agent_task_delegate_product_performance(
  uuid, text, uuid, timestamptz, timestamptz, integer, uuid, text, bigint
) from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_delegate_payment_metrics(
  uuid, text, uuid, timestamptz, timestamptz, uuid, text, bigint
) from public, anon, authenticated;
revoke all on function public.admin_ai_agent_task_delegate_result_checkpoint(
  uuid, uuid, text, bigint, text, text, jsonb
) from public, anon, authenticated;
grant execute on function public.admin_ai_agent_task_delegate_product_performance(
  uuid, text, uuid, timestamptz, timestamptz, integer, uuid, text, bigint
) to service_role;
grant execute on function public.admin_ai_agent_task_delegate_payment_metrics(
  uuid, text, uuid, timestamptz, timestamptz, uuid, text, bigint
) to service_role;
grant execute on function public.admin_ai_agent_task_delegate_result_checkpoint(
  uuid, uuid, text, bigint, text, text, jsonb
) to service_role;

commit;
