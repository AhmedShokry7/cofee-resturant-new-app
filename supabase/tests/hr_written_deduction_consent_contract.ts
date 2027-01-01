import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const worker = "00000000-0000-0000-0000-000000000011";
const outside = "00000000-0000-0000-0000-000000000012";
const consent = "00000000-0000-0000-0000-000000000021";
try {
  await db.exec(`
    create role anon; create role authenticated;
    create schema hr; create schema identity;
    create table hr.employee_documents(
      id uuid primary key, staff_id uuid not null, document_key text not null,
      title text not null, file_name text not null, status text not null,
      uploaded_at timestamptz not null default now()
    );
    create table hr.adjustments(
      id uuid primary key, staff_id uuid not null, kind text not null,
      amount numeric not null, reason text not null, status text not null,
      source_type text not null, written_consent_document_id uuid,
      review_note text not null default ''
    );
    create function hr.require_permission(text) returns uuid language sql as
      $$ select '${worker}'::uuid $$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql as
      $$ begin if $1 <> '${worker}'::uuid then raise insufficient_privilege; end if; end $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language plpgsql as
      $$ begin return; end $$;
    create function public.admin_hr_create_adjustment(uuid,text,numeric,text,date,numeric)
    returns jsonb language plpgsql as $fn$
    declare v_id uuid := gen_random_uuid();
    begin
      insert into hr.adjustments(id,staff_id,kind,amount,reason,status,source_type)
      values(v_id,$1,$2,$3,$4,'pending','manual');
      return jsonb_build_object('id',v_id,'status','pending');
    end;$fn$;
    create function public.admin_hr_generate_payroll(integer,integer,text)
    returns jsonb language plpgsql as $fn$
    declare v_adj record; v_count int := 0;
    begin
      for v_adj in select * from hr.adjustments loop
        if v_adj.kind = 'deduction' then v_count := v_count + 1; end if;
      end loop;
      return jsonb_build_object('claim_count',v_count);
    end;$fn$;
    create function public.admin_hr_preview_payroll_legacy_employment_gap(integer,integer)
    returns jsonb language plpgsql as $fn$
    declare v_adj_row record; v_lines jsonb := '[]'::jsonb;
    begin
      for v_adj_row in select * from hr.adjustments loop
        if v_adj_row.kind = 'deduction' then
          v_lines := v_lines || jsonb_build_object('state','ready');
        end if;
      end loop;
      return v_lines;
    end;$fn$;
    create function public.admin_hr_preview_payroll(integer,integer)
    returns jsonb language sql as $wrapper$
      select public.admin_hr_preview_payroll_legacy_employment_gap($1,$2)
    $wrapper$;
    create function public.admin_hr_adjustments(text,uuid,text,integer)
    returns jsonb language plpgsql as $fn$
    declare a hr.adjustments%rowtype;
    begin
      select * into a from hr.adjustments where staff_id=$2
       order by written_consent_document_id desc nulls last limit 1;
      return jsonb_build_object(
          'review_note', a.review_note,
          'kind', a.kind
      );
    end;$fn$;
    insert into hr.employee_documents(id,staff_id,document_key,title,file_name,status)
    values('${consent}','${worker}','deduction_consent','Signed consent','signed.pdf','active'),
          ('00000000-0000-0000-0000-000000000022','${outside}','deduction_consent','Other worker','other.pdf','active'),
          ('00000000-0000-0000-0000-000000000023','${worker}','deduction_consent','Archived consent','old.pdf','archived');
    insert into hr.adjustments values
      ('00000000-0000-0000-0000-000000000031','${worker}','deduction',80,'legacy','approved','manual',null);
  `);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231201000_hr_written_deduction_consent.sql",
        import.meta.url,
      ),
    ),
  );

  const listed = await db.query<{ count: number }>(
    "select jsonb_array_length(public.admin_hr_deduction_consent_documents($1)) as count",
    [worker],
  );
  if (listed.rows[0].count !== 1) {
    throw Error("Consent picker returned out-of-scope or inactive documents");
  }
  const acl = await db.query<
    { anon_exec: boolean; authenticated_exec: boolean }
  >(`
    select has_function_privilege('anon','public.admin_hr_create_adjustment_with_consent(uuid,text,numeric,text,date,numeric,uuid)','execute') as anon_exec,
           has_function_privilege('authenticated','public.admin_hr_create_adjustment_with_consent(uuid,text,numeric,text,date,numeric,uuid)','execute') as authenticated_exec`);
  if (acl.rows[0].anon_exec || !acl.rows[0].authenticated_exec) {
    throw Error(
      "Consent create RPC ACL is not restricted to authenticated users",
    );
  }
  const created = await db.query<{ result: { id: string } }>(
    "select public.admin_hr_create_adjustment_with_consent($1,'deduction',50,'Signed agreement',current_date,null,$2) as result",
    [worker, consent],
  );
  const id = created.rows[0].result.id;
  try {
    await db.query(
      "update hr.adjustments set status='approved',written_consent_document_id=null where id=$1",
      [id],
    );
    throw Error("Approval without a consent document was accepted");
  } catch (error) {
    if (
      error instanceof Error &&
      error.message === "Approval without a consent document was accepted"
    ) throw error;
  }
  await db.query("update hr.adjustments set status='approved' where id=$1", [
    id,
  ]);
  await db.query(
    "update hr.employee_documents set status='superseded' where id=$1",
    [consent],
  );
  const payroll = await db.query<{ claim_count: number }>(
    "select (public.admin_hr_generate_payroll(2026,11,null)->>'claim_count')::int as claim_count",
  );
  if (payroll.rows[0].claim_count !== 1) {
    throw Error("Payroll included an unconsented legacy deduction");
  }
  const preview = await db.query<{ value: unknown }>(
    "select public.admin_hr_preview_payroll(2026,11) as value",
  );
  if (!JSON.stringify(preview.rows[0].value).includes("consent_required")) {
    throw Error("Payroll preview did not surface a missing-consent exception");
  }
  const listedAdjustment = await db.query<
    { value: { written_consent_document_title: string } }
  >(
    "select public.admin_hr_adjustments(null,$1,null,60) as value",
    [worker],
  );
  if (
    listedAdjustment.rows[0].value.written_consent_document_title !==
      "Signed consent"
  ) {
    throw Error(
      "Adjustment list does not expose the linked consent document title",
    );
  }
  try {
    await db.query(
      "select public.admin_hr_create_adjustment_with_consent($1,'deduction',50,'bad doc',current_date,null,$2)",
      [worker, "00000000-0000-0000-0000-000000000022"],
    );
    throw Error("A different employee's consent was accepted");
  } catch (error) {
    if (
      error instanceof Error &&
      error.message === "A different employee's consent was accepted"
    ) throw error;
  }
  let outOfScopeDenied = false;
  try {
    await db.query("select public.admin_hr_deduction_consent_documents($1)", [
      outside,
    ]);
  } catch {
    outOfScopeDenied = true;
  }
  if (!outOfScopeDenied) {
    throw Error("Consent document list accepted an out-of-scope employee");
  }
  console.log(
    "Written-consent contract passed: scoped active documents, approval guard, legacy payroll exclusion and preview exception",
  );
} finally {
  await db.close();
}
