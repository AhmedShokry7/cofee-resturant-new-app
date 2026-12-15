-- Read-only evidence for attribution after a lost refund response.
create function public.moyasar_refund_was_dispatched(p_refund_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from payments.payment_refunds r
    where auth.role() = 'service_role' and r.id = p_refund_id
      and r.provider = 'moyasar' and r.status in ('pending','unknown')
      and r.provider_metadata->>'request_started' = 'true'
  );
$$;
revoke all on function public.moyasar_refund_was_dispatched(uuid)
  from public, anon, authenticated;
grant execute on function public.moyasar_refund_was_dispatched(uuid) to service_role;
