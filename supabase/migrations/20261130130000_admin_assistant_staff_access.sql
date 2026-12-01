-- Separate profile authorization from provider-key management. Tool RPCs keep
-- enforcing each staff member's domain permissions and branch scope.
create or replace function public.admin_ai_assistant_can_use_agent()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select identity.is_staff()
$fn$;

comment on function public.admin_ai_assistant_can_use_agent() is
  'Allows active staff to enter the private admin assistant profile. Each business tool still enforces its own permission and branch scope.';
revoke all on function public.admin_ai_assistant_can_use_agent() from public, anon;
grant execute on function public.admin_ai_assistant_can_use_agent() to authenticated;

notify pgrst, 'reload schema';
