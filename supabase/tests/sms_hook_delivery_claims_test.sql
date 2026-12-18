BEGIN;

DO $test$
DECLARE
  v_first boolean;
  v_duplicate boolean;
  v_rejected boolean := false;
BEGIN
  PERFORM set_config('request.jwt.claim.role', 'service_role', true);
  v_first := public.claim_auth_sms_hook_delivery('test-hook-claim-0001');
  v_duplicate := public.claim_auth_sms_hook_delivery('test-hook-claim-0001');
  IF NOT v_first OR v_duplicate THEN
    RAISE EXCEPTION 'SMS webhook claim was not idempotent';
  END IF;

  IF EXISTS (
    SELECT 1 FROM identity.auth_sms_hook_delivery_claims
    WHERE webhook_id = 'test-hook-claim-0001'
  ) THEN
    -- The storage row intentionally contains only a webhook ID and timestamp.
    NULL;
  ELSE
    RAISE EXCEPTION 'SMS webhook claim was not persisted';
  END IF;

  PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
  BEGIN
    PERFORM public.claim_auth_sms_hook_delivery('test-hook-claim-0002');
  EXCEPTION WHEN insufficient_privilege THEN
    v_rejected := true;
  END;
  IF NOT v_rejected THEN
    RAISE EXCEPTION 'non-service caller claimed SMS delivery';
  END IF;
END;
$test$;

ROLLBACK;
