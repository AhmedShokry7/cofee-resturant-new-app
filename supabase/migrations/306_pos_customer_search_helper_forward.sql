-- Restore the protected raw query behind the Saudi-prefix POS search wrapper.
-- The live wrapper was installed without its renamed implementation. This
-- forward repair preserves the original staff/permission gate and excludes
-- unverified customer phone numbers from matching and returned values.
DO $preflight$
BEGIN
  IF to_regprocedure('public.admin_pos_customers(text,integer)') IS NULL THEN
    RAISE EXCEPTION 'POS customer search wrapper is missing';
  END IF;
  IF to_regclass('identity.profiles') IS NULL OR to_regclass('orders.pos_customers') IS NULL OR to_regclass('orders.orders') IS NULL THEN
    RAISE EXCEPTION 'POS customer search dependencies are incomplete';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='auth' AND table_name='users' AND column_name='phone_confirmed_at') THEN
    RAISE EXCEPTION 'Supabase Auth verified-phone metadata is missing';
  END IF;
END;
$preflight$;

CREATE OR REPLACE FUNCTION public.admin_pos_customers_raw(
  p_search text DEFAULT NULL,
  p_limit integer DEFAULT 20
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_term text := nullif(btrim(left(coalesce(p_search, ''), 80)), '');
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 50));
BEGIN
  IF NOT identity.is_staff() THEN
    RAISE EXCEPTION 'not authenticated' USING errcode = '42501';
  END IF;
  IF NOT identity.has_permission('pos.manage') THEN
    RAISE EXCEPTION 'missing permission: pos.manage' USING errcode = '42501';
  END IF;

  RETURN coalesce((
    SELECT jsonb_agg(
      jsonb_build_object(
        'id', r.id, 'source', r.source, 'full_name', r.full_name,
        'email', r.email, 'phone', r.phone, 'avatar_url', r.avatar_url,
        'is_vip', r.is_vip, 'orders_count', r.orders_count,
        'last_order_at', r.last_order_at
      ) ORDER BY r.sort_rank, r.last_order_at DESC NULLS LAST, r.full_name
    )
    FROM (
      SELECT
        p.id,
        'registered'::text AS source,
        coalesce(nullif(btrim(p.full_name), ''), nullif(btrim(p.email), ''), '') AS full_name,
        p.email,
        CASE WHEN u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone THEN p.phone ELSE NULL END AS phone,
        p.avatar_url,
        p.is_vip,
        coalesce(o.cnt, 0) AS orders_count,
        o.last_order_at,
        CASE
          WHEN v_term IS NULL THEN 3
          WHEN u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone
            AND coalesce(p.phone, '') ILIKE '%' || v_term || '%' THEN 0
          WHEN coalesce(p.full_name, '') ILIKE '%' || v_term || '%' THEN 1
          ELSE 2
        END AS sort_rank
      FROM identity.profiles p
      LEFT JOIN auth.users u ON u.id = p.id
      LEFT JOIN LATERAL (
        SELECT count(*)::integer AS cnt, max(o.placed_at) AS last_order_at
        FROM orders.orders o WHERE o.user_id = p.id
      ) o ON true
      WHERE NOT p.is_blacklisted
        AND NOT EXISTS (SELECT 1 FROM identity.staff_members sm WHERE sm.user_id = p.id)
        AND (
          v_term IS NULL
          OR coalesce(p.full_name, '') ILIKE '%' || v_term || '%'
          OR coalesce(p.email, '') ILIKE '%' || v_term || '%'
          OR (u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone
              AND coalesce(p.phone, '') ILIKE '%' || v_term || '%')
        )

      UNION ALL

      SELECT
        c.id, 'walk_in'::text AS source, c.full_name, c.email, c.phone,
        NULL::text AS avatar_url, false AS is_vip,
        coalesce(o.cnt, 0) AS orders_count, o.last_order_at,
        CASE
          WHEN v_term IS NULL THEN 3
          WHEN coalesce(c.phone, '') ILIKE '%' || v_term || '%' THEN 0
          WHEN c.full_name ILIKE '%' || v_term || '%' THEN 1
          ELSE 2
        END AS sort_rank
      FROM orders.pos_customers c
      LEFT JOIN LATERAL (
        SELECT count(*)::integer AS cnt, max(o.placed_at) AS last_order_at
        FROM orders.orders o WHERE o.pos_customer_id = c.id
      ) o ON true
      WHERE v_term IS NULL
        OR c.full_name ILIKE '%' || v_term || '%'
        OR coalesce(c.email, '') ILIKE '%' || v_term || '%'
        OR coalesce(c.phone, '') ILIKE '%' || v_term || '%'
      ORDER BY sort_rank, last_order_at DESC NULLS LAST, full_name
      LIMIT v_limit
    ) r
  ), '[]'::jsonb);
END;
$fn$;

COMMENT ON FUNCTION public.admin_pos_customers_raw(text, integer) IS
  'Protected POS customer lookup; requires staff pos.manage and only searches/discloses verified registered phone numbers.';
REVOKE ALL ON FUNCTION public.admin_pos_customers_raw(text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_pos_customers_raw(text, integer) TO authenticated;

DO $postflight$
BEGIN
  IF (SELECT NOT prosecdef OR proconfig IS DISTINCT FROM ARRAY['search_path=""']::text[] FROM pg_proc WHERE oid=to_regprocedure('public.admin_pos_customers_raw(text,integer)')) THEN
    RAISE EXCEPTION 'POS raw function security configuration differs';
  END IF;
  IF has_function_privilege('anon','public.admin_pos_customers_raw(text,integer)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.admin_pos_customers_raw(text,integer)','EXECUTE') THEN
    RAISE EXCEPTION 'POS raw function grants differ';
  END IF;
END;
$postflight$;



