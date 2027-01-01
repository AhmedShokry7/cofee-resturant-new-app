import { PGlite } from "@electric-sql/pglite";
import { pgcrypto } from "@electric-sql/pglite/contrib/pgcrypto";
import { readFile } from "node:fs/promises";
import { randomUUID } from "node:crypto";
import assert from "node:assert/strict";
import test from "node:test";
import { FIRST_PREVIOUS_HASH, buildUbl } from "@rawasi/zatca";
import { documentFor } from "./document.mjs";

const read = (path) => readFile(new URL(path, import.meta.url), "utf8");

async function setup() {
  const db = new PGlite({ extensions: { pgcrypto } });
  await db.exec(await read("./fixture.sql"));
  await db.exec("create table auth.users(id uuid primary key)");
  await db.exec(`create or replace function auth.role() returns text language sql as $$
    select coalesce(nullif(current_setting('test.role',true),''),'authenticated')
  $$`);
  await db.exec(await read("../../supabase/migrations/20261231010000_zatca_management_workspace.sql"));
  await db.exec(await read("../../supabase/migrations/20261231210000_product_tax_engine.sql"));
  await db.exec(await read("../../supabase/migrations/20261231220000_zatca_pdfa_xml_delivery.sql"));
  await db.exec(await read("../../supabase/migrations/20261231230000_zatca_versioned_wrapping_keys.sql"));
  await db.exec(await read("../../supabase/migrations/20261231240000_zatca_mixed_credit_note_tax.sql"));
  await db.exec(`
    create schema subscriptions;
    create table identity.profiles(id uuid primary key,full_name text,email text,phone text);
    create table subscriptions.plans(
      id uuid primary key,code text unique,name_ar text not null,name_en text not null,
      price numeric(12,2) not null,currency_code text not null default 'SAR',
      duration_days integer not null default 30,cups_per_cycle integer not null default 0,
      bonus_type text not null default 'none',bonus_value numeric not null default 0,
      bonus_expires_with_cycle boolean not null default true,rollover_cap_cups integer not null default 0,
      renewal_policy text not null default 'manual',auto_renew_supported boolean not null default false,
      is_active boolean not null default true,is_for_sale boolean not null default true);
    create table subscriptions.subscriptions(
      id uuid primary key,user_id uuid not null,plan_id uuid not null references subscriptions.plans(id),
      status text not null,starts_at timestamptz,ends_at timestamptz,cups_entitled integer not null default 0,
      cups_used integer not null default 0,cups_carried_over integer not null default 0,
      cups_reserved integer not null default 0,bonus_balance numeric not null default 0,bonus_expires_at timestamptz,
      auto_renew boolean not null default false,payment_reference text,idempotency_key text unique,
      rollover_applied boolean not null default false,created_at timestamptz not null default now());
    create table subscriptions.subscription_events(
      id bigserial primary key,subscription_id uuid,user_id uuid,event_type text,payload jsonb default '{}'::jsonb);
    create table payments.payment_transactions(
      id uuid primary key,order_id uuid,subscription_id uuid,provider text,provider_reference text,
      amount numeric not null,currency_code text not null,status text not null,
      verified_by_server boolean not null default false,paid_at timestamptz,
      refund_status text not null default 'none',refunded_at timestamptz,
      created_at timestamptz not null default now());
    create sequence orders.invoice_number_seq;
    create or replace function subscriptions.create_pending_subscription(p_plan_id uuid,p_key text)
      returns uuid language plpgsql security definer set search_path='' as $$
      declare result uuid; uid uuid:=auth.uid();
      begin
        select id into result from subscriptions.subscriptions where idempotency_key=p_key;
        if result is not null then return result; end if;
        insert into subscriptions.subscriptions(id,user_id,plan_id,status,idempotency_key)
          values(extensions.gen_random_uuid(),uid,p_plan_id,'pending_payment',p_key) returning id into result;
        return result;
      end $$;
    create or replace function public.complete_payment_refund(
      p_refund_id uuid,p_status text,p_confirmed_amount numeric,p_provider_refund_id text,p_provider_metadata jsonb)
      returns jsonb language plpgsql security definer set search_path='' as $$
      declare r payments.payment_refunds%rowtype; t payments.payment_transactions%rowtype; total numeric;
      begin
        select * into r from payments.payment_refunds where id=p_refund_id for update;
        update payments.payment_refunds set status=p_status,confirmed_amount=p_confirmed_amount,
          provider_refund_id=p_provider_refund_id,provider_metadata=p_provider_metadata where id=p_refund_id;
        select * into t from payments.payment_transactions where id=r.payment_transaction_id for update;
        select coalesce(sum(confirmed_amount),0) into total from payments.payment_refunds
          where payment_transaction_id=t.id and status='succeeded';
        update payments.payment_transactions set refund_status=case when total=t.amount then 'refunded'
          else 'partially_refunded' end,status=case when total=t.amount then 'refunded' else 'captured' end
          where id=t.id;
        return jsonb_build_object('fully_refunded',total=t.amount);
      end $$;
  `);
  await db.exec(await read("../../supabase/migrations/20261231250000_zatca_subscription_fiscal_events.sql"));
  const branch = randomUUID();
  const ownerRole = randomUUID();
  const owner = branch;
  const customer = randomUUID();
  await db.query(
    `insert into core.branches(id,code,name_ar,name_en,is_active,legal_name,vat_number,address,
       address_ar,address_en) values($1,'SUBT','اختبار','Synthetic Coffee',true,
       'Synthetic Seller','310122393500003','Riyadh','الرياض','Riyadh')`,
    [branch],
  );
  await db.query("insert into core.brands(id,tax_registration_status,tax_rate,tax_included) values($1,'registered',15,true)", [randomUUID()]);
  await db.query("insert into identity.roles(id,code) values($1,'owner')", [ownerRole]);
  const staff = randomUUID();
  await db.query("insert into auth.users(id) values($1)", [owner]);
  await db.query("insert into identity.staff_members(id,user_id,status) values($1,$2,'active')", [staff, owner]);
  await db.query("insert into identity.staff_roles(staff_id,role_id) values($1,$2)", [staff, ownerRole]);
  await db.query("insert into identity.profiles(id,full_name,email,phone) values($1,'Synthetic customer','buyer@example.invalid','+966500000000')", [customer]);
  await db.query("select set_config('test.uid',$1,false)", [owner]);
  const unit = randomUUID();
  await db.query(
    `insert into einvoice.units(id,branch_id,environment,common_name,serial_number,organization_unit,
      invoice_type,business_activity,is_active,is_default,onboarding_status,compliance_status,certificate_expires_at)
     values($1,$2,'sandbox','Synthetic sandbox EGS','1-coffee|2-test|3-synthetic','Riyadh',
      '1100','Coffee',true,true,'onboarded','passed',now()+interval '90 days')`,
    [unit, branch],
  );
  return { db, branch, owner, customer, unit };
}

