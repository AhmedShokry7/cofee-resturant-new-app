import { PGlite } from "npm:@electric-sql/pglite@0.6.4";
const db = new PGlite();
const a = "00000000-0000-0000-0000-000000000001";
const b = "00000000-0000-0000-0000-000000000002";
const employeeA = "00000000-0000-0000-0000-000000000011";
const employeeB = "00000000-0000-0000-0000-000000000012";
try {
  await db.exec(`create role anon; create role authenticated;
    create schema extensions; create schema identity; create schema hr; create schema core;
    create function extensions.gen_random_uuid() returns uuid language sql as $$select gen_random_uuid()$$;
    create table identity.permissions(id bigint generated always as identity primary key,code text unique,name_ar text,name_en text,description text);
    create table identity.roles(id bigint generated always as identity primary key,code text unique);
    create table identity.role_permissions(role_id bigint,permission_id bigint,unique(role_id,permission_id));
    create table identity.staff_members(id uuid primary key,full_name text,status text default 'active');
    create table identity.staff_roles(staff_id uuid,branch_id uuid);
    create table core.branches(id uuid primary key,is_active boolean);
    create table hr.employee_documents(id uuid primary key,staff_id uuid,status text);
    create function hr.require_permission(text) returns uuid language plpgsql as $$begin
      if current_setting('test.permission',true) <> $1 then raise exception 'denied' using errcode='42501'; end if;
      return '${employeeA}'::uuid; end$$;
    create function hr.can_access_staff(uuid) returns boolean language sql as $$
      select current_setting('test.all_branches',true)='true' or $1='${employeeA}'::uuid$$;
    create function hr.assert_staff_access(uuid) returns uuid language plpgsql as $$begin
      if not hr.can_access_staff($1) then raise exception 'denied' using errcode='42501'; end if;
      return $1; end$$;
    create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'::text$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql as $$
      select current_setting('test.all_branches',true)='true' or $1='${a}'::uuid$$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
    insert into identity.roles(code) values ('manager'),('branch_manager');
    insert into identity.staff_members values ('${employeeA}','Worker A'),('${employeeB}','Worker B');
    insert into core.branches values ('${a}',true),('${b}',true);
    insert into identity.staff_roles values ('${employeeA}','${a}'),('${employeeB}','${b}');
    set test.permission='hr.obligation.manage'; set test.all_branches='false';`);
  const sql = await Deno.readTextFile(
    new URL(
      "../migrations/20261231180000_hr_employee_obligations.sql",
      import.meta.url,
    ),
  );
  await db.exec(sql);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231270000_hr_obligation_dashboard_due_summary.sql",
        import.meta.url,
      ),
    ),
  );
  const grants = await db.query<{ role_code: string; permission_code: string }>(
    `select r.code as role_code,p.code as permission_code
     from identity.role_permissions rp
     join identity.roles r on r.id=rp.role_id
     join identity.permissions p on p.id=rp.permission_id
     where p.code like 'hr.obligation.%' order by r.code,p.code`,
  );
  if (
    grants.rows.map((r) => `${r.role_code}:${r.permission_code}`).join(",") !==
      "branch_manager:hr.obligation.read,manager:hr.obligation.manage,manager:hr.obligation.read"
  ) {
    throw Error("Unexpected obligation grants");
  }
  const visibleStaff = await db.query<{ staff_id: string }>(
    "select value->>'staff_id' as staff_id from jsonb_array_elements(public.admin_hr_obligation_staff()) value",
  );
  if (
    visibleStaff.rows.length !== 1 ||
    visibleStaff.rows[0].staff_id !== employeeA
  ) {
    throw Error("Staff picker crossed branch scope");
  }
  const input = [
    null,
    employeeA,
    "iqama",
    "Iqama renewal",
    "2027-02-01",
    "650.00",
    null,
    null,
    "planned",
    null,
    null,
    null,
    "Expected amount only",
  ];
  const save =
    "select public.admin_hr_save_employee_obligation($1::uuid,$2::uuid,$3::text,$4::text,$5::date,$6::numeric,$7::numeric,$8::numeric,$9::text,$10::text,$11::date,$12::uuid,$13::text) as id";
  const row = await db.query<{ id: string }>(save, input);
  if (!row.rows[0].id) throw Error("Missing saved ID");
  const defaultResponsibility = await db.query<{ cost_responsibility: string }>(
    "select cost_responsibility from hr.employee_obligations where id=$1",
    [row.rows[0].id],
  );
  if (defaultResponsibility.rows[0].cost_responsibility !== "employer") {
    throw Error("Employer cost must be the default responsibility");
  }
  const saveWithResponsibility =
    "select public.admin_hr_save_employee_obligation($1::uuid,$2::uuid,$3::text,$4::text,$5::date,$6::numeric,$7::numeric,$8::numeric,$9::text,$10::text,$11::date,$12::uuid,$13::text,$14::integer,$15::text) as id";
  try {
    await db.query(saveWithResponsibility, [
      null,
      employeeA,
      "iqama",
      "Residence renewal",
      "2027-02-01",
      "650.00",
      null,
      null,
      "planned",
      null,
      null,
      null,
      "",
      12,
      "pending_review",
    ]);
    throw Error("Article 40 employer fee accepted review-only responsibility");
  } catch (error) {
    if (
      !(error instanceof Error) || !("code" in error) || error.code !== "23514"
    ) throw error;
  }
  await db.query(saveWithResponsibility, [
    null,
    employeeA,
    "return_ticket",
    "Return ticket after employment",
    "2027-02-01",
    "900.00",
    null,
    null,
    "planned",
    null,
    null,
    null,
    "",
    1,
    "employer",
  ]);
  try {
    await db.query(save, [
      row.rows[0].id,
      employeeA,
      "iqama",
      "Iqama renewal",
      "2027-02-01",
      "650.00",
      "650.00",
      null,
      "paid",
      "invoice-1",
      "2027-01-20",
      null,
      "",
    ]);
    throw Error("Payment without amount was accepted");
  } catch (error) {
    if (
      !(error instanceof Error) || !("code" in error) || error.code !== "23514"
    ) throw error;
  }
  await db.query(save, [
    row.rows[0].id,
    employeeA,
    "iqama",
    "Iqama renewal",
    "2027-02-01",
    "650.00",
    "650.00",
    "650.00",
    "paid",
    "invoice-1",
    "2027-01-20",
    null,
    "",
  ]);
  try {
    await db.query(save, [
      row.rows[0].id,
      employeeA,
      "iqama",
      "Iqama renewal",
      "2027-02-01",
      "650.00",
      "650.00",
      "650.00",
      "verified",
      "invoice-1",
      "2027-01-20",
      null,
      "",
    ]);
    throw Error("Verification without document was accepted");
  } catch (error) {
    if (
      !(error instanceof Error) || !("code" in error) || error.code !== "23514"
    ) throw error;
  }
  await db.exec("set test.permission='hr.obligation.read'");
  const own = await db.query<{ items: { staff_id: string }[] }>(
    "select public.admin_hr_employee_obligations()->'x' as unused, public.admin_hr_employee_obligations() as items",
  );
  if (
    own.rows[0].items.length !== 2 ||
    own.rows[0].items.some((item) => item.staff_id !== employeeA)
  ) throw Error("Wrong scoped obligations");
  async function denied(query: string, params: unknown[] = []) {
    try {
      await db.query(query, params);
      throw Error("Unexpected success");
    } catch (error) {
      if (
        !(error instanceof Error) || !("code" in error) ||
        error.code !== "42501"
      ) throw error;
    }
  }
  await denied(
    "select public.admin_hr_employee_obligations(null,null,$1::uuid)",
    [employeeB],
  );
  await denied(save, [
    null,
    employeeB,
    "iqama",
    "Other",
    "2027-02-01",
    null,
    null,
    null,
    "planned",
    null,
    null,
    null,
    "",
  ]);
  await db.exec("set test.permission='hr.obligation.manage'");
  await denied(save, [
    null,
    employeeB,
    "iqama",
    "Other",
    "2027-02-01",
    null,
    null,
    null,
    "planned",
    null,
    null,
    null,
    "",
  ]);
  await db.exec("set test.all_branches='true'");
  await db.query(save, [
    null,
    employeeB,
    "iqama",
    "Other",
    "2027-02-01",
    null,
    null,
    null,
    "planned",
    null,
    null,
    null,
    "",
  ]);
  await db.query(save, [
    null,
    employeeA,
    "work_permit",
    "Past due work permit",
    "2027-01-31",
    null,
    null,
    null,
    "payment_pending",
    null,
    null,
    null,
    "",
  ]);
  await db.query(save, [
    null,
    employeeA,
    "iqama",
    "Renewal due soon",
    "2027-02-10",
    null,
    null,
    null,
    "planned",
    null,
    null,
    null,
    "",
  ]);
  await db.query(save, [
    null,
    employeeA,
    "iqama",
    "Exactly 30 days out",
    "2027-03-03",
    null,
    null,
    null,
    "approval_pending",
    null,
    null,
    null,
    "",
  ]);
  await db.query(save, [
    null,
    employeeA,
    "iqama",
    "Outside 30-day window",
    "2027-03-04",
    null,
    null,
    null,
    "planned",
    null,
    null,
    null,
    "",
  ]);
  await db.exec(
    "set test.all_branches='false'; set test.permission='hr.obligation.read'",
  );
  const branchSummary = await db.query<{ summary: Record<string, unknown> }>(
    `select public.admin_hr_obligation_dashboard('2027-02-01','${a}') as summary`,
  );
  if (
    branchSummary.rows[0].summary.overdue !== 1 ||
    branchSummary.rows[0].summary.due_soon !== 3 ||
    branchSummary.rows[0].summary.window_days !== 30
  ) throw Error("Due summary counted wrong dates or crossed branch scope");
  await db.exec("set test.all_branches='true'");
  const allBranchSummary = await db.query<{
    summary: Record<string, unknown>;
  }>(
    "select public.admin_hr_obligation_dashboard('2027-02-01',null) as summary",
  );
  if (
    allBranchSummary.rows[0].summary.overdue !== 1 ||
    allBranchSummary.rows[0].summary.due_soon !== 4
  ) throw Error("All-branch summary omitted a visible employee obligation");
  await db.exec("set test.all_branches='false'");
  await denied(
    `select public.admin_hr_obligation_dashboard('2027-02-01','${b}')`,
  );
  await db.exec("set test.permission=''");
  await denied(
    `select public.admin_hr_obligation_dashboard('2027-02-01','${a}')`,
  );
  const acl = await db.query<{ anon: boolean; authenticated: boolean }>(
    `select has_function_privilege('anon','public.admin_hr_obligation_dashboard(date,uuid)','execute') as anon,
      has_function_privilege('authenticated','public.admin_hr_obligation_dashboard(date,uuid)','execute') as authenticated`,
  );
  if (acl.rows[0].anon || !acl.rows[0].authenticated) {
    throw Error("Unexpected obligation dashboard RPC ACL");
  }
  console.log("Employee obligation scope, payment, and document checks passed");
} finally {
  await db.close();
}
