import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const branch = "00000000-0000-0000-0000-000000000081";
const otherBranch = "00000000-0000-0000-0000-000000000082";
const manager = "00000000-0000-0000-0000-000000000083";
const worker = "00000000-0000-0000-0000-000000000084";
const incidentDocument = "00000000-0000-0000-0000-000000000085";
const noticeDocument = "00000000-0000-0000-0000-000000000086";
const discrepancy = "00000000-0000-0000-0000-000000000087";
const legacyDiscrepancy = "00000000-0000-0000-0000-000000000088";

try {
  await db.exec(`create role anon; create role authenticated;
create schema auth; create schema hr; create schema identity; create schema core;
create table identity.staff_members(id uuid primary key, full_name text);
create table core.branches(id uuid primary key,name_ar text,name_en text);
create table hr.employee_documents(
 id uuid primary key,staff_id uuid,document_key text,status text,
 title text,file_name text,uploaded_at timestamptz default now());
create table hr.cashier_discrepancies(
 id uuid primary key,branch_id uuid,signed_variance numeric,status text,
 attributed_staff_id uuid,created_at timestamptz default current_date,
 liability_basis text,liability_evidence text,liability_document_id uuid,
 third_party_fault boolean,force_majeure boolean,liability_assessed_by uuid,
 liability_assessed_at timestamptz,worker_notified_at date,
 worker_notice_acknowledged_at timestamptz,worker_notice_acknowledged_by uuid);
create function auth.uid() returns uuid language sql stable as $$
 select nullif(current_setting('test.user_id',true),'')::uuid $$;
create function hr.my_staff_id() returns uuid language sql stable as $$
 select auth.uid() $$;
create function hr.require_permission(text) returns uuid language plpgsql stable as $$
begin
 if current_setting('test.permission',true) is distinct from 'yes' then
  raise exception 'permission denied' using errcode='42501';
 end if;
 return auth.uid();
end$$;
create function hr.assert_staff_access(uuid) returns void language plpgsql stable as $$
begin
 if $1 <> auth.uid() and current_setting('test.scope',true) is distinct from 'yes' then
  raise exception 'staff out of scope' using errcode='42501';
 end if;
end$$;
create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$
 select current_setting('test.branch',true) = $1::text $$;
create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
create function public.admin_hr_review_discrepancy(uuid,text,text,text,uuid,numeric)
returns jsonb language plpgsql security definer set search_path='' as $fn$
declare v_d hr.cashier_discrepancies%rowtype; v_settings record;
begin
 select * into v_d from hr.cashier_discrepancies where id=$1 for update;
 if v_d.signed_variance >= 0
    or v_d.liability_basis is null
    or v_d.liability_evidence = ''
    or v_d.liability_document_id is null
    or v_d.third_party_fault is distinct from false
    or v_d.force_majeure is distinct from false
    or v_d.liability_assessed_by is null
    or v_d.liability_assessed_at is null
    or v_d.worker_notified_at is null then
   raise exception 'Article 91 evidence and notice required' using errcode='23514';
 end if;
 if not coalesce(v_settings.cashier_deduction_allowed, false) then
   return jsonb_build_object('deducted', false);
 end if;
 return jsonb_build_object('deducted', true);
end;$fn$;
create function public.admin_hr_review_discrepancy_article91(
 uuid,text,text,numeric,uuid,text,boolean,boolean,date)
returns jsonb language plpgsql security definer set search_path='' as $fn$
begin
 update hr.cashier_discrepancies set worker_notified_at=$9 where id=$1;
 return public.admin_hr_review_discrepancy($1,'deduct',$2,null,null,$4);
end;$fn$;
insert into identity.staff_members values
 ('${manager}','Manager'),('${worker}','Worker');
insert into core.branches values('${branch}','فرع أ','Branch A'),('${otherBranch}','فرع ب','Branch B');
insert into hr.employee_documents(id,staff_id,document_key,status,title,file_name) values
 ('${incidentDocument}','${worker}','damage_evidence','active','Incident proof','incident.pdf'),
 ('${noticeDocument}','${worker}','article91_notice_delivery','active','Signed notice receipt','receipt.pdf'),
 ('00000000-0000-0000-0000-000000000089','${worker}','article91_notice_delivery','archived','Old receipt','old.pdf'),
 ('00000000-0000-0000-0000-000000000090','${manager}','article91_notice_delivery','active','Other staff receipt','other.pdf');
insert into hr.cashier_discrepancies(
 id,branch_id,signed_variance,status,attributed_staff_id,liability_basis,
 liability_evidence,liability_document_id,third_party_fault,force_majeure,
 liability_assessed_by,liability_assessed_at)
values
 ('${discrepancy}','${branch}',-100,'confirmed','${worker}','worker_negligence',
  'POS and camera review','${incidentDocument}',false,false,'${manager}',now()),
 ('${legacyDiscrepancy}','${branch}',-80,'confirmed','${worker}','worker_negligence',
  'POS review','${incidentDocument}',false,false,'${manager}',now());
grant usage on schema auth,hr,identity,core to authenticated;
`);

  const migration = await Deno.readTextFile(
    new URL(
      "../migrations/20261231280000_hr_article91_notice_delivery_evidence.sql",
      import.meta.url,
    ),
  );
  await db.exec(migration);
  await db.exec(
    `set test.user_id='${manager}'; set test.permission='yes';
     set test.scope='yes'; set test.branch='${branch}'`,
  );

  const documents = await db.query<{ rows: Array<{ id: string }> }>(
    `select public.admin_hr_article91_notice_documents('${worker}') as rows`,
  );
  const noticeRows = documents.rows[0].rows;
  if (noticeRows.length !== 1 || noticeRows[0].id !== noticeDocument) {
    throw new Error(
      "Notice evidence list leaked a wrong or inactive employee file",
    );
  }

  await db.exec(`set test.permission='no'`);
  try {
    await db.query(
      `select public.admin_hr_article91_notice_documents('${worker}')`,
    );
    throw new Error("Notice evidence list ignored finance permission");
  } catch (error) {
    if (!(error instanceof Error) || !/permission denied/.test(error.message)) {
      throw error;
    }
  }
  await db.exec(`set test.permission='yes'; set test.scope='no'`);
  try {
    await db.query(
      `select public.admin_hr_article91_notice_documents('${worker}')`,
    );
    throw new Error("Notice evidence list ignored employee scope");
  } catch (error) {
    if (
      !(error instanceof Error) || !/staff out of scope/.test(error.message)
    ) throw error;
  }
  await db.exec(`set test.scope='yes'; set test.branch='${otherBranch}'`);
  try {
    await db.query(
      `select public.admin_hr_record_article91_notice(
        '${discrepancy}',current_date,'in-person signed receipt','${noticeDocument}')`,
    );
    throw new Error("Notice evidence accepted an unmanageable branch");
  } catch (error) {
    if (
      !(error instanceof Error) || !/branch out of scope/.test(error.message)
    ) throw error;
  }
  await db.exec(`set test.branch='${branch}'`);

  for (
    const [label, staffId, docId] of [
      ["wrong-category", worker, incidentDocument],
      ["wrong-employee", manager, "00000000-0000-0000-0000-000000000090"],
    ]
  ) {
    try {
      await db.query(
        `select public.admin_hr_record_article91_notice(
          '${discrepancy}',current_date,'in-person signed receipt','${docId}')`,
      );
      throw new Error(`Accepted ${label} notice proof`);
    } catch (error) {
      if (
        !(error instanceof Error) ||
        !/attach active evidence/.test(error.message)
      ) {
        throw error;
      }
    }
    if (staffId === manager) {
      const row = await db.query<{ method: string | null }>(
        `select worker_notice_method as method from hr.cashier_discrepancies where id='${discrepancy}'`,
      );
      if (row.rows[0].method !== null) {
        throw new Error("Rejected evidence was written");
      }
    }
  }

  const recorded = await db.query<{
    result: { worker_notice_method: string; notice_delivery_recorded: boolean };
  }>(
    `select public.admin_hr_record_article91_notice(
      '${discrepancy}',current_date,'in-person signed receipt','${noticeDocument}') as result`,
  );
  if (
    recorded.rows[0].result.worker_notice_method !==
      "in-person signed receipt" ||
    recorded.rows[0].result.notice_delivery_recorded !== true
  ) throw new Error("Valid notice evidence was not recorded");

  await db.exec(
    `set test.user_id='${worker}'; set test.permission='yes'; set test.scope='yes'; set test.branch='${branch}'`,
  );
  const workerNotices = await db.query<
    { notices: Array<Record<string, unknown>> }
  >(
    `select public.hr_my_article91_notices() as notices`,
  );
  if (
    workerNotices.rows[0].notices[0].delivery_method !==
      "in-person signed receipt" ||
    "worker_notice_document_id" in workerNotices.rows[0].notices[0]
  ) {
    throw new Error(
      "Worker notice view omitted the method or exposed the private file id",
    );
  }

  try {
    await db.query(
      `select public.admin_hr_record_article91_notice(
        '${discrepancy}',current_date,'in-person signed receipt','${noticeDocument}')`,
    );
    throw new Error("Accepted a second, mutable delivery record");
  } catch (error) {
    if (!(error instanceof Error) || !/already recorded/.test(error.message)) {
      throw error;
    }
  }

  await db.exec(
    `set test.user_id='${manager}'; set test.permission='yes'; set test.scope='yes'; set test.branch='${branch}'`,
  );
  try {
    await db.query(
      `select public.admin_hr_review_discrepancy_article91(
        '${legacyDiscrepancy}','review','evidence',20,'${incidentDocument}',
        'worker_negligence',false,false,current_date)`,
    );
    throw new Error("Legacy Article 91 RPC bypassed delivery evidence");
  } catch (error) {
    if (
      !(error instanceof Error) ||
      !/Article 91 evidence and notice required/.test(error.message)
    ) {
      throw error;
    }
  }

  const acl = await db.query<{ allowed: boolean; anon: boolean }>(
    `select has_function_privilege('authenticated',
       'public.admin_hr_record_article91_notice(uuid,date,text,uuid)','execute') as allowed,
       has_function_privilege('anon',
       'public.admin_hr_record_article91_notice(uuid,date,text,uuid)','execute') as anon`,
  );
  if (!acl.rows[0].allowed || acl.rows[0].anon) {
    throw new Error("Article 91 notice RPC ACL is not authenticated-only");
  }
  console.log(
    "Article 91 notice date/method/file proof, employee branch scope, immutable delivery, private employee visibility and legacy deduction denial passed",
  );
} finally {
  await db.close();
}
