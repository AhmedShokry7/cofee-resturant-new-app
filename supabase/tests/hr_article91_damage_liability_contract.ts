import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
try {
  await db.exec(`
    create role anon;
    create role authenticated;
    create schema hr;
    create schema identity;
    create table identity.staff_members(id uuid primary key);
    create table hr.employee_documents(
      id uuid primary key, staff_id uuid not null,
      document_key text not null, status text not null,
      title text not null, file_name text not null, uploaded_at timestamptz not null
    );
    insert into hr.employee_documents values (
      '30000000-0000-0000-0000-000000000001',
      '00000000-0000-0000-0000-000000000001',
      'damage_evidence','active','Incident evidence','incident.pdf',now()
    );
    create table hr.settings(cashier_deduction_allowed boolean);
    insert into hr.settings values(true);
    create table hr.cashier_discrepancies(
      id uuid primary key, branch_id uuid not null, status text not null,
      signed_variance numeric not null, amount numeric not null,
      attributed_staff_id uuid, created_at timestamptz not null default now(),
      review_note text not null default '', evidence text not null default ''
    );
    insert into identity.staff_members values
      ('00000000-0000-0000-0000-000000000001'),
      ('00000000-0000-0000-0000-000000000002');
    insert into hr.employee_documents values (
      '30000000-0000-0000-0000-000000000002',
      '00000000-0000-0000-0000-000000000002',
      'damage_evidence','active','Other employee evidence','other.pdf',now()
    );
    create function hr.require_permission(text) returns uuid
      language sql as $$ select '00000000-0000-0000-0000-000000000001'::uuid $$;
    create function hr.assert_staff_access(uuid) returns void
      language sql as $$ select null::void $$;
    create function identity.can_manage_branch(uuid) returns boolean
      language sql as $$ select true $$;
    create function public.admin_hr_review_discrepancy(
      uuid,text,text,text,uuid,numeric
    ) returns jsonb language plpgsql as $fn$
    declare
      v_d hr.cashier_discrepancies%rowtype;
      v_settings hr.settings%rowtype;
    begin
      select * into v_d from hr.cashier_discrepancies where id=$1;
      select * into v_settings from hr.settings;
      if $2 = 'deduct' then
        if not coalesce(v_settings.cashier_deduction_allowed, false) then
          raise exception 'cashier deductions are disabled in the HR settings'
            using errcode = '23514';
        end if;
      end if;
      return jsonb_build_object('id',$1,'status','deduction_approved');
    end;$fn$;
    insert into hr.cashier_discrepancies(id,branch_id,status,signed_variance,amount,attributed_staff_id)
    values
      ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','confirmed',-100,100,'00000000-0000-0000-0000-000000000001'),
      ('10000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000001','confirmed',100,100,'00000000-0000-0000-0000-000000000001'),
      ('10000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000001','confirmed',-50,50,'00000000-0000-0000-0000-000000000001');
  `);
  await db.exec(await Deno.readTextFile(new URL(
    "../migrations/20261231203000_hr_article91_damage_liability_evidence.sql",
    import.meta.url,
  )));

  const rpc = `public.admin_hr_review_discrepancy_article91(
    $1::uuid,'reviewed','camera 44; worker statement',25,
    '30000000-0000-0000-0000-000000000001',
    'worker_negligence',false,false,current_date)`;
  await db.query(`select ${rpc}`, [
    "10000000-0000-0000-0000-000000000002",
  ]).then(() => { throw Error("Positive variance must not be charged as a loss"); }).catch((error) => {
    if (!String(error).includes("positive cash variance")) throw error;
  });
  await db.query(`select ${rpc}`, [
    "10000000-0000-0000-0000-000000000001",
  ]);

  const result = await db.query<{ liability_basis: string; evidence: string; notified: Date | string; document_id: string }>(`
    select liability_basis, liability_evidence as evidence,
           liability_document_id as document_id,
           worker_notified_at as notified
      from hr.cashier_discrepancies
     where id='10000000-0000-0000-0000-000000000001'
  `);
  const row = result.rows[0];
  if (row.liability_basis !== "worker_negligence" ||
      row.evidence !== "camera 44; worker statement" ||
      row.document_id !== "30000000-0000-0000-0000-000000000001" || !row.notified) {
    throw Error(`Article 91 case metadata was not persisted: ${JSON.stringify(row)}`);
  }

  await db.query(`select public.admin_hr_damage_evidence_documents(
    '00000000-0000-0000-0000-000000000001')`).then((result) => {
    if (JSON.stringify(result.rows[0]).includes('Other employee evidence')) {
      throw Error("Damage evidence list leaked another employee's document");
    }
  });

  const rejectedCauseCases = [
    `public.admin_hr_review_discrepancy_article91(
      '10000000-0000-0000-0000-000000000003','reviewed','proof',10,
      '30000000-0000-0000-0000-000000000001',
      'worker_negligence',true,false,current_date)`,
    `public.admin_hr_review_discrepancy_article91(
      '10000000-0000-0000-0000-000000000003','reviewed','proof',10,
      '30000000-0000-0000-0000-000000000001',
      'worker_negligence',false,true,current_date)`,
    `public.admin_hr_review_discrepancy_article91(
      '10000000-0000-0000-0000-000000000003','reviewed','proof',10,
      '30000000-0000-0000-0000-000000000002',
      'worker_negligence',false,false,current_date)`,
    `public.admin_hr_review_discrepancy_article91(
      '10000000-0000-0000-0000-000000000003','reviewed','',10,
      '30000000-0000-0000-0000-000000000001',
      'worker_negligence',false,false,current_date)`,
  ];
  for (const call of rejectedCauseCases) {
    await db.query(`select ${call}`).then(() => {
      throw Error("An excluded or unsupported Article 91 case was accepted");
    }).catch((error) => {
      if (String(error).includes("An excluded")) throw error;
    });
  }

  await db.query(`select public.admin_hr_review_discrepancy(
    '10000000-0000-0000-0000-000000000003','deduct','reviewed',null,null,10)`)
    .then(() => { throw Error("The legacy RPC bypassed Article 91 evidence"); })
    .catch((error) => {
      if (String(error).includes("legacy RPC bypassed")) throw error;
      if (!String(error).includes("Article 91 liability evidence")) throw error;
    });
  const acl = await db.query<{ anon: boolean; authenticated: boolean }>(`
    select has_function_privilege('anon',
      'public.admin_hr_review_discrepancy_article91(uuid,text,text,numeric,uuid,text,boolean,boolean,date)','EXECUTE') as anon,
      has_function_privilege('authenticated',
      'public.admin_hr_review_discrepancy_article91(uuid,text,text,numeric,uuid,text,boolean,boolean,date)','EXECUTE') as authenticated
  `);
  if (acl.rows[0].anon || !acl.rows[0].authenticated) {
    throw Error(`Unexpected Article 91 RPC grants: ${JSON.stringify(acl.rows[0])}`);
  }
  console.log("Article 91 liability contract passed: positive variance, missing proof, third-party/force-majeure exclusions and direct-RPC bypass are denied");
} finally {
  await db.close();
}
