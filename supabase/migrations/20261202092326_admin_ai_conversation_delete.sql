-- Forward-only release for the owner-authorized AI assistant implementation.

-- Staff may remove only their own saved assistant conversation.
create or replace function public.admin_ai_conversation_delete(p_id text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not identity.is_staff() then
    raise exception 'active staff required' using errcode = '42501';
  end if;
  if p_id is null or length(p_id) < 1 or length(p_id) > 80 then
    raise exception 'invalid conversation id' using errcode = '22023';
  end if;
  delete from public.admin_ai_conversations
   where staff_user_id = v_uid and id = p_id;
  return true;
end;
$$;

revoke all on function public.admin_ai_conversation_delete(text) from public, anon;
grant execute on function public.admin_ai_conversation_delete(text) to authenticated;
