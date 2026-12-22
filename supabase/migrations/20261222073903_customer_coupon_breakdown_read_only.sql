-- Coupon line attribution is a read-only display helper. The former body
-- called replace_customer_cart() from a STABLE function, which executes in a
-- read-only transaction through PostgREST and fails with SQLSTATE 25006. It
-- also wrote the customer's cart during what should be a display-only read.
-- Resolve only the already-synchronized active cart owned by auth.uid(), and
-- require it to match the supplied snapshot before calculating attribution.
create or replace function public.coupon_line_breakdown(
  p_branch_id uuid,
  p_code text,
  p_lines jsonb
)
returns table (
  cart_item_id uuid,
  product_id uuid,
  product_name_ar text,
  product_name_en text,
  line_total numeric,
  eligible boolean,
  discount numeric
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with cart as (
    select c.id as cart_id
      from orders.carts c
     where c.user_id = auth.uid()
       and c.branch_id = p_branch_id
       and c.status = 'active'
       and orders.cart_lines_match(c.id, p_lines)
     limit 1
  ),
  resolved as (
    select c.cart_id, v.coupon_id, v.discount
      from cart c
      cross join lateral marketing.validate_coupon(
        p_code,
        (select coalesce(round(sum(ci.line_total), 2), 0)
           from orders.cart_items ci
          where ci.cart_id = c.cart_id),
        p_branch_id
      ) v
  ),
  eligible as (
    select el.cart_item_id, el.product_id, el.line_total
      from resolved r
      cross join lateral marketing.coupon_eligible_lines(r.coupon_id, r.cart_id) el
  ),
  shares as (
    select a.cart_item_id, a.discount
      from resolved r
      cross join lateral marketing.allocate_coupon_discount(
        r.coupon_id, r.cart_id, r.discount
      ) a
  )
  select ci.id, ci.product_id, p.name_ar, p.name_en, ci.line_total,
         e.cart_item_id is not null,
         coalesce(s.discount, 0)
    from cart c
    join orders.cart_items ci on ci.cart_id = c.cart_id
    left join catalog.products p on p.id = ci.product_id
    left join eligible e on e.cart_item_id = ci.id
    left join shares s on s.cart_item_id = ci.id
   order by ci.id;
$fn$;

comment on function public.coupon_line_breakdown(uuid, text, jsonb) is
  'Read-only per-line coupon attribution for the authenticated customer cart; '
  'returns no rows when the synchronized cart snapshot no longer matches.';

revoke all on function public.coupon_line_breakdown(uuid, text, jsonb)
  from public, anon;
grant execute on function public.coupon_line_breakdown(uuid, text, jsonb)
  to authenticated, service_role;

notify pgrst, 'reload schema';
