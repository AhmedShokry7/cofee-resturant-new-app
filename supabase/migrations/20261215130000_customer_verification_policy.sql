-- Versioned application verification policy. Demo Mode is an audited,
-- account-scoped exception that writes only isolated demo workflows.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

CREATE TABLE IF NOT EXISTS core.customer_verification_policy (
  singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
  version integer NOT NULL CHECK (version > 0),
  mode text NOT NULL CHECK (mode IN ('email_first', 'sms_enabled')),
  policy jsonb NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);

INSERT INTO core.customer_verification_policy(singleton, version, mode, policy)
VALUES (
  true, 1, 'email_first',
  '{
    "authentication": {"email_password_requires_verified_email": true, "email_otp_requires_verified_email": true, "approved_trusted_identity": [], "account_identity_requirement": "email_or_trusted"},
    "contact": {"fulfillment_requires_valid_contact_phone": true, "contact_phone_requires_verification": false},
    "services": {
      "online_payment": {"requires_authenticated_customer": true, "requires_verified_phone": false},
      "reservation": {"requires_authenticated_customer": true, "requires_valid_contact_phone": true, "requires_verified_phone": false},
      "cash_on_delivery": {"requires_authenticated_customer": true, "requires_verified_phone": true, "abuse_controls": ["server_rate_limit", "order_value_limit", "address_velocity_limit", "account_age_check"]}
    },
    "sensitive_operations": {"require_recent_reauthentication": true},
    "phone_otp": {"available_only_when_provider_operational": true},
    "demo": {"enabled": false, "authorized_customer_ids": []}
  }'::jsonb
)
ON CONFLICT (singleton) DO NOTHING;

