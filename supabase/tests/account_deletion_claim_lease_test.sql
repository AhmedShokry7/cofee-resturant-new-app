-- Account-deletion claim leases prevent duplicate workers and stale finishes.
-- All synthetic rows are rolled back; never run against the manual-acceptance DB.
\set ON_ERROR_STOP on

BEGIN;

INSERT INTO auth.users (id, email) VALUES
  ('ad130000-0000-4000-8000-000000000001', 'lease-admin@test.local'),
  ('ad130000-0000-4000-8000-000000000002', 'lease-customer@test.local'),
  ('ad130000-0000-4000-8000-000000000003', 'lease-legacy-customer@test.local');

INSERT INTO identity.profiles (id, full_name, email)
VALUES (
  'ad130000-0000-4000-8000-000000000002',
  'Lease Customer',
  'lease-customer@test.local'
)
ON CONFLICT (id) DO UPDATE
  SET full_name = EXCLUDED.full_name,
      email = EXCLUDED.email;

INSERT INTO identity.profiles (id, full_name, email)
VALUES (
  'ad130000-0000-4000-8000-000000000003',
  'Legacy Lease Customer',
  'lease-legacy-customer@test.local'
)
ON CONFLICT (id) DO UPDATE
  SET full_name = EXCLUDED.full_name,
      email = EXCLUDED.email;

INSERT INTO identity.staff_members (id, user_id, status, full_name, email)
VALUES (
  'ad230000-0000-4000-8000-000000000001',
  'ad130000-0000-4000-8000-000000000001',
  'active',
  'Lease Admin',
  'lease-admin@test.local'
);

INSERT INTO identity.staff_roles (staff_id, role_id, branch_id)
SELECT 'ad230000-0000-4000-8000-000000000001', id, NULL
  FROM identity.roles
 WHERE code = 'manager';

INSERT INTO identity.role_permissions (role_id, permission_id)
SELECT r.id, p.id
  FROM identity.roles r
  JOIN identity.permissions p ON p.code = 'admin.staff.write'
 WHERE r.code = 'manager'
ON CONFLICT DO NOTHING;

INSERT INTO identity.account_deletion_requests (id, user_id)
VALUES (
  'ad330000-0000-4000-8000-000000000001',
  'ad130000-0000-4000-8000-000000000002'
), (
  'ad330000-0000-4000-8000-000000000002',
  'ad130000-0000-4000-8000-000000000003'
);

SET LOCAL ROLE authenticated;
SELECT set_config(
  'request.jwt.claims',
  '{"sub":"ad130000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);
SELECT set_config('request.jwt.claim.sub', 'ad130000-0000-4000-8000-000000000001', true);
SELECT set_config('request.jwt.claim.role', 'authenticated', true);

DO $claim$
DECLARE
  v_first jsonb;
  v_denied_v2 boolean := false;
  v_denied_legacy boolean := false;
  v_legacy_user uuid;
  v_legacy_v2_denied boolean := false;
BEGIN
  v_first := public.admin_claim_account_deletion_v2(
    'ad330000-0000-4000-8000-000000000001'
  );
  PERFORM set_config('test.account_deletion_first_claim', v_first::text, true);

  BEGIN
    PERFORM public.admin_claim_account_deletion_v2(
      'ad330000-0000-4000-8000-000000000001'
    );
  EXCEPTION WHEN OTHERS THEN
    v_denied_v2 := true;
  END;
  IF NOT v_denied_v2 THEN
    RAISE EXCEPTION 'FAIL: a second v2 worker claimed an active lease';
  END IF;

  BEGIN
    PERFORM public.admin_claim_account_deletion(
      'ad330000-0000-4000-8000-000000000001'
    );
  EXCEPTION WHEN OTHERS THEN
    v_denied_legacy := true;
  END;
  IF NOT v_denied_legacy THEN
    RAISE EXCEPTION 'FAIL: legacy claim reclaimed an active v2 lease';
  END IF;

  v_legacy_user := public.admin_claim_account_deletion(
    'ad330000-0000-4000-8000-000000000002'
  );
  IF v_legacy_user <> 'ad130000-0000-4000-8000-000000000003'::uuid THEN
    RAISE EXCEPTION 'FAIL: legacy claim returned the wrong subject';
  END IF;
  BEGIN
    PERFORM public.admin_claim_account_deletion_v2(
      'ad330000-0000-4000-8000-000000000002'
    );
  EXCEPTION WHEN OTHERS THEN
    v_legacy_v2_denied := true;
  END;
  IF NOT v_legacy_v2_denied THEN
    RAISE EXCEPTION 'FAIL: v2 stole an active legacy grace-window claim';
  END IF;
END
$claim$;

RESET ROLE;
DO $legacy_grace$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM identity.account_deletion_requests
     WHERE id = 'ad330000-0000-4000-8000-000000000002'
       AND claim_token IS NULL
       AND claim_expires_at > now()
  ) THEN
    RAISE EXCEPTION 'FAIL: legacy claim did not receive a bounded grace window';
  END IF;
