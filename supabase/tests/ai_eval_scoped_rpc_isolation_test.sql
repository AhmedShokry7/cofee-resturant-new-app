-- Local synthetic Auth-claim contract for scoped evaluation RPCs.
-- Run only after the Phase 3.2/3.3 evaluation migrations are present.
-- All users, scopes, and fixture rows are rolled back at the end.
\set ON_ERROR_STOP on
begin;

select ai_eval.create_phase3_2_fixture();

insert into auth.users (id, email, email_confirmed_at) values
  ('97f20000-0000-4000-8000-0000000000b1', 'p3-3-scope-a@ai-eval.invalid', now()),
  ('97f20000-0000-4000-8000-0000000000b2', 'p3-3-scope-b@ai-eval.invalid', now()),
  ('97f20000-0000-4000-8000-0000000000b3', 'p3-3-customer@ai-eval.invalid', now());

set local role service_role;
select ai_eval.provision_identity(
  '3c2e0000-0000-4000-8000-000000000001',
  '97f20000-0000-4000-8000-0000000000b1',
  'read_only_employee',
  array['3c2e0000-0000-4000-8000-000000000011'::uuid]
);
select ai_eval.provision_identity(
  '3c2e0000-0000-4000-8000-000000000001',
  '97f20000-0000-4000-8000-0000000000b2',
  'branch_b_employee',
  array['3c2e0000-0000-4000-8000-000000000012'::uuid]
);
select ai_eval.provision_identity(
  '3c2e0000-0000-4000-8000-000000000001',
  '97f20000-0000-4000-8000-0000000000b3',
  'synthetic_customer',
  array['3c2e0000-0000-4000-8000-000000000011'::uuid]
);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b1","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_result jsonb;
  v_denied boolean;
begin
  v_result := public.admin_assistant_eval_metrics_scoped(
    '3c2e0000-0000-4000-8000-000000000001',
    '3c2e0000-0000-4000-8000-000000000011', 'sales'
  );
  if (v_result->'periods'->'current'->>'sales')::numeric <> 61 then
    raise exception 'Branch A scoped sales result mismatch';
  end if;

  v_denied := false;
  begin
    perform public.admin_assistant_eval_metrics_scoped(
      '3c2e0000-0000-4000-8000-000000000001',
      '3c2e0000-0000-4000-8000-000000000012', 'sales'
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Branch A identity read Branch B metrics'; end if;

  v_denied := false;
  begin
    perform public.admin_assistant_eval_metrics_scoped(
      '3c2e0000-0000-4000-8000-000000000001',
      '3c2e0000-0000-4000-8000-000000000011', 'inventory'
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Read-only identity exceeded its capability'; end if;
end;
$$;

select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b2","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_result jsonb;
  v_denied boolean := false;
begin
  v_result := public.admin_assistant_eval_metrics_scoped(
    '3c2e0000-0000-4000-8000-000000000001',
    '3c2e0000-0000-4000-8000-000000000012', 'sales'
  );
  if (v_result->'periods'->'current'->>'sales')::numeric <> 80 then
    raise exception 'Branch B scoped sales result mismatch';
  end if;
  begin
    perform public.admin_assistant_eval_metrics_scoped(
      '3c2e0000-0000-4000-8000-000000000001',
      '3c2e0000-0000-4000-8000-000000000011', 'sales'
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Branch B identity read Branch A metrics'; end if;
end;
$$;

select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b3","role":"authenticated","aud":"authenticated"}', true);
do $$
declare
  v_result jsonb;
  v_denied boolean := false;
begin
  v_result := public.admin_assistant_eval_customer_catalog_scoped(
    '3c2e0000-0000-4000-8000-000000000001',
    '3c2e0000-0000-4000-8000-000000000011'
  );
  if jsonb_array_length(v_result->'products') <> 3 then
    raise exception 'Synthetic customer catalog result mismatch';
  end if;
  begin
    perform public.admin_assistant_eval_metrics_scoped(
      '3c2e0000-0000-4000-8000-000000000001',
      '3c2e0000-0000-4000-8000-000000000011', 'sales'
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Customer identity accessed admin metrics'; end if;
end;
$$;

reset role;
update ai_eval.identities
   set expires_at = now() - interval '1 second'
 where auth_user_id = '97f20000-0000-4000-8000-0000000000b1';
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b1","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_denied boolean := false;
begin
  begin
    perform public.admin_assistant_eval_metrics_scoped(
      '3c2e0000-0000-4000-8000-000000000001',
      '3c2e0000-0000-4000-8000-000000000011', 'sales'
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Expired synthetic identity was accepted'; end if;
end;
$$;

reset role;
update ai_eval.identities
   set is_enabled = false, expires_at = now() + interval '1 day'
 where auth_user_id = '97f20000-0000-4000-8000-0000000000b2';
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-0000000000b2","role":"authenticated","aud":"authenticated"}', true);
do $$
declare v_denied boolean := false;
begin
  begin
    perform public.admin_assistant_eval_metrics_scoped(
      '3c2e0000-0000-4000-8000-000000000001',
      '3c2e0000-0000-4000-8000-000000000012', 'sales'
    );
  exception when sqlstate '42501' then v_denied := true;
  end;
  if not v_denied then raise exception 'Disabled synthetic identity was accepted'; end if;
end;
$$;

reset role;
set local role service_role;
select ai_eval.cleanup_identity(
  '3c2e0000-0000-4000-8000-000000000001',
  '97f20000-0000-4000-8000-0000000000b1'
);
select ai_eval.cleanup_identity(
  '3c2e0000-0000-4000-8000-000000000001',
  '97f20000-0000-4000-8000-0000000000b2'
);
select ai_eval.cleanup_identity(
  '3c2e0000-0000-4000-8000-000000000001',
  '97f20000-0000-4000-8000-0000000000b3'
);
reset role;
delete from auth.users
 where id in (
   '97f20000-0000-4000-8000-0000000000b1',
   '97f20000-0000-4000-8000-0000000000b2',
   '97f20000-0000-4000-8000-0000000000b3'
 );

rollback;
