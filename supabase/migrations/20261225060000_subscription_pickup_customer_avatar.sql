begin;

-- Carry the requesting customer's avatar path in the same authorized pickup
-- response the Orders queue already reads, so the queue can show who asked
-- without a second profile lookup. The value stays a private-bucket path;
-- the admin client exchanges it for a short-lived signed URL at read time.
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
    'customer_avatar_url', coalesce(nullif(btrim(cp.avatar_url), ''), ''),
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

notify pgrst, 'reload schema';
commit;
