-- Forward-only, reviewed repair for the existing project. Admin access is
-- granted only through customer_websites.read; customer ownership policies
-- remain unchanged and the bridge view executes as the caller.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

DO $preflight$
DECLARE
  v_rls boolean;
BEGIN
  IF current_database() <> 'postgres' THEN
    RAISE EXCEPTION 'unexpected target database';
  END IF;
  IF to_regclass('engagement.customer_websites') IS NULL THEN
    RAISE EXCEPTION 'customer websites base table is missing';
  END IF;
  SELECT relrowsecurity INTO v_rls
    FROM pg_class WHERE oid = 'engagement.customer_websites'::regclass;
  IF NOT v_rls THEN
    RAISE EXCEPTION 'customer websites RLS is not enabled';
  END IF;
  IF EXISTS (SELECT 1 FROM identity.permissions WHERE code='customer_websites.read') THEN
    RAISE EXCEPTION 'customer_websites.read appeared after preflight; re-review';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM identity.roles WHERE code='manager') THEN
    RAISE EXCEPTION 'manager role is missing';
  END IF;
  IF to_regclass('public.customer_websites') IS NOT NULL THEN
    RAISE EXCEPTION 'public customer websites bridge already exists; re-review';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='engagement'
             AND tablename='customer_websites' AND policyname='customer_websites_admin_read') THEN
    RAISE EXCEPTION 'Admin policy already exists; re-review';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='engagement'
                 AND tablename='customer_websites' AND policyname='customer_websites_select_own'
                 AND cmd='SELECT') THEN
    RAISE EXCEPTION 'customer owner SELECT policy is missing';
  END IF;
  IF NOT has_table_privilege('anon','engagement.customer_websites','SELECT')
     OR has_table_privilege('anon','engagement.customer_websites','INSERT')
     OR has_table_privilege('anon','engagement.customer_websites','UPDATE')
     OR has_table_privilege('anon','engagement.customer_websites','DELETE') THEN
    RAISE EXCEPTION 'anonymous table grants differ from the reviewed state';
  END IF;
END
$preflight$;

INSERT INTO identity.permissions (code, name_ar, name_en, description)
VALUES (
  'customer_websites.read',
  'قراءة مواقع العملاء',
  'Read customer websites',
  'Read customer-owned website configuration in Admin.'
);

INSERT INTO identity.role_permissions (role_id, permission_id)
SELECT r.id, p.id
  FROM identity.roles r
  CROSS JOIN identity.permissions p
 WHERE r.code='manager' AND p.code='customer_websites.read'
ON CONFLICT DO NOTHING;

REVOKE SELECT ON engagement.customer_websites FROM anon;

CREATE POLICY customer_websites_admin_read
  ON engagement.customer_websites
  FOR SELECT TO authenticated
  USING ((SELECT identity.has_permission('customer_websites.read')));

CREATE VIEW public.customer_websites
  WITH (security_invoker = true) AS
  SELECT id, user_id, title, description, contact_email, contact_phone,
         theme, created_at, updated_at
    FROM engagement.customer_websites;

REVOKE ALL ON public.customer_websites FROM public, anon, authenticated;
GRANT SELECT ON public.customer_websites TO authenticated;

DO $assertions$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM identity.role_permissions rp
                 JOIN identity.roles r ON r.id=rp.role_id
                 JOIN identity.permissions p ON p.id=rp.permission_id
                 WHERE r.code='manager' AND p.code='customer_websites.read') THEN
    RAISE EXCEPTION 'manager permission assertion failed';
  END IF;
  IF has_table_privilege('anon','engagement.customer_websites','SELECT') THEN
    RAISE EXCEPTION 'anonymous SELECT revocation assertion failed';
  END IF;
  IF NOT has_table_privilege('authenticated','public.customer_websites','SELECT') THEN
    RAISE EXCEPTION 'authenticated bridge grant assertion failed';
  END IF;
  IF NOT (SELECT reloptions @> ARRAY['security_invoker=true']
          FROM pg_class WHERE oid='public.customer_websites'::regclass) THEN
    RAISE EXCEPTION 'security-invoker view assertion failed';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_policies WHERE schemaname='engagement'
                 AND tablename='customer_websites' AND policyname='customer_websites_select_own'
                 AND cmd='SELECT') THEN
    RAISE EXCEPTION 'customer owner policy changed';
  END IF;
END
$assertions$;

NOTIFY pgrst, 'reload schema';
COMMIT;
