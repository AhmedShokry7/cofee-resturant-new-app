import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const branchA = "00000000-0000-0000-0000-000000000001";
const branchB = "00000000-0000-0000-0000-000000000002";
const alice = "00000000-0000-0000-0000-000000000011";
const bob = "00000000-0000-0000-0000-000000000012";
const charlie = "00000000-0000-0000-0000-000000000013";
try {
  await db.exec(
    `create role anon;create role authenticated;create schema identity;create schema hr;create schema core;create schema extensions;
 create function extensions.gen_random_uuid() returns uuid language sql as $$select gen_random_uuid()$$;
 create table identity.permissions(id bigint generated always as identity primary key,code text unique,name_ar text,name_en text,description text);
 create table identity.roles(id bigint generated always as identity primary key,code text unique);
 create table identity.role_permissions(role_id bigint,permission_id bigint,unique(role_id,permission_id));
 create table identity.staff_members(id uuid primary key,full_name text,status text default 'active');
 create table identity.staff_roles(staff_id uuid,branch_id uuid);
 create table core.branches(id uuid primary key,is_active boolean,name_ar text default 'فرع',name_en text default 'Branch');
 create table hr.employee_documents(id uuid primary key,staff_id uuid,status text);
 create table hr.compensations(id uuid primary key default gen_random_uuid(),staff_id uuid,basic_salary numeric,housing_allowance numeric,transport_allowance numeric,other_allowance numeric,currency_code text,effective_from date,effective_to date,created_at timestamptz default now());
 create function hr.require_permission(text) returns uuid language plpgsql as $$begin
  if current_setting('test.permission',true) <> $1 then raise exception 'denied' using errcode='42501';end if;
  return '${alice}'::uuid;end$$;
 create function hr.can_access_staff(uuid) returns boolean language sql as $$select current_setting('test.all_branches',true)='true' or $1 in ('${alice}'::uuid,'${charlie}'::uuid)$$;
 create function hr.assert_staff_access(uuid) returns uuid language plpgsql as $$begin if not hr.can_access_staff($1) then raise exception 'denied' using errcode='42501';end if;return $1;end$$;
 create function identity.can_manage_branch(uuid) returns boolean language sql as $$select current_setting('test.all_branches',true)='true' or $1='${branchA}'::uuid$$;
 create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
 insert into identity.roles(code) values('manager');
 insert into identity.staff_members(id,full_name) values('${alice}','Alice'),('${bob}','Bob'),('${charlie}','Charlie');
 insert into identity.staff_roles values('${alice}','${branchA}'),('${bob}','${branchB}'),('${charlie}','${branchA}');
 insert into core.branches values('${branchA}',true),('${branchB}',true);
 set test.all_branches='false';set test.permission='hr.housing.manage';`,
  );
  await db.exec(
    await Deno.readTextFile(
      new URL("../migrations/20261231183000_hr_housing.sql", import.meta.url),
    ),
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231180000_hr_employee_obligations.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231184500_hr_employee_cost_planning.sql",
        import.meta.url,
      ),
    ),
  );
  const save =
    "select public.admin_hr_save_housing_site($1::uuid,$2::uuid,$3::text,$4::text,$5::numeric,$6::integer,$7::date,$8::date,$9::integer) as id";
  const site = await db.query<{ id: string }>(save, [
    null,
    branchA,
    "Staff Housing",
    "Address",
    "1200.00",
    1,
    "2026-01-01",
    null,
    1,
  ]);
  const siteId = site.rows[0].id;
  async function denied(sql: string, params: unknown[] = [], code = "42501") {
    try {
      await db.query(sql, params);
      throw Error("Unexpected success");
    } catch (e) {
      if (!(e instanceof Error) || !("code" in e) || e.code !== code) throw e;
    }
  }
  await denied(save, [
    null,
    branchB,
    "Other",
    "",
    1000,
    1,
    "2026-01-01",
    null,
    1,
  ]);
  const assign =
    "select public.admin_hr_assign_housing($1::uuid,$2::uuid,$3::date,$4::date) as id";
  await db.query(assign, [siteId, alice, "2026-12-01", null]);
  await denied(assign, [siteId, alice, "2026-12-05", null], "23505");
  await denied(assign, [siteId, bob, "2026-12-05", null]);
  await denied(assign, [siteId, charlie, "2026-12-05", null], "23514");
  const occupancy = await db.query<{ id: string }>(
    "select id from hr.housing_occupancies where staff_id=$1::uuid",
    [alice],
  );
  await db.query(
    "select public.admin_hr_end_housing_occupancy($1::uuid,$2::date)",
    [occupancy.rows[0].id, "2026-12-15"],
  );
  await db.query(assign, [siteId, charlie, "2026-12-16", null]);
  await db.exec("set test.permission='hr.housing.read'");
  const overview = await db.query<{ data: unknown[] }>(
    "select public.admin_hr_housing_overview('2026-12-15'::date) as data",
  );
  if (overview.rows[0].data.length !== 1) throw Error("Wrong housing scope");
  await denied(save, [
    null,
    branchA,
    "Other",
    "",
    1000,
    1,
    "2026-01-01",
    null,
    1,
  ]);
  await db.exec(
    `insert into hr.compensations(staff_id,basic_salary,housing_allowance,transport_allowance,other_allowance,currency_code,effective_from)
    values('${alice}',2500,0,300,0,'SAR','2026-01-01');
    insert into hr.employee_obligations(staff_id,obligation_kind,title,due_on,expected_amount,coverage_months)
    values('${alice}','iqama','Residency renewal','2027-02-01',650,12);
    set test.permission='hr.cost.read';`,
  );
  const costs = await db.query<{ items: Array<Record<string, unknown>> }>(
    "select public.admin_hr_employee_cost_planning('2026-12-10'::date) as items",
  );
  const aliceCost = costs.rows[0].items.find((row) => row.staff_id === alice);
  if (
    !aliceCost || Number(aliceCost.monthly_planning_total) !== 4054.17 ||
    Number(aliceCost.housing_rent_share) !== 1200 ||
    costs.rows[0].items.some((row) => row.staff_id === bob)
  ) {
    throw Error("Employee cost planning mixed branches or components");
  }
  if (
    costs.rows[0].items.find((row) => row.staff_id === charlie)?.complete !==
      false
  ) {
    throw Error("Missing salary was shown as complete");
  }
  console.log("Housing scope, assignment, overlap, and read checks passed");
} finally {
  await db.close();
}
