-- Conditional value rollback for the standalone card correction only.
-- Before execution, replace the timestamp below with the `updated_at` value
-- captured by the post-deployment verification query. Do not guess it.
-- Expected UPDATE row count: exactly 1; otherwise stop and inspect Admin edits.
begin;
set local lock_timeout = '2s';
set local statement_timeout = '15s';
set local time zone 'UTC';

do $rollback$
declare
  v_rows integer;
begin
  update payments.payment_methods
     set requires_saved_card = true,
         updated_at = created_at
   where code = 'card'
     and is_active is true
     and is_online is true
     and requires_saved_card is false
     and created_at = timestamptz '2026-10-14 21:32:15.592505+00'
     and updated_at = timestamptz 'REPLACE_WITH_CAPTURED_APPLIED_UPDATED_AT';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then
    raise exception 'rollback refused: expected unchanged corrected row, affected %',v_rows;
  end if;
end
$rollback$;
commit;
