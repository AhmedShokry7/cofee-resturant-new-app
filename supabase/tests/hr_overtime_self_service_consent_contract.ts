import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
const worker = "00000000-0000-0000-0000-000000000011";
const outside = "00000000-0000-0000-0000-000000000012";
try {
  await db.exec(`
    create role anon; create role authenticated; create role service_role;
    create schema hr; create schema identity; create schema extensions;
    create function extensions.gen_random_uuid() returns uuid language sql
      as $$ select gen_random_uuid() $$;
    create table identity.staff_members(id uuid primary key);
    insert into identity.staff_members values ('${worker}'),('${outside}');
    create table hr.employee_documents(
      id uuid primary key, staff_id uuid not null, document_key text not null,
      title text, status text not null, expires_on date
    );
    create table hr.adjustments(
      id uuid primary key default gen_random_uuid(), staff_id uuid not null,
      kind text not null, amount numeric(12,2) not null, quantity numeric(10,2),
      effective_date date not null, reason text not null, status text not null,
      source_type text not null, requested_by uuid,
      written_consent_document_id uuid, review_note text not null default ''
    );
    create function hr.business_time_zone() returns text language sql as $$ select 'Asia/Riyadh' $$;
    create function hr.require_staff() returns uuid language sql as $$ select '${worker}'::uuid $$;
    create function hr.require_permission(text) returns uuid language sql as $$ select '${worker}'::uuid $$;
    create function hr.assert_staff_access(uuid) returns void language plpgsql as
      $$ begin if $1 <> '${worker}'::uuid then raise insufficient_privilege; end if; end $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void language plpgsql as
      $$ begin return; end $$;
    create function public.admin_hr_adjustments(text,uuid,text,integer)
    returns jsonb language plpgsql as $fn$
    declare a hr.adjustments%rowtype;
    begin
      select * into a from hr.adjustments where staff_id = $2 order by effective_date desc limit 1;
      return jsonb_build_object(
        'written_consent_document_id', a.written_consent_document_id,
        'written_consent_document_title', (select d.title from hr.employee_documents d
           where d.id = a.written_consent_document_id and d.staff_id = a.staff_id
             and d.document_key = 'deduction_consent' and d.status in ('active', 'superseded')),
        'review_note', a.review_note,
        'kind', a.kind
      );
    end; $fn$;
  `);
  for (const file of [
    "../migrations/20270101141000_hr_overtime_annual_ceiling.sql",
    "../migrations/20270101142000_hr_overtime_worker_consent.sql",
    "../migrations/20270101143000_hr_overtime_self_service_consent.sql",
  ]) {
    await db.exec(await Deno.readTextFile(new URL(file, import.meta.url)));
  }
  const yearResult = await db.query<{ current_year: number }>(
    `select extract(year from (now() at time zone 'Asia/Riyadh'))::integer current_year`,
  );
  const year = yearResult.rows[0].current_year;
  await db.exec(`insert into hr.adjustments(staff_id,kind,amount,quantity,effective_date,reason,status,source_type)
    values ('${worker}','overtime',100,700,make_date(${year},1,2),'Approved hours','approved','manual'),
           ('${worker}','overtime',50,20,make_date(${year},11,1),'Pending hours','pending','manual'),
           ('${outside}','overtime',100,720,make_date(${year},1,2),'Other worker','approved','manual')`);

  const before = await db.query<{ consented: boolean; used: number }>(
    `select (public.hr_my_overtime_consent($1)->>'consented')::boolean consented,
            (public.hr_my_overtime_consent($1)->>'used_hours')::numeric used`,
    [year],
  );
  if (before.rows[0].consented || Number(before.rows[0].used) !== 720) {
    throw new Error("Self-service state leaked consent or miscounted annual hours");
  }
  const accepted = await db.query<{ result: { consent_event_id: string } }>(
    `select public.hr_accept_overtime_above_720($1) result`, [year],
  );
  const eventId = accepted.rows[0].result.consent_event_id;
  const saved = await db.query<{ result: { id: string } }>(
    `select public.admin_hr_create_overtime_adjustment($1,100,'Overtime with direct worker consent',make_date($2,12,1),4,null,$3) result`,
    [worker, year, eventId],
  );
  const linked = await db.query<{ event_id: string }>(
    `select overtime_worker_consent_event_id event_id from hr.adjustments where id=$1`,
    [saved.rows[0].result.id],
  );
  if (linked.rows[0].event_id !== eventId) throw new Error("Authenticated worker consent was not linked to the overtime record");
  const projected = await db.query<{ event_id: string; event_at: string }>(
    `select (public.admin_hr_adjustments(null,$1,null,60)->>'overtime_worker_consent_event_id') event_id,
            (public.admin_hr_adjustments(null,$1,null,60)->>'overtime_worker_consent_event_at') event_at`,
    [worker],
  );
  if (projected.rows[0].event_id !== eventId || !projected.rows[0].event_at) {
    throw new Error("Finance adjustment projection omitted the worker consent event");
  }
  const managerUsage = await db.query<{ consented: boolean; used: number }>(
    `select (public.admin_hr_overtime_annual_usage($1,$2)->>'worker_consented')::boolean consented,
            (public.admin_hr_overtime_annual_usage($1,$2)->>'used_hours')::numeric used`,
    [worker, year],
  );
  if (!managerUsage.rows[0].consented || Number(managerUsage.rows[0].used) !== 724) {
    throw new Error("Manager overtime view did not expose the worker consent and full reservation");
  }
  await db.query(`select public.hr_revoke_overtime_above_720_consent($1)`, [year]);
  const after = await db.query<{ consented: boolean; revoked_at: string | null }>(
    `select (public.hr_my_overtime_consent($1)->>'consented')::boolean consented,
            public.hr_my_overtime_consent($1)->>'revoked_at' revoked_at`, [year],
  );
  if (after.rows[0].consented || !after.rows[0].revoked_at) {
    throw new Error("Worker revocation was not retained as the current consent state");
  }
  try {
    await db.query(`select public.admin_hr_create_overtime_adjustment($1,100,'After withdrawal',make_date($2,12,2),4,null,$3)`, [worker, year, eventId]);
    throw new Error("A revoked worker consent authorized a later overtime adjustment");
  } catch (error) {
    if (error instanceof Error && error.message.startsWith("A revoked")) throw error;
  }
  let outOfScopeDenied = false;
  try { await db.query(`select public.admin_hr_overtime_annual_usage($1,$2)`, [outside, year]); }
  catch { outOfScopeDenied = true; }
  if (!outOfScopeDenied) throw new Error("Manager hours RPC accepted an out-of-scope worker");
  const acl = await db.query<{ anon: boolean; auth: boolean; public_table: boolean }>(`
    select has_function_privilege('anon','public.hr_accept_overtime_above_720(integer)','execute') anon,
           has_function_privilege('authenticated','public.hr_accept_overtime_above_720(integer)','execute') auth,
           has_table_privilege('authenticated','hr.overtime_worker_consent_events','select') public_table`);
  if (acl.rows[0].anon || !acl.rows[0].auth || acl.rows[0].public_table) {
    throw new Error("Self-service consent ACL is not authenticated RPC-only");
  }
  await db.query("set role service_role");
  let appendOnly = false;
  try {
    await db.query(`update hr.overtime_worker_consent_events set action='revoked' where id=$1`, [eventId]);
  } catch { appendOnly = true; }
  await db.query("reset role");
  if (!appendOnly) throw new Error("Consent event history allowed an UPDATE");
  console.log("Self-service overtime consent contract passed: worker identity, immutable accept/revoke, annual usage, adjustment linkage, revocation gate, branch scope and ACL");
} finally {
  await db.close();
}
