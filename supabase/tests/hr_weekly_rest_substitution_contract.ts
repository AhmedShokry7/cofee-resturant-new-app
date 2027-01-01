import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const manager = "00000000-0000-0000-0000-000000000001";
const worker = "00000000-0000-0000-0000-000000000002";
const outsideWorker = "00000000-0000-0000-0000-000000000003";
const branch = "00000000-0000-0000-0000-000000000011";
const outsideBranch = "00000000-0000-0000-0000-000000000012";
const document = "00000000-0000-0000-0000-000000000021";

try {
  await db.exec(
    `create role anon; create role authenticated; create role service_role;
    create schema auth; create schema identity; create schema hr; create schema core;
    create table core.branches(id uuid primary key, is_active boolean not null);
    create table identity.staff_members(id uuid primary key, full_name text, status text);
    create table hr.employee_documents(id uuid primary key, staff_id uuid not null,
      document_key text not null, status text not null);
    create function auth.uid() returns uuid language sql stable as $$select '${manager}'::uuid$$;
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
    insert into identity.staff_members values
      ('${manager}','Manager','active'),('${worker}','Worker','active'),
      ('${outsideWorker}','Other Worker','active');
    insert into hr.employee_documents values ('${document}','${worker}','weekly_rest_day_notice','active');
    set test.permissions='hr.schedule.manage,hr.schedule.read';
    set test.branches='${branch}';
    set test.staff_ids='${worker}';`,
  );

  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231282000_hr_weekly_rest_substitution_notice.sql",
        import.meta.url,
      ),
    ),
  );

  const inserted = await db.query<{ result: Record<string, unknown> }>(`
    select public.admin_hr_record_weekly_rest_substitution(
      '${worker}'::uuid,'${branch}'::uuid,3::smallint,
      '2027-01-01'::date,null,'2026-12-29'::date,
      'MOHR-REF-1001','${document}'::uuid,true) as result`);
  if (
    inserted.rows[0].result.alternative_weekday !== 3 ||
    inserted.rows[0].result.weekly_24_hour_rule_still_applies !== undefined
  ) throw Error("Unexpected substitution record response");

  const listed = await db.query<{ rows: Array<Record<string, unknown>> }>(`
    select public.admin_hr_weekly_rest_substitutions('2027-01-01','2027-01-31','${branch}') as rows`);
  if (
    listed.rows[0].rows.length !== 1 ||
    listed.rows[0].rows[0].staff_id !== worker
  ) {
    throw Error("Branch-scoped notice evidence was not returned");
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
    `select public.admin_hr_weekly_rest_substitutions('2027-01-01','2027-01-31','${outsideBranch}')`,
    "Out-of-scope branch listing",
  );
  const base =
    `'${worker}'::uuid,'${branch}'::uuid,3::smallint,'2027-03-31'::date,'2027-06-30'::date,'2027-03-29'::date,'MOHR-REF-1002','${document}'::uuid,true`;
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution(${base})`,
    "Overlapping notice periods",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution('${worker}'::uuid,'${branch}'::uuid,5::smallint,'2027-04-01'::date,null,'2027-03-29'::date,'MOHR-REF-1002','${document}'::uuid,true)`,
    "Friday as a substitute day",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution('${worker}'::uuid,'${branch}'::uuid,2::smallint,'2027-04-01'::date,null,'2027-04-02'::date,'MOHR-REF-1002','${document}'::uuid,true)`,
    "Notice after the effective date",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution('${worker}'::uuid,'${branch}'::uuid,2::smallint,'2027-04-01'::date,null,'2027-03-29'::date,'MOHR-REF-1002','${outsideWorker}'::uuid,true)`,
    "Unlinked notice evidence",
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution('${outsideWorker}'::uuid,'${branch}'::uuid,2::smallint,'2027-04-01'::date,null,'2027-03-29'::date,'MOHR-REF-1002','${document}'::uuid,true)`,
    "Out-of-scope employee",
  );

  await db.exec("set test.permissions='hr.schedule.read';");
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution(${base})`,
    "Read-only manager write",
  );
  await db.exec(
    `set test.permissions='hr.schedule.manage,hr.schedule.read'; set test.branches='${outsideBranch}';`,
  );
  await denied(
    `select public.admin_hr_record_weekly_rest_substitution(${base})`,
    "Out-of-scope branch write",
  );
  await denied(
    `select public.admin_hr_end_weekly_rest_substitution('${
      inserted.rows[0].result.id
    }'::uuid,'2027-03-31'::date)`,
    "Out-of-scope branch close",
  );
  await db.exec(`set test.branches='${branch}';`);
  const ended = await db.query<{ result: Record<string, unknown> }>(`
    select public.admin_hr_end_weekly_rest_substitution(
      '${inserted.rows[0].result.id}'::uuid,'2027-03-31'::date) as result`);
  if (ended.rows[0].result.effective_until !== "2027-03-31") {
    throw Error("End date was not recorded");
  }
  await denied(
    `select public.admin_hr_end_weekly_rest_substitution('${
      inserted.rows[0].result.id
    }'::uuid,'2027-03-31'::date)`,
    "Closing an already closed period",
  );
  await db.query(`select public.admin_hr_record_weekly_rest_substitution(
    '${worker}'::uuid,'${branch}'::uuid,4::smallint,'2027-04-01'::date,null,
    '2027-03-31'::date,'MOHR-REF-1003','${document}'::uuid,true)`);

  const acl = await db.query<
    {
      anon: boolean;
      auth: boolean;
      end_anon: boolean;
      end_auth: boolean;
      direct_select: boolean;
    }
  >(`
    select has_function_privilege('anon','public.admin_hr_record_weekly_rest_substitution(uuid,uuid,smallint,date,date,date,text,uuid,boolean)','execute') as anon,
      has_function_privilege('authenticated','public.admin_hr_record_weekly_rest_substitution(uuid,uuid,smallint,date,date,date,text,uuid,boolean)','execute') as auth,
      has_function_privilege('anon','public.admin_hr_end_weekly_rest_substitution(uuid,date)','execute') as end_anon,
      has_function_privilege('authenticated','public.admin_hr_end_weekly_rest_substitution(uuid,date)','execute') as end_auth,
      has_table_privilege('authenticated','hr.weekly_rest_substitution_notices','select') as direct_select`);
  if (
    acl.rows[0].anon || !acl.rows[0].auth || acl.rows[0].end_anon ||
    !acl.rows[0].end_auth || acl.rows[0].direct_select
  ) {
    throw Error("Unexpected substitution notice ACL");
  }
  console.log(
    "Weekly-rest substitution dates, evidence, branch scope, permission, overlap and ACL passed",
  );
} finally {
  await db.close();
}
