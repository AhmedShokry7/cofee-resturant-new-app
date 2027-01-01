import { PGlite } from "npm:@electric-sql/pglite@0.6.4";

const db = new PGlite();
try {
  await db.exec(`
    create role anon;
    create role authenticated;
    create role service_role;
    create schema extensions;
    create function extensions.gen_random_uuid() returns uuid
      language sql volatile as $$ select pg_catalog.gen_random_uuid() $$;
    create schema hr;
    create schema identity;
    create schema core;
    create table core.branches(id uuid primary key,name_ar text,name_en text);
    insert into core.branches values ('20000000-0000-0000-0000-000000000001','فرع','Branch');
    create table identity.staff_members(id uuid primary key);
    insert into identity.staff_members values
      ('00000000-0000-0000-0000-000000000001'),
      ('00000000-0000-0000-0000-000000000002');
    create table hr.settings(cashier_deduction_allowed boolean);
    insert into hr.settings values(true);
    create table hr.employee_documents(
      id uuid primary key, staff_id uuid not null,
      document_key text not null, status text not null,
      title text not null, file_name text not null, uploaded_at timestamptz not null
    );
    create table hr.cashier_discrepancies(
      id uuid primary key, branch_id uuid not null, status text not null,
      signed_variance numeric not null, amount numeric not null,
      attributed_staff_id uuid, created_at timestamptz not null default now(),
      review_note text not null default '', evidence text not null default ''
    );
    insert into hr.employee_documents values (
      '30000000-0000-0000-0000-000000000001',
      '00000000-0000-0000-0000-000000000001',
      'damage_evidence','active','Incident evidence','incident.pdf',now()
    );
    insert into hr.employee_documents values
      ('30000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000001',
       'labor_court_judgment','active','Court judgment','judgment.pdf',now()),
      ('30000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001',
       'deduction_refund_payment','active','Refund receipt','refund.pdf',now());
    create table hr.adjustments(
      id uuid primary key, staff_id uuid not null, kind text not null,
      amount numeric not null, effective_date date not null, reason text not null,
      status text not null, source_type text not null, source_id uuid,
      payroll_run_id uuid, review_note text not null default '',
      created_at timestamptz not null default now(),
      updated_at timestamptz not null default now()
    );
    create table hr.payroll_runs(id uuid primary key,status text not null);
    create table hr.payroll_line_items(
      id uuid primary key default gen_random_uuid(), payroll_run_id uuid not null,
      source_type text not null, source_id uuid, kind text not null,
      category text not null, amount numeric not null
    );
    insert into hr.adjustments(
      id,staff_id,kind,amount,effective_date,reason,status,source_type,
      source_id,payroll_run_id,created_at
    ) values
      ('40000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','deduction',100,current_date,'Cash discrepancy','approved','cashier_discrepancy','10000000-0000-0000-0000-000000000001',null,now()),
      ('40000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002','deduction',200,current_date,'Other worker','approved','cashier_discrepancy','10000000-0000-0000-0000-000000000002',null,now()),
      ('40000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001','deduction',50,current_date,'Second discrepancy','approved','cashier_discrepancy','10000000-0000-0000-0000-000000000003',null,now());
    insert into hr.cashier_discrepancies(id,branch_id,status,signed_variance,amount,attributed_staff_id)
    values
      ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','deduction_approved',-100,100,'00000000-0000-0000-0000-000000000001'),
      ('10000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000001','deduction_approved',-200,200,'00000000-0000-0000-0000-000000000002'),
      ('10000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000001','deduction_approved',-50,50,'00000000-0000-0000-0000-000000000001');
    create function hr.my_staff_id() returns uuid language sql stable
      as $$ select '00000000-0000-0000-0000-000000000001'::uuid $$;
    create function hr.require_permission(text) returns uuid language sql
      as $$ select '00000000-0000-0000-0000-000000000002'::uuid $$;
    create function hr.assert_staff_access(uuid) returns void language sql
      as $$ select null::void $$;
    create function hr.is_owner() returns boolean language sql as $$ select false $$;
    create function identity.can_manage_branch(uuid) returns boolean language sql
      as $$ select true $$;
    create function hr.can_access_staff(uuid) returns boolean language sql
      as $$ select true $$;
    create function identity.audit(text,text,uuid,jsonb,jsonb,uuid) returns void
      language sql as $$ select null::void $$;
    create function public.admin_hr_review_discrepancy(uuid,text,text,text,uuid,numeric)
      returns jsonb language plpgsql as $fn$
    declare v_d hr.cashier_discrepancies%rowtype; v_settings hr.settings%rowtype;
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
    create function public.admin_hr_generate_payroll(integer,integer,text)
      returns jsonb language plpgsql as $fn$
    declare v_adj record; v_total numeric := 0;
    begin
      for v_adj in select * from hr.adjustments loop
        if v_adj.kind = 'deduction' then
          v_total := v_total + v_adj.amount;
        end if;
      end loop;
      return jsonb_build_object('deductions',v_total);
    end;$fn$;
    create function public.admin_hr_preview_payroll(integer,integer)
      returns jsonb language plpgsql as $fn$
    declare v_adj_row record; v_lines jsonb := '[]'::jsonb;
    begin
      for v_adj_row in select * from hr.adjustments loop
        if v_adj_row.kind = 'deduction' then
          v_lines := v_lines || jsonb_build_object('state','included','amount',v_adj_row.amount);
        end if;
      end loop;
      return v_lines;
    end;$fn$;
    create function public.admin_hr_adjustments(text,uuid,text,integer)
      returns jsonb language plpgsql as $fn$
    begin
      return (select jsonb_build_object('review_note', a.review_note, 'id', a.id)
        from hr.adjustments a order by a.id limit 1);
    end;$fn$;
    create function public.admin_hr_approve_payroll(uuid,text) returns jsonb
      language plpgsql as $fn$
      declare v_run hr.payroll_runs%rowtype;
      begin
        select * into v_run from hr.payroll_runs where id = $1;
        update hr.payroll_runs set status = 'approved' where id = $1;
        return '{}'::jsonb;
      end;$fn$;
    create function public.admin_hr_pay_payroll(uuid,text) returns jsonb
      language plpgsql as $fn$
      declare v_run hr.payroll_runs%rowtype;
      begin
        select * into v_run from hr.payroll_runs where id = $1;
        update hr.payroll_runs set status = 'paid' where id = $1;
        return '{}'::jsonb;
      end;$fn$;
  `);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231203000_hr_article91_damage_liability_evidence.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(`update hr.cashier_discrepancies
    set worker_notified_at=current_date
    where id in ('10000000-0000-0000-0000-000000000001',
                 '10000000-0000-0000-0000-000000000003')`);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231204000_hr_worker_damage_appeals.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231205000_hr_article91_court_refunds.sql",
        import.meta.url,
      ),
    ),
  );
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261231210100_hr_article91_worker_notice_acknowledgement.sql",
        import.meta.url,
      ),
    ),
  );

  const ownCases = await db.query<{ value: unknown }>(
    "select public.hr_my_damage_deductions() as value",
  );
  const cases = JSON.stringify(ownCases.rows[0].value);
  if (
    !cases.includes("40000000-0000-0000-0000-000000000001") ||
    cases.includes("40000000-0000-0000-0000-000000000002")
  ) {
    throw Error(`Employee deduction list did not remain self-scoped: ${cases}`);
  }
  if (!cases.includes('"source_id":"10000000-0000-0000-0000-000000000001"')) {
    throw Error(
      `Employee deduction list omitted its linked notice ID: ${cases}`,
    );
  }

  await db.query(
    "select public.hr_appeal_my_damage_deduction($1,$2)",
    ["40000000-0000-0000-0000-000000000002", "wrong employee"],
  ).then(() => {
    throw Error("Employee appealed another worker's deduction");
  })
    .catch((error) => {
      if (String(error).includes("Employee appealed")) throw error;
      if (!String(error).includes("current employee")) throw error;
    });
  await db.query(
    "select public.hr_appeal_my_damage_deduction($1,$2)",
    [
      "40000000-0000-0000-0000-000000000001",
      "I dispute the amount and attribution",
    ],
  );
  const adminList = await db.query<{ value: unknown }>(
    "select public.admin_hr_adjustments(null,null,null,100) as value",
  );
  const adminJson = JSON.stringify(adminList.rows[0].value);
  if (
    !adminJson.includes('"appeal_status"') ||
    !adminJson.includes('"pending_review"')
  ) {
    throw Error(
      "Finance adjustment list did not expose the pending worker appeal",
    );
  }
  await db.query(
    "select public.hr_appeal_my_damage_deduction($1,$2)",
    ["40000000-0000-0000-0000-000000000001", "duplicate appeal"],
  ).then(() => {
    throw Error("Two active appeals were accepted for one deduction");
  })
    .catch((error) => {
      if (String(error).includes("Two active")) throw error;
      if (!String(error).includes("already under review")) throw error;
    });
  await db.query(
    "select public.hr_appeal_my_damage_deduction($1,$2)",
    ["40000000-0000-0000-0000-000000000003", "I dispute the cash count"],
  );
  const held = await db.query<{ deductions: string }>(
    "select (public.admin_hr_generate_payroll(2026,12,null)->>'deductions')::numeric as deductions",
  );
  if (Number(held.rows[0].deductions) !== 200) {
    throw Error(
      `Pending appealed deduction was not suspended: ${
        JSON.stringify(held.rows[0])
      }`,
    );
  }
  const preview = await db.query<{ value: unknown }>(
    "select public.admin_hr_preview_payroll(2026,12) as value",
  );
  if (!JSON.stringify(preview.rows[0].value).includes("worker_appeal_review")) {
    throw Error("Payroll preview did not expose the appealed deduction hold");
  }
  const pendingAppeal = await db.query<{ id: string }>(
    "select id from hr.deduction_appeals where adjustment_id='40000000-0000-0000-0000-000000000003'",
  );
  await db.query(
    "select public.admin_hr_review_damage_deduction_appeal($1,'Independent review upheld the charge')",
    [pendingAppeal.rows[0].id],
  );
  const upheld = await db.query<{ status: string }>(
    "select status from hr.deduction_appeals where id=$1",
    [pendingAppeal.rows[0].id],
  );
  if (upheld.rows[0].status !== "employer_upheld") {
    throw Error("Authorized reviewer did not close the internal appeal");
  }
  await db.query(
    "select public.hr_withdraw_my_damage_appeal(id,'worker withdrew') from hr.deduction_appeals where adjustment_id='40000000-0000-0000-0000-000000000001'",
  );
  const resumed = await db.query<{ deductions: string }>(
    "select (public.admin_hr_generate_payroll(2026,12,null)->>'deductions')::numeric as deductions",
  );
  if (Number(resumed.rows[0].deductions) !== 350) {
    throw Error(
      `Withdrawn appeal did not return to payroll review: ${
        JSON.stringify(resumed.rows[0])
      }`,
    );
  }
  await db.query(
    "select public.hr_appeal_my_damage_deduction($1,$2)",
    ["40000000-0000-0000-0000-000000000001", "I still dispute the attribution"],
  );
  const resubmitted = await db.query<{ deductions: string }>(
    "select (public.admin_hr_generate_payroll(2026,12,null)->>'deductions')::numeric as deductions",
  );
  if (Number(resubmitted.rows[0].deductions) !== 250) {
    throw Error(
      `Resubmitted appeal did not suspend future collection: ${
        JSON.stringify(resubmitted.rows[0])
      }`,
    );
  }
  const acl = await db.query<{ anon: boolean; authenticated: boolean }>(`
    select has_function_privilege('anon','public.hr_appeal_my_damage_deduction(uuid,text)','EXECUTE') as anon,
           has_function_privilege('authenticated','public.hr_appeal_my_damage_deduction(uuid,text)','EXECUTE') as authenticated
  `);
  if (acl.rows[0].anon || !acl.rows[0].authenticated) {
    throw Error(
      `Unexpected worker appeal grants: ${JSON.stringify(acl.rows[0])}`,
    );
  }

  await db.exec(`
    insert into hr.payroll_runs values
      ('50000000-0000-0000-0000-000000000001','paid'),
      ('50000000-0000-0000-0000-000000000002','calculated');
    insert into hr.payroll_line_items(payroll_run_id,source_type,source_id,kind,category,amount)
    values
      ('50000000-0000-0000-0000-000000000001','adjustment','40000000-0000-0000-0000-000000000001','deduction','cashier_shortage',75),
      ('50000000-0000-0000-0000-000000000002','adjustment','40000000-0000-0000-0000-000000000003','deduction','cashier_shortage',25);
  `);
  const judgment = await db.query<{ value: unknown }>(
    `select public.admin_hr_record_damage_court_judgment(
       '40000000-0000-0000-0000-000000000001',current_date - 2,50,
       '30000000-0000-0000-0000-000000000002','Court awarded SAR 50') as value`,
  );
  const judgmentJson = judgment.rows[0].value as Record<string, unknown>;
  if (
    Number(judgmentJson.refund_due_amount) !== 25 ||
    String(judgmentJson.refund_deadline) !==
      String(
        await db.query<{ due: string }>(
          "select (current_date + 5)::text as due",
        ).then((result) => result.rows[0].due),
      )
  ) {
    throw Error(
      `Court refund amount or seven-day deadline was wrong: ${
        JSON.stringify(judgmentJson)
      }`,
    );
  }
  const reversed = await db.query<{ status: string }>(
    "select status from hr.adjustments where id='40000000-0000-0000-0000-000000000001'",
  );
  if (reversed.rows[0].status !== "reversed") {
    throw Error(
      "Court award did not prevent further deduction after the paid amount exceeded the award",
    );
  }
  await db.query(
    `select public.admin_hr_record_damage_refund_payment(
       (select id from hr.deduction_court_judgments where adjustment_id='40000000-0000-0000-0000-000000000001'),
       10,current_date,'30000000-0000-0000-0000-000000000003','First refund transfer')`,
  );
  const refund = await db.query<{ outstanding: number }>(`
    select refund_due_amount - (select coalesce(sum(amount),0)
      from hr.deduction_refund_payments p where p.judgment_id=j.id) as outstanding
      from hr.deduction_court_judgments j
     where j.adjustment_id='40000000-0000-0000-0000-000000000001'
  `);
  if (Number(refund.rows[0].outstanding) !== 15) {
    throw Error(
      "Partial refund payment did not keep the correct outstanding balance",
    );
  }
  await db.query(
    `select public.admin_hr_record_damage_refund_payment(
       (select id from hr.deduction_court_judgments where adjustment_id='40000000-0000-0000-0000-000000000001'),
       16,current_date,'30000000-0000-0000-0000-000000000003','Overpayment')`,
  ).then(() => {
    throw Error("Refund payment exceeded the court-ordered amount");
  })
    .catch((error) => {
      if (String(error).includes("Refund payment exceeded")) throw error;
      if (!String(error).includes("exceeds the court-ordered amount")) {
        throw error;
      }
    });

  const courtRows = await db.query<{ value: unknown }>(
    "select public.admin_hr_adjustments(null,null,null,100) as value",
  );
  const courtJson = JSON.stringify(courtRows.rows[0].value);
  if (
    !courtJson.includes('"court_refund_due":25') ||
    !courtJson.includes('"court_refund_paid":10')
  ) {
    throw Error(
      `Finance adjustment output omitted court refund state: ${courtJson}`,
    );
  }
  const employeeRefunds = await db.query<{ value: unknown }>(
    "select public.hr_my_damage_court_refunds() as value",
  );
  const employeeJson = JSON.stringify(employeeRefunds.rows[0].value);
  if (
    !employeeJson.includes("40000000-0000-0000-0000-000000000001") ||
    employeeJson.includes("40000000-0000-0000-0000-000000000002")
  ) {
    throw Error(`Court refund view was not self-scoped: ${employeeJson}`);
  }

  await db.query(
    `select public.admin_hr_record_damage_court_judgment(
       '40000000-0000-0000-0000-000000000003',current_date,20,
       '30000000-0000-0000-0000-000000000002','Court awarded SAR 20')`,
  );
  const cappedAdjustment = await db.query<{ amount: number }>(
    "select amount from hr.adjustments where id='40000000-0000-0000-0000-000000000003'",
  );
  if (Number(cappedAdjustment.rows[0].amount) !== 20) {
    throw Error("Court award did not cap the future damage deduction amount");
  }
  await db.query(
    "select public.admin_hr_approve_payroll('50000000-0000-0000-0000-000000000002','test')",
  )
    .then(() => {
      throw Error(
        "Payroll approval allowed a cashier deduction over its court award",
      );
    })
    .catch((error) => {
      if (String(error).includes("Payroll approval allowed")) throw error;
      if (!String(error).includes("exceeds the Labor Court award")) throw error;
    });
  await db.exec(`update hr.payroll_line_items set amount=20
    where payroll_run_id='50000000-0000-0000-0000-000000000002'`);
  await db.query(
    "select public.admin_hr_approve_payroll('50000000-0000-0000-0000-000000000002','test')",
  );
  await db.query(
    "select public.admin_hr_pay_payroll('50000000-0000-0000-0000-000000000002','test')",
  );
  const noticeList = await db.query<{ value: unknown }>(
    "select public.hr_my_article91_notices() as value",
  );
  const noticeJson = JSON.stringify(noticeList.rows[0].value);
  if (
    !noticeJson.includes("10000000-0000-0000-0000-000000000001") ||
    noticeJson.includes("10000000-0000-0000-0000-000000000002")
  ) {
    throw Error(`Article 91 notice list was not self-scoped: ${noticeJson}`);
  }
  const acknowledged = await db.query<{ value: unknown }>(
    `select public.hr_acknowledge_my_article91_notice(
      '10000000-0000-0000-0000-000000000001') as value`,
  );
  const acknowledgement = acknowledged.rows[0].value as Record<string, unknown>;
  if (
    !acknowledgement.acknowledged_at ||
    acknowledgement.acknowledgement_is_receipt_only !== true
  ) {
    throw Error(
      `Worker notice receipt was not recorded correctly: ${
        JSON.stringify(acknowledgement)
      }`,
    );
  }
  const firstAck = await db.query<{ acknowledged_at: string }>(`
    select worker_notice_acknowledged_at::text as acknowledged_at
      from hr.cashier_discrepancies
     where id='10000000-0000-0000-0000-000000000001'
  `);
  await db.query(
    `select public.hr_acknowledge_my_article91_notice(
      '10000000-0000-0000-0000-000000000001')`,
  );
  const repeatedAck = await db.query<{ acknowledged_at: string }>(`
    select worker_notice_acknowledged_at::text as acknowledged_at
      from hr.cashier_discrepancies
     where id='10000000-0000-0000-0000-000000000001'
  `);
  if (
    firstAck.rows[0].acknowledged_at !== repeatedAck.rows[0].acknowledged_at
  ) {
    throw Error("Repeated acknowledgement changed the first receipt time");
  }
  await db.query(
    `select public.hr_acknowledge_my_article91_notice(
      '10000000-0000-0000-0000-000000000002')`,
  ).then(() => {
    throw Error("Worker acknowledged another employee's notice");
  }).catch((error) => {
    if (String(error).includes("Worker acknowledged")) throw error;
    if (!String(error).includes("not found for the current employee")) {
      throw error;
    }
  });
  const noticeAcl = await db.query<{ anon: boolean; authenticated: boolean }>(`
    select has_function_privilege('anon','public.hr_acknowledge_my_article91_notice(uuid)','EXECUTE') as anon,
           has_function_privilege('authenticated','public.hr_acknowledge_my_article91_notice(uuid)','EXECUTE') as authenticated
  `);
  if (noticeAcl.rows[0].anon || !noticeAcl.rows[0].authenticated) {
    throw Error(
      `Unexpected worker notice grants: ${JSON.stringify(noticeAcl.rows[0])}`,
    );
  }
  console.log(
    "Worker Article 91 contract passed: court award/refund, self-scoped notice receipt, immutable acknowledgement, payroll ceiling and ACL checks",
  );
} finally {
  await db.close();
}
