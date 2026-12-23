-- Keep the current verification policy and its Auth-based checks. Project
-- verified numbers only on future Auth changes, with no historical backfill.
begin;
set local lock_timeout = '3s';
set local statement_timeout = '30s';

alter table identity.profiles add column if not exists phone_verified_at timestamptz;
create unique index if not exists profiles_verified_phone_number_uidx
  on identity.profiles (phone)
  where phone_verified_at is not null and phone is not null;

-- PostgREST serves public.profiles. A writable view must apply the owner RLS
-- policies, and the client must not be able to assign privileged profile flags.
alter view public.profiles set (security_invoker = true);
revoke insert, update on identity.profiles, public.profiles from public, anon, authenticated;
grant insert (id, email, full_name, contact_phone, avatar_url, language)
  on identity.profiles to authenticated;
grant update (full_name, contact_phone, avatar_url, language, last_seen_at, updated_at, phone)
  on identity.profiles, public.profiles to authenticated;

-- Older clients echo the confirmed Auth number on a profile save. Require an
-- exact match with the caller's verified number before accepting such writes.
create or replace function identity.check_customer_profile_phone()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare
  v_verified_phone text;
  v_confirmed_at timestamptz;
begin
  if auth.uid() is distinct from new.id then
    return new;
  end if;
  select identity.normalize_customer_contact_phone(u.phone), u.phone_confirmed_at
    into v_verified_phone, v_confirmed_at
    from auth.users u where u.id = new.id;
  if new.phone is null and (v_confirmed_at is null or v_verified_phone is null) then
    new.phone_verified_at := null;
    return new;
  end if;
  if v_confirmed_at is null or v_verified_phone is null
     or identity.normalize_customer_contact_phone(new.phone) is distinct from v_verified_phone then
    raise exception 'phone must be verified by Supabase Auth' using errcode = '42501';
  end if;
  new.phone := v_verified_phone;
  new.phone_verified_at := v_confirmed_at;
  return new;
end;
$fn$;
revoke all on function identity.check_customer_profile_phone() from public, anon, authenticated;
create or replace trigger tr_profiles_check_customer_phone
  before update of phone on identity.profiles
  for each row execute function identity.check_customer_profile_phone();

create or replace function identity.mirror_confirmed_auth_phone()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare
  v_phone text;
  v_confirmed_at timestamptz;
begin
  if tg_op = 'UPDATE' and new.phone is not distinct from old.phone
     and new.phone_confirmed_at is not distinct from old.phone_confirmed_at then
    return new;
  end if;
  if new.phone_confirmed_at is not null then
    v_phone := identity.normalize_customer_contact_phone(new.phone);
    if v_phone is not null then v_confirmed_at := new.phone_confirmed_at; end if;
  end if;
  update identity.profiles
     set phone = v_phone, phone_verified_at = v_confirmed_at
   where id = new.id and (phone is distinct from v_phone
       or phone_verified_at is distinct from v_confirmed_at);
  return new;
end;
$fn$;
revoke all on function identity.mirror_confirmed_auth_phone() from public, anon, authenticated;
grant execute on function identity.mirror_confirmed_auth_phone() to supabase_auth_admin;
-- Alphabetical ordering places the mirror after on_auth_user_created.
create or replace trigger tr_auth_mirror_confirmed_phone
  after insert or update of phone, phone_confirmed_at on auth.users
  for each row execute function identity.mirror_confirmed_auth_phone();
commit;
