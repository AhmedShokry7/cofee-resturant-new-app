-- PostgREST writes target public.profiles, a security-invoker view.  Grant
-- only the profile columns the authenticated Customer app may update; the
-- underlying identity.profiles RLS policy still limits rows to auth.uid().
begin;
set local lock_timeout = '3s';
set local statement_timeout = '30s';

revoke update on public.profiles from public, anon, authenticated;
grant update (full_name, contact_phone, avatar_url, language,
              last_seen_at, updated_at, phone)
  on public.profiles to authenticated;

do $verify$
begin
  if not (select reloptions @> array['security_invoker=true']
            from pg_catalog.pg_class
           where oid = 'public.profiles'::regclass)
     or not has_column_privilege('authenticated', 'public.profiles', 'full_name', 'UPDATE')
     or not has_column_privilege('authenticated', 'public.profiles', 'contact_phone', 'UPDATE')
     or not has_column_privilege('authenticated', 'public.profiles', 'phone', 'UPDATE')
     or has_column_privilege('authenticated', 'public.profiles', 'branch_id', 'UPDATE')
     or has_column_privilege('anon', 'public.profiles', 'full_name', 'UPDATE') then
    raise exception 'Customer profile view update ACL is not least-privilege';
  end if;
end;
$verify$;

commit;