async function plan(db, price = 115, code = `PLAN-${randomUUID().slice(0, 8)}`) {
  const id = randomUUID();
  await db.query(
    "insert into subscriptions.plans(id,code,name_ar,name_en,price,currency_code) values($1,$2,'اشتراك اختبار','Synthetic membership',$3,'SAR')",
    [id, code, price],
  );
  return id;
}

async function policy(db, branch, planId, eventKind = "initial_purchase", taxIncluded = true, environment = "sandbox") {
  let saved;
  try {
    saved = (await db.query(
      `select public.admin_save_subscription_tax_policy($1::uuid,$2::uuid,$3::text,$4::text,'S',15,null,null,$5::boolean,now()) result`,
      [planId, branch, environment, eventKind, taxIncluded],
    )).rows[0].result;
  } catch (error) {
    throw new Error(JSON.stringify({message:error.message,where:error.where,internalQuery:error.internalQuery,position:error.position}));
  }
  try {
    await db.query("select public.admin_approve_subscription_tax_policy($1,'Synthetic tax-adviser review 2026-12')", [saved.id]);
  } catch (error) {
    throw new Error(JSON.stringify({message:error.message,where:error.where,internalQuery:error.internalQuery,position:error.position}));
  }
  return saved.id;
}

async function subscription(db, customer, planId, values = {}, branchId = null) {
  const id = randomUUID();
  await db.query(
    `insert into subscriptions.subscriptions(id,user_id,plan_id,status,idempotency_key,
      fiscal_branch_id,fiscal_event_kind,fiscal_source_subscription_id,fiscal_base_amount,fiscal_discount_amount,invoice_buyer_snapshot)
     values($1,$2,$3,'pending_payment',$4,$5,$6,$7,$8,$9,$10::jsonb)`,
    [id, customer, planId, randomUUID(), branchId, values.kind ?? "initial_purchase", values.source ?? null,
      values.base ?? null, values.discount ?? 0, values.buyer ? JSON.stringify(values.buyer) : null],
  );
  return id;
}

