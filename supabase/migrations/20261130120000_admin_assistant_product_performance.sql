-- Deterministic product sales aggregates for the admin agent. This migration is
-- additive and is intentionally not applied to any Supabase project here.
create or replace function public.admin_assistant_product_performance(
  p_from timestamptz default null,
  p_until timestamptz default null,
  p_branch_id uuid default null,
  p_limit integer default 20
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_from timestamptz := coalesce(p_from, now() - interval '60 days');
  v_until timestamptz := coalesce(p_until, now());
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 100));
begin
  if not identity.is_staff()
     or not identity.has_permission('orders.read') then
    raise exception 'missing permission: orders.read' using errcode = '42501';
  end if;
  if v_from >= v_until or v_until - v_from > interval '366 days' then
    raise exception 'invalid report window' using errcode = '22023';
  end if;
  if p_branch_id is not null
     and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  return (
    with product_lines as materialized (
      select oi.product_id,
             oi.product_name_ar,
             oi.product_name_en,
             oi.sku_snapshot,
             oi.quantity,
             oi.line_total,
             o.currency_code,
             o.branch_id,
             o.id as order_id
        from orders.order_items oi
        join orders.orders o on o.id = oi.order_id
       where identity.can_manage_branch(o.branch_id)
         and (p_branch_id is null or o.branch_id = p_branch_id)
         and o.test_only is not true
         and o.status <> 'cancelled'
         and o.placed_at >= v_from and o.placed_at < v_until
    ), aggregated as (
      select product_id, product_name_ar, product_name_en, sku_snapshot,
             currency_code,
             sum(quantity)::bigint as units_sold,
             count(distinct order_id)::int as orders,
             sum(line_total)::numeric as line_sales
        from product_lines
       group by product_id, product_name_ar, product_name_en, sku_snapshot, currency_code
    ), totals as (
      select currency_code, sum(line_sales)::numeric as line_sales,
             sum(units_sold)::bigint as units_sold,
             count(*)::int as product_rows
        from aggregated group by currency_code
    )
    select jsonb_build_object(
      'from', v_from,
      'until', v_until,
      'branch_id', p_branch_id,
      'products', coalesce((
        select jsonb_agg(jsonb_build_object(
          'product_id', product_id,
          'name_ar', product_name_ar,
          'name_en', product_name_en,
          'sku', sku_snapshot,
          'currency_code', currency_code,
          'units_sold', units_sold,
          'orders', orders,
          'line_sales', line_sales
        ) order by line_sales desc, units_sold desc, product_name_ar)
          from (select * from aggregated order by line_sales desc, units_sold desc, product_name_ar limit v_limit) top_products
      ), '[]'::jsonb),
      'totals_by_currency', coalesce((
        select jsonb_agg(jsonb_build_object(
          'currency_code', currency_code,
          'line_sales', line_sales,
          'units_sold', units_sold,
          'product_rows', product_rows
        ) order by currency_code) from totals
      ), '[]'::jsonb)
    )
  );
end;
$fn$;

comment on function public.admin_assistant_product_performance(timestamptz, timestamptz, uuid, integer) is
  'Aggregate authorized non-cancelled order line sales by immutable product snapshots; excludes test orders and customer data.';
revoke all on function public.admin_assistant_product_performance(timestamptz, timestamptz, uuid, integer) from public, anon;
grant execute on function public.admin_assistant_product_performance(timestamptz, timestamptz, uuid, integer) to authenticated;

notify pgrst, 'reload schema';
