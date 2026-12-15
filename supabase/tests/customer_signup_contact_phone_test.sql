-- Rollback-only behavior contract for the contact-phone signup trigger.
-- Run after all numbered migrations on an isolated disposable PostgreSQL DB.
BEGIN;
DO $test$
DECLARE
  v_id uuid := extensions.gen_random_uuid();
  v_invalid_id uuid := extensions.gen_random_uuid();
  v_malformed_type_id uuid := extensions.gen_random_uuid();
  v_duplicate_id uuid := extensions.gen_random_uuid();
  v_phone text;
  v_profiles integer;
  v_trigger_count integer;
  v_security_definer boolean;
  v_empty_search_path boolean;
  v_rejected boolean;
BEGIN
  SELECT count(*) INTO v_trigger_count
    FROM pg_trigger t
    WHERE t.tgrelid='auth.users'::regclass AND t.tgfoid='identity.handle_new_user()'::regprocedure
      AND NOT t.tgisinternal;
  IF v_trigger_count <> 1 THEN RAISE EXCEPTION 'signup trigger binding changed'; END IF;
  SELECT prosecdef, coalesce(proconfig,ARRAY[]::text[]) @> ARRAY['search_path=""']::text[]
    INTO v_security_definer,v_empty_search_path
    FROM pg_proc WHERE oid='identity.handle_new_user()'::regprocedure;
  IF v_security_definer IS DISTINCT FROM true OR v_empty_search_path IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'signup trigger lost security-definer or fixed empty search path';
  END IF;
  IF (SELECT count(*) FROM pg_constraint
       WHERE conrelid='identity.profiles'::regclass AND contype='p') <> 1
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns
       WHERE table_schema='identity' AND table_name='profiles' AND column_name='phone')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns
       WHERE table_schema='identity' AND table_name='profiles' AND column_name='contact_phone'
         AND is_nullable='YES') THEN
    RAISE EXCEPTION 'customer profile identity or nullable phone constraints changed';
  END IF;
  IF EXISTS (SELECT 1 FROM pg_index i
       WHERE i.indrelid='identity.profiles'::regclass AND i.indisunique
         AND pg_get_indexdef(i.indexrelid) ILIKE '%contact_phone%') THEN
    RAISE EXCEPTION 'unverified contact phone must not have a unique index';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
       WHERE conrelid='identity.profiles'::regclass
         AND conname='profiles_contact_phone_e164_check') THEN
    RAISE EXCEPTION 'contact phone storage must enforce normalized E.164';
  END IF;
  IF NOT has_table_privilege('authenticated','public.profiles','SELECT') THEN
    RAISE EXCEPTION 'authenticated profile bridge read permission was lost';
  END IF;
  -- Direct trigger functions cannot be invoked outside trigger context. Exercise
  -- the same trigger body by inserting synthetic Auth rows only in replay DB.
  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES (v_id, 'contact-phone-trigger@example.invalid',
          '{"full_name":"Signup Test","contact_phone":"050 123 4567"}'::jsonb);
  SELECT contact_phone INTO v_phone FROM identity.profiles WHERE id = v_id;
  IF v_phone IS DISTINCT FROM '+966501234567' THEN
    RAISE EXCEPTION 'valid signup contact phone was not copied to profile';
  END IF;
  IF EXISTS (SELECT 1 FROM auth.users WHERE id = v_id AND phone_confirmed_at IS NOT NULL) THEN
    RAISE EXCEPTION 'signup metadata incorrectly created verified Auth phone';
  END IF;
  IF EXISTS (SELECT 1 FROM auth.users WHERE id = v_id AND phone IS NOT NULL) THEN
    RAISE EXCEPTION 'contact metadata unexpectedly populated Auth phone';
  END IF;
  IF EXISTS (SELECT 1 FROM identity.profiles WHERE id = v_id AND phone IS NOT NULL) THEN
    RAISE EXCEPTION 'contact number leaked into the Auth-verified phone field';
  END IF;
  IF identity.normalize_customer_contact_phone('+966 50-123-4567') IS DISTINCT FROM '+966501234567'
     OR identity.normalize_customer_contact_phone('00966501234567') IS DISTINCT FROM '+966501234567'
     OR identity.normalize_customer_contact_phone('٠٥٠١٢٣٤٥٦٧') IS DISTINCT FROM '+966501234567'
     OR identity.normalize_customer_contact_phone('+111111111') IS NOT NULL THEN
    RAISE EXCEPTION 'Saudi contact phone normalization failed';
  END IF;

  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES (v_invalid_id, 'invalid-contact-phone-trigger@example.invalid',
          '{"contact_phone":"not-a-phone"}'::jsonb);
  SELECT contact_phone INTO v_phone FROM identity.profiles WHERE id = v_invalid_id;
  IF v_phone IS NOT NULL THEN
    RAISE EXCEPTION 'malformed signup contact phone was persisted';
  END IF;
  v_rejected := false;
  BEGIN
    UPDATE identity.profiles SET contact_phone='0501234567' WHERE id=v_invalid_id;
  EXCEPTION WHEN check_violation THEN v_rejected := true;
  END;
  IF NOT v_rejected THEN RAISE EXCEPTION 'direct profile writes must enforce E.164 contact phones'; END IF;

  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES (v_malformed_type_id, 'malformed-type-contact-trigger@example.invalid',
          '{"contact_phone":{"number":"0501234567"}}'::jsonb);
  IF (SELECT contact_phone FROM identity.profiles WHERE id=v_malformed_type_id) IS NOT NULL THEN
    RAISE EXCEPTION 'non-string contact metadata was persisted as a phone';
  END IF;

  INSERT INTO auth.users (id, email, raw_user_meta_data)
  VALUES (v_duplicate_id, 'duplicate-contact-phone-trigger@example.invalid',
          '{"contact_phone":"+966501234567"}'::jsonb);
  IF (SELECT contact_phone FROM identity.profiles WHERE id = v_duplicate_id)
       IS DISTINCT FROM '+966501234567' THEN
    RAISE EXCEPTION 'duplicate unverified contact number unexpectedly prevented signup';
  END IF;

  SELECT count(*) INTO v_profiles FROM identity.profiles WHERE id IN (v_id, v_invalid_id, v_malformed_type_id, v_duplicate_id);
  IF v_profiles <> 4 THEN RAISE EXCEPTION 'signup profiles were not created'; END IF;
  IF EXISTS (SELECT 1 FROM identity.staff_members WHERE user_id IN (v_id,v_invalid_id,v_malformed_type_id,v_duplicate_id)) THEN
    RAISE EXCEPTION 'customer signup crossed into the staff identity table';
  END IF;
END;
$test$;
ROLLBACK;
