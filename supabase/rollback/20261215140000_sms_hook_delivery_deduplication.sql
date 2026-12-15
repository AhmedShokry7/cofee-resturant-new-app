-- Fail closed: delivery claims are the replay guard for signed SMS webhooks.
-- Removing them may duplicate messages and charges. Preserve the table; deploy
-- a forward repair if a function or constraint needs correction.
DO $rollback$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE p.proname = 'claim_auth_sms_hook_delivery'
      AND n.nspname = 'public'
  ) OR EXISTS (
    SELECT 1 FROM identity.auth_sms_hook_delivery_claims
  ) THEN
    RAISE EXCEPTION 'SMS delivery claim rollback refused; use forward recovery';
  END IF;
  RAISE EXCEPTION 'SMS delivery claim rollback is forward-only';
END;
$rollback$;
