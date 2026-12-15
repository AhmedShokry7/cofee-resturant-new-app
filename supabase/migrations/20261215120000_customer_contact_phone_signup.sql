-- Preserve a signup phone as an unverified contact field, separate from the
-- Auth-owned verified phone mirrored by later profile-sync deployments.
-- Never copy metadata into identity.profiles.phone or auth.users.phone.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

ALTER TABLE identity.profiles
  ADD COLUMN IF NOT EXISTS contact_phone text;

DO $contact_constraint$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_constraint
    WHERE conrelid='identity.profiles'::regclass
      AND conname='profiles_contact_phone_e164_check') THEN
    ALTER TABLE identity.profiles ADD CONSTRAINT profiles_contact_phone_e164_check
      CHECK (contact_phone IS NULL OR contact_phone ~ '^\+[1-9][0-9]{7,14}$');
  END IF;
END
$contact_constraint$;

-- Keep the PostgREST bridge aligned with the additive profile column.
CREATE OR REPLACE VIEW public.profiles WITH (security_invoker = true) AS
  SELECT id, full_name, email, phone, avatar_url, branch_id, language,
         last_seen_at, created_at, updated_at, contact_phone
    FROM identity.profiles;

CREATE OR REPLACE FUNCTION identity.normalize_customer_contact_phone(p_phone text)
RETURNS text
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $fn$
DECLARE v_text text; v_digits text;
BEGIN
  v_text := translate(btrim(coalesce(p_phone,'')),
    '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹','01234567890123456789');
  IF v_text = '' THEN RETURN NULL; END IF;
  v_digits := regexp_replace(v_text, '[^0-9]', '', 'g');
  IF v_digits = '' THEN RETURN NULL; END IF;
  IF left(v_text,1) = '+' THEN
    IF v_digits ~ '^[1-9][0-9]{7,14}$'
       AND v_digits <> repeat(left(v_digits,1),length(v_digits))
       AND NOT (v_digits ~ '^9660{8}$') THEN RETURN '+' || v_digits; END IF;
    RETURN NULL;
  END IF;
  IF left(v_digits,2) = '00' THEN
    v_digits := substring(v_digits from 3);
    IF v_digits ~ '^[1-9][0-9]{7,14}$'
       AND v_digits <> repeat(left(v_digits,1),length(v_digits))
       AND NOT (v_digits ~ '^9660{8}$') THEN RETURN '+' || v_digits; END IF;
    RETURN NULL;
  END IF;
  IF left(v_digits,2) = '05' AND length(v_digits) = 10 THEN
    RETURN '+966' || substring(v_digits from 2);
  END IF;
  IF left(v_digits,1) = '5' AND length(v_digits) = 9 THEN
    RETURN '+966' || v_digits;
  END IF;
  IF v_digits ~ '^[1-9][0-9]{7,14}$'
     AND v_digits <> repeat(left(v_digits,1),length(v_digits))
     AND NOT (v_digits ~ '^9660{8}$') THEN RETURN '+' || v_digits; END IF;
  RETURN NULL;
END;
$fn$;
REVOKE ALL ON FUNCTION identity.normalize_customer_contact_phone(text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION identity.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $fn$
DECLARE
  v_contact_phone text;
BEGIN
  -- Metadata is user supplied. Normalize and store contact information only.
  v_contact_phone := CASE
    WHEN jsonb_typeof(new.raw_user_meta_data -> 'contact_phone') = 'string'
      THEN identity.normalize_customer_contact_phone(new.raw_user_meta_data ->> 'contact_phone')
    ELSE NULL
  END;

  INSERT INTO identity.profiles (id, email, full_name, contact_phone)
  VALUES (
    new.id,
    new.email,
    coalesce(
      new.raw_user_meta_data ->> 'full_name',
      new.raw_user_meta_data ->> 'name',
      split_part(coalesce(new.email, ''), '@', 1)
    ),
    v_contact_phone
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN new;
END;
$fn$;

COMMENT ON FUNCTION identity.handle_new_user() IS
  'Creates customer profile on Auth signup. A validated E.164 metadata phone is stored in contact_phone only and is never treated as verified.';

COMMENT ON COLUMN identity.profiles.contact_phone IS
  'Customer-supplied contact number; not proof of ownership. Auth verified phone remains in phone and is sourced only from Auth confirmation.';

COMMIT;
