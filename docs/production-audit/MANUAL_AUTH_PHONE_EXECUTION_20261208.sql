-- SUPERSEDED HISTORICAL PACKET — DO NOT EXECUTE.
-- The checkout phone-verification requirement now uses the supported
-- Auth-backed function in migration
-- 20261208141126_enforce_verified_auth_phone_for_checkout.sql. No Auth-owned
-- trigger, index, or Support execution is required for checkout enforcement.
-- This file is retained only as an audit artifact for the abandoned mirror
-- design; its preflight reflects an obsolete implementation.
--
-- MANUAL OWNER EXECUTION PACKET (SUPERSEDED)
-- Migration: 20261126161000_mandatory_verified_customer_phone.sql
-- Target: existing Supabase project webzzasosevzymftgszn / production.
--
-- Historical execution-path assessment:
-- Supabase docs state Dashboard SQL Editor queries run as database role
-- postgres. The linked production postgres role is not superuser, does not own
-- auth.users (owner: supabase_auth_admin), and cannot SET ROLE to that owner.
-- Therefore this packet MUST NOT be run from the Dashboard SQL Editor or the
-- current direct postgres connection. Ask Supabase Support / an authorized
-- managed-database operator to execute this packet in the existing project
-- the Auth-owned objects. That path is not used by the current implementation.
--
-- This is one atomic transaction. Preconditions fail before any DDL. The
-- migration only changes schema/code; it does not update existing profile,
-- auth, order, payment, subscription, or loyalty rows. Unexpected postconditions
-- raise and abort the transaction. If any statement fails, issue ROLLBACK (or
-- close the failed transaction) and do not continue with a partial script.
--
-- Recovery/reversal: before COMMIT, ROLLBACK is the complete reversal. After
-- COMMIT and before any verified phone signups/changes, restore the saved
-- pre-migration definitions in .tmp/verified-recovery-20261208-113203/
-- phone-auth-before-20261126161000.json, drop only the two migration-owned
-- triggers and three migration-owned indexes, remove the appended profile-view
-- column and phone_verified_at column, and drop the four migration-owned
-- identity functions; restore the prior checkout and POS function definitions
-- from that snapshot. Do not run this reversal after verified phone activity:
-- it would remove derived verification state and requires a new reviewed plan.
--
-- Review evidence (no customer values): auth.users owner is
-- supabase_auth_admin; postgres cannot trigger ALTER/INDEX ownership path;
-- profile view is security_invoker; 0 Auth-confirmed phone rows and 0 pending
-- phone changes at review time. Re-run preconditions immediately before use.

BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

DO $preflight$
DECLARE
  v_current_superuser boolean;
BEGIN
  SELECT rolsuper INTO v_current_superuser FROM pg_roles WHERE rolname = current_user;
  IF NOT coalesce(v_current_superuser, false) THEN
    RAISE EXCEPTION 'this packet requires a supported privileged managed-database operator; Dashboard SQL Editor postgres is insufficient';
  END IF;
  IF to_regclass('identity.profiles') IS NULL
     OR to_regclass('public.profiles') IS NULL
     OR to_regprocedure('orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)') IS NULL
     OR to_regprocedure('public.admin_pos_customer_create(text,text,text,text)') IS NULL
     OR to_regprocedure('public.admin_pos_customers_raw(text,integer)') IS NULL THEN
    RAISE EXCEPTION 'required live objects/signatures changed; re-review before execution';
  END IF;
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
     WHERE table_schema='identity' AND table_name='profiles' AND column_name='phone_verified_at'
  ) OR to_regprocedure('identity.phone_e164(text)') IS NOT NULL
    OR EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='auth.users'::regclass AND tgname='tr_auth_sync_verified_customer_phone' AND NOT tgisinternal)
    OR to_regclass('auth.uq_auth_users_pending_phone_change') IS NOT NULL THEN
    RAISE EXCEPTION 'partial or prior phone migration state found; inspect and reconcile first';
  END IF;
  IF coalesce((SELECT reloptions @> ARRAY['security_invoker=true'] FROM pg_class WHERE oid='public.profiles'::regclass),false) IS NOT TRUE
     OR position('phone_verified_at' in pg_get_viewdef('public.profiles'::regclass,true)) > 0 THEN
    RAISE EXCEPTION 'profiles view changed from reviewed baseline; inspect before execution';
  END IF;
  IF (SELECT count(*) FROM auth.users WHERE phone IS NOT NULL AND phone_confirmed_at IS NOT NULL) <> 0
     OR (SELECT count(*) FROM auth.users WHERE nullif(phone_change,'') IS NOT NULL) <> 0 THEN
    RAISE EXCEPTION 'Auth phone state changed since review; run duplicate/backfill analysis and re-review';
  END IF;
  IF position('u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone' in pg_get_functiondef('public.admin_pos_customers_raw(text,integer)'::regprocedure)) = 0
     OR position('identity.phone_e164' in pg_get_functiondef('public.admin_pos_customer_create(text,text,text,text)'::regprocedure)) > 0 THEN
    RAISE EXCEPTION 'POS phone helper definitions changed from reviewed baseline';
  END IF;
