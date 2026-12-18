-- Compatibility no-op for the Auth-owned trigger migration candidate.
--
-- The original source is preserved in
-- legacy_20261126161000_mandatory_verified_customer_phone.sql and the later
-- corrected candidate is protected in ignored recovery artifacts. The hosted
-- project confirms auth.users is owned by supabase_auth_admin; the available
-- postgres role cannot create its index or trigger. Do not alter Auth
-- ownership or require Dashboard SQL Editor privileges this role does not
-- have.
--
-- The supported forward implementation reads phone_confirmed_at from the
-- trusted Auth row by auth.uid() inside an internal SECURITY DEFINER function
-- and enforces it at checkout. POS reads already use auth.users directly.
-- See 20261208141126_enforce_verified_auth_phone_for_checkout.sql.
--
-- Original numbered candidate SHA-256 before compatibility conversion:
-- B8F89041BB200E9942D03033A2AC4BE6A52762A16CF158EDCB47109D34F23338
DO $compatibility$
BEGIN
  NULL;
END
$compatibility$;
