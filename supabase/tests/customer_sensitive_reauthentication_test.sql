-- Server-side reauthentication contract for account deletion.
\set ON_ERROR_STOP on
BEGIN;
DO $test$
DECLARE
  v_user uuid := extensions.gen_random_uuid();
  v_denied boolean;
  v_request uuid;
  v_now bigint := extract(epoch FROM clock_timestamp())::bigint;
  v_policy jsonb;
BEGIN
  INSERT INTO auth.users(id,email,email_confirmed_at)
  VALUES(v_user,'recent-auth-'||v_user||'@example.invalid',clock_timestamp());
  PERFORM set_config('request.jwt.claim.sub',v_user::text,true);
  PERFORM set_config('request.jwt.claim.role','authenticated',true);

  PERFORM set_config('request.jwt.claims',jsonb_build_object(
    'sub',v_user,'role','authenticated','aud','authenticated',
    'amr',jsonb_build_array(jsonb_build_object('method','token_refresh','timestamp',v_now))
  )::text,true);
  v_denied := false;
  BEGIN
    PERFORM public.request_account_deletion();
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := sqlerrm='recent reauthentication required';
  END;
  IF NOT v_denied THEN RAISE EXCEPTION 'token refresh alone bypassed sensitive-operation reauthentication'; END IF;

  PERFORM set_config('request.jwt.claims',jsonb_build_object(
    'sub',v_user,'role','authenticated','aud','authenticated',
    'amr',jsonb_build_array(jsonb_build_object('method','otp','timestamp',v_now-301))
  )::text,true);
  v_denied := false;
  BEGIN
    PERFORM public.request_account_deletion();
  EXCEPTION WHEN insufficient_privilege THEN
    v_denied := sqlerrm='recent reauthentication required';
  END;
  IF NOT v_denied THEN RAISE EXCEPTION 'stale authentication method was accepted'; END IF;

  PERFORM set_config('request.jwt.claims',jsonb_build_object(
    'sub',v_user,'role','authenticated','aud','authenticated',
    'amr',jsonb_build_array(jsonb_build_object('method','otp','timestamp',v_now))
  )::text,true);
  v_request := public.request_account_deletion();
  IF v_request IS NULL OR NOT EXISTS (
    SELECT 1 FROM identity.account_deletion_requests
     WHERE id=v_request AND user_id=v_user AND status='pending'
  ) THEN
    RAISE EXCEPTION 'fresh verified OTP did not create the authenticated customer request';
  END IF;

  IF identity.customer_has_recent_authentication() IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'fresh Auth AMR should satisfy the five-minute policy';
  END IF;
  SELECT policy INTO v_policy FROM core.customer_verification_policy WHERE singleton;
  v_denied := false;
  BEGIN
    UPDATE core.customer_verification_policy
       SET policy=jsonb_set(policy,'{sensitive_operations,reauthentication_max_age_seconds}','301'::jsonb)
     WHERE singleton;
  EXCEPTION WHEN check_violation THEN
    v_denied := true;
  END;
  IF NOT v_denied THEN RAISE EXCEPTION 'policy update weakened the five-minute reauthentication limit'; END IF;
  PERFORM set_config('request.jwt.claims',jsonb_build_object(
    'sub',v_user,'role','authenticated','aud','authenticated',
    'amr',jsonb_build_array(jsonb_build_object('method','otp','timestamp',v_now+31))
  )::text,true);
  IF identity.customer_has_recent_authentication() IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'future-dated Auth AMR was accepted';
  END IF;
  IF has_function_privilege('authenticated','identity.customer_has_recent_authentication()','EXECUTE')
     OR has_function_privilege('authenticated','identity.require_recent_customer_authentication()','EXECUTE') THEN
    RAISE EXCEPTION 'internal authentication helpers must not be directly callable';
  END IF;
END;
$test$;
ROLLBACK;
