import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const source = await Deno.readTextFile(
  new URL("../migrations/212_hr_workforce.sql", import.meta.url),
);
const functionStart = source.indexOf(
  "create or replace function public.admin_hr_employees(",
);
const functionEnd = source.indexOf("$fn$;", functionStart) + 5;
if (functionStart < 0 || functionEnd < 5) {
  throw Error("Employee directory function missing from migration 212");
}
const employeeFunction = source.slice(functionStart, functionEnd);

const db = new PGlite();
try {
  await db.exec(`
    create role authenticated;
    create schema core;
    create schema hr;
    create schema identity;
    create table core.branches(
      id uuid primary key, name_ar text, name_en text
    );
    create table identity.staff_members(
      id uuid primary key, user_id uuid, full_name text, email text,
      avatar_url text, status text
    );
    create table identity.roles(
      id uuid primary key, code text, name_ar text, name_en text
    );
    create table identity.staff_roles(
      staff_id uuid, role_id uuid, branch_id uuid
    );
    create table hr.employment_records(
      staff_id uuid primary key, employee_number text, department text,
      job_title text, employment_type text, employment_status text,
      hired_on date, terminated_on date, phone text
    );
    insert into core.branches values
      ('10000000-0000-0000-0000-000000000001','فرع أ','Branch A'),
      ('10000000-0000-0000-0000-000000000002','فرع ب','Branch B');
    insert into identity.roles values
      ('20000000-0000-0000-0000-000000000001','cashier','كاشير','Cashier');
    insert into identity.staff_members values
      ('30000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','مدير أ','a@test.local',null,'active'),
      ('30000000-0000-0000-0000-000000000002','40000000-0000-0000-0000-000000000002','موظف مشترك','shared@test.local',null,'active'),
      ('30000000-0000-0000-0000-000000000003','40000000-0000-0000-0000-000000000003','موظف ب','b@test.local',null,'active');
    insert into identity.staff_roles values
      ('30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001'),
      ('30000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001'),
      ('30000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000002'),
      ('30000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000002');
    create function identity.can_manage_branch(p_branch_id uuid)
      returns boolean language sql stable as $$
        select current_setting('test.all_branches',true) = 'true'
          or p_branch_id = any(string_to_array(
            current_setting('test.branches',true), ',')::uuid[])
      $$;
    create function hr.require_permission(text)
      returns void language plpgsql as $$ begin return; end $$;
    create function hr.can_access_staff(p_staff_id uuid)
      returns boolean language sql stable as $$
        select current_setting('test.all_branches',true) = 'true'
          or exists(select 1 from identity.staff_roles sr
             where sr.staff_id=p_staff_id
               and identity.can_manage_branch(sr.branch_id))
      $$;
    create function core.normalize_ar(text)
      returns text language sql immutable as $$ select lower(coalesce($1,'')) $$;
    select set_config('test.all_branches','false',false);
    select set_config('test.branches','10000000-0000-0000-0000-000000000001',false);
    select set_config('test.current_staff','30000000-0000-0000-0000-000000000001',false);
  `);
  await db.exec(employeeFunction);
  await db.exec(`
    create function public.admin_hr_employee(p_staff_id uuid)
    returns jsonb language plpgsql stable security definer set search_path = ''
    as $fn$
    declare
      v_self boolean := p_staff_id = current_setting('test.current_staff')::uuid;
      v_result jsonb;
    begin
      select jsonb_build_object(
        'roles', coalesce((
          select jsonb_agg(jsonb_build_object(
            'code', r.code, 'branch_id', sr.branch_id
          ) order by r.code)
      from identity.staff_roles sr
      join identity.roles r on r.id = sr.role_id
      where sr.staff_id = sm.id
        ), '[]'::jsonb),
        'branches', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', b.id, 'name_ar', b.name_ar, 'name_en', b.name_en
          ) order by b.name_ar)
      from identity.staff_roles sr
      join core.branches b on b.id = sr.branch_id
      where sr.staff_id = sm.id
        ), '[]'::jsonb)
      ) into v_result
      from identity.staff_members sm
      where sm.id = p_staff_id;
      return v_result;
    end;
    $fn$;
  `);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261221150000_hr_employee_branch_metadata_scope.sql",
        import.meta.url,
      ),
    ),
  );

  const scoped = await db.query<{ value: unknown }>(
    "select public.admin_hr_employees(null,null,null,null) as value",
  );
  const rows = scoped.rows[0].value as Array<Record<string, unknown>>;
  const visibleIds = rows.map((row) => String(row.staff_id));
  if (
    visibleIds.includes("30000000-0000-0000-0000-000000000003") ||
    !visibleIds.includes("30000000-0000-0000-0000-000000000002")
  ) {
    throw Error(
      `Top-level employee scope changed unexpectedly: ${JSON.stringify(rows)}`,
    );
  }

  const sharedFile = await db.query<{ value: unknown }>(
    "select public.admin_hr_employee($1::uuid) as value",
    ["30000000-0000-0000-0000-000000000002"],
  );
  const file = sharedFile.rows[0].value as Record<string, unknown>;
  if (
    (file.branches as unknown[]).length !== 1 ||
    (file.roles as unknown[]).length !== 1
  ) {
    throw Error(
      `Employee file exposed out-of-scope metadata: ${JSON.stringify(file)}`,
    );
  }
  await db.exec(
    "select set_config('test.current_staff','30000000-0000-0000-0000-000000000002',false)",
  );
  const ownFile = await db.query<{ value: unknown }>(
    "select public.admin_hr_employee($1::uuid) as value",
    ["30000000-0000-0000-0000-000000000002"],
  );
  const own = ownFile.rows[0].value as Record<string, unknown>;
  if (
    (own.branches as unknown[]).length !== 2 ||
    (own.roles as unknown[]).length !== 2
  ) {
    throw Error(
      `Employee self-service lost own branch metadata: ${JSON.stringify(own)}`,
    );
  }
  const shared = rows.find((row) =>
    row.staff_id === "30000000-0000-0000-0000-000000000002"
  )!;
  const branches = shared.branches as Array<Record<string, unknown>>;
  const roles = shared.roles as Array<Record<string, unknown>>;
  if (
    branches.length !== 1 ||
    branches[0].id !== "10000000-0000-0000-0000-000000000001" ||
    roles.length !== 1 ||
    roles[0].branch_id !== "10000000-0000-0000-0000-000000000001"
  ) {
    throw Error(
      `Branch-scoped employee exposed hidden assignments: ${
        JSON.stringify(shared)
      }`,
    );
  }

  await db.exec("select set_config('test.all_branches','true',false)");
  const global = await db.query<{ value: unknown }>(
    "select public.admin_hr_employees(null,null,null,null) as value",
  );
  const globalRows = global.rows[0].value as Array<Record<string, unknown>>;
  const globalShared = globalRows.find((row) =>
    row.staff_id === "30000000-0000-0000-0000-000000000002"
  )!;
  if (
    (globalShared.branches as unknown[]).length !== 2 ||
    (globalShared.roles as unknown[]).length !== 2 ||
    !globalRows.some((row) =>
      row.staff_id === "30000000-0000-0000-0000-000000000003"
    )
  ) {
    throw Error(
      `All-branch scope hid valid employee assignments: ${
        JSON.stringify(globalRows)
      }`,
    );
  }
  console.log(
    "Employee branch metadata contract passed: manager directory/file views stay scoped while self and all-branch views retain complete metadata",
  );
} finally {
  await db.close();
}
