-- Coupon redemption staff reads follow the branch on the redeemed order.
-- The customer-own policy remains independent and continues to union with this
-- policy under PostgreSQL's permissive RLS policy semantics.

drop policy if exists coupon_redemptions_select_staff
  on marketing.coupon_redemptions;

create policy coupon_redemptions_select_staff
  on marketing.coupon_redemptions
  for select to authenticated
  using (
    identity.has_permission('orders.read')
    and exists (
      select 1
        from orders.orders o
       where o.id = coupon_redemptions.order_id
         and identity.can_manage_branch(o.branch_id)
    )
  );