async function capture(db, subscriptionId, amount, status = "captured", verified = true) {
  const id = randomUUID();
  await db.query(
    `insert into payments.payment_transactions(id,subscription_id,provider,provider_reference,amount,currency_code,status,verified_by_server,paid_at)
     values($1,$2,'synthetic',$4,$3,'SAR','pending',false,now())`,
    [id, subscriptionId, amount, `synthetic-${id}`],
  );
  try {
    await db.query("update payments.payment_transactions set status=$2,verified_by_server=$3,paid_at=now(),zatca_environment='sandbox' where id=$1", [id, status, verified]);
  } catch (error) {
    throw new Error(JSON.stringify({message:error.message,where:error.where,internalQuery:error.internalQuery,position:error.position}));
  }
  return id;
}

test("subscription lifecycle waits for approved policy, then issues one routed invoice", async () => {
  const { db, branch, customer, unit } = await setup();
  try {
    const planId = await plan(db, 115);
    const subId = await subscription(db, customer, planId, {}, branch);
    const txId = await capture(db, subId, 115);
    let event = (await db.query("select * from einvoice.subscription_fiscal_events where payment_transaction_id=$1", [txId])).rows[0];
    assert.equal(event.status, "policy_pending");
    assert.equal((await db.query("select count(*) from orders.invoices where subscription_id=$1", [subId])).rows[0].count, 0);

    await policy(db, branch, planId);
    await policy(db, branch, planId, "initial_purchase", true, "production");
    await db.query("update payments.payment_transactions set paid_at=now()+interval '1 minute' where id=$1", [txId]);
    await db.query("select set_config('test.uid',$1,false)", [customer]);
    const liveQuote = (await db.query(
      "select public.subscription_payment_quote($1) result", [subId],
    )).rows[0].result;
    assert.equal(liveQuote.ready, false);
    assert.equal(liveQuote.reason, "active_egs_unit_unavailable");
    const quote = (await db.query("select einvoice.subscription_payment_quote($1,'sandbox') result", [subId])).rows[0].result;
    assert.equal(quote.ready, true);
    assert.equal(Number(quote.amount), 115);
    const invoiceId = (await db.query("select einvoice.process_subscription_payment_event($1) result", [txId])).rows[0].result;
    assert.ok(invoiceId);
    assert.equal((await db.query("select id from einvoice.jobs where id=$1 and unit_id=$2", [invoiceId, unit])).rows.length, 1);
    const invoice = (await db.query("select * from orders.invoices where id=$1", [invoiceId])).rows[0];
    assert.equal(invoice.order_id, null);
    assert.equal(invoice.subscription_id, subId);
    assert.equal(invoice.zatca_environment, "sandbox");
    assert.equal(invoice.snapshot.invoice_type, "simplified");
    assert.equal(invoice.snapshot.taxable_base, 100);
    assert.equal(invoice.snapshot.vat_amount, 15);
    assert.equal(invoice.snapshot.grand_total, 115);
    const seller = {
      name: "Synthetic Seller",
      vatNumber: "310122393500003",
      crNumber: "1010010000",
      address: {
        country: "SA", street: "Test Street", district: "Test District",
        city: "Riyadh", postalCode: "12345", buildingNumber: "1234",
        additionalNumber: "5678",
      },
    };
    const fiscalDocument = documentFor(invoice, seller, 1, FIRST_PREVIOUS_HASH);
    const ubl = buildUbl(fiscalDocument);
    assert.equal(fiscalDocument.type, "SIMPLIFIED");
    assert.match(ubl, new RegExp(invoice.invoice_number));
    assert.match(ubl, /اشتراك اختبار/);
    assert.match(ubl, /<cbc:PayableAmount currencyID="SAR">115\.00<\/cbc:PayableAmount>/);
    assert.equal((await db.query("select einvoice.process_subscription_payment_event($1) result", [txId])).rows[0].result, invoiceId);
    event = (await db.query("select * from einvoice.subscription_fiscal_events where payment_transaction_id=$1", [txId])).rows[0];
    assert.equal(event.status, "issued");
    assert.equal(event.invoice_id, invoiceId);
  } finally {
    await db.close();
  }
});