END
$legacy_grace$;

UPDATE identity.account_deletion_requests
   SET claim_expires_at = now() - interval '1 second'
 WHERE id = 'ad330000-0000-4000-8000-000000000001';

SET LOCAL ROLE authenticated;
DO $reclaim$
DECLARE
  v_second jsonb;
BEGIN
  v_second := public.admin_claim_account_deletion_v2(
    'ad330000-0000-4000-8000-000000000001'
  );
  PERFORM set_config('test.account_deletion_second_claim', v_second::text, true);
END
$reclaim$;

RESET ROLE;
SET LOCAL ROLE service_role;
SELECT set_config('request.jwt.claims', '{"role":"service_role"}', true);
SELECT set_config('request.jwt.claim.role', 'service_role', true);

DO $finish$
DECLARE
  v_first jsonb := current_setting('test.account_deletion_first_claim')::jsonb;
  v_second jsonb := current_setting('test.account_deletion_second_claim')::jsonb;
  v_stale_denied boolean := false;
BEGIN
  BEGIN
    PERFORM public.service_finish_account_deletion_v2(
      'ad330000-0000-4000-8000-000000000001',
      'ad130000-0000-4000-8000-000000000002',
      (v_first->>'claim_token')::uuid,
      'stale worker failure'
    );
  EXCEPTION WHEN OTHERS THEN
    v_stale_denied := true;
  END;
  IF NOT v_stale_denied THEN
    RAISE EXCEPTION 'FAIL: an expired worker changed the replacement claim';
  END IF;

  PERFORM public.service_finish_account_deletion_v2(
    'ad330000-0000-4000-8000-000000000001',
    'ad130000-0000-4000-8000-000000000002',
    (v_second->>'claim_token')::uuid,
    'temporary provider failure'
  );
END
$finish$;

RESET ROLE;
SET LOCAL ROLE authenticated;
DO $retry$
DECLARE
  v_retry jsonb;
BEGIN
  v_retry := public.admin_claim_account_deletion_v2(
    'ad330000-0000-4000-8000-000000000001'
  );
  PERFORM set_config('test.account_deletion_retry_claim', v_retry::text, true);
END
$retry$;

RESET ROLE;
SET LOCAL ROLE service_role;
DO $complete$
DECLARE
  v_retry jsonb := current_setting('test.account_deletion_retry_claim')::jsonb;
  v_stale_denied boolean := false;
  v_legacy_stale_denied boolean := false;
BEGIN
  PERFORM public.service_finish_account_deletion_v2(
    'ad330000-0000-4000-8000-000000000001',
    'ad130000-0000-4000-8000-000000000002',
    (v_retry->>'claim_token')::uuid,
    NULL
  );

  BEGIN
    PERFORM public.service_finish_account_deletion_v2(
      'ad330000-0000-4000-8000-000000000001',
      'ad130000-0000-4000-8000-000000000002',
      (v_retry->>'claim_token')::uuid,
      'late error after completion'
    );
  EXCEPTION WHEN OTHERS THEN
    v_stale_denied := true;
  END;
  IF NOT v_stale_denied THEN
    RAISE EXCEPTION 'FAIL: a stale failure reopened a completed request';
  END IF;

  BEGIN
    PERFORM public.service_finish_account_deletion(
      'ad330000-0000-4000-8000-000000000001',
      'ad130000-0000-4000-8000-000000000002',
      'late legacy worker failure'
    );
  EXCEPTION WHEN OTHERS THEN
    v_legacy_stale_denied := true;
  END;
  IF NOT v_legacy_stale_denied THEN
    RAISE EXCEPTION 'FAIL: a stale legacy failure reopened a completed request';
  END IF;
END
$complete$;

RESET ROLE;
DO $assertion$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM identity.account_deletion_requests
     WHERE id = 'ad330000-0000-4000-8000-000000000001'
       AND status = 'completed'
       AND claim_token IS NULL
  ) THEN
    RAISE EXCEPTION 'FAIL: completed deletion request did not remain terminal';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM identity.profiles
     WHERE id = 'ad130000-0000-4000-8000-000000000002'
       AND full_name = 'Deleted account'
       AND email IS NULL
  ) THEN
    RAISE EXCEPTION 'FAIL: successful deletion did not anonymize the profile';
  END IF;
END
$assertion$;

ROLLBACK;
