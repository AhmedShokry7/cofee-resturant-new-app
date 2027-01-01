import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const branchA = "00000000-0000-0000-0000-000000000101";
const branchB = "00000000-0000-0000-0000-000000000102";
const manager = "00000000-0000-0000-0000-000000000111";
const workerA = "00000000-0000-0000-0000-000000000112";
const workerB = "00000000-0000-0000-0000-000000000113";
const site = "00000000-0000-0000-0000-000000000121";

try {
  await db.exec(`
    create role anon;
    create role authenticated;
    create schema auth;
    create schema core;
    create schema hr;
    create schema identity;
    create table identity.permissions(
      id uuid primary key default gen_random_uuid(), code text unique,
      name_ar text, name_en text, description text
    );
    create table identity.roles(id uuid primary key, code text unique);
    create table identity.role_permissions(
      role_id uuid references identity.roles(id),
      permission_id uuid references identity.permissions(id),
      primary key(role_id, permission_id)
    );
    create table identity.staff_members(
      id uuid primary key, user_id uuid, status text, full_name text
    );
    create table identity.staff_roles(staff_id uuid, branch_id uuid);
    create table core.branches(id uuid primary key, is_active boolean);
    create table hr.compensations(
      id uuid primary key, staff_id uuid, effective_from date,
      effective_to date, currency_code text, basic_salary numeric,
      housing_allowance numeric, transport_allowance numeric,
      other_allowance numeric, created_at timestamptz default now()
    );
    create table hr.housing_sites(
      id uuid primary key, name text, monthly_rent numeric,
      lease_starts_on date, lease_ends_on date
    );
    create table hr.housing_occupancies(
      site_id uuid, staff_id uuid, starts_on date, ends_on date
    );
    create table hr.employee_obligations(
      staff_id uuid, status text, due_on date, confirmed_amount numeric,
      expected_amount numeric, coverage_months integer
    );
    create table hr.employee_assets(
      id uuid primary key, branch_id uuid, purchase_cost numeric,
      useful_life_months integer, acquired_on date, status text
    );
    create table hr.employee_asset_assignments(
      asset_id uuid, staff_id uuid, branch_id uuid, starts_on date,
      ends_on date, status text
    );
    create function auth.uid() returns uuid language sql stable as $$
      select nullif(current_setting('test.user_id', true), '')::uuid
    $$;
    create function identity.manages_all_branches() returns boolean
      language sql stable as $$
        select current_setting('test.all_branches', true) = 'true'
      $$;
    create function identity.can_manage_branch(uuid) returns boolean
      language sql stable as $$
        select identity.manages_all_branches() or exists (
          select 1 from identity.staff_roles sr
          join core.branches b on b.id = sr.branch_id
          where sr.staff_id = auth.uid() and sr.branch_id = $1 and b.is_active
        )
      $$;
    create function hr.require_permission(text) returns uuid
      language plpgsql stable as $$
      begin
        if current_setting('test.permission', true) <> $1 then
          raise exception 'permission denied' using errcode='42501';
        end if;
        return auth.uid();
      end
      $$;
    create function hr.can_access_staff(uuid) returns boolean
      language sql stable as $$
        select $1 = auth.uid() or identity.manages_all_branches() or exists (
          select 1 from identity.staff_roles mine
          join identity.staff_roles target using (branch_id)
          where mine.staff_id = auth.uid() and target.staff_id = $1
        )
      $$;
    insert into identity.roles(id, code)
      values ('00000000-0000-0000-0000-000000000131', 'manager'),
        ('00000000-0000-0000-0000-000000000132', 'owner'),
        ('00000000-0000-0000-0000-000000000133', 'branch_manager');
    insert into core.branches values
      ('${branchA}', true), ('${branchB}', true);
    insert into identity.staff_members values
      ('${manager}', '00000000-0000-0000-0000-000000000141', 'active', 'Manager'),
      ('${workerA}', '00000000-0000-0000-0000-000000000142', 'active', 'Worker A'),
      ('${workerB}', '00000000-0000-0000-0000-000000000143', 'active', 'Worker B');
    insert into identity.staff_roles values
      ('${manager}', '${branchA}'), ('${workerA}', '${branchA}'),
      ('${workerB}', '${branchB}');
  `);

  const migration = await Deno.readTextFile(
    new URL(
      "../migrations/20261231184500_hr_employee_cost_planning.sql",
      import.meta.url,
    ),
  );
  await db.exec(migration);
  await db.exec(await Deno.readTextFile(
    new URL("../migrations/20270101200000_hr_employee_asset_costs.sql", import.meta.url),
  ));
  await db.exec(await Deno.readTextFile(
    new URL("../migrations/20270101201000_hr_cost_planning_role_grants.sql", import.meta.url),
  ));
  const roleGrants = await db.query<{ role_count: number }>(`
    select count(*)::integer as role_count
    from identity.role_permissions rp join identity.roles r on r.id=rp.role_id
    join identity.permissions p on p.id=rp.permission_id
    where p.code='hr.cost.read' and r.code in ('owner','branch_manager')
  `);
  if (roleGrants.rows[0].role_count !== 2) {
    throw Error("Owner and branch manager lack explicit cost-read permission");
  }
  await db.exec(`
    insert into hr.compensations(
      id, staff_id, effective_from, effective_to, currency_code,
      basic_salary, housing_allowance, transport_allowance, other_allowance
    ) values
      ('00000000-0000-0000-0000-000000000151', '${workerA}', '2026-01-01', null,
       'SAR', 4000, 500, 200, 100),
      ('00000000-0000-0000-0000-000000000153', '${manager}', '2026-01-01', null,
       'SAR', 5000, 0, 0, 0),
      ('00000000-0000-0000-0000-000000000152', '${workerB}', '2026-01-01', null,
       'USD', 3000, 0, 0, 0);
    insert into hr.housing_sites values
      ('${site}', 'Shared housing', 2400, '2026-01-01', null);
    insert into hr.housing_occupancies values
      ('${site}', '${workerA}', '2026-01-01', null),
      ('${site}', '${workerB}', '2026-01-01', null);
    insert into hr.employee_obligations values
      ('${workerA}', 'planned', '2026-06-01', 1200, 1200, 12),
      ('${workerA}', 'paid', '2026-07-01', 600, 600, 12),
      ('${workerA}', 'planned', '2025-12-01', 900, 900, 12);
    insert into hr.employee_assets values
      ('00000000-0000-0000-0000-000000000161','${branchA}',1200,12,'2026-01-01','assigned');
    insert into hr.employee_asset_assignments values
      ('00000000-0000-0000-0000-000000000161','${workerA}','${branchA}','2026-01-01',null,'assigned');
    set test.user_id='${manager}';
    set test.permission='hr.cost.read';
    set test.all_branches='false';
  `);

  const scoped = await db.query<{
    plan: Array<{
      staff_id: string;
      monthly_planning_total: number;
      housing_rent_share: number;
      asset_monthly_depreciation: number;
      upcoming_renewals_monthly_reserve: number;
    }>;
  }>(`select public.admin_hr_employee_cost_planning('2026-01-01') as plan`);
  const visible = scoped.rows[0].plan;
  if (
    visible.length !== 2 ||
    !visible.some((row) => row.staff_id === manager) ||
    !visible.some((row) => row.staff_id === workerA) ||
    visible.some((row) => row.staff_id === workerB)
  ) {
    throw Error("Cost plan exposed a worker outside the manager's branch");
  }
  if (
    Number(
        visible.find((row) => row.staff_id === workerA)?.housing_rent_share,
      ) !==
      1200 ||
    Number(
      visible.find((row) => row.staff_id === workerA)?.asset_monthly_depreciation,
    ) !== 100 ||
    Number(
        visible.find((row) => row.staff_id === workerA)
          ?.upcoming_renewals_monthly_reserve,
      ) !== 100 ||
    Number(
        visible.find((row) => row.staff_id === workerA)?.monthly_planning_total,
      ) !== 6200
  ) {
    throw Error("Salary, housing share, or unpaid renewal reserve was wrong");
  }

  await db.exec("set test.all_branches='true'");
  const global = await db.query<{
    plan: Array<{
      staff_id: string;
      complete: boolean;
      monthly_planning_total: number | null;
    }>;
  }>(`select public.admin_hr_employee_cost_planning('2026-01-01') as plan`);
  const globalPlan = global.rows[0].plan;
  const nonSar = globalPlan.find((row) => row.staff_id === workerB);
  if (
    globalPlan.length !== 3 || !nonSar || nonSar.complete ||
    nonSar.monthly_planning_total !== null
  ) {
    throw Error("All-branch scope or non-SAR incomplete-total handling failed");
  }

  await db.exec("set test.permission='hr.obligation.read'");
  try {
    await db.query(
      "select public.admin_hr_employee_cost_planning('2026-01-01')",
    );
    throw Error("Cost plan ignored the dedicated cost-read permission");
  } catch (error) {
    if (
      !(error instanceof Error) || !("code" in error) || error.code !== "42501"
    ) throw error;
  }

  const acl = await db.query<{
    anon_execute: boolean;
    authenticated_execute: boolean;
  }>(`
    select
      has_function_privilege(
        'anon', 'public.admin_hr_employee_cost_planning(date)', 'execute'
      ) as anon_execute,
      has_function_privilege(
        'authenticated', 'public.admin_hr_employee_cost_planning(date)', 'execute'
      ) as authenticated_execute
  `);
  if (acl.rows[0].anon_execute || !acl.rows[0].authenticated_execute) {
    throw Error("Cost plan RPC ACL is not authenticated-only");
  }
  console.log(
    "Cost planning branch scope, full branch view, salary/rent/renewal totals, permission gate and ACL passed",
  );
} finally {
  await db.close();
}
