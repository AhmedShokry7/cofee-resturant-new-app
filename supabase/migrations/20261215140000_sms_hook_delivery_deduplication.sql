-- Claim each signed Supabase Send SMS webhook ID once. This records no phone,
-- OTP, request body, or provider response and keeps retries from resending an
-- already accepted or delivery-uncertain request.
CREATE TABLE IF NOT EXISTS identity.auth_sms_hook_delivery_claims (
  webhook_id text PRIMARY KEY,
  claimed_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  CONSTRAINT auth_sms_hook_delivery_id_shape CHECK (
    webhook_id ~ '^[A-Za-z0-9._-]{8,128}$'
  )
);

ALTER TABLE identity.auth_sms_hook_delivery_claims ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON identity.auth_sms_hook_delivery_claims FROM PUBLIC, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.claim_auth_sms_hook_delivery(
  p_webhook_id text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_rows integer := 0;
BEGIN
  IF current_setting('request.jwt.claim.role', true) IS DISTINCT FROM 'service_role' THEN
    RAISE EXCEPTION 'service role required' USING ERRCODE = '42501';
  END IF;
  IF p_webhook_id IS NULL OR p_webhook_id !~ '^[A-Za-z0-9._-]{8,128}$' THEN
    RAISE EXCEPTION 'invalid webhook id' USING ERRCODE = '22023';
  END IF;

  DELETE FROM identity.auth_sms_hook_delivery_claims
  WHERE claimed_at < pg_catalog.clock_timestamp() - interval '7 days';

  INSERT INTO identity.auth_sms_hook_delivery_claims(webhook_id)
  VALUES (p_webhook_id)
  ON CONFLICT (webhook_id) DO NOTHING;
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RETURN v_rows > 0;
END;
$function$;

ALTER FUNCTION public.claim_auth_sms_hook_delivery(text) OWNER TO postgres;
REVOKE ALL ON FUNCTION public.claim_auth_sms_hook_delivery(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.claim_auth_sms_hook_delivery(text) TO service_role;