END;
$preflight$;

ALTER TABLE identity.profiles
  ADD COLUMN phone_verified_at timestamptz;

-- Append the new field to the existing invoker-secured profile view. Existing
-- column order and grants remain intact; the Customer app already queries this
-- field, and the historical migration omitted it.
CREATE OR REPLACE VIEW public.profiles WITH (security_invoker = true) AS
SELECT id, full_name, email, phone, avatar_url, branch_id, language,
       last_seen_at, created_at, updated_at, phone_verified_at
  FROM identity.profiles;

create or replace function identity.phone_e164(p_phone text)
returns text
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_digits text := regexp_replace(coalesce(p_phone, ''), '[^0-9]', '', 'g');
begin
  if v_digits = '' then return null; end if;
  if left(v_digits, 2) = '00' then
    v_digits := substr(v_digits, 3);
  elsif left(v_digits, 3) = '966' then
    null;
  elsif left(v_digits, 2) = '05' then
    v_digits := '966' || substr(v_digits, 2);
  elsif left(v_digits, 1) = '5' and length(v_digits) = 9 then
    v_digits := '966' || v_digits;
  elsif left(coalesce(p_phone, ''), 1) <> '+' then
    -- Without a country code, only Saudi local mobile formats are unambiguous.
    return null;
  end if;
  if length(v_digits) not between 8 and 15 or left(v_digits, 1) = '0' then
    return null;
  end if;
  return '+' || v_digits;
end;
$fn$;

create unique index if not exists uq_profiles_verified_phone
  on identity.profiles (identity.phone_e164(phone))
  where phone_verified_at is not null and phone is not null;

create or replace function identity.protect_verified_customer_phone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_auth_phone text;
  v_confirmed_at timestamptz;
begin
  select u.phone, u.phone_confirmed_at
    into v_auth_phone, v_confirmed_at
    from auth.users u
   where u.id = new.id;

  if tg_op = 'INSERT' then
    if new.phone is not null or new.phone_verified_at is not null then
      if v_confirmed_at is null
         or new.phone is distinct from v_auth_phone
         or new.phone_verified_at is distinct from v_confirmed_at then
        raise exception 'phone must be verified by Supabase Auth'
          using errcode = '42501';
      end if;
    end if;
  elsif new.phone is distinct from old.phone
     or new.phone_verified_at is distinct from old.phone_verified_at then
    if v_confirmed_at is null
       and new.phone is null
       and new.phone_verified_at is null then
      null;
    elsif v_confirmed_at is null
       or new.phone is distinct from v_auth_phone
       or new.phone_verified_at is distinct from v_confirmed_at then
      raise exception 'phone must be verified by Supabase Auth'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$fn$;

revoke all on function identity.protect_verified_customer_phone() from public, anon, authenticated;
revoke all on function identity.phone_e164(text) from public, anon, authenticated;
grant execute on function identity.phone_e164(text) to authenticated;

