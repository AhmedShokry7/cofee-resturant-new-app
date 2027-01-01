import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const source = await Deno.readTextFile(
  new URL("../migrations/212_hr_workforce.sql", import.meta.url),
);
const functionStart = source.indexOf(
  "create or replace function public.admin_hr_save_leave_type(",
);
const functionEnd = source.indexOf("$fn$;", functionStart) + 5;
if (functionStart < 0 || functionEnd < 5) {
  throw Error("Leave type RPC missing from migration 212");
}
const leaveTypeFunction = source.slice(functionStart, functionEnd);
const db = new PGlite();
try {
  await db.exec(`
    create role authenticated;
    create role anon;
    create schema hr;
    create schema identity;
    create table hr.leave_types(
      id uuid primary key default gen_random_uuid(), code text unique, name_ar text, name_en text,
      requires_document boolean, is_paid boolean, tracks_balance boolean,
      default_annual_days numeric, is_active boolean
    );
    insert into hr.leave_types values
      ('10000000-0000-0000-0000-000000000001','annual','سنوية','Annual',false,true,true,21,true);
    create table identity.audit_events(
      action text, entity_type text, entity_id uuid,
      old_data jsonb, new_data jsonb, branch_id uuid
    );
    create function hr.require_permission(text) returns uuid language sql
      as $$ select '20000000-0000-0000-0000-000000000001'::uuid $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid)
      returns void language plpgsql as $$
        begin
          insert into identity.audit_events values($1,$2,$3,$4,$5,$6);
          return;
        end
      $$;
  `);
  await db.exec(leaveTypeFunction);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20270101091000_hr_leave_type_default_preservation.sql",
        import.meta.url,
      ),
    ),
  );

  await db.query(
    `select public.admin_hr_save_leave_type(
      p_id := $1::uuid, p_code := 'annual', p_name_ar := 'سنوية معدلة',
      p_name_en := 'Updated Annual', p_requires_document := true,
      p_is_paid := false, p_tracks_balance := true)`,
    ["10000000-0000-0000-0000-000000000001"],
  );
  const preserved = await db.query<{ value: number }>(
    "select default_annual_days as value from hr.leave_types where code='annual'",
  );
  if (Number(preserved.rows[0].value) !== 21) {
    throw Error("Omitted annual entitlement cleared the existing default");
  }
  const updatedAudit = await db.query<{
    old_data: Record<string, unknown>;
    new_data: Record<string, unknown>;
  }>(
    "select old_data,new_data from identity.audit_events order by ctid desc limit 1",
  );
  if (
    updatedAudit.rows[0].old_data.default_annual_days !== 21 ||
    updatedAudit.rows[0].new_data.default_annual_days !== 21 ||
    updatedAudit.rows[0].old_data.tracks_balance !== true ||
    updatedAudit.rows[0].new_data.tracks_balance !== true ||
    updatedAudit.rows[0].old_data.requires_document !== false ||
    updatedAudit.rows[0].new_data.requires_document !== true ||
    updatedAudit.rows[0].old_data.is_paid !== true ||
    updatedAudit.rows[0].new_data.is_paid !== false
  ) {
    throw Error(
      `Leave type audit did not record full before/after state: ${
        JSON.stringify(updatedAudit.rows[0])
      }`,
    );
  }

  await db.query(
    `select public.admin_hr_save_leave_type(
      p_id := $1::uuid, p_code := 'annual', p_name_ar := 'سنوية معدلة',
      p_name_en := 'Updated Annual', p_default_annual_days := 30)`,
    ["10000000-0000-0000-0000-000000000001"],
  );
  const explicit = await db.query<{ value: number }>(
    "select default_annual_days as value from hr.leave_types where code='annual'",
  );
  if (Number(explicit.rows[0].value) !== 30) {
    throw Error("Explicit annual entitlement was not saved");
  }

  await db.query(
    `select public.admin_hr_save_leave_type(
      p_code := 'sick', p_name_ar := 'مرضية', p_name_en := 'Sick')`,
  );
  const created = await db.query<{ value: number | null }>(
    "select default_annual_days as value from hr.leave_types where code='sick'",
  );
  if (created.rows[0].value !== null) {
    throw Error(
      "New non-annual leave type received an implicit annual default",
    );
  }
  const acl = await db.query<{
    anon_execute: boolean;
    authenticated_execute: boolean;
  }>(`
    select has_function_privilege('anon','public.admin_hr_save_leave_type(uuid,text,text,text,boolean,boolean,boolean,numeric,boolean)','execute') as anon_execute,
           has_function_privilege('authenticated','public.admin_hr_save_leave_type(uuid,text,text,text,boolean,boolean,boolean,numeric,boolean)','execute') as authenticated_execute
  `);
  if (acl.rows[0].anon_execute || !acl.rows[0].authenticated_execute) {
    throw Error(
      `Unexpected leave type RPC ACL: ${JSON.stringify(acl.rows[0])}`,
    );
  }
  console.log(
    "Leave type contract passed: omitted default is preserved, explicit updates apply, full before/after audit is stored, and ACL stays authenticated-only",
  );
} finally {
  await db.close();
}
