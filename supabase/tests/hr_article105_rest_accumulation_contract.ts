import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const outside = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";
const otherBranch = "00000000-0000-0000-0000-000000000012";
const agreement = "00000000-0000-0000-0000-000000000021";
const approval = "00000000-0000-0000-0000-000000000022";

try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema identity; create schema hr; create schema core;
    create function hr.business_time_zone() returns text language sql stable as $$select 'Asia/Riyadh'$$;
    create table core.branches(id uuid primary key, is_active boolean not null);
    create table identity.staff_members(id uuid primary key, full_name text, status text);
    create table hr.employee_documents(id uuid primary key, staff_id uuid not null,
      document_key text not null, status text not null);
    create function hr.require_staff() returns uuid language sql stable as $$select '${manager}'::uuid$$;
    create function hr.can_access_staff(uuid) returns boolean language sql stable as $$
      select $1::text = any(string_to_array(coalesce(current_setting('test.staff_ids',true),''),','))$$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql stable as $$
      begin if not hr.can_access_staff($1) then raise exception 'staff out of scope' using errcode='42501'; end if; end$$;
    create function identity.has_permission(text) returns boolean language sql stable as $$
      select coalesce(current_setting('test.permissions',true),'') like '%' || $1 || '%'$$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$
      select $1::text = any(string_to_array(coalesce(current_setting('test.branches',true),''),','))$$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language sql as $$select$$;
    insert into core.branches values ('${branch}',true),('${otherBranch}',false);
    insert into identity.staff_members values ('${manager}','Manager','active'),
      ('${worker}','Worker','active'),('${outside}','Other','active');
    insert into hr.employee_documents values
      ('${agreement}','${worker}','weekly_rest_accumulation_worker_agreement','active'),
      ('${approval}','${worker}','weekly_rest_accumulation_ministry_approval','active');
    set test.permissions='hr.schedule.manage,hr.schedule.read';
    set test.branches='${branch}'; set test.staff_ids='${worker}';
  `);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231283000_hr_article105_rest_accumulation_approval.sql",
        import.meta.url,
      ),
    ),
  );

  const record = (
    staff = worker,
    start = "2027-01-01",
    end = "2027-02-25",
    weeks = 8,
    branchId = branch,
    agreementId = agreement,
    approvalId = approval,
    continuous = true,
  ) =>
    `public.admin_hr_record_weekly_rest_accumulation_approval(
      '${staff}'::uuid,'${branchId}'::uuid,'${start}'::date,'${end}'::date,
      '${start} 09:00:00'::timestamp,'${end} 17:00:00'::timestamp,
      'Remote locality','${agreementId}'::uuid,'${approvalId}'::uuid,
      'MOHR-105-01',${weeks}::smallint,${continuous})`;

  const saved = await db.query<{ result: Record<string, unknown> }>(
    `select ${record()} as result`,
  );
  if (
    saved.rows[0].result.accumulated_rest_weeks !== 8 ||
    saved.rows[0].result.weekly_rest_schedule_guard_still_applies !== true
  ) {
    throw Error(
      "Article 105 evidence response or guard disclosure is incorrect",
    );
  }
  const listed = await db.query<{ rows: Array<Record<string, unknown>> }>(
    `select public.admin_hr_weekly_rest_accumulation_approvals(
      '2027-01-01','2027-02-28','${branch}') as rows`,
  );
  if (
    listed.rows[0].rows.length !== 1 ||
    listed.rows[0].rows[0].staff_id !== worker
  ) {
    throw Error("Branch-scoped Article 105 evidence was not returned");
  }
  async function denied(sql: string, label: string) {
    try {
      await db.query(sql);
    } catch {
      return;
    }
    throw Error(`${label} was accepted`);
  }
  const laterApproval = await db.query<{ result: Record<string, unknown> }>(
    `select ${record(worker, "2027-03-01", "2027-03-07", 1)} as result`,
  );
  if (laterApproval.rows[0].result.accumulated_rest_weeks !== 1) {
    throw Error("A later non-overlapping approval was not recorded");
  }
  await denied(
    `select public.admin_hr_weekly_rest_accumulation_approvals(
    '2027-01-01','2027-02-28','${otherBranch}')`,
    "Out-of-scope branch read",
  );
  await denied(
    `select ${record(worker, "2027-02-01", "2027-02-10", 2)}`,
    "Overlapping Article 105 period",
  );
  await denied(
    `select ${record(worker, "2027-03-01", "2027-03-08", 9)}`,
    "More than eight accumulated weeks",
  );
  await denied(
    `select ${record(worker, "2027-03-01", "2027-04-27", 8)}`,
    "Period longer than eight weeks",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_accumulation_approval(
      '${worker}'::uuid,'${branch}'::uuid,'2027-03-01'::date,'2027-03-08'::date,
      '2027-03-09 09:00:00'::timestamp,'2027-03-08 17:00:00'::timestamp,
      'Remote locality','${agreement}'::uuid,'${approval}'::uuid,'MOHR-105-02',1::smallint,true)`,
    "Return before arrival at nearest transport city",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_accumulation_approval(
      '${worker}'::uuid,'${branch}'::uuid,'2027-03-01'::date,'2027-03-08'::date,
      '2027-03-01 09:00:00'::timestamp,'2027-05-01 17:00:00'::timestamp,
      'Remote locality','${agreement}'::uuid,'${approval}'::uuid,'MOHR-105-03',1::smallint,true)`,
    "Travel-boundary span above eight weeks",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_accumulation_approval(
      '${worker}'::uuid,'${branch}'::uuid,'2027-03-01'::date,'2027-03-08'::date,
      '2027-02-28 23:30:00'::timestamp,'2027-03-08 17:00:00'::timestamp,
      'Remote locality','${agreement}'::uuid,'${approval}'::uuid,'MOHR-105-04',1::smallint,true)`,
    "Arrival outside the effective period in business time zone",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_accumulation_approval(
      '${worker}'::uuid,'${branch}'::uuid,'2027-03-01'::date,'2027-03-08'::date,
      '2027-03-01 09:00:00'::timestamp,'2027-03-09 00:30:00'::timestamp,
      'Remote locality','${agreement}'::uuid,'${approval}'::uuid,'MOHR-105-05',1::smallint,true)`,
    "Return outside the effective period in business time zone",
  );
  await denied(
    `select ${
      record(
        worker,
        "2027-03-01",
        "2027-03-07",
        1,
        branch,
        agreement,
        approval,
        false,
      )
    }`,
    "Unconfirmed continuous work condition",
  );
  await denied(
    `select ${record(outside, "2027-03-01", "2027-03-07", 1)}`,
    "Out-of-scope employee",
  );
  await denied(
    `select ${
      record(worker, "2027-03-01", "2027-03-07", 1, branch, approval, agreement)
    }`,
    "Wrong document types",
  );
  await db.exec("set test.permissions='hr.schedule.read';");
  await denied(
    `select ${record(worker, "2027-03-01", "2027-03-07", 1)}`,
    "Read-only manager write",
  );
  await db.exec(`set test.permissions='hr.schedule.manage,hr.schedule.read';
    set test.branches='${otherBranch}';`);
  await denied(
    `select ${record(worker, "2027-03-01", "2027-03-07", 1)}`,
    "Out-of-scope branch write",
  );
  const acl = await db.query<{ anon: boolean; auth: boolean; direct: boolean }>(
    `
    select has_function_privilege('anon','public.admin_hr_record_weekly_rest_accumulation_approval(uuid,uuid,date,date,timestamp without time zone,timestamp without time zone,text,uuid,uuid,text,smallint,boolean)','execute') as anon,
      has_function_privilege('authenticated','public.admin_hr_record_weekly_rest_accumulation_approval(uuid,uuid,date,date,timestamp without time zone,timestamp without time zone,text,uuid,uuid,text,smallint,boolean)','execute') as auth,
      has_table_privilege('authenticated','hr.weekly_rest_accumulation_approvals','select') as direct`,
  );
  if (acl.rows[0].anon || !acl.rows[0].auth || acl.rows[0].direct) {
    throw Error("Article 105 evidence ACL is too broad or unavailable");
  }
  console.log(
    "Article 105 approval, later non-overlap, travel boundaries, 8-week, branch and permission contract passed",
  );
} finally {
  await db.close();
}
