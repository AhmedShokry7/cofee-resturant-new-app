-- Enforce a recent Supabase Auth method for sensitive customer operations.
-- The `amr` claim is issued by Auth; app metadata and contact_phone are not
-- accepted as proof. This migration changes local candidates only.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

UPDATE core.customer_verification_policy
SET version = version + 1,
    policy = jsonb_set(
      policy,
      '{sensitive_operations,reauthentication_max_age_seconds}',
      '300'::jsonb,
      true
    ),
    updated_at = clock_timestamp()
WHERE singleton
  AND policy#>'{sensitive_operations,reauthentication_max_age_seconds}' IS DISTINCT FROM '300'::jsonb;

ALTER TABLE core.customer_verification_policy
  ADD CONSTRAINT customer_reauthentication_max_age_fixed
  CHECK (
    policy#>'{sensitive_operations,require_recent_reauthentication}' IS NOT DISTINCT FROM 'true'::jsonb
    AND policy#>'{sensitive_operations,reauthentication_max_age_seconds}' IS NOT DISTINCT FROM '300'::jsonb
  );

CREATE OR REPLACE FUNCTION identity.customer_has_recent_authentication()
RETURNS boolean
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_policy jsonb;
  v_amr jsonb;
  v_max_age_text text;
  v_max_age integer;
  v_last_auth numeric;
  v_now numeric := extract(epoch FROM clock_timestamp());
BEGIN
  IF auth.uid() IS NULL THEN RETURN false; END IF;

  v_policy := identity.customer_verification_policy();
  IF v_policy#>>'{sensitive_operations,require_recent_reauthentication}' IS DISTINCT FROM 'true' THEN
    RAISE EXCEPTION 'sensitive operation policy unavailable' USING ERRCODE='55000';
  END IF;
  v_max_age_text := v_policy#>>'{sensitive_operations,reauthentication_max_age_seconds}';
  IF v_max_age_text IS NULL
     OR v_max_age_text !~ '^[1-9][0-9]{0,2}$'
     OR v_max_age_text::integer <> 300 THEN
    RAISE EXCEPTION 'sensitive operation reauthentication policy invalid' USING ERRCODE='55000';
  END IF;
  v_max_age := v_max_age_text::integer;
  v_amr := auth.jwt()->'amr';
  IF jsonb_typeof(v_amr) IS DISTINCT FROM 'array' THEN RETURN false; END IF;

  SELECT max((v_method->>'timestamp')::numeric)
    INTO v_last_auth
    FROM jsonb_array_elements(v_amr) AS methods(v_method)
   WHERE v_method->>'method' IN ('password','otp','oauth','totp','magiclink','recovery')
     AND coalesce(v_method->>'timestamp','') ~ '^[0-9]+(\.[0-9]+)?$';

  RETURN v_last_auth IS NOT NULL
     AND v_last_auth >= v_now - v_max_age
     AND v_last_auth <= v_now + 30;
END;
$fn$;
ALTER FUNCTION identity.customer_has_recent_authentication() OWNER TO postgres;
REVOKE ALL ON FUNCTION identity.customer_has_recent_authentication() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION identity.require_recent_customer_authentication()
RETURNS void
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = ''
AS $fn$
BEGIN
  IF NOT identity.customer_has_recent_authentication() THEN
    RAISE EXCEPTION 'recent reauthentication required' USING ERRCODE='42501';
  END IF;
END;
$fn$;
ALTER FUNCTION identity.require_recent_customer_authentication() OWNER TO postgres;
REVOKE ALL ON FUNCTION identity.require_recent_customer_authentication() FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.request_account_deletion()
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RAISE insufficient_privilege; END IF;
  PERFORM identity.require_recent_customer_authentication();
  INSERT INTO identity.account_deletion_requests(user_id)
  VALUES(v_uid)
  ON CONFLICT(user_id) DO UPDATE
    SET status='pending', created_at=clock_timestamp(), processed_at=NULL, resolution_note=NULL
    WHERE identity.account_deletion_requests.status='rejected'
  RETURNING id INTO v_id;
  IF v_id IS NULL THEN
    SELECT id INTO v_id
      FROM identity.account_deletion_requests
     WHERE user_id=v_uid;
  END IF;
  RETURN v_id;
END;
$fn$;
ALTER FUNCTION public.request_account_deletion() OWNER TO postgres;
REVOKE ALL ON FUNCTION public.request_account_deletion() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.request_account_deletion() TO authenticated;

COMMIT;
