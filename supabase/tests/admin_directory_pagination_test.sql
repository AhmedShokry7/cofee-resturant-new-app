-- Disposable replay only: bounded customer/staff directory RPC contracts.
-- All rows and role claims are synthetic and the enclosing transaction rolls back.
begin;

do $$ begin
  if to_regprocedure('public.admin_customer_directory(text,text,integer,integer)') is null
     or to_regprocedure('public.admin_staff_directory(text,text,text[],text[],text[],integer,integer)') is null then
    raise exception 'directory RPC migration is missing';
  end if;
end $$;

insert into auth.users (id, email, phone, phone_confirmed_at)
values ('a0000000-0000-4000-8000-000000000001', 'dir-owner@test.local', null, null)
on conflict (id) do nothing;
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('a1000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-000000000001',
        'active', 'Directory Synthetic Owner', 'dir-owner@test.local')
on conflict (id) do nothing;
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a1000000-0000-4000-8000-000000000001', r.id, null
  from identity.roles r where r.code = 'owner'
on conflict do nothing;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a0000000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare v jsonb;
begin
  v := public.admin_customer_directory(null, 'all', 9, 0);
  if (v->>'total')::integer <> 0 or jsonb_array_length(v->'rows') <> 0 then
    raise exception 'empty customer directory must have empty rows and zero total: %', v;
  end if;
end $$;

reset role;

insert into auth.users (id, email, phone, phone_confirmed_at)
select format('a2000000-0000-4000-8000-%012s', to_char(n, 'FM000000000000'))::uuid,
       format('directory-customer-%s@test.local', n), null, now()
  from generate_series(1, 31) n
on conflict (id) do nothing;

update identity.profiles p
   set full_name = format('عميل رقم %s Customer %s', to_char(n, 'FM00'), to_char(n, 'FM00')),
       email = format('directory-customer-%s@test.local', n),
       created_at = now() - make_interval(mins => n),
       is_vip = (n % 3 = 0),
       is_blacklisted = (n % 10 = 0)
  from generate_series(1, 31) n
 where p.email = format('directory-customer-%s@test.local', n);

insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values ('a3000000-0000-4000-8000-000000000001',
        (select id from core.brands order by id limit 1),
        'DIR-TEST', 'فرع الدليل', 'Directory Branch', 'synthetic', true, '{}'::jsonb)
on conflict (id) do nothing;

insert into orders.orders (
  id, order_number, user_id, branch_id, fulfillment_type, status, payment_status,
  subtotal, discount_total, delivery_fee, tax_total, grand_total, idempotency_key
) values (
  'a4000000-0000-4000-8000-000000000001', 'DIR-ORDER-1',
  (select id from auth.users where email = 'directory-customer-1@test.local'),
  'a3000000-0000-4000-8000-000000000001', 'pickup', 'confirmed', 'unpaid',
  10, 0, 0, 0, 10, 'directory-synthetic-order-1'
);

insert into auth.users (id, email, phone, phone_confirmed_at)
select format('a5000000-0000-4000-8000-%012s', to_char(n, 'FM000000000000'))::uuid,
       format('directory-staff-%s@test.local', n), null, null
  from generate_series(1, 24) n
on conflict (id) do nothing;

insert into identity.staff_members (id, user_id, status, full_name, email, created_at)
select format('a6000000-0000-4000-8000-%012s', to_char(n, 'FM000000000000'))::uuid,
       u.id,
       case when n % 3 = 0 then 'invited' when n % 3 = 1 then 'active' else 'suspended' end,
       format('Synthetic Team Member %s', to_char(n, 'FM00')),
       u.email,
       now() - make_interval(mins => n)
  from generate_series(1, 24) n
  join auth.users u on u.email = format('directory-staff-%s@test.local', n)
on conflict (id) do nothing;

insert into identity.staff_roles (staff_id, role_id, branch_id)
select sm.id, r.id, 'a3000000-0000-4000-8000-000000000001'::uuid
  from identity.staff_members sm
  cross join identity.roles r
 where sm.email like 'directory-staff-%@test.local'
   and r.code = 'cashier'
on conflict do nothing;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a0000000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v jsonb;
  v_export jsonb;
  v_selected uuid[];
  v_before integer;
