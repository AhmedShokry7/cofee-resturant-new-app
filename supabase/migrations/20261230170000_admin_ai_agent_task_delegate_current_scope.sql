-- Issue background read delegation only across branches the authenticated
-- employee can manage at the time the saved task plan is created.
begin;

create or replace function public.admin_ai_agent_task_delegate_issue_current_scope(
  p_task_run_id uuid,
  p_allowed_tools text[],
  p_ttl_seconds integer default 900
) returns jsonb
language plpgsql security definer set search_path = ''
as $function$
declare
  v_branches uuid[];
begin
  if auth.uid() is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  select coalesce(array_agg(branch.id order by branch.id), '{}'::uuid[])
    into v_branches
    from core.branches branch
   where branch.is_active is true
     and identity.can_manage_branch(branch.id);
  if cardinality(v_branches) = 0 then
    raise exception 'no currently managed active branches' using errcode = '42501';
  end if;
  return public.admin_ai_agent_task_delegate_issue(
    p_task_run_id, p_allowed_tools, v_branches, p_ttl_seconds);
end;
$function$;

revoke all on function public.admin_ai_agent_task_delegate_issue_current_scope(
  uuid, text[], integer
) from public, anon, service_role;
grant execute on function public.admin_ai_agent_task_delegate_issue_current_scope(
  uuid, text[], integer
) to authenticated;

commit;
