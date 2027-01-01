import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const other = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";
const outsideBranch = "00000000-0000-0000-0000-000000000012";
const annualDoc = "00000000-0000-0000-0000-000000000021";
const seasonDoc = "00000000-0000-0000-0000-000000000022";

try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema identity; create schema hr; create schema core;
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
    insert into core.branches values ('${branch}',true),('${outsideBranch}',false);
    insert into identity.staff_members values ('${manager}','Manager','active'),
      ('${worker}','Worker','active'),('${other}','Other','active');
    insert into hr.employee_documents values
      ('${annualDoc}','${worker}','article106_annual_operations','active'),
      ('${seasonDoc}','${worker}','article106_seasonal_event','active');
    set test.permissions='hr.schedule.manage,hr.schedule.read';
    set test.branches='${branch}'; set test.staff_ids='${worker}';
  `);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231284000_hr_article106_exception_evidence.sql",
        import.meta.url,
      ),
    ),
  );
  const record = (
    type = "annual_operations",
    start = "2027-01-01",
    end = "2027-01-30",
    days = 30,
    doc = annualDoc,
    staff = worker,
    branchId = branch,
  ) =>
    `public.admin_hr_record_article106_evidence(
      '${staff}'::uuid,'${branchId}'::uuid,'${type}','${start}'::date,'${end}'::date,
      ${days}::smallint,'${doc}'::uuid,'CASE-106-1','Qualified statutory case evidence')`;
  const saved = await db.query<{ result: Record<string, unknown> }>(
    `select ${record()} as result`,
  );
  if (
    saved.rows[0].result.case_type !== "annual_operations" ||
    saved.rows[0].result.twenty_four_hour_weekly_rest_still_applies !== true ||
    saved.rows[0].result.schedule_guard_still_applies !== true
  ) {
    throw Error("Article 106 evidence improperly changes schedule protections");
  }
  const listing = await db.query<{ rows: Array<Record<string, unknown>> }>(`
    select public.admin_hr_article106_evidence('2027-01-01','2027-12-31','${branch}') as rows`);
  if (
    listing.rows[0].rows.length !== 1 ||
    listing.rows[0].rows[0].staff_id !== worker
  ) {
    throw Error("Article 106 records are not branch/staff scoped");
  }
  async function denied(sql: string, label: string) {
    try {
      await db.query(sql);
    } catch {
      return;
    }
    throw Error(`${label} was accepted`);
  }
  await denied(
    `select ${record("annual_operations", "2027-02-01", "2027-02-02", 1)}`,
    "Thirty-first annual-operations day",
  );
  await denied(
    `select ${record("annual_operations", "2027-02-01", "2027-03-01", 30)}`,
    "Annual period crossing calendar years",
  );
  await denied(
    `select ${
      record("prevent_accident_or_loss", "2027-02-01", "2027-02-02", 2)
    }`,
    "Wrong case-specific evidence file",
  );
  await denied(
    `select ${record("annual_operations", "2027-01-20", "2027-01-25", 2)}`,
    "Overlapping case evidence period",
  );
  await denied(
    `select ${
      record(
        "annual_operations",
        "2027-02-01",
        "2027-02-01",
        1,
        annualDoc,
        other,
      )
    }`,
    "Out-of-scope employee",
  );
  await denied(
    `select ${
      record(
        "annual_operations",
        "2027-02-01",
        "2027-02-01",
        1,
        annualDoc,
        worker,
        outsideBranch,
      )
    }`,
    "Out-of-scope branch",
  );
  await db.exec("set test.permissions='hr.schedule.read';");
  await denied(
    `select ${record("annual_operations", "2027-02-01", "2027-02-01", 1)}`,
    "Read-only manager write",
  );
  await db.exec(`set test.permissions='hr.schedule.manage,hr.schedule.read';
    set test.branches='${branch}';`);
  const seasonal = await db.query<{ result: Record<string, unknown> }>(
    `select ${
      record("seasonal_event", "2027-02-01", "2027-02-03", 3, seasonDoc)
    } as result`,
  );
  if (seasonal.rows[0].result.case_type !== "seasonal_event") {
    throw Error("Seasonal case evidence did not persist");
  }
  const acl = await db.query<{ anon: boolean; auth: boolean; direct: boolean }>(
    `
    select has_function_privilege('anon','public.admin_hr_record_article106_evidence(uuid,uuid,text,date,date,smallint,uuid,text,text)','execute') as anon,
      has_function_privilege('authenticated','public.admin_hr_record_article106_evidence(uuid,uuid,text,date,date,smallint,uuid,text,text)','execute') as auth,
      has_table_privilege('authenticated','hr.article106_exception_evidence','select') as direct`,
  );
  if (acl.rows[0].anon || !acl.rows[0].auth || acl.rows[0].direct) {
    throw Error("Article 106 evidence ACL is too broad or unavailable");
  }
  console.log(
    "Article 106 four-case evidence, annual cap, branch, employee and permission contract passed",
  );
} finally {
  await db.close();
}
