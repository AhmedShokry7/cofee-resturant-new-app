-- Rollback-only policy contract. Runs against the disposable migration replay.
BEGIN;
DO $test$
DECLARE v_policy jsonb;
  v_expected_version integer;
  v_phone_required boolean;
  v_finalizer text;
  v_rejected boolean;
  v_customer uuid := extensions.gen_random_uuid();
  v_sms_policy jsonb;
BEGIN
  v_policy := identity.customer_verification_policy();
  SELECT version INTO v_expected_version
    FROM core.customer_verification_policy WHERE singleton;
  IF v_policy->>'mode' IS DISTINCT FROM NULL THEN
    NULL;
  END IF;
  IF v_policy->>'mode' IS DISTINCT FROM 'email_first'
     OR v_policy->>'version' IS DISTINCT FROM v_expected_version::text THEN
    RAISE EXCEPTION 'policy mode/version is not exposed authoritatively';
  END IF;
  IF v_policy#>>'{customer_phone_verification,required_for_customer_workflows}' IS DISTINCT FROM 'false' THEN
    RAISE EXCEPTION 'customer workflow phone verification should be independently disabled';
  END IF;
  IF coalesce((v_policy#>>'{services,online_payment,requires_verified_phone}')::boolean, true) THEN
    RAISE EXCEPTION 'email-first online payment must not require verified phone';
  END IF;
  IF coalesce((v_policy#>>'{services,cash_on_delivery,requires_verified_phone}')::boolean, true) THEN
    RAISE EXCEPTION 'COD phone requirement should follow the central customer setting';
  END IF;
  IF coalesce((v_policy#>>'{services,reservation,requires_valid_contact_phone}')::boolean, false) IS DISTINCT FROM true
     OR coalesce((v_policy#>>'{services,online_payment,requires_valid_contact_phone}')::boolean, false) IS DISTINCT FROM true
     OR coalesce((v_policy#>>'{services,cash_on_delivery,requires_valid_contact_phone}')::boolean, false) IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'checkout and reservation must require valid contact phone';
  END IF;
  BEGIN
    PERFORM identity.customer_verification_policy('unknown_service');
    RAISE EXCEPTION 'invalid/missing policy service should fail closed';
  EXCEPTION WHEN SQLSTATE '55000' THEN NULL;
  END;
  v_rejected := false;
  BEGIN
    PERFORM public.admin_update_customer_verification_policy(
      1,'email_first',jsonb_set(v_policy,'{services,cash_on_delivery,requires_verified_phone}','false'::jsonb),'test bypass');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_rejected := true;
    WHEN SQLSTATE '42501' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'unsafe COD policy update unexpectedly accepted'; END IF;
  v_rejected := false;
  BEGIN
    PERFORM public.admin_update_customer_verification_policy(
      1,'sms_enabled',jsonb_set(v_policy,'{services,online_payment,requires_verified_phone}','true'::jsonb),'invalid trusted phone bypass');
  EXCEPTION WHEN SQLSTATE '22023' THEN v_rejected := true;
    WHEN SQLSTATE '42501' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'invalid policy update unexpectedly accepted'; END IF;
  IF has_function_privilege('anon','identity.require_customer_verification(text)','EXECUTE') THEN
    RAISE EXCEPTION 'anonymous caller can execute customer verification enforcement';
  END IF;
  IF NOT has_function_privilege('authenticated','public.require_customer_verification(text)','EXECUTE')
     OR has_function_privilege('anon','public.require_customer_verification(text)','EXECUTE')
     OR NOT has_function_privilege('authenticated','public.customer_verification_policy(text)','EXECUTE') THEN
    RAISE EXCEPTION 'public PostgREST policy bridge grants are incorrect';
  END IF;
  SELECT (value->>'requires_verified_phone')::boolean
    INTO v_phone_required
    FROM core.customer_verification_policy p,
         jsonb_each(p.policy->'services') AS item(key,value)
   WHERE key='cash_on_delivery';
  IF v_phone_required IS DISTINCT FROM false THEN RAISE EXCEPTION 'COD phone policy is not driven by the central setting'; END IF;
  IF position('identity.require_customer_verification' in pg_get_functiondef(
      'public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint)'::regprocedure
    )) = 0 OR position('identity.require_customer_verification' in pg_get_functiondef(
      'public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)'::regprocedure
    )) = 0 OR position('identity.require_customer_verification' in pg_get_functiondef(
      'public.quote_checkout(uuid,jsonb,text,uuid,text,uuid)'::regprocedure
    )) = 0 THEN
    RAISE EXCEPTION 'current or legacy quote-aware checkout path bypasses policy';
  END IF;
  IF position('identity.require_customer_verification(' in pg_get_functiondef(
      'orders.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure
    )) = 0 OR position('identity.current_customer_phone_verified()' in pg_get_functiondef(
      'orders.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure
    )) > 0 THEN
    RAISE EXCEPTION 'legacy cart checkout still has independent verified-phone enforcement';
  END IF;
  IF position('identity.require_customer_verification(' in pg_get_functiondef(
      'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure
    )) = 0 OR position('identity.current_customer_phone_verified()' in pg_get_functiondef(
      'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure
    )) > 0 THEN
    RAISE EXCEPTION 'legacy line checkout is not governed by the central phone policy';
  END IF;
  v_finalizer := pg_get_functiondef('public.finalize_moyasar_checkout(uuid,uuid)'::regprocedure);
  IF position('identity.require_customer_verification_for_customer(' in v_finalizer) = 0
     OR position('v_user_id' in v_finalizer) = 0 THEN
    RAISE EXCEPTION 'provider finalization path bypasses online-payment policy';
  END IF;
  IF (identity.customer_verification_policy()->'phone_otp'->>'available_only_when_provider_operational')::boolean IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'SMS configuration must remain provider gated';
  END IF;
  IF position('identity.require_customer_verification_for_customer(' in pg_get_functiondef(
      'public.create_customer_reservation(jsonb)'::regprocedure
    )) = 0 OR position('identity.require_customer_verification_for_customer(' in pg_get_functiondef(
      'public.create_my_customer_event_request(jsonb)'::regprocedure
    )) = 0 THEN
    RAISE EXCEPTION 'reservation or event request path bypasses policy';
  END IF;

  -- With the central phone requirement off, a verified email plus valid
  -- unverified contact is enough for ordinary authenticated workflows.
  INSERT INTO auth.users(id,email,email_confirmed_at,raw_user_meta_data)
    VALUES(v_customer,'policy-customer-test@example.invalid',now(),'{"contact_phone":"0501234567"}'::jsonb);
  PERFORM set_config('request.jwt.claim.sub',v_customer::text,true);
  PERFORM set_config('request.jwt.claim.role','authenticated',true);
  PERFORM identity.require_customer_verification('online_payment');
  PERFORM identity.require_customer_verification('cash_on_delivery');
  PERFORM identity.require_customer_verification_for_customer('reservation',v_customer,'0501234567');
  UPDATE identity.profiles SET contact_phone=NULL WHERE id=v_customer;
  v_rejected := false;
  BEGIN
    PERFORM identity.require_customer_verification('cash_on_delivery');
  EXCEPTION WHEN SQLSTATE '42501' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'checkout allowed missing fulfillment contact'; END IF;
  UPDATE identity.profiles SET contact_phone='+966501234567' WHERE id=v_customer;

  -- Turning the central requirement on restores the Auth-verified phone gate.
  v_sms_policy := v_policy - 'mode' - 'version';
  v_sms_policy := jsonb_set(v_sms_policy,'{customer_phone_verification,required_for_customer_workflows}','true'::jsonb);
  v_sms_policy := jsonb_set(v_sms_policy,'{services,online_payment,requires_verified_phone}','true'::jsonb);
  v_sms_policy := jsonb_set(v_sms_policy,'{services,reservation,requires_verified_phone}','true'::jsonb);
  v_sms_policy := jsonb_set(v_sms_policy,'{services,cash_on_delivery,requires_verified_phone}','true'::jsonb);
  UPDATE core.customer_verification_policy SET mode='sms_enabled',policy=v_sms_policy WHERE singleton;
  v_rejected := false;
  BEGIN
    PERFORM identity.require_customer_verification('online_payment');
  EXCEPTION WHEN SQLSTATE '42501' THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'SMS-enabled payment allowed an unverified phone'; END IF;
  UPDATE auth.users SET phone='+966501234567',phone_confirmed_at=now() WHERE id=v_customer;
  PERFORM identity.require_customer_verification('online_payment');
  PERFORM identity.require_customer_verification_for_customer('reservation',v_customer,'0501234567');
END;
$test$;
ROLLBACK;
