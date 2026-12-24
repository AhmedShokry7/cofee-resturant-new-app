-- Rollback for 20261224120000_subscription_qr_preview.
-- Additive-only migration: dropping the preview RPC restores the exact
-- prior state. The live consumption path is unaffected.
begin;
drop function if exists public.preview_subscription_qr(text, uuid);
drop function if exists subscriptions.preview_qr(text, uuid);
notify pgrst, 'reload schema';
commit;
