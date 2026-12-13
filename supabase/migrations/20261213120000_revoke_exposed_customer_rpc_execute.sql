-- Restrict customer-memory mutations and reads to the Edge Function's
-- service_role. Migration 230 added customer UUID parameters (three- and
-- seven-argument signatures) but its revoke statements still target the older
-- two- and five-argument overloads, leaving the new SECURITY DEFINER overloads
-- executable by PUBLIC/anon.
revoke all on function public.recall_learned_answer(text, real, uuid)
  from public, anon, authenticated;
grant execute on function public.recall_learned_answer(text, real, uuid)
  to service_role;

revoke all on function public.remember_answer(
  text, text, text, text, text, text, uuid
) from public, anon, authenticated;
grant execute on function public.remember_answer(
  text, text, text, text, text, text, uuid
) to service_role;

-- coupon_availability is scoped by auth.uid(); anonymous execution returns
-- no customer usage but also exposes system-wide total coupon redemptions.
-- The customer app is signed in to use this endpoint.
revoke all on function public.coupon_availability() from public, anon;
grant execute on function public.coupon_availability() to authenticated, service_role;

notify pgrst, 'reload schema';
