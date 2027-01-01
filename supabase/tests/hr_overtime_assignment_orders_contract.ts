import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000021";
const worker = "00000000-0000-0000-0000-000000000022";
const outside = "00000000-0000-0000-0000-000000000023";
const branch = "00000000-0000-0000-0000-000000000031";
const otherBranch = "00000000-0000-0000-0000-000000000032";

try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema hr; create schema identity; create schema core;
    create table identity.staff_members(
      id uuid primary key, status text not null default 'active'
    );
    insert into identity.staff_members values
      ('${manager}','active'),('${worker}','active'),('${outside}','active');
    create table core.branches(id uuid primary key,is_active boolean not null);
    insert into core.branches values ('${branch}',true),('${otherBranch}',true);
    create table hr.employment_records(staff_id uuid,employment_status text);
    insert into hr.employment_records values ('${worker}','active'),('${outside}','active');
    create table hr.employee_documents(
      id uuid primary key, staff_id uuid, document_key text, status text,
      expires_on date
    );
    create table hr.overtime_worker_consent_events(
      id uuid primary key, staff_id uuid, calendar_year integer,
      action text, event_at timestamptz not null default now()
    );
    create table hr.adjustments(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      kind text not null, amount numeric(12,2) not null,
      quantity numeric(10,2), effective_date date not null,
      reason text not null, status text not null, source_type text not null,
      requested_by uuid, written_consent_document_id uuid,
      overtime_worker_consent_event_id uuid, overtime_assignment_id uuid,
      review_note text not null default ''
    );
    create function hr.business_time_zone() returns text language sql
      as $$ select 'Asia/Riyadh' $$;
    create function identity.can_manage_branch(uuid) returns boolean language sql
      as $$ select $1 = '${branch}'::uuid $$;
    create function hr.require_permission(text) returns uuid language plpgsql as $$
      begin
        if $1 not in ('hr.schedule.manage','hr.finance.adjust') then raise insufficient_privilege; end if;
        return '${manager}'::uuid;
      end $$;
    create function hr.require_staff() returns uuid language sql
      as $$ select '${worker}'::uuid $$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql as $$
      begin if $1 not in ('${manager}'::uuid,'${worker}'::uuid)
        then raise insufficient_privilege; end if; end $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid)
      returns void language plpgsql as $$ begin return; end $$;
    create function public.admin_hr_adjustments(text,uuid,text,integer)
    returns jsonb language plpgsql as $fn$
    declare a hr.adjustments%rowtype;
    begin
      select * into a from hr.adjustments where staff_id = $2 limit 1;
      return jsonb_build_object('review_note', a.review_note, 'kind', a.kind);
    end; $fn$;
  `);
  await db.exec(await Deno.readTextFile(
    new URL("../migrations/20270101153000_hr_overtime_assignment_orders.sql", import.meta.url),
  ));
  await db.exec(await Deno.readTextFile(
    new URL("../migrations/20270101154000_hr_overtime_adjustment_assignment_link.sql", import.meta.url),
  ));

  const dates = await db.query<{ today: string }>(
    `select (now() at time zone 'Asia/Riyadh')::date::text today`,
  );
  const today = dates.rows[0].today;

  const issued = await db.query<{ result: { id: string } }>(
    `select public.admin_hr_issue_overtime_assignment(
       $1,$2,$3::date,2.5,'Cover the agreed evening rush'
     ) result`, [worker, branch, today],
  );
  const assignmentId = issued.rows[0].result.id;
  const own = await db.query<{ items: unknown[] }>(
    `select public.hr_my_overtime_assignments() items`,
  );
  if (own.rows[0].items.length !== 1) throw new Error("Worker did not receive their assignment");
  const deniedOtherBranch = await db.query<{ denied: boolean }>(
    `select not identity.can_manage_branch($1) denied`, [otherBranch],
  );
  if (!deniedOtherBranch.rows[0].denied) throw new Error("Branch test fixture lost scope");
  let outOfScopeDenied = false;
  try {
    await db.query(`select public.admin_hr_issue_overtime_assignment(
      $1,$2,date '2027-01-04',1,'Out of scope'
    )`, [outside, otherBranch]);
  } catch { outOfScopeDenied = true; }
  if (!outOfScopeDenied) throw new Error("Out-of-scope assignment was accepted");
  let malformedDenied = false;
  try {
    await db.query(`select public.admin_hr_issue_overtime_assignment(
      $1,$2,date '2027-01-04',0,'Invalid hours'
    )`, [worker, branch]);
  } catch { malformedDenied = true; }
  if (!malformedDenied) throw new Error("Non-positive assigned hours were accepted");

  const receipt = await db.query<{ result: { worker_consent: boolean } }>(
    `select public.hr_acknowledge_overtime_assignment($1) result`, [assignmentId],
  );
  if (receipt.rows[0].result.worker_consent) throw new Error("Receipt was misreported as worker consent");
  await db.query(`select public.hr_acknowledge_overtime_assignment($1)`, [assignmentId]);
  const afterReceipt = await db.query<{ received: boolean; receipts: number }>(`
    select (public.hr_my_overtime_assignments()->0->>'received')::boolean received,
      (select count(*)::integer from hr.overtime_assignment_receipts) receipts
  `);
  if (!afterReceipt.rows[0].received || afterReceipt.rows[0].receipts !== 1) {
    throw new Error("Receipt was not idempotently recorded for the employee");
  }
  const financeAssignments = await db.query<{ items: unknown[] }>(
    `select public.admin_hr_overtime_assignments($1,$2::date) items`,
    [worker, today],
  );
  if (financeAssignments.rows[0].items.length !== 1) {
    throw new Error("Finance did not receive the worker's in-scope issued assignment");
  }
  const adjustment = await db.query<{ result: { id: string } }>(`
    select public.admin_hr_create_overtime_adjustment_from_assignment(
      $1,200,2,'Verified worked overtime',null,null
    ) result
  `, [assignmentId]);
  const linked = await db.query<{ assignment_id: string; hours: number }>(`
    select overtime_assignment_id::text assignment_id, quantity hours
      from hr.adjustments where id = $1
  `, [adjustment.rows[0].result.id]);
  if (linked.rows[0].assignment_id !== assignmentId || Number(linked.rows[0].hours) !== 2) {
    throw new Error("Finance adjustment did not preserve its exact Article 29 assignment link");
  }
  const projected = await db.query<{ assignment_id: string }>(`
    select public.admin_hr_adjustments(null,$1,null,20)->>'overtime_assignment_id' assignment_id
  `, [worker]);
  if (projected.rows[0].assignment_id !== assignmentId) {
    throw new Error("Finance adjustment projection omitted the assignment link");
  }
  let assignedHoursEnforced = false;
  try {
    await db.query(`insert into hr.adjustments(
      staff_id,kind,amount,quantity,effective_date,reason,status,source_type,
      overtime_assignment_id
    ) values ($1,'overtime',250,3,$2::date,'Over assignment','pending','manual',$3)`,
      [worker, today, assignmentId]);
  } catch { assignedHoursEnforced = true; }
  if (!assignedHoursEnforced) throw new Error("Hours over assignment were accepted");
  let assignmentRequired = false;
  try {
    await db.query(`insert into hr.adjustments(
      staff_id,kind,amount,quantity,effective_date,reason,status,source_type
    ) values ($1,'overtime',50,1,$2::date,'No assignment','pending','manual')`,
      [worker, today]);
  } catch { assignmentRequired = true; }
  if (!assignmentRequired) throw new Error("Unassigned overtime payroll row was accepted");
  let anonymousDenied = false;
  await db.exec("set role anon");
  try {
    await db.query(`select public.hr_acknowledge_overtime_assignment($1)`, [assignmentId]);
  } catch { anonymousDenied = true; }
  await db.exec("reset role");
  if (!anonymousDenied) throw new Error("Anonymous assignment receipt was accepted");
  const acl = await db.query<{ anon: boolean; direct_read: boolean; direct_write: boolean }>(`
    select has_function_privilege('anon','public.hr_my_overtime_assignments(date,date)','execute') anon,
      has_table_privilege('authenticated','hr.overtime_assignment_orders','select') direct_read,
      has_table_privilege('authenticated','hr.overtime_assignment_receipts','insert') direct_write
  `);
  if (acl.rows[0].anon || acl.rows[0].direct_read || acl.rows[0].direct_write) {
    throw new Error("Assignment tables/RPC ACLs are not private RPC-only");
  }
  console.log("Overtime assignment contract passed: Article 29 day/hour record, employee scope, receipt-only meaning, idempotence, payroll linkage, assigned-hours ceiling, branch authorization and RPC-only ACL");
} finally {
  await db.close();
}
