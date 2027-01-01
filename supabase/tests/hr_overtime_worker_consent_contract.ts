import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const worker = "00000000-0000-0000-0000-000000000011";
const outside = "00000000-0000-0000-0000-000000000012";
const consent = "00000000-0000-0000-0000-000000000021";
try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema hr; create schema identity;
    create table identity.staff_members(id uuid primary key);
    insert into identity.staff_members values ('${worker}'),('${outside}');
    create table hr.employee_documents(
      id uuid primary key, staff_id uuid not null, document_key text not null,
      title text not null, file_name text not null, status text not null,
      expires_on date, uploaded_at timestamptz not null default now()
    );
    create table hr.adjustments(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      kind text not null, amount numeric(12,2) not null, quantity numeric(10,2),
      effective_date date not null, reason text not null, status text not null,
      source_type text not null, requested_by uuid,
      written_consent_document_id uuid
    );
    create function public.admin_hr_adjustments(text,uuid,text,integer)
    returns jsonb language plpgsql as $fn$
    declare a hr.adjustments%rowtype;
    begin
      select * into a from hr.adjustments where staff_id = $2
       order by effective_date desc limit 1;
      return jsonb_build_object(
        'written_consent_document_id', a.written_consent_document_id,
        'written_consent_document_title', (select d.title from hr.employee_documents d
           where d.id = a.written_consent_document_id and d.staff_id = a.staff_id
             and d.document_key = 'deduction_consent' and d.status in ('active', 'superseded')),
        'review_note', a.reason,
        'kind', a.kind
      );
    end; $fn$;
    create function hr.require_permission(text) returns uuid language sql as
      $$ select '${worker}'::uuid $$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql as
      $$ begin if $1 <> '${worker}'::uuid then raise insufficient_privilege; end if; end $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language plpgsql as
      $$ begin return; end $$;
    insert into hr.employee_documents values
      ('${consent}','${worker}','overtime_consent','Signed overtime consent','signed.pdf','active',null,now()),
      ('00000000-0000-0000-0000-000000000022','${outside}','overtime_consent','Other worker','other.pdf','active',null,now()),
      ('00000000-0000-0000-0000-000000000023','${worker}','overtime_consent','Expired consent','expired.pdf','active','2026-12-31',now()),
      ('00000000-0000-0000-0000-000000000024','${worker}','overtime_consent','Archived consent','archived.pdf','archived',null,now());
  `);
  for (const file of [
    "../migrations/20270101141000_hr_overtime_annual_ceiling.sql",
    "../migrations/20270101142000_hr_overtime_worker_consent.sql",
  ]) {
    await db.exec(await Deno.readTextFile(new URL(file, import.meta.url)));
  }
  await db.exec(`insert into hr.adjustments(staff_id,kind,amount,quantity,effective_date,reason,status,source_type)
    values ('${worker}','overtime',100,700,'2027-01-02','Prior OT','approved','manual'),
           ('${worker}','overtime',50,20,'2027-11-01','Pending OT','pending','manual'),
           ('${worker}','overtime',100,400,'2026-12-31','Prior year','approved','manual'),
           ('${outside}','overtime',100,700,'2027-01-02','Other employee','approved','manual')`);

  const reject = async (sql: string, params: unknown[] = []) => {
    try { await db.query(sql, params); } catch { return; }
    throw new Error("Expected worker consent contract rejection");
  };
  await reject(`select public.admin_hr_create_overtime_adjustment($1,25,'no consent','2027-12-01',1,null)`, [worker]);
  await reject(`select public.admin_hr_create_overtime_adjustment($1,25,'wrong worker','2027-12-01',1,$2)`, [worker, "00000000-0000-0000-0000-000000000022"]);
  await reject(`select public.admin_hr_create_overtime_adjustment($1,25,'expired','2027-12-01',1,$2)`, [worker, "00000000-0000-0000-0000-000000000023"]);
  await reject(`select public.admin_hr_overtime_annual_usage($1,2027)`, [outside]);

  const listed = await db.query<{ count: number }>(
    `select jsonb_array_length(public.admin_hr_overtime_consent_documents($1,'2027-01-01')) count`,
    [worker],
  );
  if (listed.rows[0].count !== 1) throw new Error("Consent picker leaked other or inactive documents");
  const created = await db.query<{ result: { id: string } }>(
    `select public.admin_hr_create_overtime_adjustment($1,125,'Worker consent recorded','2027-12-01',5,$2) result`,
    [worker, consent],
  );
  const usage = await db.query<{ used: number; remaining: number }>(
    `select (public.admin_hr_overtime_annual_usage($1,2027)->>'used_hours')::numeric used,
            (public.admin_hr_overtime_annual_usage($1,2027)->>'remaining_hours')::numeric remaining`,
    [worker],
  );
  if (Number(usage.rows[0].used) !== 725 || Number(usage.rows[0].remaining) !== 0) {
    throw new Error(`Annual usage did not include all overtime: ${JSON.stringify(usage.rows[0])}`);
  }
  const linked = await db.query<{ document_id: string }>(
    `select written_consent_document_id document_id from hr.adjustments where id=$1`,
    [created.rows[0].result.id],
  );
  if (linked.rows[0].document_id !== consent) throw new Error("Consent evidence was not linked");
  const listedAdjustment = await db.query<{ title: string }>(
    `select (public.admin_hr_adjustments(null,$1,null,60)->>'written_consent_document_title') title`,
    [worker],
  );
  if (listedAdjustment.rows[0].title !== "Signed overtime consent") {
    throw new Error("Finance adjustment list did not identify its overtime consent evidence");
  }
  const acl = await db.query<{ anon_create: boolean; auth_create: boolean; anon_usage: boolean }>(`
    select has_function_privilege('anon','public.admin_hr_create_overtime_adjustment(uuid,numeric,text,date,numeric,uuid)','execute') anon_create,
           has_function_privilege('authenticated','public.admin_hr_create_overtime_adjustment(uuid,numeric,text,date,numeric,uuid)','execute') auth_create,
           has_function_privilege('anon','public.admin_hr_overtime_annual_usage(uuid,integer)','execute') anon_usage`);
  if (acl.rows[0].anon_create || !acl.rows[0].auth_create || acl.rows[0].anon_usage) {
    throw new Error("Overtime consent RPC ACL is not authenticated-only");
  }
  console.log("Overtime consent contract passed: annual usage, consent validation, branch scope, evidence link, 720-hour gate and authenticated-only ACL");
} finally {
  await db.close();
}
