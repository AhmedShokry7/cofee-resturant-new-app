-- Runtime privacy and consent contract for assistant customer memory.
-- All synthetic account and memory fixtures roll back at the end.
\set ON_ERROR_STOP on

begin;

insert into auth.users (id, email) values
  ('a2300000-0000-4000-8000-000000000001', 'assistant-memory-a@test.local'),
  ('a2300000-0000-4000-8000-000000000002', 'assistant-memory-b@test.local');

set local role authenticated;

do $test$
declare
  v_a uuid := 'a2300000-0000-4000-8000-000000000001';
  v_b uuid := 'a2300000-0000-4000-8000-000000000002';
  v_id uuid;
begin
  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_a, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', v_a::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);

  if exists (select 1 from public.assistant_get_consent()) then
    raise exception 'FAIL: new customer unexpectedly has assistant consent';
  end if;

  begin
    perform public.assistant_remember('preference', 'drink:milk', 'oat', 'user_said', 0.9, false, null, null, null, null);
    raise exception 'FAIL: remember succeeded without consent';
  exception when sqlstate '22023' then
    null;
  end;

  perform public.assistant_set_consent(true, false, null);
  v_id := public.assistant_remember('preference', 'drink:milk', 'oat', 'user_said', 0.9, false, null, null, null, null);
  if not exists (select 1 from public.assistant_recall_memory('', 40, null) r where r.id = v_id and r.value = 'oat') then
    raise exception 'FAIL: owner could not recall consented memory';
  end if;

  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_b, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', v_b::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  if exists (select 1 from public.assistant_recall_memory('', 40, v_a)) then
    raise exception 'FAIL: another customer recalled this account memory';
  end if;
  begin
    perform public.assistant_forget(v_id, null, v_a);
    raise exception 'FAIL: another customer deleted this account memory';
  exception when insufficient_privilege then
    null;
  end;

  perform set_config('request.jwt.claims', jsonb_build_object('sub', v_a, 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', v_a::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform public.assistant_set_consent(false, false, null);
  if exists (select 1 from public.assistant_recall_memory('', 40, null)) then
    raise exception 'FAIL: revoked consent did not disable recall';
  end if;
  perform public.assistant_erase(null);
end
$test$;

reset role;

do $catalog$
begin
  if exists (
    select 1 from ai.customer_memory
    where customer_id = 'a2300000-0000-4000-8000-000000000001'
  ) then
    raise exception 'FAIL: erase left customer memory rows';
  end if;
  if not exists (
    select 1 from ai.assistant_memory_consent
    where customer_id = 'a2300000-0000-4000-8000-000000000001'
      and memory_enabled = false
  ) then
    raise exception 'FAIL: erase unexpectedly removed or changed the consent record';
  end if;
  if has_table_privilege('authenticated', 'ai.customer_memory', 'SELECT')
     or has_table_privilege('authenticated', 'ai.customer_memory', 'INSERT')
     or has_table_privilege('authenticated', 'ai.customer_memory', 'UPDATE')
     or has_table_privilege('authenticated', 'ai.customer_memory', 'DELETE') then
    raise exception 'FAIL: authenticated retained direct access to the private memory table';
  end if;
  if has_function_privilege(
       'anon', 'public.assistant_get_consent(uuid)', 'EXECUTE'
     ) or has_function_privilege(
       'anon', 'public.assistant_set_consent(boolean, boolean, uuid)', 'EXECUTE'
     ) or has_function_privilege(
       'anon', 'public.assistant_recall_memory(text, integer, uuid)', 'EXECUTE'
     ) or has_function_privilege(
       'anon', 'public.assistant_remember(text, text, text, text, real, boolean, text, uuid, text, uuid)', 'EXECUTE'
     ) or has_function_privilege(
       'anon', 'public.assistant_forget(uuid, text, uuid)', 'EXECUTE'
     ) or has_function_privilege(
       'anon', 'public.assistant_erase(uuid)', 'EXECUTE'
     ) then
    raise exception 'FAIL: anon can execute a customer-memory RPC';
  end if;
end
$catalog$;

rollback;
