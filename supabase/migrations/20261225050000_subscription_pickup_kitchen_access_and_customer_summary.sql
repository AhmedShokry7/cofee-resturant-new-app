begin;

-- Include the customer's identity in the same authorized pickup response used
-- by Orders and Kitchen. The RPC is owner-scoped for customers and branch-
-- scoped for staff, so these fields never become a public profile lookup.
create or replace function subscriptions.pickup_request_json(p_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', r.id,
    'request_number', r.request_number,
    'subscription_id', r.subscription_id,
    'branch_id', r.branch_id,
    'branch_name_ar', b.name_ar,
    'branch_name_en', b.name_en,
    'plan_name_ar', p.name_ar,
    'plan_name_en', p.name_en,
    'customer_name', coalesce(nullif(btrim(cp.full_name), ''), ''),
    'customer_phone', coalesce(
      nullif(btrim(cp.contact_phone), ''),
      nullif(btrim(cp.phone), ''),
      ''
    ),
    'pickup_date', r.pickup_date,
    'status', r.status,
    'quantity', r.quantity,
    'customer_note', r.customer_note,
    'created_at', r.created_at,
    'updated_at', r.updated_at,
    'pickup_code', case when r.user_id = auth.uid() then (
      select k.pickup_code
        from subscriptions.pickup_request_secrets k
       where k.request_id = r.id
    ) else null end,
    'remaining_cups', greatest(
      0,
      s.cups_entitled + s.cups_carried_over - s.cups_used - s.cups_reserved
    ),
    'cups_reserved', s.cups_reserved,
    'lines', (
      select coalesce(
        jsonb_agg(
          jsonb_build_object(
            'product_id', l.product_id,
            'name_ar', l.name_ar,
            'name_en', l.name_en,
            'image_url', l.image_url,
            'quantity', l.quantity
          ) order by l.product_id
        ),
        '[]'::jsonb
      )
        from public.subscription_pickup_request_lines l
       where l.request_id = r.id
    )
  )
    from public.subscription_pickup_requests r
    join subscriptions.subscriptions s on s.id = r.subscription_id
    join subscriptions.plans p on p.id = s.plan_id
    join core.branches b on b.id = r.branch_id
    left join identity.profiles cp on cp.id = r.user_id
   where r.id = p_id;
$$;

-- Kitchen-only staff can read branch pickup tickets. The previous RPC required
-- orders.read, so the kitchen tab returned no requests for kitchen.manage-only
-- staff even though the UI and status mutation accepted that role.
create or replace function public.staff_subscription_pickup_requests(
  p_branch_id uuid default null,
  p_status text default null,
  p_limit integer default 100
)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not (
    identity.has_permission('orders.read') is true or
    identity.has_permission('kitchen.manage') is true
  ) then
    raise exception 'orders.read or kitchen.manage permission required'
      using errcode = '42501';
  end if;
  if p_branch_id is not null and
     identity.can_manage_branch(p_branch_id) is not true then
    raise exception 'branch management required' using errcode = '42501';
  end if;
  if p_status is not null and p_status not in (
    'pending', 'preparing', 'ready', 'completed', 'cancelled'
  ) then
    raise exception 'invalid request status' using errcode = '22023';
  end if;

  return query
  select subscriptions.pickup_request_json(r.id)
    from public.subscription_pickup_requests r
   where (p_branch_id is null or r.branch_id = p_branch_id)
     and identity.can_manage_branch(r.branch_id) is true
     and (
       identity.has_permission('orders.read') is true or
       identity.has_permission('kitchen.manage') is true
     )
     and (p_status is null or r.status = p_status)
   order by (r.status in ('completed', 'cancelled')),
     case when r.status not in ('completed', 'cancelled')
       then r.created_at end asc,
     r.created_at desc
   limit greatest(1, least(coalesce(p_limit, 100), 200));
end;
$$;

revoke all on function public.staff_subscription_pickup_requests(uuid, text, integer)
  from public, anon, authenticated;
grant execute on function public.staff_subscription_pickup_requests(uuid, text, integer)
  to authenticated;
notify pgrst, 'reload schema';
commit;
