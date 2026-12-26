begin;

-- The cashier preview (and the numeric-code lookup) are exposed through
-- SECURITY INVOKER public wrappers, so the authenticated caller also needs
-- EXECUTE on the inner security-definer functions. `preview_qr` was created
-- with its PUBLIC grant revoked and no authenticated grant added, so every
-- cashier preview failed with 42501 before the token was ever looked up;
-- `qr_numeric_code` had the same gap. Both inner functions enforce their own
-- checks (consume permission + managed branch; token ownership), so granting
-- EXECUTE here opens no data the wrappers do not already gate.
grant execute on function subscriptions.preview_qr(text, uuid) to authenticated;
grant execute on function subscriptions.qr_numeric_code(text) to authenticated;

notify pgrst, 'reload schema';
commit;
