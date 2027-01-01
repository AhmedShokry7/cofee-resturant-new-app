import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const outside = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";
const otherBranch = "00000000-0000-0000-0000-000000000012";

async function expectDenied(action: () => Promise<unknown>, message: string) {
  let denied = false;
  try {
    await action();
  } catch {
    denied = true;
  }
  if (!denied) throw Error(message);
}

try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema auth; create schema core; create schema extensions; create schema hr; create schema identity;
    create function extensions.gen_random_uuid() returns uuid language sql volatile as $$select pg_catalog.gen_random_uuid()$$;
    create table core.branches(id uuid primary key,name_ar text,name_en text,is_active boolean not null default true);
    create table identity.staff_members(id uuid primary key,full_name text,status text not null default 'active');
    create table identity.staff_roles(staff_id uuid not null,branch_id uuid not null);
    create table hr.employee_documents(id uuid primary key,staff_id uuid not null,status text not null,title text not null,document_key text not null,file_name text not null,uploaded_at timestamptz not null default now());
    create table identity.permissions(id uuid primary key default gen_random_uuid(),code text unique not null,name_ar text,name_en text,description text);
    create table identity.roles(id uuid primary key default gen_random_uuid(),code text unique not null);
    create table identity.role_permissions(role_id uuid,permission_id uuid,unique(role_id,permission_id));
    insert into identity.roles(code) values('manager'),('branch_manager');
    insert into core.branches values('${branch}','الفرع','Branch',true),('${otherBranch}','فرع آخر','Other branch',true);
    insert into identity.staff_members values('${manager}','Manager','active'),('${worker}','Worker','active'),('${outside}','Outside','active');
    insert into identity.staff_roles values('${manager}','${branch}'),('${worker}','${branch}'),('${outside}','${otherBranch}');
    create function identity.has_permission(text) returns boolean language sql stable as $$
      select $1=any(string_to_array(coalesce(current_setting('test.permissions',true),''),','))
    $$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$
      select $1::text=any(string_to_array(coalesce(current_setting('test.branches',true),''),','))
    $$;
    create function hr.require_staff() returns uuid language plpgsql stable as $$
      begin if current_setting('test.actor',true) is null then raise exception 'signed in staff required'; end if;
      return current_setting('test.actor')::uuid; end
    $$;
    create function hr.require_permission(text) returns uuid language plpgsql stable as $$
      begin if not identity.has_permission($1) then raise exception 'permission denied' using errcode='42501'; end if;
      return current_setting('test.actor')::uuid; end
    $$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql stable as $$
      begin if not hr.can_access_staff($1) then raise exception 'staff outside scope' using errcode='42501'; end if; end
    $$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable as $$
      select $1::text=any(string_to_array(coalesce(current_setting('test.staff',true),''),','))
    $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language plpgsql as $$begin return; end$$;
    set test.actor='${manager}'; set test.branches='${branch}'; set test.staff='${manager},${worker}';
    set test.permissions='hr.recruitment.manage,hr.recruitment.read,hr.recruitment.approve,hr.onboarding.manage,hr.onboarding.read';
  `);

  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101170000_hr_recruitment_onboarding_workflows.sql",
    import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101180000_hr_organization_structure.sql",
    import.meta.url,
  )));
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20270101190000_hr_contracts_and_assets.sql",
    import.meta.url,
  )));

  const requisition = await db.query<{ id: string }>(
    `select public.admin_hr_save_requisition(null,'${branch}','Cafe supervisor','Operations','full_time',2,'2027-02-01','Lead daily cafe operations') as id`,
  );
  const requisitionId = requisition.rows[0].id;
  await expectDenied(
    () => db.query(`select public.admin_hr_add_candidate('${requisitionId}','Candidate Example','candidate@example.test','555-0100','Referral')`),
    "A candidate was added to a draft requisition",
  );

  await db.exec("set test.permissions='hr.recruitment.manage'");
  await expectDenied(
    () => db.query(`select public.admin_hr_set_requisition_status('${requisitionId}','open')`),
    "A recruitment manager opened a requisition without approval permission",
  );
  await db.exec("set test.permissions='hr.recruitment.manage,hr.recruitment.approve'");
  await db.query(`select public.admin_hr_set_requisition_status('${requisitionId}','open')`);
  const candidate = await db.query<{ id: string }>(
    `select public.admin_hr_add_candidate('${requisitionId}','Candidate Example','candidate@example.test','555-0100','Referral') as id`,
  );
  const candidateId = candidate.rows[0].id;
  await expectDenied(
    () => db.query(`select public.admin_hr_move_candidate('${candidateId}','applied','offer','skip stages',null)`),
    "An invalid candidate stage jump was accepted",
  );
  for (const [from, to] of [
    ["applied", "screening"],
    ["screening", "interview"],
    ["interview", "offer"],
  ]) {
    await db.query(
      `select public.admin_hr_move_candidate('${candidateId}','${from}','${to}','Reviewed',null)`,
    );
  }
  await db.query(
    `select public.admin_hr_move_candidate('${candidateId}','offer','hired','Accepted offer','${worker}')`,
  );
  const history = await db.query<{ count: number }>(
    `select count(*)::int as count from hr.recruitment_candidate_events where candidate_id='${candidateId}'`,
  );
  if (history.rows[0].count !== 5) throw Error("Candidate stage history was not append-only across all transitions");

  await db.exec("set test.permissions='hr.onboarding.manage,hr.onboarding.read'");
  const task = await db.query<{ id: string }>(
    `select public.admin_hr_save_onboarding_task(null,'${worker}','${branch}','Complete food-safety orientation','training','2027-02-03','pending','${manager}','Bring completion record') as id`,
  );
  await expectDenied(
    () => db.query(`select public.admin_hr_save_onboarding_task(null,'${outside}','${branch}','Collect badge','access',null,'pending','${manager}','')`),
    "Onboarding task crossed the employee's branch boundary",
  );
  await db.query(
    `select public.admin_hr_save_onboarding_task('${task.rows[0].id}','${worker}','${branch}','Complete food-safety orientation','training','2027-02-03','completed','${manager}','Completion evidence reviewed')`,
  );
  const completed = await db.query<{ status: string; completed_by: string | null }>(
    `select status,completed_by from hr.onboarding_tasks where id='${task.rows[0].id}'`,
  );
  if (completed.rows[0].status !== "completed" || completed.rows[0].completed_by !== manager) {
    throw Error("Onboarding completion actor was not captured");
  }

  await db.exec("set test.permissions='hr.onboarding.read'");
  const onboardingOnly = await db.query<{ workspace: Record<string, unknown> }>(
    `select public.admin_hr_people_workspace('${branch}') as workspace`,
  );
  const data = onboardingOnly.rows[0].workspace;
  if (!Array.isArray(data.onboarding_tasks) || (data.onboarding_tasks as unknown[]).length !== 1 ||
    !Array.isArray(data.candidates) || (data.candidates as unknown[]).length !== 0) {
    throw Error("Onboarding-only permission exposed recruitment contact data or hid its own tasks");
  }
  await expectDenied(
    () => db.query(`select public.admin_hr_people_workspace('${otherBranch}')`),
    "A branch-scoped HR user read another branch's people data",
  );
  const acl = await db.query<{ anon: boolean; authenticated: boolean; table_read: boolean }>(`
    select has_function_privilege('anon','public.admin_hr_people_workspace(uuid)','execute') as anon,
      has_function_privilege('authenticated','public.admin_hr_people_workspace(uuid)','execute') as authenticated,
      has_table_privilege('authenticated','hr.recruitment_candidates','select') as table_read
  `);
  if (acl.rows[0].anon || !acl.rows[0].authenticated || acl.rows[0].table_read) {
    throw Error("People workspace grants expose anonymous or direct candidate table access");
  }

  await db.exec("set test.permissions='hr.organization.manage,hr.organization.read'");
  const unit = await db.query<{ id: string }>(
    `select public.admin_hr_save_org_unit(null,'${branch}',null,'OPS','العمليات','Operations','active') as id`,
  );
  const position = await db.query<{ id: string }>(
    `select public.admin_hr_save_org_position(null,'${branch}','${unit.rows[0].id}','مدير فرع','Branch manager',2,'open') as id`,
  );
  const assignment = await db.query<{ id: string }>(
    `select public.admin_hr_assign_org_position(null,'${worker}','${branch}','${position.rows[0].id}','2027-01-01',null,'active','') as id`,
  );
  await expectDenied(
    () => db.query(`select public.admin_hr_assign_org_position(null,'${worker}','${branch}','${position.rows[0].id}','2027-02-01',null,'planned','Overlap')`),
    "An employee received overlapping effective-dated organization assignments",
  );
  await expectDenied(
    () => db.query(`select public.admin_hr_assign_org_position(null,'${outside}','${branch}','${position.rows[0].id}','2027-01-01',null,'active','Cross branch')`),
    "An employee was assigned to a position outside their branch",
  );
  const organization = await db.query<{ workspace: Record<string, unknown> }>(
    `select public.admin_hr_organization_workspace('${branch}') as workspace`,
  );
  const org = organization.rows[0].workspace;
  if ((org.units as unknown[]).length !== 1 || (org.positions as unknown[]).length !== 1 ||
      (org.assignments as unknown[]).length !== 1 || !assignment.rows[0].id) {
    throw Error("Organization workspace did not return the branch-scoped unit, position and assignment");
  }
  await expectDenied(
    () => db.query(`select public.admin_hr_organization_workspace('${otherBranch}')`),
    "An organization user read another branch's structure",
  );
  const orgAcl = await db.query<{ anon: boolean; direct_read: boolean }>(`
    select has_function_privilege('anon','public.admin_hr_organization_workspace(uuid)','execute') as anon,
      has_table_privilege('authenticated','hr.org_assignments','select') as direct_read
  `);
  if (orgAcl.rows[0].anon || orgAcl.rows[0].direct_read) {
    throw Error("Organization data is directly readable or publicly executable");
  }

  await db.exec("set test.permissions='hr.operations.manage,hr.operations.read,hr.contract.approve'");
  const contract = await db.query<{ id: string }>(`
    select public.admin_hr_create_contract('${worker}','${branch}','C-2027-01','fixed_term','2027-01-01','2027-12-31','2027-03-31',null,'Test term') as id
  `);
  await db.query(`select public.admin_hr_decide_contract('${contract.rows[0].id}','approved','Reviewed')`);
  const secondContract = await db.query<{ id: string }>(`
    select public.admin_hr_create_contract('${worker}','${branch}','C-2027-02','fixed_term','2027-06-01','2028-05-31',null,null,'Overlapping term') as id
  `);
  await expectDenied(
    () => db.query(`select public.admin_hr_decide_contract('${secondContract.rows[0].id}','approved','Overlap')`),
    "An overlapping active contract was approved",
  );
  const asset = await db.query<{ id: string }>(`
    select public.admin_hr_save_employee_asset(null,'${branch}','LAP-01','Laptop','computer','2027-01-01',4200,36,'available') as id
  `);
  const custody = await db.query<{ id: string }>(`
    select public.admin_hr_assign_employee_asset('${asset.rows[0].id}','${worker}','${branch}','2027-01-01','Good condition') as id
  `);
  await expectDenied(
    () => db.query(`select public.admin_hr_assign_employee_asset('${asset.rows[0].id}','${worker}','${branch}','2027-01-02','Duplicate')`),
    "The same asset was assigned twice while in custody",
  );
  await db.query(`select public.admin_hr_return_employee_asset('${custody.rows[0].id}','2027-01-03','Returned')`);
  const employeeOps = await db.query<{ data: Record<string, unknown> }>(
    `select public.admin_hr_employee_operations('${worker}') as data`,
  );
  if ((employeeOps.rows[0].data.contracts as unknown[]).length !== 2 ||
      (employeeOps.rows[0].data.assets as unknown[]).length !== 1) {
    throw Error("Employee operations workspace hid contracts or assets after return");
  }
  await expectDenied(
    () => db.query(`select public.admin_hr_employee_operations('${outside}')`),
    "Employee operations were read outside branch scope",
  );
  const opsAcl = await db.query<{ anon: boolean; direct_contract_read: boolean; direct_asset_read: boolean }>(`
    select has_function_privilege('anon','public.admin_hr_employee_operations(uuid)','execute') as anon,
      has_table_privilege('authenticated','hr.employee_contracts','select') as direct_contract_read,
      has_table_privilege('authenticated','hr.employee_assets','select') as direct_asset_read
  `);
  if (opsAcl.rows[0].anon || opsAcl.rows[0].direct_contract_read || opsAcl.rows[0].direct_asset_read) {
    throw Error("Contract or asset rows are directly accessible or publicly callable");
  }
  console.log("HR talent/org/employee-operations contract passed: branch scope, separate approvals, stage history, onboarding, dated organization, contract overlap denial, asset custody and private table ACLs");
} finally {
  await db.close();
}
