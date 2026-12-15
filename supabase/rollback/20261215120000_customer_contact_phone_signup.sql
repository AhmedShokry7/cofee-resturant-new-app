-- Roll back only the local candidate AUTH-01 migration.
-- Preflight: stop if later migrations depend on contact_phone or the normalizer.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';
DO $preflight$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname NOT IN ('pg_catalog','information_schema')
      AND p.oid <> to_regprocedure('identity.handle_new_user()')
      AND pg_get_functiondef(p.oid) LIKE '%contact_phone%'
  ) THEN RAISE EXCEPTION 'later function depends on contact_phone; use forward repair'; END IF;
  IF EXISTS (SELECT 1 FROM identity.profiles WHERE contact_phone IS NOT NULL) THEN
    RAISE EXCEPTION 'contact_phone data exists; preserve it and use forward recovery';
  END IF;
END
$preflight$;

-- Restore the exact previous signup behavior from migration 003, retaining the
-- security-definer owner and existing trigger binding/grants.
CREATE OR REPLACE FUNCTION identity.handle_new_user()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $fn$
BEGIN
  INSERT INTO identity.profiles (id, email, full_name)
  VALUES (new.id, new.email, coalesce(
    new.raw_user_meta_data ->> 'full_name',
    new.raw_user_meta_data ->> 'name',
    split_part(coalesce(new.email, ''), '@', 1)))
  ON CONFLICT (id) DO NOTHING;
  RETURN new;
END;
$fn$;
COMMENT ON FUNCTION identity.handle_new_user() IS
  'Trigger on auth.users: creates identity.profiles row on signup.';

DO $restore_profile_bridge$
DECLARE v_owner name := pg_get_userbyid((SELECT relowner FROM pg_class WHERE oid='public.profiles'::regclass));
BEGIN
  DROP VIEW public.profiles;
  CREATE VIEW public.profiles WITH (security_invoker = true) AS
    SELECT id, full_name, email, phone, avatar_url, branch_id, language,
           last_seen_at, created_at, updated_at
      FROM identity.profiles;
  EXECUTE format('ALTER VIEW public.profiles OWNER TO %I',v_owner);
  REVOKE ALL ON public.profiles FROM PUBLIC, anon;
  GRANT SELECT ON public.profiles TO authenticated;
END
$restore_profile_bridge$;

DROP FUNCTION IF EXISTS identity.normalize_customer_contact_phone(text);
ALTER TABLE identity.profiles DROP CONSTRAINT IF EXISTS profiles_contact_phone_e164_check;
ALTER TABLE identity.profiles DROP COLUMN IF EXISTS contact_phone;
COMMIT;
