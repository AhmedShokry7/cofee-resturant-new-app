-- Standalone, approval-gated card eligibility correction.
-- Target: project webzzasosevzymftgszn
-- Read-only preflight observed 2026-12-15; no hosted write has been made.
-- Expected UPDATE row count: exactly 1.
begin;
set local lock_timeout = '2s';
set local statement_timeout = '15s';
set local time zone 'UTC';

do $apply$
declare
  v_rows integer;
begin
  if exists (
    select 1 from supabase_migrations.schema_migrations
    where version = '20261215020000'
       or name = 'moyasar_card_not_saved_only_by_default'
  ) then
    raise exception 'card correction already appears in migration history; stop and verify state';
  end if;

  if not exists (
    select 1 from supabase_migrations.schema_migrations
    where version = '20261214143850'
      and name = 'moyasar_guarded_payment_cutover_20261214'
  ) then
    raise exception 'expected consolidated payment cutover is absent; stop';
  end if;

  if not exists (
    select 1 from payments.payment_methods
    where code = 'mada' and is_active and is_online
      and requires_saved_card is false
      and md5(concat_ws('|',code,is_active::text,is_online::text,
            requires_saved_card::text,created_at::text,updated_at::text)) =
          '8562eca5471a20d86cef7a05b577fe9c'
  ) then
    raise exception 'mada fingerprint/configuration drifted; stop';
  end if;

  update payments.payment_methods
     set requires_saved_card = false,
         updated_at = clock_timestamp()
   where code = 'card'
     and is_active is true
     and is_online is true
     and requires_saved_card is true
     and created_at = updated_at
     and created_at = timestamptz '2026-10-14 21:32:15.592505+00'
     and md5(concat_ws('|',code,is_active::text,is_online::text,
           requires_saved_card::text,created_at::text,updated_at::text)) =
         'eacd453daef743c6d6d142bbb2812306';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'expected one untouched seeded card row; affected %',v_rows;
  end if;

  if not exists (
    select 1 from payments.payment_methods
    where code = 'card' and is_active and is_online
      and requires_saved_card is false
      and created_at = timestamptz '2026-10-14 21:32:15.592505+00'
      and updated_at > created_at
  ) then
    raise exception 'post-update card verification failed';
  end if;
  if not exists (
    select 1 from payments.payment_methods
    where code = 'mada' and is_active and is_online
      and requires_saved_card is false
      and md5(concat_ws('|',code,is_active::text,is_online::text,
            requires_saved_card::text,created_at::text,updated_at::text)) =
          '8562eca5471a20d86cef7a05b577fe9c'
  ) then
    raise exception 'mada changed during card correction';
  end if;
end
$apply$;
commit;
