-- Forward-only release for the owner-authorized AI assistant implementation.
-- This unique version avoids colliding with the incomplete local migration ledger.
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
