-- Admin content CRUD goes through security-invoker bridge views. The existing
-- base-table grants and RLS policies remain the authorization boundary; these
-- view grants only make the same operations available through PostgREST.
-- Keep app_settings private: its public view may contain non-public settings.
grant select, insert, update, delete on
  public.legal_documents,
  public.faq_items,
  public.onboarding_slides
  to authenticated;

notify pgrst, 'reload schema';
