begin;

-- Let branch-scoped kitchen managers advance subscription pickup requests from
-- the kitchen screen. Cancellation stays an Orders-only action. Preserve the
-- private pickup code and one-time subscription QR verification paths.
create or replace function public.update_subscription_pickup_request(
  p_request_id uuid,
  p_status text,
  p_pickup_code text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  r public.subscription_pickup_requests%rowtype;
  s subscriptions.subscriptions%rowtype;
  v_qr subscriptions.qr_tokens%rowtype;
  staff boolean;
  qr_collection boolean := false;
  v_input text := regexp_replace(coalesce(p_pickup_code, ''), '[\s-]', '', 'g');
  l record;
begin
  if uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_status is null or p_status not in ('preparing', 'ready', 'completed', 'cancelled') then
    raise exception 'invalid request transition' using errcode = '22023';
  end if;

  select * into r
    from public.subscription_pickup_requests
   where id = p_request_id
   for update;
  if not found then
    raise exception 'request not available' using errcode = '42501';
  end if;

  staff := identity.can_manage_branch(r.branch_id) is true
       and (
         (identity.has_permission('orders.read') is true
          and identity.has_permission('orders.status.update') is true)
         or
         (p_status <> 'cancelled'
          and identity.has_permission('kitchen.manage') is true)
       );
  if not staff and not (
    r.user_id = uid and p_status = 'cancelled' and r.status in ('pending', 'cancelled')
  ) then
    raise exception 'request update not allowed' using errcode = '42501';
  end if;
  if r.status = p_status then
    return subscriptions.pickup_request_json(r.id);
  end if;

  if p_status = 'completed' then
    if not exists (
      select 1
        from subscriptions.pickup_request_secrets k
       where k.request_id = r.id
         and k.pickup_code = upper(btrim(p_pickup_code))
    ) then
      select q.* into v_qr
        from subscriptions.qr_tokens q
       where q.user_id = r.user_id
         and q.subscription_id = r.subscription_id
         and q.expires_at > now()
         and q.consumed_at is null
         and (q.numeric_code = v_input or subscriptions.qr_derived_code(q.token) = v_input)
       order by case when q.numeric_code = v_input then 1 else 0 end desc,
                q.expires_at desc
       limit 1
       for update;
      if not found then
        raise exception 'invalid pickup code' using errcode = '23514';
      end if;
      qr_collection := true;
    end if;
  end if;

  if r.status in ('completed', 'cancelled')
     or not (
       p_status = 'cancelled'
       or (r.status = 'pending' and p_status = 'preparing')
       or (r.status = 'preparing' and p_status = 'ready')
       or (r.status = 'ready' and p_status = 'completed')
     ) then
    raise exception 'invalid request transition' using errcode = '23514';
  end if;

  if p_status in ('completed', 'cancelled') then
    select * into s
      from subscriptions.subscriptions
     where id = r.subscription_id
     for update;
    if not found or s.cups_reserved < r.quantity then
      raise exception 'subscription reservation mismatch' using errcode = '23514';
    end if;
    update subscriptions.subscriptions
       set cups_reserved = cups_reserved - r.quantity,
           cups_used = cups_used + case when p_status = 'completed' then r.quantity else 0 end
     where id = s.id;

    if p_status = 'completed' then
      for l in
        select * from public.subscription_pickup_request_lines where request_id = r.id
      loop
        insert into subscriptions.subscription_usage
          (subscription_id, branch_id, product_id, quantity, method, idempotency_key, performed_by)
        values
          (s.id, r.branch_id, l.product_id, l.quantity, 'app_order',
           'subscription-pickup:' || r.id::text || ':' || l.product_id::text, uid);
      end loop;
      if qr_collection then
        update subscriptions.qr_tokens
           set consumed_at = now()
         where token = v_qr.token and consumed_at is null;
        if not found then
          raise exception 'invalid pickup code' using errcode = '23514';
        end if;
      end if;
    end if;
  end if;

  update public.subscription_pickup_requests
     set status = p_status,
         updated_at = now(),
         completed_at = case when p_status = 'completed' then now() else completed_at end,
         cancelled_at = case when p_status = 'cancelled' then now() else cancelled_at end
   where id = r.id;

  insert into subscriptions.subscription_events
    (subscription_id, user_id, event_type, payload)
  values
    (r.subscription_id, r.user_id, 'pickup_' || p_status,
     jsonb_build_object(
       'request_id', r.id,
       'branch_id', r.branch_id,
       'quantity', r.quantity,
       'performed_by', uid,
       'verification', case when qr_collection then 'subscription_qr' else 'pickup_code' end
     ));

  return subscriptions.pickup_request_json(r.id);
end;
$$;

notify pgrst, 'reload schema';
commit;
