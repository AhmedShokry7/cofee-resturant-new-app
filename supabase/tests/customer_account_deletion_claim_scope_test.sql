-- SQL contract test for customer self-claim scope and recent-auth enforcement.
-- This sets request claims directly inside an isolated rollback transaction;
-- it does not exercise Supabase Auth token issuance or an Edge request.
\set ON_ERROR_STOP on

BEGIN;

SELECT set_config('test.customer_deletion_owner', gen_random_uuid()::text, true);
SELECT set_config('test.customer_deletion_other', gen_random_uuid()::text, true);
SELECT set_config('test.customer_deletion_stale', gen_random_uuid()::text, true);
SELECT set_config('test.customer_deletion_owner_request', gen_random_uuid()::text, true);
SELECT set_config('test.customer_deletion_stale_request', gen_random_uuid()::text, true);

INSERT INTO auth.users (id, email, email_confirmed_at)
SELECT current_setting('test.customer_deletion_owner')::uuid,
       'self-claim-owner-' || current_setting('test.customer_deletion_owner') || '@example.invalid',
       now()
UNION ALL
SELECT current_setting('test.customer_deletion_other')::uuid,
       'self-claim-other-' || current_setting('test.customer_deletion_other') || '@example.invalid',
       now()
UNION ALL
SELECT current_setting('test.customer_deletion_stale')::uuid,
       'self-claim-stale-' || current_setting('test.customer_deletion_stale') || '@example.invalid',
       now();

INSERT INTO identity.profiles (id, full_name, email)
SELECT current_setting('test.customer_deletion_owner')::uuid,
       'Self Claim Owner',
       'self-claim-owner-' || current_setting('test.customer_deletion_owner') || '@example.invalid'
UNION ALL
SELECT current_setting('test.customer_deletion_other')::uuid,
       'Other Customer',
       'self-claim-other-' || current_setting('test.customer_deletion_other') || '@example.invalid'
UNION ALL
SELECT current_setting('test.customer_deletion_stale')::uuid,
       'Stale Customer',
       'self-claim-stale-' || current_setting('test.customer_deletion_stale') || '@example.invalid'
ON CONFLICT (id) DO UPDATE
  SET full_name = EXCLUDED.full_name,
      email = EXCLUDED.email;

INSERT INTO identity.account_deletion_requests (id, user_id)
SELECT current_setting('test.customer_deletion_owner_request')::uuid,
       current_setting('test.customer_deletion_owner')::uuid
UNION ALL
SELECT current_setting('test.customer_deletion_stale_request')::uuid,
       current_setting('test.customer_deletion_stale')::uuid;

SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claim.role', 'authenticated', true);

DO $test$
DECLARE
  v_now bigint := extract(epoch FROM clock_timestamp())::bigint;
  v_claim jsonb;
  v_denied boolean;
BEGIN
  -- A recently reauthenticated customer cannot claim another customer's row.
  PERFORM set_config(
    'request.jwt.claim.sub',
    current_setting('test.customer_deletion_other'),
    true
  );
  PERFORM set_config('request.jwt.claims', jsonb_build_object(
    'sub', current_setting('test.customer_deletion_other'),
    'role', 'authenticated',
    'aud', 'authenticated',
    'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', v_now))
  )::text, true);
  v_denied := false;
  BEGIN
    PERFORM public.admin_claim_account_deletion_v2(
      current_setting('test.customer_deletion_owner_request')::uuid
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'FAIL: a customer claimed another customer deletion request';
  END IF;

  -- The owner can claim their own pending request with fresh Auth AMR proof.
  PERFORM set_config(
    'request.jwt.claim.sub',
    current_setting('test.customer_deletion_owner'),
    true
  );
  PERFORM set_config('request.jwt.claims', jsonb_build_object(
    'sub', current_setting('test.customer_deletion_owner'),
    'role', 'authenticated',
    'aud', 'authenticated',
    'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', v_now))
  )::text, true);
  v_claim := public.admin_claim_account_deletion_v2(
    current_setting('test.customer_deletion_owner_request')::uuid
  );
  IF v_claim->>'user_id' <> current_setting('test.customer_deletion_owner')
     OR (v_claim->>'claim_token')::uuid IS NULL THEN
    RAISE EXCEPTION 'FAIL: customer self-claim returned an invalid lease';
  END IF;

  -- A stale proof cannot claim the owner's still-pending request.
  PERFORM set_config(
    'request.jwt.claim.sub',
    current_setting('test.customer_deletion_stale'),
    true
  );
  PERFORM set_config('request.jwt.claims', jsonb_build_object(
    'sub', current_setting('test.customer_deletion_stale'),
    'role', 'authenticated',
    'aud', 'authenticated',
    'amr', jsonb_build_array(jsonb_build_object('method', 'otp', 'timestamp', v_now - 301))
  )::text, true);
  v_denied := false;
  BEGIN
    PERFORM public.admin_claim_account_deletion_v2(
      current_setting('test.customer_deletion_stale_request')::uuid
    );
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN
    RAISE EXCEPTION 'FAIL: stale authentication proof claimed a customer request';
  END IF;
END
$test$;

RESET ROLE;
DO $assertions$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM identity.account_deletion_requests
     WHERE id = current_setting('test.customer_deletion_owner_request')::uuid
       AND status = 'processing'
       AND claim_token IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'FAIL: valid self-claim did not create an active lease';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM identity.account_deletion_requests
     WHERE id = current_setting('test.customer_deletion_stale_request')::uuid
       AND status = 'pending'
       AND claim_token IS NULL
  ) THEN
    RAISE EXCEPTION 'FAIL: denied stale self-claim changed the request';
  END IF;
END
$assertions$;

ROLLBACK;
