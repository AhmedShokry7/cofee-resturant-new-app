-- Isolated behavior-test compatibility only. Old SQL test fixtures insert a
-- profile timestamp that the current production schema does not contain.
-- Payment enforcement still reads auth.users.phone_confirmed_at.
alter table identity.profiles add column if not exists phone_verified_at timestamptz;
