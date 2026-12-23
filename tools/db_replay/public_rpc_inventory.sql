-- Record argument names visible in the isolated schema before rollback tests.
-- OUT arguments in TABLE-returning functions are not part of the request.
select jsonb_object_agg(proname, signatures order by proname)
from (
  select proname, jsonb_agg(jsonb_build_object(
    'args', coalesce(proargnames[1:pronargs], array[]::text[]),
    'required', pronargs - pronargdefaults,
    'anon', has_function_privilege('anon', oid, 'execute'),
    'user', has_function_privilege('authenticated', oid, 'execute'),
    'service', has_function_privilege('service_role', oid, 'execute')
  ) order by oid) as signatures
  from pg_proc
  where pronamespace = 'public'::regnamespace and prokind = 'f'
    and prorettype <> 'trigger'::regtype
  group by proname
) as public_functions;
