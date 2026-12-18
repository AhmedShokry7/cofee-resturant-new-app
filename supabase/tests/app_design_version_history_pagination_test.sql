-- Keyset pagination contract for Theme Studio's published version metadata.
-- Every fixture is synthetic and rolls back with this transaction.
begin;

insert into auth.users (id, email)
values
  ('a8900000-0000-4000-8000-000000000001', 'version-owner@test.local'),
  ('a8900000-0000-4000-8000-000000000002', 'version-cashier@test.local');

insert into core.branches (id, brand_id, code, name_ar, name_en, address)
values (
  'a8910000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000001',
  'VERSION_PAGE_TEST', 'فرع اختبار الإصدارات', 'Version Page Test', 'Synthetic fixture'
);

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('a8920000-0000-4000-8000-000000000001', 'a8900000-0000-4000-8000-000000000001', 'active', 'Version Owner', 'version-owner@test.local'),
  ('a8920000-0000-4000-8000-000000000002', 'a8900000-0000-4000-8000-000000000002', 'active', 'Version Cashier', 'version-cashier@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a8920000-0000-4000-8000-000000000001', r.id, null
  from identity.roles r where r.code = 'manager';

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a8920000-0000-4000-8000-000000000002', r.id,
       'a8910000-0000-4000-8000-000000000001'
  from identity.roles r where r.code = 'cashier';

insert into core.app_design_versions (schema_version, document, name, note)
select 1, '{}'::jsonb, 'pagination-fixture-' || n, 'synthetic'
  from generate_series(1, 105) as n;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a8900000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v_first jsonb;
  v_second jsonb;
  v_third jsonb;
  v_first_items jsonb;
  v_second_items jsonb;
  v_third_items jsonb;
  v_second_cursor integer;
  v_third_cursor integer;
  v_first_newest integer;
  v_first_oldest integer;
  v_page jsonb;
  v_items jsonb;
  v_cursor integer;
  v_last_version integer;
  v_version integer;
  v_seen integer := 0;
begin
  if has_function_privilege(
    'anon',
    'public.admin_list_app_design_versions_page(integer,integer)',
    'EXECUTE'
  ) then
    raise exception 'anonymous role can execute version page RPC';
  end if;
  if not has_function_privilege(
    'authenticated',
    'public.admin_list_app_design_versions_page(integer,integer)',
    'EXECUTE'
  ) then
    raise exception 'authenticated role cannot execute version page RPC';
  end if;

  v_first := public.admin_list_app_design_versions_page(null, 2);
  v_first_items := v_first -> 'items';
  if jsonb_array_length(v_first_items) <> 2
     or v_first ->> 'has_more' <> 'true' then
    raise exception 'first page has wrong size or continuation: %', v_first;
  end if;
  v_first_newest := (v_first_items -> 0 ->> 'version_number')::integer;
  v_first_oldest := (v_first_items -> 1 ->> 'version_number')::integer;
  if v_first_newest <= v_first_oldest
     or (v_first ->> 'next_before_version')::integer <> v_first_oldest then
    raise exception 'first page order or cursor is wrong: %', v_first;
  end if;

  v_second_cursor := (v_first ->> 'next_before_version')::integer;
  v_second := public.admin_list_app_design_versions_page(v_second_cursor, 2);
  v_second_items := v_second -> 'items';
  if jsonb_array_length(v_second_items) <> 2
     or v_second ->> 'has_more' <> 'true' then
    raise exception 'second page has wrong size or continuation: %', v_second;
  end if;
  if (v_second_items -> 0 ->> 'version_number')::integer >= v_second_cursor
     or (v_second_items -> 0 ->> 'version_number')::integer <=
        (v_second_items -> 1 ->> 'version_number')::integer then
    raise exception 'second page is not strictly older and descending: %', v_second;
  end if;

  v_third_cursor := (v_second ->> 'next_before_version')::integer;
  v_third := public.admin_list_app_design_versions_page(v_third_cursor, 2);
  v_third_items := v_third -> 'items';
  if jsonb_array_length(v_third_items) <> 2
     or v_third ->> 'has_more' <> 'true' then
    raise exception 'third page has wrong size or continuation: %', v_third;
  end if;

  -- Walk every page and prove the cursor moves monotonically without gaps,
  -- duplicates, or an unbounded response.
  v_cursor := null;
  v_last_version := null;
  loop
    v_page := public.admin_list_app_design_versions_page(v_cursor, 17);
    v_items := v_page -> 'items';
    for v_version in
      select (item ->> 'version_number')::integer
        from jsonb_array_elements(v_items) as item
    loop
      if v_last_version is not null and v_version >= v_last_version then
        raise exception 'version cursor returned duplicate or unordered row %', v_version;
      end if;
      v_last_version := v_version;
      v_seen := v_seen + 1;
    end loop;
    exit when v_page ->> 'has_more' = 'false';
    v_cursor := (v_page ->> 'next_before_version')::integer;
  end loop;
  if v_seen <> 105 then
    raise exception 'pagination returned % rows; expected 105', v_seen;
  end if;

  -- The public RPC enforces a 100-row ceiling even when a caller requests an
  -- extreme value; the next cursor still reaches the remaining five rows.
  v_first := public.admin_list_app_design_versions_page(null, 1000000);
  if jsonb_array_length(v_first -> 'items') <> 100
     or v_first ->> 'has_more' <> 'true'
     or v_first -> 'next_before_version' = 'null'::jsonb then
    raise exception 'page limit handling changed unexpectedly: %', v_first;
  end if;

  -- The migration is security-definer, so verify its explicit function-level
  -- authorization separately from its execute grant.
  perform set_config('request.jwt.claims',
    '{"sub":"a8900000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  begin
    perform public.admin_list_app_design_versions_page(null, 2);
    raise exception 'cashier without design.edit read version history';
  exception when insufficient_privilege then
    null;
  end;
end;
$$;

rollback;