-- Reserve in-flight phone-change requests globally. Supabase Auth remains the
-- account/session authority; this index closes the race between two accounts
-- both requesting verification for the same number.
create unique index if not exists uq_auth_users_pending_phone_change
  on auth.users (identity.phone_e164(phone_change))
  where nullif(phone_change, '') is not null;

drop trigger if exists tr_profiles_verified_phone_guard on identity.profiles;
create trigger tr_profiles_verified_phone_guard
  before insert or update on identity.profiles
  for each row execute function identity.protect_verified_customer_phone();

create or replace function identity.sync_verified_customer_phone()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.phone is not null and new.phone_confirmed_at is not null then
    update identity.profiles
       set phone = new.phone,
           phone_verified_at = new.phone_confirmed_at
     where id = new.id
       and (phone is distinct from new.phone
         or phone_verified_at is distinct from new.phone_confirmed_at);
  else
    update identity.profiles
       set phone = null,
           phone_verified_at = null
     where id = new.id
       and (phone is not null or phone_verified_at is not null);
  end if;
  return new;
end;
$fn$;

revoke all on function identity.sync_verified_customer_phone() from public, anon, authenticated;
grant execute on function identity.sync_verified_customer_phone() to supabase_auth_admin;

drop trigger if exists tr_auth_sync_verified_customer_phone on auth.users;
create trigger tr_auth_sync_verified_customer_phone
  after insert or update of phone, phone_confirmed_at on auth.users
  for each row execute function identity.sync_verified_customer_phone();

create or replace function identity.current_customer_phone_verified()
returns boolean
language sql
stable
set search_path = ''
as $fn$
  select exists (
    select 1
      from identity.profiles p
     where p.id = auth.uid()
       and p.phone_verified_at is not null
  );
$fn$;

revoke all on function identity.current_customer_phone_verified() from public, anon;
grant execute on function identity.current_customer_phone_verified() to authenticated, service_role;

-- The customer checkout RPC is SECURITY DEFINER, so enforce the verified-phone
-- requirement here as well as in Flutter's route gate.
do $migration$
declare
  v_definition text;
  v_updated text;
begin
  v_definition := pg_get_functiondef(
    'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure
  );
  v_updated := regexp_replace(
    v_definition,
    '(?m)^[[:space:]]*if v_uid is null then[[:space:]]+raise exception ''authentication required'' using errcode = ''42501'';[[:space:]]+end if;',
    E'  if v_uid is null then\n    raise exception ''authentication required'' using errcode = ''42501'';\n  end if;\n  if not identity.current_customer_phone_verified() then\n    raise exception ''verified phone required'' using errcode = ''42501'';\n  end if;'
  );
  if v_updated = v_definition then
    raise exception 'checkout authorization shape changed; review this packet';
  end if;
  execute v_updated;
end;
$migration$;

-- Make the cashier's existing create/reuse path resolve only verified customer
-- identities, and normalize international E.164 and Saudi-local spellings.
do $migration$
declare
  v_definition text;
  v_updated text;
  v_old text;
  v_new text;
begin
  v_definition := pg_get_functiondef(
    'public.admin_pos_customer_create(text,text,text,text)'::regprocedure
  );
  v_old := 'v_phone_norm := nullif(regexp_replace(v_phone, ''[^0-9+]'', '''', ''g''), '''');';
  v_new := 'v_phone_norm := identity.phone_e164(v_phone);';
  if position(v_old in v_definition) = 0 then
    raise exception 'POS customer create phone normalization changed; review migration';
  end if;
  v_updated := replace(v_definition, v_old, v_new);
  v_new := regexp_replace(
    v_updated,
    $re$where regexp_replace\(coalesce\(p\.phone, ''\), '\[\^0-9\+\]', '', 'g'\)[[:space:]]*=[[:space:]]*v_phone_norm$re$,
    $replacement$where p.phone_verified_at is not null and identity.phone_e164(p.phone) = v_phone_norm$replacement$
  );
  if v_new = v_updated then
    raise exception 'POS registered customer lookup changed; review migration';
  end if;
  execute v_new;
end;
$migration$;

do $migration$
declare
  v_definition text;
  v_updated text;
  v_old text;
  v_new text;