test("subscription payment reservation pins production and idempotently reuses only its route", async () => {
  const { db, customer } = await setup();
  try {
    const planId = await plan(db, 115);
    const subId = await subscription(db, customer, planId);
    await db.query("select set_config('test.uid',$1,false)", [customer]);
    await db.query("select set_config('test.role','service_role',false)");
    const paymentId = randomUUID();
    const first = (await db.query(
      "select public.reserve_moyasar_subscription_attempt($1,$2,$3,115,'SAR','production') result",
      [customer, paymentId, subId],
    )).rows[0].result;
    assert.equal(first.reused, false);
    assert.equal(first.same_price, true);
    const repeated = (await db.query(
      "select public.reserve_moyasar_subscription_attempt($1,$2,$3,115,'SAR','production') result",
      [customer, randomUUID(), subId],
    )).rows[0].result;
    assert.equal(repeated.reused, true);
    assert.equal(repeated.payment_id, paymentId);
    assert.equal(repeated.same_price, true);
    assert.equal((await db.query(
      "select zatca_environment from payments.payment_transactions where subscription_id=$1", [subId],
    )).rows[0].zatca_environment, "production");
    await assert.rejects(() => db.query(
      "select public.reserve_moyasar_subscription_attempt($1,$2,$3,115,'SAR','sandbox')",
      [customer, randomUUID(), subId],
    ), /invalid production subscription payment reservation/);
  } finally {
    await db.close();
  }
});

