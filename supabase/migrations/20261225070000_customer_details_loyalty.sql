begin;

-- Extend the customer card with the loyalty account and its latest ledger
-- rows, plus the plan price on each subscription row. Same staff guard,
-- permission and response shape as 269; the new keys are additive and the
-- client renders them when present.
create or replace function public.admin_customer_details(p_customer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('customers.read') then
    raise exception 'missing permission: customers.read' using errcode = '42501';
  end if;
  if exists (
    select 1 from identity.staff_members sm where sm.user_id = p_customer_id
  ) then
    raise exception 'not a customer account' using errcode = '42501';
  end if;

  return (
    select jsonb_build_object(
      'profile', jsonb_build_object(
        'id', p.id,
        'full_name', p.full_name,
        'email', p.email,
        'phone', p.phone,
        'avatar_url', p.avatar_url,
        'language', p.language,
        'last_seen_at', p.last_seen_at,
        'created_at', p.created_at,
        'updated_at', p.updated_at,
        'is_vip', p.is_vip,
        'is_blacklisted', p.is_blacklisted,
        'admin_notes', p.admin_notes
      ),
      'addresses', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', a.id,
          'label', a.label,
          'details', a.details,
          'is_default', a.is_default
        ) order by a.created_at)
        from identity.customer_addresses a
        where a.user_id = p.id and a.archived_at is null
      ), '[]'::jsonb),
      'orders', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', o.id,
          'branch_id', o.branch_id,
          'branch_name_ar', b.name_ar,
          'branch_name_en', b.name_en,
          'fulfillment_type', o.fulfillment_type,
          'status', o.status,
          'grand_total', o.grand_total,
          'placed_at', o.placed_at,
          'items', coalesce((
            select jsonb_agg(jsonb_build_object(
              'product_name_ar', pr2.name_ar,
              'product_name_en', pr2.name_en,
              'quantity', oi.quantity,
              'unit_price', oi.unit_price,
              'line_total', oi.line_total
            ) order by oi.id)
            from orders.order_items oi
            left join catalog.products pr2 on pr2.id = oi.product_id
            where oi.order_id = o.id
          ), '[]'::jsonb)
        ) order by o.placed_at desc)
        from orders.orders o
        left join core.branches b on b.id = o.branch_id
        where o.user_id = p.id
      ), '[]'::jsonb),
      'subscriptions', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', recent.id,
          'status', case
            when recent.status = 'active'
              and recent.ends_at is not null
              and recent.ends_at <= now() then 'expired'
            else recent.status
          end,
          'starts_at', recent.starts_at,
          'ends_at', recent.ends_at,
          'cups_entitled', recent.cups_entitled,
          'cups_used', recent.cups_used,
          'cups_carried_over', recent.cups_carried_over,
          'cups_reserved', recent.cups_reserved,
          'auto_renew', recent.auto_renew,
          'plan', jsonb_build_object(
            'name_ar', pl.name_ar,
            'name_en', pl.name_en,
            'price', pl.price,
            'currency_code', pl.currency_code
          )
        ) order by recent.created_at desc)
        from (
          select sub.*
           from subscriptions.subscriptions sub
           where sub.user_id = p.id
           order by sub.created_at desc
           limit 20
        ) recent
        left join subscriptions.plans pl on pl.id = recent.plan_id
      ), '[]'::jsonb),
      'loyalty', coalesce((
        select jsonb_build_object(
          'points_balance', la.points_balance,
          'lifetime_points', la.lifetime_points,
          'tier', la.tier
        )
        from loyalty.loyalty_accounts la
        where la.user_id = p.id
      ), jsonb_build_object(
        'points_balance', 0,
        'lifetime_points', 0,
        'tier', 'bronze'
      )),
      'loyalty_transactions', coalesce((
        select jsonb_agg(jsonb_build_object(
          'points', t.points,
          'reason', t.reason,
          'note', t.note,
          'balance_after', t.balance_after,
          'created_at', t.created_at
        ) order by t.created_at desc)
        from (
          select points, reason, note, balance_after, created_at
          from loyalty.loyalty_transactions lt
          where lt.user_id = p.id
          order by lt.created_at desc
          limit 10
        ) t
      ), '[]'::jsonb)
    )
    from identity.profiles p
    where p.id = p_customer_id
  );
end;
$fn$;

comment on function public.admin_customer_details(uuid) is
  'Customer card with profile, addresses, orders, subscriptions and loyalty. Staff accounts are not customers.';

revoke all on function public.admin_customer_details(uuid) from public, anon;
grant execute on function public.admin_customer_details(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
