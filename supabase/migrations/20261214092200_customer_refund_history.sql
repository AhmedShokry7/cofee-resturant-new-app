-- Return only the signed-in order owner's receipt fields. Provider metadata,
-- staff identities, internal reasons and idempotency keys stay private.
create function public.customer_refund_history(p_order_id uuid, p_offset integer default 0)
returns table (reference uuid, status text, amount text, currency text,
               requested_at timestamptz, completed_at timestamptz)
language sql stable security definer set search_path = ''
as $$
  select r.id, r.status,
         (case when r.status = 'succeeded' then r.confirmed_amount
               else r.requested_amount end)::text,
         r.currency_code, r.requested_at, r.completed_at
    from payments.payment_refunds r
    join orders.orders o on o.id = r.order_id
   where o.id = p_order_id and o.user_id = auth.uid()
     and auth.role() = 'authenticated'
   order by r.requested_at desc, r.id desc
   limit 21 offset greatest(coalesce(p_offset, 0), 0)
$$;
revoke all on function public.customer_refund_history(uuid,integer) from public,anon;
grant execute on function public.customer_refund_history(uuid,integer) to authenticated;