test("initial, renewal, upgrade, and downgrade cycles keep branch and source identity idempotent", async () => {
  const { db, branch, customer } = await setup();
  try {
    await db.query("insert into auth.users(id) values($1)", [customer]);
    await db.query("select set_config('test.uid',$1,false)", [customer]);
    const basePlan = await plan(db, 100, 'CYCLE-BASE');
    const upgradePlan = await plan(db, 150, 'CYCLE-UP');
    const downgradePlan = await plan(db, 75, 'CYCLE-DOWN');
    const initialKey = randomUUID();
    const initialId = (await db.query(
      "select public.begin_subscription_fiscal_cycle($1,$2,'initial_purchase',null,$3,false) id",
      [basePlan, branch, initialKey],
    )).rows[0].id;
    const repeated = (await db.query(
      "select public.begin_subscription_fiscal_cycle($1,$2,'initial_purchase',null,$3,false) id",
      [basePlan, branch, initialKey],
    )).rows[0].id;
    assert.equal(repeated, initialId);
    await assert.rejects(() => db.query(
      "select public.begin_subscription_fiscal_cycle($1,$2,'initial_purchase',null,$3,false)",
      [upgradePlan, branch, initialKey],
    ), /subscription_cycle_idempotency_conflict/);

    for (const [sourceId, sourcePlan] of [[initialId, basePlan]]) {
      await db.query("update subscriptions.subscriptions set status='active' where id=$1", [sourceId]);
      const renewedId = (await db.query(
        "select public.begin_subscription_fiscal_cycle($1,$2,'renewal',$3,$4,false) id",
        [sourcePlan, branch, sourceId, randomUUID()],
      )).rows[0].id;
      const renewed = (await db.query(
        "select fiscal_event_kind,fiscal_source_subscription_id,fiscal_branch_id from subscriptions.subscriptions where id=$1",
        [renewedId],
      )).rows[0];
      assert.equal(renewed.fiscal_event_kind, 'renewal');
      assert.equal(renewed.fiscal_source_subscription_id, sourceId);
      assert.equal(renewed.fiscal_branch_id, branch);

      const upgradedId = (await db.query(
        "select public.begin_subscription_fiscal_cycle($1,$2,'upgrade',$3,$4,false) id",
        [upgradePlan, branch, sourceId, randomUUID()],
      )).rows[0].id;
      assert.equal((await db.query("select fiscal_event_kind from subscriptions.subscriptions where id=$1", [upgradedId])).rows[0].fiscal_event_kind, 'upgrade');
      const downgradedId = (await db.query(
        "select public.begin_subscription_fiscal_cycle($1,$2,'downgrade',$3,$4,false) id",
        [downgradePlan, branch, sourceId, randomUUID()],
      )).rows[0].id;
      assert.equal((await db.query("select fiscal_event_kind from subscriptions.subscriptions where id=$1", [downgradedId])).rows[0].fiscal_event_kind, 'downgrade');
    }
  } finally {
    await db.close();
  }
});

test("subscription quote handles exclusive prices, discounts, failed and mismatched captures", async () => {
  const { db, branch, customer } = await setup();
  try {
    const exclusivePlan = await plan(db, 100);
    await policy(db, branch, exclusivePlan, "initial_purchase", false);
    const subId = await subscription(db, customer, exclusivePlan, { base: 100, discount: 10 }, branch);
    await db.query("select set_config('test.uid',$1,false)", [customer]);
    const quote = (await db.query("select einvoice.subscription_payment_quote($1,'sandbox') result", [subId])).rows[0].result;
    assert.equal(Number(quote.amount), 103.5);
    const failedTx = await capture(db, subId, 103.5, "failed", false);
    assert.equal((await db.query("select status from einvoice.subscription_fiscal_events where payment_transaction_id=$1", [failedTx])).rows[0].status, "payment_failed");
    const mismatchSub = await subscription(db, customer, exclusivePlan, { base: 100 }, branch);
    const mismatchTx = await capture(db, mismatchSub, 100);
    assert.equal((await db.query("select status,error_code from einvoice.subscription_fiscal_events where payment_transaction_id=$1", [mismatchTx])).rows[0].status, "payment_mismatch");
    const paidSub = await subscription(db, customer, exclusivePlan, { base: 100, discount: 10 }, branch);
    const paidTx = await capture(db, paidSub, 103.5);
    const invoice = (await db.query("select snapshot from orders.invoices where subscription_payment_transaction_id=$1", [paidTx])).rows[0].snapshot;
    assert.equal(invoice.discount_total, 10);
    assert.equal(invoice.taxable_base, 90);
    assert.equal(invoice.vat_amount, 13.5);
    assert.equal(invoice.grand_total, 103.5);
  } finally {
    await db.close();
  }
});