begin
  v_definition := pg_get_functiondef(
    'public.admin_pos_customer_create(text,text,text,text)'::regprocedure
  );
  v_old := 'v_reused     boolean := false;';
  v_new := v_old || E'\n  v_match_count integer := 0;';
  if position(v_old in v_definition) = 0 then
    raise exception 'POS customer variables changed; review migration';
  end if;
  v_updated := replace(v_definition, v_old, v_new);

  v_old := '  insert into orders.pos_customers (';
  v_new := $block$  if v_phone_norm is not null then
    select count(*)::integer into v_match_count
      from orders.pos_customers c
     where identity.phone_e164(c.phone) = v_phone_norm;
    if v_match_count > 1 then
      raise exception 'multiple POS customers match this phone; manual review required'
        using errcode = '23505';
    elsif v_match_count = 1 then
      select * into v_customer
        from orders.pos_customers c
       where identity.phone_e164(c.phone) = v_phone_norm
       limit 1;
      v_reused := true;
    end if;
  end if;

  if v_customer.id is null then
  insert into orders.pos_customers ($block$;
  if position(v_old in v_updated) = 0 then
    raise exception 'POS customer insertion changed; review migration';
  end if;
  v_updated := replace(v_updated, v_old, v_new);

  v_old := '  returning * into v_customer;';
  v_new := v_old || E'\n  end if;';
  if position(v_old in v_updated) = 0 then
    raise exception 'POS customer insert return changed; review migration';
  end if;
  v_updated := replace(v_updated, v_old, v_new);
  execute v_updated;
end;
$migration$;

do $migration$
declare
  v_definition text;
begin
  v_definition := pg_get_functiondef(
    'public.admin_pos_customers_raw(text,integer)'::regprocedure
  );
  -- This deployed helper already emits a registered phone only when Auth
  -- confirms it and the profile value equals auth.users.phone. Preserve that
  -- verified behavior; the stale local patch expected its pre-hardening body.
  if position('u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone' in v_definition) = 0
     or position('auth.users u' in v_definition) = 0 then
    raise exception 'POS customer helper no longer has the reviewed Auth verification guard';
  end if;
end;
$migration$;

DO $postflight$
DECLARE
  v_checkout text := pg_get_functiondef('orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure);
  v_pos_create text := pg_get_functiondef('public.admin_pos_customer_create(text,text,text,text)'::regprocedure);
  v_pos_raw text := pg_get_functiondef('public.admin_pos_customers_raw(text,integer)'::regprocedure);
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='identity' AND table_name='profiles' AND column_name='phone_verified_at')
     OR NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='profiles' AND column_name='phone_verified_at')
     OR NOT EXISTS (SELECT 1 FROM pg_indexes WHERE schemaname='identity' AND indexname='uq_profiles_verified_phone')
     OR NOT EXISTS (SELECT 1 FROM pg_indexes WHERE schemaname='auth' AND indexname='uq_auth_users_pending_phone_change')
     OR NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='identity.profiles'::regclass AND tgname='tr_profiles_verified_phone_guard' AND NOT tgisinternal)
     OR NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='auth.users'::regclass AND tgname='tr_auth_sync_verified_customer_phone' AND NOT tgisinternal) THEN
    RAISE EXCEPTION 'verified-phone schema postcondition failed';
  END IF;
  IF coalesce((SELECT reloptions @> ARRAY['security_invoker=true'] FROM pg_class WHERE oid='public.profiles'::regclass),false) IS NOT TRUE
     OR position('identity.current_customer_phone_verified()' in v_checkout)=0
     OR position('verified phone required' in v_checkout)=0
     OR position('identity.phone_e164' in v_pos_create)=0
     OR position('phone_verified_at' in v_pos_create)=0
     OR position('u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone' in v_pos_raw)=0 THEN
    RAISE EXCEPTION 'verified-phone compatibility/security postcondition failed';
  END IF;
  IF (SELECT relrowsecurity FROM pg_class WHERE oid='identity.profiles'::regclass) IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'profile RLS state changed unexpectedly';
  END IF;
END;
$postflight$;

COMMIT;