ALTER TABLE core.customer_verification_policy ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON core.customer_verification_policy FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION identity.customer_verification_policy(p_service text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE v_policy jsonb;
  v_mode text;
  v_version integer;
  v_demo_enabled boolean;
  v_demo_customer boolean := false;
BEGIN
  SELECT policy, mode, version,
         coalesce((policy#>>'{demo,enabled}')::boolean, false)
    INTO v_policy, v_mode, v_version, v_demo_enabled
    FROM core.customer_verification_policy WHERE singleton;
  IF v_policy IS NULL
     OR jsonb_typeof(v_policy) <> 'object'
     OR NOT (v_policy ? 'authentication' AND v_policy ? 'contact' AND v_policy ? 'services') THEN
    RAISE EXCEPTION 'customer verification policy unavailable' USING ERRCODE = '55000';
  END IF;
  IF p_service IS NULL THEN
    IF auth.uid() IS NOT NULL THEN
      v_demo_customer := identity.is_authorized_demo_customer(auth.uid());
    END IF;
    v_policy := jsonb_set(
      jsonb_set(jsonb_set(v_policy, '{mode}', to_jsonb(v_mode), true),
        '{version}', to_jsonb(v_version), true),
      '{demo,authorized}', to_jsonb(v_demo_customer), true);
    -- Never expose the allow-list to ordinary customer sessions.
    IF NOT coalesce(identity.has_permission('settings.write'), false) THEN
      v_policy := jsonb_set(v_policy, '{demo}',
        (v_policy->'demo') - 'authorized_customer_ids', true);
    END IF;
    RETURN v_policy;
  END IF;
  IF NOT (v_policy->'services' ? p_service)
     OR jsonb_typeof(v_policy->'services'->p_service) <> 'object' THEN
    RAISE EXCEPTION 'customer verification service policy unavailable' USING ERRCODE = '55000';
  END IF;
  RETURN v_policy->'services'->p_service;
END;
$fn$;

REVOKE ALL ON FUNCTION identity.customer_verification_policy(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION identity.customer_verification_policy(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION identity.demo_mode_enabled()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT coalesce((policy#>>'{demo,enabled}')::boolean, false)
    FROM core.customer_verification_policy
   WHERE singleton
$fn$;

CREATE OR REPLACE FUNCTION identity.is_authorized_demo_customer(p_customer_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
  SELECT p_customer_id IS NOT NULL
     AND identity.demo_mode_enabled()
     AND EXISTS (
       SELECT 1 FROM identity.profiles p
        WHERE p.id = p_customer_id
          AND NOT EXISTS (
            SELECT 1 FROM identity.staff_members s WHERE s.user_id = p_customer_id
          )
     )
     AND EXISTS (
       SELECT 1 FROM core.customer_verification_policy v
        WHERE v.singleton
          AND coalesce(v.policy#>'{demo,authorized_customer_ids}', '[]'::jsonb)
              ? p_customer_id::text
     )
$fn$;

REVOKE ALL ON FUNCTION identity.demo_mode_enabled() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION identity.is_authorized_demo_customer(uuid) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION identity.require_customer_verification_for_customer(p_service text, p_customer_id uuid, p_contact_phone text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_auth_uid uuid := auth.uid();
  v_uid uuid := coalesce(auth.uid(), p_customer_id);
  v_policy jsonb;
  v_mode text;
  v_requires_contact boolean;
  v_requires_phone boolean;
  v_requires_verified_email boolean;
  v_email_verified boolean;
  v_trusted_identity boolean := false;
  v_contact text;
  v_phone_verified boolean;
BEGIN
  IF v_uid IS NULL OR (v_auth_uid IS NULL AND (auth.role() <> 'service_role' OR p_customer_id IS NULL))
     OR (v_auth_uid IS NOT NULL AND p_customer_id IS NOT NULL AND v_auth_uid <> p_customer_id) THEN
    RAISE EXCEPTION 'authentication required' USING ERRCODE = '42501';
  END IF;
  v_policy := identity.customer_verification_policy(p_service);
  v_mode := identity.customer_verification_policy()->>'mode';
  IF coalesce(v_policy->>'requires_verified_phone','true') !~ '^(true|false)$'
     OR coalesce(v_policy->>'requires_authenticated_customer','true') !~ '^(true|false)$'
     OR coalesce(v_policy->>'requires_valid_contact_phone',
          CASE WHEN p_service='reservation' THEN 'true' ELSE 'false' END) !~ '^(true|false)$' THEN
    RAISE EXCEPTION 'invalid customer verification policy' USING ERRCODE = '55000';
  END IF;
  IF coalesce((v_policy->>'requires_authenticated_customer')::boolean, true) IS NOT TRUE THEN
    RAISE EXCEPTION 'customer policy cannot disable authentication' USING ERRCODE='55000';
  END IF;
  v_requires_contact := coalesce((v_policy->>'requires_valid_contact_phone')::boolean, (p_service = 'reservation'));
  v_requires_phone := coalesce((v_policy->>'requires_verified_phone')::boolean, true);
  v_requires_verified_email := CASE
    WHEN v_mode = 'sms_enabled' AND v_requires_phone THEN false
    ELSE coalesce((identity.customer_verification_policy()->'authentication'
      ->>'email_password_requires_verified_email')::boolean, true)
  END;
  IF v_mode NOT IN ('email_first','sms_enabled') THEN
    RAISE EXCEPTION 'invalid customer verification mode' USING ERRCODE='55000';
  END IF;
  IF (v_mode='sms_enabled' AND NOT v_requires_phone)
     OR (p_service='cash_on_delivery' AND NOT v_requires_phone) THEN
    RAISE EXCEPTION 'customer verification policy cannot weaken phone protection' USING ERRCODE='55000';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM identity.profiles p WHERE p.id = v_uid) THEN
    RAISE EXCEPTION 'customer account required' USING ERRCODE = '42501';
  END IF;

  SELECT u.email_confirmed_at IS NOT NULL, coalesce(
           identity.normalize_customer_contact_phone(p_contact_phone), p.contact_phone),
         u.phone_confirmed_at IS NOT NULL AND nullif(btrim(u.phone), '') IS NOT NULL
    INTO v_email_verified, v_contact, v_phone_verified
    FROM auth.users u LEFT JOIN identity.profiles p ON p.id = u.id WHERE u.id = v_uid;
  IF v_requires_verified_email AND v_email_verified IS DISTINCT FROM true THEN
    IF jsonb_typeof(v_policy->'authentication'->'approved_trusted_identity') <> 'array' THEN
      RAISE EXCEPTION 'approved trusted identity policy is invalid' USING ERRCODE='55000';
    END IF;
    IF jsonb_array_length(v_policy->'authentication'->'approved_trusted_identity') > 0
       AND to_regclass('auth.identities') IS NOT NULL THEN
      SELECT EXISTS (
        SELECT 1
        FROM auth.identities i
        JOIN jsonb_array_elements_text(v_policy->'authentication'->'approved_trusted_identity')
          AS approved(provider) ON approved.provider = i.provider
        WHERE i.user_id = v_uid
      ) INTO v_trusted_identity;
    END IF;
    IF NOT v_trusted_identity THEN
      RAISE EXCEPTION 'verified account identity required' USING ERRCODE = '42501';
    END IF;
  END IF;
  IF v_requires_contact AND (v_contact IS NULL OR v_contact !~ '^\+[1-9][0-9]{7,14}$') THEN
    RAISE EXCEPTION 'valid contact phone required' USING ERRCODE = '42501';
  END IF;
  IF v_requires_phone AND NOT coalesce(v_phone_verified, false) THEN
    RAISE EXCEPTION 'verified phone required' USING ERRCODE = '42501';
  END IF;
  RETURN jsonb_build_object('ok', true, 'policy_version',
    (identity.customer_verification_policy()->>'version')::integer);
END;
$fn$;

CREATE OR REPLACE FUNCTION identity.require_customer_verification_for_customer(p_service text, p_customer_id uuid)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
  SELECT identity.require_customer_verification_for_customer(p_service, p_customer_id, NULL)
$fn$;

CREATE OR REPLACE FUNCTION identity.require_customer_verification(p_service text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
  SELECT identity.require_customer_verification_for_customer(p_service, auth.uid(), NULL)
$fn$;

REVOKE ALL ON FUNCTION identity.require_customer_verification(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION identity.require_customer_verification_for_customer(text,uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION identity.require_customer_verification_for_customer(text,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION identity.require_customer_verification(text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION identity.require_customer_verification_for_customer(text,uuid) TO service_role;
GRANT EXECUTE ON FUNCTION identity.require_customer_verification_for_customer(text,uuid,text) TO authenticated, service_role;

-- Supabase PostgREST serves the public schema only in this project. Publish
-- narrow RPC bridges while keeping policy data and enforcement in identity.
CREATE OR REPLACE FUNCTION public.customer_verification_policy(p_service text DEFAULT NULL)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
  SELECT identity.customer_verification_policy(p_service)
$fn$;
REVOKE ALL ON FUNCTION public.customer_verification_policy(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.customer_verification_policy(text) TO authenticated, service_role;

CREATE OR REPLACE FUNCTION public.require_customer_verification(p_service text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $fn$
  SELECT identity.require_customer_verification(p_service)
$fn$;
REVOKE ALL ON FUNCTION public.require_customer_verification(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.require_customer_verification(text) TO authenticated, service_role;

-- Versioned update surface uses the existing global settings permission and
-- audit log. Application roles cannot write the policy table directly.
CREATE OR REPLACE FUNCTION public.admin_update_customer_verification_policy(
  p_expected_version integer,
  p_mode text,
  p_policy jsonb,
  p_reason text
) RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE v_new_version integer;
  v_demo_ids jsonb;
  v_demo_id uuid;
BEGIN
  IF auth.uid() IS NULL OR NOT identity.has_permission('settings.write') THEN
    RAISE EXCEPTION 'settings.write permission required' USING ERRCODE = '42501';
  END IF;
  IF p_mode NOT IN ('email_first','sms_enabled') OR jsonb_typeof(p_policy) <> 'object'
     OR nullif(btrim(p_reason),'') IS NULL OR length(p_reason) > 500 THEN
    RAISE EXCEPTION 'invalid verification policy update' USING ERRCODE = '22023';
  END IF;
  IF NOT (p_policy ? 'demo') THEN
    p_policy := jsonb_set(p_policy, '{demo}',
      '{"enabled":false,"authorized_customer_ids":[]}'::jsonb, true);
  END IF;
  IF NOT (p_policy ? 'authentication' AND p_policy ? 'contact' AND p_policy ? 'services')
     OR NOT (p_policy->'services' ? 'online_payment'
         AND p_policy->'services' ? 'reservation'
         AND p_policy->'services' ? 'cash_on_delivery') THEN
    RAISE EXCEPTION 'incomplete verification policy' USING ERRCODE = '22023';
  END IF;
  IF p_mode = 'email_first' AND coalesce((p_policy#>>'{services,online_payment,requires_verified_phone}')::boolean,true) IS TRUE THEN
    RAISE EXCEPTION 'email-first online policy must not require verified phone' USING ERRCODE='22023';
  END IF;
  IF p_mode = 'sms_enabled' AND (
       p_policy#>'{services,online_payment,requires_verified_phone}' IS DISTINCT FROM 'true'::jsonb
       OR p_policy#>'{services,reservation,requires_verified_phone}' IS DISTINCT FROM 'true'::jsonb
     ) THEN
    RAISE EXCEPTION 'SMS-enabled online and reservation services require verified phone' USING ERRCODE='22023';
  END IF;
  IF p_policy->'authentication'->'email_password_requires_verified_email' IS DISTINCT FROM 'true'::jsonb
     OR p_policy->'authentication'->'email_otp_requires_verified_email' IS DISTINCT FROM 'true'::jsonb
     OR p_policy->'contact'->'fulfillment_requires_valid_contact_phone' IS DISTINCT FROM 'true'::jsonb
     OR p_policy->'contact'->'contact_phone_requires_verification' IS DISTINCT FROM 'false'::jsonb
     OR p_policy->'sensitive_operations'->'require_recent_reauthentication' IS DISTINCT FROM 'true'::jsonb
     OR p_policy->'phone_otp'->'available_only_when_provider_operational' IS DISTINCT FROM 'true'::jsonb THEN
    RAISE EXCEPTION 'non-overridable authentication safeguards missing' USING ERRCODE='22023';
  END IF;
  IF p_policy#>'{services,online_payment,requires_authenticated_customer}' IS DISTINCT FROM 'true'::jsonb
     OR p_policy#>'{services,reservation,requires_authenticated_customer}' IS DISTINCT FROM 'true'::jsonb
     OR p_policy#>'{services,cash_on_delivery,requires_authenticated_customer}' IS DISTINCT FROM 'true'::jsonb
     OR p_policy#>'{services,reservation,requires_valid_contact_phone}' IS DISTINCT FROM 'true'::jsonb THEN
    RAISE EXCEPTION 'customer service authentication/contact requirements cannot be disabled' USING ERRCODE='22023';
  END IF;
  IF p_policy#>'{services,cash_on_delivery,requires_verified_phone}' IS DISTINCT FROM 'true'::jsonb THEN
    RAISE EXCEPTION 'COD verified-phone protection cannot be disabled' USING ERRCODE='22023';
  END IF;
  IF jsonb_typeof(p_policy->'demo') <> 'object'
     OR p_policy#>'{demo,enabled}' IS NULL
     OR p_policy#>'{demo,enabled}' NOT IN ('true'::jsonb, 'false'::jsonb) THEN
    RAISE EXCEPTION 'invalid demo mode policy' USING ERRCODE='22023';
  END IF;
  IF jsonb_typeof(p_policy#>'{demo,authorized_customer_ids}') <> 'array' THEN
    RAISE EXCEPTION 'invalid demo customer allow-list' USING ERRCODE='22023';
  END IF;
  IF jsonb_array_length(p_policy#>'{demo,authorized_customer_ids}') > 25 THEN
    RAISE EXCEPTION 'invalid demo mode policy' USING ERRCODE='22023';
  END IF;
  v_demo_ids := p_policy#>'{demo,authorized_customer_ids}';
  IF (p_policy#>>'{demo,enabled}')::boolean AND jsonb_array_length(v_demo_ids) = 0 THEN
    RAISE EXCEPTION 'demo mode requires at least one authorized customer' USING ERRCODE='22023';
  END IF;
  FOR v_demo_id IN
    SELECT value::uuid FROM jsonb_array_elements_text(v_demo_ids) AS ids(value)
  LOOP
    IF NOT EXISTS (SELECT 1 FROM identity.profiles p WHERE p.id = v_demo_id)
       OR EXISTS (SELECT 1 FROM identity.staff_members s WHERE s.user_id = v_demo_id) THEN
      RAISE EXCEPTION 'demo mode account must be an existing customer' USING ERRCODE='22023';
    END IF;
  END LOOP;
  UPDATE core.customer_verification_policy
     SET version = version + 1, mode = p_mode, policy = p_policy,
         updated_at = now(), updated_by = auth.uid()
   WHERE singleton AND version = p_expected_version
   RETURNING version INTO v_new_version;
  IF v_new_version IS NULL THEN
    RAISE EXCEPTION 'verification policy version conflict' USING ERRCODE = '40001';
  END IF;
  PERFORM identity.audit('settings.customer_verification_policy.update',
    'customer_verification_policy', NULL, NULL,
    jsonb_build_object('version', v_new_version, 'mode', p_mode,
      'demo_enabled', (p_policy#>>'{demo,enabled}')::boolean,
      'demo_customer_count', jsonb_array_length(v_demo_ids),
      'reason', btrim(p_reason)), NULL);
  RETURN v_new_version;
END;
$fn$;

REVOKE ALL ON FUNCTION public.admin_update_customer_verification_policy(integer,text,jsonb,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_update_customer_verification_policy(integer,text,jsonb,text) TO authenticated;

-- Apply the active service policy to current and legacy checkout RPCs, while
-- keeping retries of an already-created order idempotent. COD defaults to the
-- existing verified-Auth-phone gate; online card/mada uses email-first policy.
DO $checkout_guards$
DECLARE v_signature text; v_oid oid; v_definition text; v_anchor text;
BEGIN
  FOREACH v_signature IN ARRAY ARRAY[
    'public.quote_checkout(uuid,jsonb,text,uuid,text,uuid)',
    'public.quote_checkout(uuid,jsonb,text,uuid,text,uuid,bigint)',
    'public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint)',
    'public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)',
    'orders.place_order(uuid,text,text,uuid,text,text,uuid)'
  ] LOOP
    v_oid := to_regprocedure(v_signature);
    IF v_oid IS NULL THEN RAISE EXCEPTION 'required checkout path missing: %', v_signature; END IF;
    v_definition := pg_get_functiondef(v_oid);
    IF position('identity.require_customer_verification(' in v_definition) = 0 THEN
      v_anchor := '  if v_uid is null then';
      IF position(v_anchor in v_definition) = 0 THEN
        v_anchor := '  IF v_uid IS NULL THEN';
      END IF;
      IF position(v_anchor in v_definition) = 0 THEN RAISE EXCEPTION 'checkout insertion anchor missing in %', v_signature; END IF;
      IF v_signature LIKE 'public.quote_checkout(%' THEN
        v_definition := replace(v_definition, v_anchor,
          E'  perform identity.require_customer_verification(''online_payment'');\n' || v_anchor);
      ELSE
        -- The legacy final-order signature carries fulfillment but no payment
        -- method. Only the trusted captured-payment context uses online policy.
        -- All direct authenticated calls retain COD's verified-phone safeguard.
        v_definition := replace(v_definition, v_anchor,
          E'  perform identity.require_customer_verification(CASE WHEN auth.role() = ''service_role'' AND current_setting(''app.moyasar_snapshot_finalization'', true) = ''on'' THEN ''online_payment'' ELSE ''cash_on_delivery'' END);\n' || v_anchor);
      END IF;
      EXECUTE v_definition;
    END IF;
  END LOOP;
END;
$checkout_guards$;

-- Payment preparation and settlement each enforce the same versioned policy.
-- Finalization is service-only and only reached after provider verification.
DO $moyasar_online_guard$
DECLARE v_signature text; v_oid oid; v_definition text; v_anchor text;
BEGIN
  FOREACH v_signature IN ARRAY ARRAY[
    'public.finalize_moyasar_checkout(uuid,uuid)'
  ] LOOP
    v_oid := to_regprocedure(v_signature);
    IF v_oid IS NULL THEN CONTINUE; END IF;
    v_definition := pg_get_functiondef(v_oid);
    IF position('identity.require_customer_verification_for_customer(' in v_definition)=0 THEN
      v_anchor := '    perform pg_catalog.pg_advisory_xact_lock(';
      IF position(v_anchor in v_definition)=0 THEN
        RAISE EXCEPTION 'finalizer policy insertion anchor unavailable: %',v_signature;
      END IF;
      v_definition := replace(v_definition, v_anchor,
        E'    perform identity.require_customer_verification_for_customer(''online_payment'', v_user_id);\n' || v_anchor);
      IF position('identity.require_customer_verification_for_customer(' in v_definition)=0 THEN
        RAISE EXCEPTION 'finalizer anchor unavailable: %',v_signature;
      END IF;
      EXECUTE v_definition;
    END IF;
  END LOOP;
END;
$moyasar_online_guard$;

CREATE OR REPLACE FUNCTION public.create_my_customer_event_request(p_payload jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_profile identity.profiles%rowtype;
  v_contact text;
  v_id uuid := gen_random_uuid();
  v_type text := lower(btrim(coalesce(p_payload->>'occasion_type','')));
  v_occasion_name text := nullif(btrim(coalesce(p_payload->>'occasion_name','')), '');
  v_space text := lower(btrim(coalesce(p_payload->>'requested_space_type','any')));
  v_branch uuid := nullif(p_payload->>'branch_id','')::uuid;
  v_start timestamptz := nullif(p_payload->>'preferred_start_at','')::timestamptz;
  v_end timestamptz := nullif(p_payload->>'preferred_end_at','')::timestamptz;
  v_guests integer := nullif(p_payload->>'guest_count','')::integer;
  v_budget numeric := nullif(p_payload->>'estimated_budget','')::numeric;
  v_reminder_minutes integer := coalesce(nullif(p_payload->>'reminder_minutes','')::integer,1440);
BEGIN
  PERFORM identity.require_customer_verification_for_customer('reservation', v_uid,
    coalesce(p_payload->>'contact_phone',p_payload->>'phone'));
  v_contact := identity.normalize_customer_contact_phone(
    coalesce(p_payload->>'contact_phone', p_payload->>'phone')
  );
  IF v_contact IS NULL THEN RAISE EXCEPTION 'valid contact phone required' USING ERRCODE='22023'; END IF;
  IF v_type NOT IN ('birthday','graduation','family_gathering','other')
     OR v_space NOT IN ('any','table','room') THEN
    RAISE EXCEPTION 'invalid event type or space' USING ERRCODE='22023';
  END IF;
  IF v_type='other' AND (v_occasion_name IS NULL OR char_length(v_occasion_name)>120) THEN
    RAISE EXCEPTION 'occasion name is required' USING ERRCODE='22023';
  END IF;
  IF v_reminder_minutes NOT IN (60,180,1440) THEN
    RAISE EXCEPTION 'invalid reminder time' USING ERRCODE='22023';
  END IF;
  IF v_branch IS NULL OR NOT EXISTS (SELECT 1 FROM core.branches b WHERE b.id=v_branch AND b.is_active) THEN
    RAISE EXCEPTION 'invalid branch' USING ERRCODE='22023';
  END IF;
  IF v_start IS NULL OR v_start <= now() OR v_end IS NULL OR v_end <= v_start
     OR v_end-v_start < interval '30 minutes' OR v_end-v_start > interval '8 hours'
     OR v_start::date < current_date OR v_start::date > current_date + 365 THEN
    RAISE EXCEPTION 'invalid event time' USING ERRCODE='22023';
  END IF;
  IF v_guests IS NULL OR v_guests < 2 OR v_guests > 40
     OR (v_budget IS NOT NULL AND (v_budget < 0 OR v_budget > 10000000)) THEN
    RAISE EXCEPTION 'invalid event size or budget' USING ERRCODE='22023';
  END IF;
  SELECT * INTO v_profile FROM identity.profiles WHERE id=v_uid;
  INSERT INTO floor.customer_event_requests(
    id,user_id,branch_id,occasion_type,occasion_name,occasion_date,preferred_start_at,
    preferred_end_at,guest_count,requested_space_type,requested_services,
    estimated_budget,reminder_minutes,customer_name,customer_phone,customer_note
  ) VALUES (
    v_id,v_uid,v_branch,
    v_type,
    CASE WHEN v_type='other' THEN v_occasion_name ELSE NULL END,
    v_start::date,
    v_start,
    v_end,
    v_guests,
    v_space,
    nullif(btrim(coalesce(p_payload->>'requested_services','')),''),
    v_budget,
    v_reminder_minutes,
    coalesce(nullif(btrim(v_profile.full_name),''),'Customer'),v_contact,
    nullif(btrim(coalesce(p_payload->>'customer_note','')),'')
  );
  RETURN v_id;
END;
$fn$;
REVOKE ALL ON FUNCTION public.create_my_customer_event_request(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_my_customer_event_request(jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.create_customer_reservation(p_payload jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
DECLARE
  v_uid uuid := auth.uid();
  v_id uuid := gen_random_uuid();
  v_branch uuid := nullif(p_payload->>'branch_id','')::uuid;
  v_space uuid := nullif(p_payload->>'table_id','')::uuid;
  v_reserved_for timestamptz := nullif(p_payload->>'reserved_for','')::timestamptz;
  v_duration integer := coalesce(nullif(p_payload->>'duration_minutes','')::integer,90);
  v_party integer := coalesce(nullif(p_payload->>'party_size','')::integer,2);
  v_type text := lower(btrim(coalesce(p_payload->>'reservation_type','table')));
  v_name text;
  v_phone text;
  v_contact text;
  v_note text := nullif(btrim(coalesce(p_payload->>'note','')),'');
  v_area text;
  v_capacity smallint;
BEGIN
  v_contact := identity.normalize_customer_contact_phone(
    coalesce(p_payload->>'contact_phone', p_payload->>'customer_phone')
  );
  PERFORM identity.require_customer_verification_for_customer('reservation', v_uid, v_contact);
  IF v_type NOT IN ('table','room') THEN RAISE EXCEPTION 'invalid reservation type' USING ERRCODE='22023'; END IF;
  IF v_branch IS NULL OR NOT EXISTS (SELECT 1 FROM core.branches b WHERE b.id=v_branch AND b.is_active) THEN
    RAISE EXCEPTION 'invalid branch' USING ERRCODE='22023';
  END IF;
  IF v_reserved_for IS NULL OR v_reserved_for <= now() THEN RAISE EXCEPTION 'reservation must be in the future' USING ERRCODE='22023'; END IF;
  IF v_duration < 30 OR v_duration > 480 THEN RAISE EXCEPTION 'invalid reservation duration' USING ERRCODE='22023'; END IF;
  IF v_party < 1 OR v_party > 40 THEN RAISE EXCEPTION 'invalid party size' USING ERRCODE='22023'; END IF;
  IF v_space IS NOT NULL THEN
    SELECT t.area,t.capacity INTO v_area,v_capacity FROM floor.tables t
     WHERE t.id=v_space AND t.branch_id=v_branch AND t.is_active=true;
    IF NOT FOUND THEN RAISE EXCEPTION 'selected room or table is unavailable' USING ERRCODE='22023'; END IF;
    IF (v_type='room' AND v_area<>'private_room') OR (v_type='table' AND v_area='private_room') THEN
      RAISE EXCEPTION 'selected space does not match reservation type' USING ERRCODE='22023';
    END IF;
    IF v_capacity<v_party THEN RAISE EXCEPTION 'selected space does not fit party size' USING ERRCODE='22023'; END IF;
  END IF;
  SELECT coalesce(nullif(btrim(p.full_name),''),'Customer'),
         coalesce(v_contact, p.contact_phone, '') INTO v_name,v_phone
    FROM identity.profiles p WHERE p.id=v_uid;
  IF v_phone='' THEN RAISE EXCEPTION 'valid contact phone required' USING ERRCODE='42501'; END IF;
  INSERT INTO floor.reservations(
    id,branch_id,table_id,user_id,source,status,reservation_type,reserved_for,
    duration_minutes,party_size,customer_name,customer_phone,note,customer_note,
    reserved_until,requested_end_at
  ) VALUES (
    v_id,v_branch,v_space,v_uid,'customer','pending',v_type,v_reserved_for,
    v_duration,v_party,v_name,v_phone,coalesce(v_note,''),v_note,
    v_reserved_for+make_interval(mins=>v_duration),v_reserved_for+make_interval(mins=>v_duration)
  );
  RETURN v_id;
END;
$fn$;
REVOKE ALL ON FUNCTION public.create_customer_reservation(jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_customer_reservation(jsonb) TO authenticated;

COMMENT ON TABLE core.customer_verification_policy IS
  'Versioned server-authoritative customer verification policy. Default mode preserves verified-phone protection for COD.';
COMMIT;
