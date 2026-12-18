-- Separate phone OTP provider availability from the phone verification
-- requirement for ordinary authenticated customer workflows.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

UPDATE core.customer_verification_policy
   SET version = version + 1,
       mode = 'email_first',
       policy = jsonb_set(
         jsonb_set(
           jsonb_set(
             jsonb_set(
               jsonb_set(
                 jsonb_set(policy,
                   '{customer_phone_verification}',
                   '{"required_for_customer_workflows":false}'::jsonb, true),
                 '{services,online_payment,requires_verified_phone}', 'false'::jsonb, true),
               '{services,online_payment,requires_valid_contact_phone}', 'true'::jsonb, true),
             '{services,reservation,requires_verified_phone}', 'false'::jsonb, true),
           '{services,cash_on_delivery,requires_verified_phone}', 'false'::jsonb, true),
         '{services,cash_on_delivery,requires_valid_contact_phone}', 'true'::jsonb, true),
       updated_at = now()
 WHERE singleton;

DO $require_customer_phone_policy$
DECLARE
  v_oid oid;
  v_definition text;
  v_old text;
  v_new text;
BEGIN
  v_oid := to_regprocedure('identity.require_customer_verification_for_customer(text,uuid,text)');
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'customer verification function is unavailable';
  END IF;
  v_definition := pg_get_functiondef(v_oid);

  v_old := $old$DECLARE
  v_auth_uid uuid := auth.uid();$old$;
  v_new := $new$DECLARE
  v_auth_uid uuid := auth.uid();
  v_full_policy jsonb;
  v_phone_requirement jsonb;$new$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'verification function declaration changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$  v_policy := identity.customer_verification_policy(p_service);
  v_mode := identity.customer_verification_policy()->>'mode';$old$;
  v_new := $new$  v_policy := identity.customer_verification_policy(p_service);
  v_full_policy := identity.customer_verification_policy();
  v_mode := v_full_policy->>'mode';
  v_phone_requirement := v_full_policy#>'{customer_phone_verification,required_for_customer_workflows}';
  IF jsonb_typeof(v_phone_requirement) IS DISTINCT FROM 'boolean' THEN
    RAISE EXCEPTION 'customer phone verification policy unavailable' USING ERRCODE='55000';
  END IF;$new$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'verification policy lookup changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$  v_requires_phone := coalesce((v_policy->>'requires_verified_phone')::boolean, true);$old$;
  v_new := $new$  v_requires_phone := CASE
    WHEN p_service IN ('online_payment','reservation','cash_on_delivery')
      THEN (v_phone_requirement #>> '{}')::boolean
    ELSE coalesce((v_policy->>'requires_verified_phone')::boolean, true)
  END;$new$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'phone requirement assignment changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$  IF (v_mode='sms_enabled' AND NOT v_requires_phone)
     OR (p_service='cash_on_delivery' AND NOT v_requires_phone) THEN
    RAISE EXCEPTION 'customer verification policy cannot weaken phone protection' USING ERRCODE='55000';
  END IF;
$old$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'legacy phone policy guard changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, '');
  EXECUTE v_definition;
END
$require_customer_phone_policy$;

DO $admin_customer_phone_policy$
DECLARE
  v_oid oid;
  v_definition text;
  v_old text;
  v_new text;
BEGIN
  v_oid := to_regprocedure('public.admin_update_customer_verification_policy(integer,text,jsonb,text)');
  IF v_oid IS NULL THEN
    RAISE EXCEPTION 'Admin verification policy updater is unavailable';
  END IF;
  v_definition := pg_get_functiondef(v_oid);

  v_old := $old$DECLARE v_new_version integer;
  v_demo_ids jsonb;$old$;
  v_new := $new$DECLARE v_new_version integer;
  v_phone_required boolean;
  v_demo_ids jsonb;$new$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'Admin policy declaration changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$  IF p_mode = 'email_first' AND coalesce((p_policy#>>'{services,online_payment,requires_verified_phone}')::boolean,true) IS TRUE THEN
    RAISE EXCEPTION 'email-first online policy must not require verified phone' USING ERRCODE='22023';
  END IF;
  IF p_mode = 'sms_enabled' AND (
       p_policy#>'{services,online_payment,requires_verified_phone}' IS DISTINCT FROM 'true'::jsonb
       OR p_policy#>'{services,reservation,requires_verified_phone}' IS DISTINCT FROM 'true'::jsonb
     ) THEN
    RAISE EXCEPTION 'SMS-enabled online and reservation services require verified phone' USING ERRCODE='22023';
  END IF;
$old$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'Admin mode/verification coupling changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, '');

  v_old := $old$  IF NOT (p_policy ? 'authentication' AND p_policy ? 'contact' AND p_policy ? 'services')
     OR NOT (p_policy->'services' ? 'online_payment'
         AND p_policy->'services' ? 'reservation'
         AND p_policy->'services' ? 'cash_on_delivery') THEN
    RAISE EXCEPTION 'incomplete verification policy' USING ERRCODE = '22023';
  END IF;$old$;
  v_new := $new$  IF NOT (p_policy ? 'authentication' AND p_policy ? 'contact' AND p_policy ? 'services')
     OR NOT (p_policy->'services' ? 'online_payment'
         AND p_policy->'services' ? 'reservation'
         AND p_policy->'services' ? 'cash_on_delivery') THEN
    RAISE EXCEPTION 'incomplete verification policy' USING ERRCODE = '22023';
  END IF;
  IF jsonb_typeof(p_policy->'customer_phone_verification') <> 'object'
     OR p_policy#>'{customer_phone_verification,required_for_customer_workflows}'
          NOT IN ('true'::jsonb, 'false'::jsonb) THEN
    RAISE EXCEPTION 'customer phone verification setting is invalid' USING ERRCODE='22023';
  END IF;
  v_phone_required := (p_policy#>>'{customer_phone_verification,required_for_customer_workflows}')::boolean;
  IF p_policy#>'{services,online_payment,requires_verified_phone}' IS DISTINCT FROM to_jsonb(v_phone_required)
     OR p_policy#>'{services,reservation,requires_verified_phone}' IS DISTINCT FROM to_jsonb(v_phone_required)
     OR p_policy#>'{services,cash_on_delivery,requires_verified_phone}' IS DISTINCT FROM to_jsonb(v_phone_required) THEN
    RAISE EXCEPTION 'service phone requirements must follow the central customer setting' USING ERRCODE='22023';
  END IF;$new$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'Admin policy shape validation changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$     OR p_policy#>'{services,reservation,requires_valid_contact_phone}' IS DISTINCT FROM 'true'::jsonb THEN
$old$;
  v_new := $new$     OR p_policy#>'{services,reservation,requires_valid_contact_phone}' IS DISTINCT FROM 'true'::jsonb
     OR p_policy#>'{services,online_payment,requires_valid_contact_phone}' IS DISTINCT FROM 'true'::jsonb
     OR p_policy#>'{services,cash_on_delivery,requires_valid_contact_phone}' IS DISTINCT FROM 'true'::jsonb THEN
$new$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'Admin contact requirement validation changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, v_new);

  v_old := $old$  IF p_policy#>'{services,cash_on_delivery,requires_verified_phone}' IS DISTINCT FROM 'true'::jsonb THEN
    RAISE EXCEPTION 'COD verified-phone protection cannot be disabled' USING ERRCODE='22023';
  END IF;
$old$;
  IF position(v_old in v_definition) = 0 THEN
    RAISE EXCEPTION 'legacy COD-only phone guard changed; review required';
  END IF;
  v_definition := replace(v_definition, v_old, '');
  EXECUTE v_definition;
END
$admin_customer_phone_policy$;

COMMENT ON COLUMN core.customer_verification_policy.policy IS
  'Versioned application policy. customer_phone_verification.required_for_customer_workflows controls verified Auth phone for ordinary customer checkout and reservation; contact phone remains required and unverified contact is never identity proof.';

COMMIT;
