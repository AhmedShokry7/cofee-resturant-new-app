-- Branch read and write RPCs enforce the caller's assigned branch scope.
-- Run only against an isolated database. All fixtures roll back.
begin;

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active)
values
  ('a1500000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'SCOPE-A', 'فرع النطاق أ', 'Scope A', 'A', true),
  ('a1500000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'SCOPE-B', 'فرع النطاق ب', 'Scope B', 'B', true);

insert into auth.users (id, email, phone, phone_confirmed_at)
values
  ('a1500000-0000-4000-8000-000000000011', 'branch-scope@test.local', null, null),
  ('a1500000-0000-4000-8000-000000000012', 'branch-global@test.local', null, null);

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('a1500000-0000-4000-8000-000000000021',
   'a1500000-0000-4000-8000-000000000011', 'active', 'Scoped manager', 'branch-scope@test.local'),
  ('a1500000-0000-4000-8000-000000000022',
   'a1500000-0000-4000-8000-000000000012', 'active', 'Global manager', 'branch-global@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1500000-0000-4000-8000-000000000021', r.id,
       'a1500000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'manager';

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1500000-0000-4000-8000-000000000022', r.id, null
  from identity.roles r where r.code = 'manager';

select set_config(
  'test.admin_branch_scope_expected_total',
  (select count(*)::text from core.branches),
  true
);

set local role authenticated;

select set_config('request.jwt.claims',
  '{"sub":"a1500000-0000-4000-8000-000000000011","role":"authenticated","aud":"authenticated"}', true);

do $test$
declare
  v_rows jsonb;
  v_metrics jsonb;
  v_result jsonb;
  v_denied boolean;
begin
  v_rows := public.admin_branches();
  if jsonb_typeof(v_rows) is distinct from 'array' then
    raise exception 'branch-scoped manager received a malformed branch list: %', v_rows;
  end if;
  if jsonb_array_length(v_rows) is distinct from 1
     or coalesce(v_rows::text like '%Scope B%', false) then
    raise exception 'branch-scoped manager received out-of-scope branch details: %', v_rows;
  end if;

  v_metrics := public.admin_branch_metrics();
  if (v_metrics->>'total')::integer is distinct from 1 then
    raise exception 'branch metrics were not scoped: %', v_metrics;
  end if;

  v_result := public.admin_save_branch(jsonb_build_object(
    'id', 'a1500000-0000-4000-8000-000000000002',
    'code', 'SCOPE-B', 'name_ar', 'Changed B', 'name_en', 'Changed B',
    'address', 'B', 'latitude', null, 'longitude', null,
    'phone', null, 'opens_at', null, 'closes_at', null
  ));
  if v_result->>'reason' is distinct from 'not_found' then
    raise exception 'out-of-scope branch update was not denied: %', v_result;
  end if;

  v_result := public.admin_set_branch_active(
    'a1500000-0000-4000-8000-000000000002', false);
  if v_result->>'reason' is distinct from 'not_found' then
    raise exception 'out-of-scope branch activation change was not denied: %', v_result;
  end if;

  v_result := public.admin_set_branch_image(
    'a1500000-0000-4000-8000-000000000002', 'https://example.test/branch.png');
  if v_result->>'reason' is distinct from 'not_found' then
    raise exception 'out-of-scope branch image change was not denied: %', v_result;
  end if;

  v_result := public.admin_delete_branch(
    'a1500000-0000-4000-8000-000000000002');
  if v_result->>'reason' is distinct from 'not_found' then
    raise exception 'out-of-scope branch deletion was not denied: %', v_result;
  end if;

  v_denied := false;
  begin
    perform public.admin_save_branch_delivery_zone(
      'a1500000-0000-4000-8000-000000000002', null, 'zone', 'zone',
      1, 0, 20, 24, 46, 5, 'fixed', 0, null, null, true, null, 0, null);
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'out-of-scope delivery zone save was not denied';
  end if;

  -- Clients from before polygon support omit the final three arguments.
  if public.admin_save_branch_delivery_zone(
    'a1500000-0000-4000-8000-000000000001', null, 'zone', 'zone',
    1, 0, 20, 24, 46, 5, 'fixed', 0, null, null, true
  ) is null then
    raise exception 'legacy in-scope delivery zone save returned no id';
  end if;

  v_denied := false;
  begin
    perform public.admin_delete_branch_delivery_zone(
      'a1500000-0000-4000-8000-000000000002',
      'a1500000-0000-4000-8000-000000000099');
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then
    raise exception 'out-of-scope delivery zone delete was not denied';
  end if;

  begin
    perform public.admin_save_branch(jsonb_build_object(
      'code', 'SCOPE-C', 'name_ar', 'فرع ج', 'name_en', 'Scope C',
      'address', 'C'));
    raise exception 'branch-scoped manager created a global branch';
  exception when sqlstate '42501' then
    null;
  end;

  if to_regprocedure('public.admin_branches_unscoped_v1()') is null
     or coalesce(has_function_privilege(
       'authenticated', 'public.admin_branches_unscoped_v1()', 'EXECUTE')
     , true)
     or coalesce(has_function_privilege(
       'anon', 'public.admin_branches_unscoped_v1()', 'EXECUTE'), true) then
    raise exception 'unscoped branch helper is directly executable';
  end if;
end;
$test$;

select set_config('request.jwt.claims',
  '{"sub":"a1500000-0000-4000-8000-000000000012","role":"authenticated","aud":"authenticated"}', true);

do $test$
declare
  v_rows jsonb;
  v_metrics jsonb;
  v_result jsonb;
begin
  v_rows := public.admin_branches();
  if jsonb_typeof(v_rows) is distinct from 'array' then
    raise exception 'global manager received a malformed branch list: %', v_rows;
  end if;
  if (
       v_rows @> jsonb_build_array(jsonb_build_object(
         'id', 'a1500000-0000-4000-8000-000000000001'
       ))
       and v_rows @> jsonb_build_array(jsonb_build_object(
         'id', 'a1500000-0000-4000-8000-000000000002'
       ))
     ) is not true then
    raise exception 'global manager lost branch visibility: %', v_rows;
  end if;
  if coalesce(v_rows::text like '%Changed B%', false) then
    raise exception 'out-of-scope branch update changed the branch record: %', v_rows;
  end if;

  v_metrics := public.admin_branch_metrics();
  if (v_metrics->>'total')::integer is distinct from
     current_setting('test.admin_branch_scope_expected_total')::integer then
    raise exception 'global manager metrics changed unexpectedly: %', v_metrics;
  end if;

  v_result := public.admin_save_branch(jsonb_build_object(
    'id', 'a1500000-0000-4000-8000-000000000002',
    'code', 'SCOPE-B', 'name_ar', 'فرع النطاق ب', 'name_en', 'Scope B Updated',
    'address', 'B', 'latitude', null, 'longitude', null,
    'phone', null, 'opens_at', null, 'closes_at', null
  ));
  if v_result->>'ok' is distinct from 'true' then
    raise exception 'global manager could not update a managed branch: %', v_result;
  end if;
end;
$test$;

rollback;