test("company subscription buyer is immutable after payment reservation and yields standard invoice", async () => {
  const { db, branch, customer } = await setup();
  try {
    const planId = await plan(db, 115);
    await policy(db, branch, planId);
    const subId = await subscription(db, customer, planId, {}, branch);
    await db.query("select set_config('test.uid',$1,false)", [customer]);
    const buyer = { name: "Synthetic Company", vatNumber: "310122393500013", address: {
      street: "Test Street", district: "Test District", city: "Riyadh", buildingNumber: "1234",
      additionalNumber: "5678", postalCode: "12345", country: "SA",
    } };
    await db.query("select public.set_subscription_invoice_buyer($1,$2::jsonb)", [subId, JSON.stringify(buyer)]);
    const txId = await capture(db, subId, 115);
    await assert.rejects(() => db.query("select public.set_subscription_invoice_buyer($1,null)", [subId]), /subscription_buyer_is_already_locked/);
    const invoice = (await db.query("select id,invoice_number,invoice_type,snapshot from orders.invoices where subscription_payment_transaction_id=$1", [txId])).rows[0];
    assert.equal(invoice.invoice_type, "standard");
    assert.deepEqual(invoice.snapshot.buyer, buyer);
    const seller = {
      name: "Synthetic Seller", vatNumber: "310122393500003", crNumber: "1010010000",
      address: { country: "SA", street: "Test Street", district: "Test District",
        city: "Riyadh", postalCode: "12345", buildingNumber: "1234", additionalNumber: "5678" },
    };
    const document = documentFor(invoice, seller, 1, FIRST_PREVIOUS_HASH);
    const ubl = buildUbl(document);
    assert.equal(document.type, "STANDARD");
    assert.match(ubl, /Synthetic Company/);
    assert.match(ubl, /310122393500013/);
  } finally {
    await db.close();
  }
});

test("mixed-category debit note checks VAT, idempotency, and original-document limits", async () => {
  const { db, branch, unit } = await setup();
  try {
    const id = randomUUID();
    const snapshot = {
      invoice_type: "simplified", tax_registration_status: "registered", tax_treatment: "standard",
      currency_code: "SAR", tax_rate: 15, tax_included: true, taxable_base: 100, vat_amount: 15,
      grand_total: 215, tax_breakdown: { breakdown: [
        { category_code: "S", rate: 15, reason_code: null, reason_text: null, taxable_base: 100, vat_amount: 15, gross_total: 115 },
        { category_code: "Z", rate: 0, reason_code: "VATEX-SA-32", reason_text: "Synthetic reason", taxable_base: 100, vat_amount: 0, gross_total: 100 },
      ] },
    };
    await db.query(
      `insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id,zatca_environment)
       values($1,$2,'MIXED-DEBIT-BASE','simplified',true,$3::jsonb,$1,'sandbox')`,
      [id, branch, JSON.stringify(snapshot)],
    );
    await db.query("update einvoice.jobs set state='reported',signed_xml='<Invoice/>',qr='synthetic-qr' where id=$1", [id]);
    const mismatchKey = randomUUID();
    await assert.rejects(() => db.query(
      "select public.admin_issue_debit_note($1,22,1.54,'Synthetic mixed adjustment',$2)", [id, mismatchKey]),
      /debit_note_vat_must_match_mixed_tax_allocation/);
    const key = randomUUID();
    const result = (await db.query(
      "select public.admin_issue_debit_note($1,22,1.53,'Synthetic mixed adjustment',$2) value", [id, key])).rows[0].value;
    const repeated = (await db.query(
      "select public.admin_issue_debit_note($1,22,1.53,'Synthetic mixed adjustment',$2) value", [id, key])).rows[0].value;
    assert.equal(repeated.id, result.id);
    assert.equal(repeated.reused, true);
    const note = (await db.query("select snapshot from orders.invoice_adjustments where id=$1", [result.id])).rows[0].snapshot;
    assert.equal(note.tax_breakdown.vat_amount, 1.53);
    assert.equal(note.rounding_amount, 0.01);
    assert.deepEqual(note.tax_breakdown.breakdown.map((line) => line.category_code), ["S", "Z"]);
    assert.equal((await db.query("select unit_id from einvoice.jobs where adjustment_id=$1", [result.id])).rows[0].unit_id, unit);
    const excessiveVat = (await db.query(
      "select (einvoice.allocate_adjustment_tax(216,$1::jsonb)->>'vat_amount')::numeric value",
      [JSON.stringify(snapshot.tax_breakdown.breakdown)],
    )).rows[0].value;
    await assert.rejects(() => db.query(
      "select public.admin_issue_debit_note($1,216,$2,'Excessive adjustment',$3)", [id, excessiveVat, randomUUID()]),
      /debit_notes_exceed_original_invoice_adjustment_limit/);
  } finally {
    await db.close();
  }
});

