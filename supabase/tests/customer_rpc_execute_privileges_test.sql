-- Read-only privilege assertions. Run after the local security migration in an
-- isolated Supabase-compatible database; never use the linked manual-test DB.
\set ON_ERROR_STOP on

do $$
begin
  if has_function_privilege('anon',
       'public.recall_learned_answer(text, real)', 'EXECUTE')
     or has_function_privilege('authenticated',
       'public.recall_learned_answer(text, real)', 'EXECUTE')
     or not has_function_privilege('service_role',
       'public.recall_learned_answer(text, real)', 'EXECUTE') then
    raise exception 'FAIL: legacy memory recall overload must remain service_role only';
  end if;

  if has_function_privilege('anon',
       'public.recall_learned_answer(text, real, uuid)', 'EXECUTE')
     or has_function_privilege('authenticated',
       'public.recall_learned_answer(text, real, uuid)', 'EXECUTE')
     or not has_function_privilege('service_role',
       'public.recall_learned_answer(text, real, uuid)', 'EXECUTE') then
    raise exception 'FAIL: customer-memory recall must be service_role only';
  end if;

  if has_function_privilege('anon',
       'public.remember_answer(text, text, text, text, text)', 'EXECUTE')
     or has_function_privilege('authenticated',
       'public.remember_answer(text, text, text, text, text)', 'EXECUTE')
     or not has_function_privilege('service_role',
       'public.remember_answer(text, text, text, text, text)', 'EXECUTE') then
    raise exception 'FAIL: legacy memory write overload must remain service_role only';
  end if;

  if has_function_privilege('anon',
       'public.remember_answer(text, text, text, text, text, text, uuid)', 'EXECUTE')
     or has_function_privilege('authenticated',
       'public.remember_answer(text, text, text, text, text, text, uuid)', 'EXECUTE')
     or not has_function_privilege('service_role',
       'public.remember_answer(text, text, text, text, text, text, uuid)', 'EXECUTE') then
    raise exception 'FAIL: customer-memory write must be service_role only';
  end if;

  if has_function_privilege('anon', 'public.coupon_availability()', 'EXECUTE')
     or not has_function_privilege('authenticated', 'public.coupon_availability()', 'EXECUTE')
     or not has_function_privilege('service_role', 'public.coupon_availability()', 'EXECUTE') then
    raise exception 'FAIL: coupon availability must require an authenticated user';
  end if;
end
$$;

select 'PASS: personal memory RPCs are service_role-only; coupon availability requires authentication'
  as customer_rpc_execute_privileges;
