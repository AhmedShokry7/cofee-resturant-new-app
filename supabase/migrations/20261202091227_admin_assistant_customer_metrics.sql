-- Forward-only release for the owner-authorized AI assistant implementation.

-- Branch-scoped customer activity metrics for the admin business agent.
create or replace function public.admin_assistant_customer_metrics(
  p_from timestamptz default null,
  p_until timestamptz default null,
  p_branch_id uuid default null
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_until timestamptz := coalesce(p_until, now());
  v_from timestamptz := coalesce(p_from, coalesce(p_until, now()) - interval '30 days');
  v_duration interval;
begin
  if not identity.is_staff()
     or not identity.has_permission('customers.read') then
    raise exception 'missing permission: customers.read' using errcode = '42501';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch outside permitted scope' using errcode = '42501';
  end if;
  if v_from >= v_until or v_until - v_from > interval '366 days' then
    raise exception 'invalid time window' using errcode = '22023';
  end if;
  v_duration := v_until - v_from;

  return (
    with scoped_orders as (
      select o.user_id, o.placed_at, o.grand_total, o.currency_code
      from orders.orders o
      where o.user_id is not null
        and coalesce(o.test_only, false) = false
        and identity.can_manage_branch(o.branch_id)
        and (p_branch_id is null or o.branch_id = p_branch_id)
        and o.placed_at >= v_from - v_duration
        and o.placed_at < v_until
        and o.status <> 'cancelled'
        and not exists (
          select 1 from identity.staff_members sm where sm.user_id = o.user_id
        )
    ), customer_stats as (
      select user_id,
        count(*) filter (where placed_at >= v_from)::integer as current_orders,
        count(*) filter (where placed_at < v_from)::integer as previous_orders
      from scoped_orders
      group by user_id
    ), currency_stats as (
      select currency_code,
        coalesce(sum(grand_total) filter (where placed_at >= v_from), 0)::numeric(14,2) as current_spend,
        coalesce(sum(grand_total) filter (where placed_at < v_from), 0)::numeric(14,2) as previous_spend
      from scoped_orders
      group by currency_code
    )
    select jsonb_build_object(
      'from', v_from,
      'until', v_until,
      'comparison_from', v_from - v_duration,
      'comparison_until', v_from,
      'branch_id', p_branch_id,
      'active_customers', (select count(*) from customer_stats where current_orders > 0),
      'repeat_customers', (select count(*) from customer_stats where current_orders >= 2),
      'orders', (select coalesce(sum(current_orders), 0) from customer_stats),
      'comparison_active_customers', (select count(*) from customer_stats where previous_orders > 0),
      'comparison_repeat_customers', (select count(*) from customer_stats where previous_orders >= 2),
      'comparison_orders', (select coalesce(sum(previous_orders), 0) from customer_stats),
      'spend_by_currency', coalesce((
        select jsonb_agg(jsonb_build_object(
          'currency_code', currency_code,
          'current_spend', current_spend,
          'comparison_spend', previous_spend
        ) order by currency_code)
        from currency_stats
      ), '[]'::jsonb)
    )
  );
end;
$$;

revoke all on function public.admin_assistant_customer_metrics(timestamptz, timestamptz, uuid) from public, anon;
grant execute on function public.admin_assistant_customer_metrics(timestamptz, timestamptz, uuid) to authenticated;

comment on function public.admin_assistant_customer_metrics(timestamptz, timestamptz, uuid) is
  'Deterministic customer activity comparison within the caller assigned branch scope.';