test("subscription refund claims reserve capacity and create mixed-tax credit notes idempotently", async () => {
  const { db, branch, customer } = await setup();
  try {
    const planId = await plan(db, 115);
    await policy(db, branch, planId);
    const subId = await subscription(db, customer, planId, {}, branch);
    const txId = await capture(db, subId, 115);
    await db.query("update payments.payment_transactions set provider='moyasar',provider_reference='synthetic-moyasar-charge' where id=$1", [txId]);
    const invoiceId = (await db.query("select id from orders.invoices where subscription_payment_transaction_id=$1", [txId])).rows[0].id;
    const originalBreakdown = (await db.query("select snapshot->'tax_breakdown'->'breakdown' value from orders.invoices where id=$1", [invoiceId])).rows[0].value;
    await db.query("update einvoice.jobs set state='reported',signed_xml='<Invoice/>' where id=$1", [invoiceId]);
    await db.query("select set_config('test.uid',$1,false)", [branch]);

    const prepared = (await db.query("select public.admin_prepare_subscription_refund($1) value", [txId])).rows[0].value;
    assert.equal(Number(prepared.remaining_amount), 115);
    const first = (await db.query(
      "select public.claim_payment_refund($1,57.50,'Synthetic partial refund',$2,$3) value",
      [txId, randomUUID(), branch],
    )).rows[0].value;
    await db.query(
      "select public.complete_payment_refund($1,'succeeded',57.50,'refund-fixture-1','{}'::jsonb)",
      [first.refund_id],
    );
    const firstNote = (await db.query(
      "select einvoice.issue_subscription_refund_credit_note($1) value", [first.refund_id],
    )).rows[0].value;
    const repeated = (await db.query(
      "select einvoice.issue_subscription_refund_credit_note($1) value", [first.refund_id],
    )).rows[0].value;
    assert.equal(repeated.id, firstNote.id);
    const firstBreakdown = (await db.query(
      "select snapshot->'tax_breakdown' value from orders.invoice_adjustments where id=$1", [firstNote.id],
    )).rows[0].value;
    assert.equal(Number(firstBreakdown.vat_amount), 7.5);

    const second = (await db.query(
      "select public.claim_payment_refund($1,57.50,'Synthetic final refund',$2,$3) value",
      [txId, randomUUID(), branch],
    )).rows[0].value;
    await db.query(
      "select public.complete_payment_refund($1,'succeeded',57.50,'refund-fixture-2','{}'::jsonb)",
      [second.refund_id],
    );
    const secondNote = (await db.query(
      "select einvoice.issue_subscription_refund_credit_note($1) value", [second.refund_id],
    )).rows[0].value;
    assert.ok(secondNote.id);
    assert.equal((await db.query("select refund_status,status from payments.payment_transactions where id=$1", [txId])).rows[0].refund_status, 'refunded');
    assert.equal((await db.query("select count(*) from orders.invoice_adjustments where payment_refund_id in ($1,$2)", [first.refund_id, second.refund_id])).rows[0].count, 2);
    await assert.rejects(() => db.query(
      "select public.claim_payment_refund($1,0.01,'Excess refund',$2,$3)", [txId, randomUUID(), branch],
    ), /only verified captured transactions may be refunded|refund exceeds remaining captured amount/);
  } finally {
    await db.close();
  }
});