begin
  -- Total/order/boundary behavior, including the final partial and empty pages.
  v := public.admin_customer_directory(null, 'all', 9, 0);
  if (v->>'total')::integer <> 31 or jsonb_array_length(v->'rows') <> 9 then
    raise exception 'customer first page/total mismatch: %', v;
  end if;
  if v->'rows'->0->>'email' <> 'directory-customer-1@test.local'
     or v->'rows'->1->>'email' <> 'directory-customer-2@test.local' then
    raise exception 'customer stable created_at order mismatch: %', v;
  end if;
  v := public.admin_customer_directory(null, 'all', 9, 27);
  if (v->>'total')::integer <> 31 or jsonb_array_length(v->'rows') <> 4 then
    raise exception 'customer final page mismatch: %', v;
  end if;
  v := public.admin_customer_directory(null, 'all', 9, 36);
  if (v->>'total')::integer <> 31 or jsonb_array_length(v->'rows') <> 0 then
    raise exception 'customer beyond-end page mismatch: %', v;
  end if;

  v := public.admin_customer_directory('عميل رقم', 'vip', 1000, 0);
  if (v->>'total')::integer <> 10 or jsonb_array_length(v->'rows') <> 10 then
    raise exception 'Arabic search + VIP filter mismatch: %', v;
  end if;
  v := public.admin_customer_directory('Customer 01', 'buyers', 25, 0);
  if (v->>'total')::integer <> 1 or v->'rows'->0->>'email' <> 'directory-customer-1@test.local' then
    raise exception 'English search + buyers filter mismatch: %', v;
  end if;
  v := public.admin_customer_directory('Customer 01', 'noOrders', 25, 0);
  if (v->>'total')::integer <> 0 then raise exception 'noOrders combination mismatch: %', v; end if;
  v := public.admin_customer_directory(null, 'blacklisted', 100, 0);
  if (v->>'total')::integer <> 3 then raise exception 'blacklist total mismatch: %', v; end if;

  -- IDs selected on two different pages remain members of the full export set.
  v := public.admin_customer_directory(null, 'vip', 9, 0);
  v_selected := array[(v->'rows'->0->>'id')::uuid, (v->'rows'->1->>'id')::uuid];
  v := public.admin_customer_directory(null, 'vip', 9, 9);
  v_selected := v_selected || (v->'rows'->0->>'id')::uuid;
  v_export := public.admin_customers();
  if (select count(*) from jsonb_array_elements(v_export) e
        where (e->>'id')::uuid = any(v_selected)) <> 3 then
    raise exception 'cross-page selection is not represented in full export';
  end if;
  v := public.admin_customer_directory(null, 'vip', 100, 0);
  if (v->>'total')::integer <> (select count(*) from jsonb_array_elements(v_export) e where (e->>'is_vip')::boolean) then
    raise exception 'paged VIP total does not match full export';
  end if;

  -- Staff rows are page-bounded; status and Arabic/English role-name search work.
  v := public.admin_staff_directory(null, 'all', '{}', '{}', '{}', 8, 0);
  if jsonb_array_length(v->'rows') <> 8 or (v->>'total')::integer < 25 then
    raise exception 'staff first page/total mismatch: %', v;
  end if;
  v_before := jsonb_array_length(v->'rows');
  v := public.admin_staff_directory(null, 'all', '{}', '{}', '{}', 8, 8);
  if jsonb_array_length(v->'rows') <> 8 then raise exception 'staff second page size mismatch'; end if;
  if exists (select 1 from jsonb_array_elements(v->'rows') a, jsonb_array_elements(
      public.admin_staff_directory(null, 'all', '{}', '{}', '{}', 8, 0)->'rows') b
      where a->>'id' = b->>'id') then
    raise exception 'staff pages overlap';
  end if;
  v := public.admin_staff_directory('كاشير', 'all', '{}', '{}', '{}', 50, 0);
  if (v->>'total')::integer <> 24 then raise exception 'Arabic role-name search mismatch: %', v; end if;
  v := public.admin_staff_directory('Cashier', 'active', '{}', '{}', '{}', 50, 0);
  if (v->>'total')::integer <> 8 then raise exception 'English role/status filter mismatch: %', v; end if;
  v := public.admin_staff_directory(null, 'invited', '{}', '{}', '{}', 50, 0);
  if (v->>'total')::integer <> 8 then raise exception 'staff status total mismatch: %', v; end if;
  if coalesce((v->'metrics'->>'active')::integer, -1) < 0
     or coalesce((v->'metrics'->>'invited')::integer, -1) < 0
     or coalesce((v->'metrics'->>'suspended')::integer, -1) < 0 then
    raise exception 'staff metrics envelope is incomplete';
  end if;
end $$;

-- The same RPCs must deny an authenticated staff account without the matching
-- permission; no caller-provided branch/search can widen that authorization.
select set_config('request.jwt.claims',
  '{"sub":"a5000000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
do $$ begin
  begin
    perform public.admin_customer_directory(null, 'all', 9, 0);
    raise exception 'customer directory allowed a caller without customers.read';
  exception when insufficient_privilege then null; end;
  begin
    perform public.admin_staff_directory(null, 'all', '{}', '{}', '{}', 8, 0);
    raise exception 'staff directory allowed a caller without admin.staff.read';
  exception when insufficient_privilege then null; end;
end $$;

rollback;
\echo 'PASS admin directory pagination, filtering, permissions and rollback'
