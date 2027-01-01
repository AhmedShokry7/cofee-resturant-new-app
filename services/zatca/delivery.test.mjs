import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";
import { PGlite } from "@electric-sql/pglite";
import { pgcrypto } from "@electric-sql/pglite/contrib/pgcrypto";

const migration = await readFile(
  new URL(
    "../../supabase/migrations/20261231260000_zatca_buyer_document_delivery.sql",
    import.meta.url,
  ),
  "utf8",
);
const ownerId = "11111111-1111-4111-8111-111111111111";
const otherId = "22222222-2222-4222-8222-222222222222";
const branchId = "33333333-3333-4333-8333-333333333333";
const invoiceId = "44444444-4444-4444-8444-444444444444";
const adjustmentId = "55555555-5555-4555-8555-555555555555";
const orderId = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const subscriptionId = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";
const subscriptionInvoiceId = "cccccccc-cccc-4ccc-8ccc-cccccccccccc";
const subscriptionAdjustmentId = "dddddddd-dddd-4ddd-8ddd-dddddddddddd";
const unitId = "eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee";

async function fixture() {
  const db = new PGlite({ extensions: { pgcrypto } });
  await db.exec(`
    create schema extensions;
    create extension pgcrypto with schema extensions;
    create schema auth;
    create schema core;
    create schema orders;
    create schema einvoice;
    create schema subscriptions;
    create schema identity;
    create role anon;
    create role authenticated;
    create role service_role;
    create function identity.is_staff() returns boolean language sql stable as $$ select false $$;
    create function identity.has_permission(text) returns boolean language sql stable as $$ select false $$;
    create function identity.can_manage_branch(uuid) returns boolean language sql stable as $$ select false $$;
    create function auth.uid() returns uuid language sql stable as $$
      select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
    $$;
    create table core.branches(id uuid primary key);
    create table orders.orders(id uuid primary key, user_id uuid not null);
    create table subscriptions.subscriptions(id uuid primary key, user_id uuid not null);
    create table orders.invoices(
      id uuid primary key,
      branch_id uuid not null references core.branches(id),
      owner_id uuid not null,
      order_id uuid references orders.orders(id),
      subscription_id uuid references subscriptions.subscriptions(id),
      invoice_number text not null,
      invoice_type text not null,
      status text not null,
      test_only boolean not null default false,
      test_run_id uuid,
      issued_at timestamptz not null,
      currency_code text not null,
      snapshot jsonb not null,
      snapshot_sha256 text not null
    );
    create table orders.invoice_adjustments(
      id uuid primary key,
      invoice_id uuid not null references orders.invoices(id),
      adjustment_number text not null,
      adjustment_type text not null,
      issued_at timestamptz not null,
      amount numeric not null,
      currency_code text not null
    );
    create table orders.invoice_documents(invoice_id uuid primary key, status text);
    create table orders.invoice_adjustment_documents(adjustment_id uuid primary key, status text);
    create table einvoice.units(
      id uuid primary key,
      branch_id uuid not null references core.branches(id),
      environment text not null
    );
    create table einvoice.jobs(
      id uuid primary key,
      adjustment_id uuid,
      state text not null,
      cleared_xml text,
      signed_xml text,
      qr text,
      unit_id uuid references einvoice.units(id)
    );
    create function public.invoice_document_access(p_invoice_id uuid)
      returns jsonb language plpgsql security definer as $$
    begin
      if not exists(select 1 from orders.invoices i
         where i.id=p_invoice_id and i.owner_id=auth.uid()) then
        raise exception 'invoice not found' using errcode='P0002';
      end if;
      return jsonb_build_object('phase2_xml','<Invoice/>');
    end $$;
    create function public.invoice_adjustment_document_access(p_adjustment_id uuid)
      returns jsonb language plpgsql security definer as $$
    begin
      if not exists(select 1 from orders.invoice_adjustments a
        join orders.invoices i on i.id=a.invoice_id
        where a.id=p_adjustment_id and i.owner_id=auth.uid()) then
        raise exception 'invoice adjustment not found' using errcode='P0002';
      end if;
      return jsonb_build_object('phase2_xml','<CreditNote/>');
    end $$;
    create function einvoice.adjustment_document_context(p_adjustment_id uuid)
      returns jsonb language sql stable as $$
      select jsonb_build_object('phase2_xml','<CreditNote/>')
       where exists(select 1 from orders.invoice_adjustments a where a.id=p_adjustment_id)
    $$;
    create function public.my_order_invoice(p_order_id uuid)
      returns jsonb language sql as $$ select null::jsonb $$;
    create function public.my_subscription_invoices(p_subscription_id uuid)
      returns jsonb language sql as $$ select '[]'::jsonb $$;
    insert into core.branches values ('${branchId}');
    insert into orders.orders values ('${orderId}','${ownerId}');
    insert into subscriptions.subscriptions values ('${subscriptionId}','${otherId}');
    insert into einvoice.units values ('${unitId}','${branchId}','developer');
    insert into orders.invoices (
      id,branch_id,owner_id,order_id,subscription_id,invoice_number,invoice_type,
      status,test_only,test_run_id,issued_at,currency_code,snapshot,snapshot_sha256
    ) values (
      '${invoiceId}','${branchId}','${ownerId}','${orderId}',null,'INV-TEST-1',
      'simplified','issued',false,null,now(),'SAR','{"grand_total":115}'::jsonb,'1'
    ), (
      '${subscriptionInvoiceId}','${branchId}','${otherId}',null,'${subscriptionId}',
      'SUB-TEST-1','simplified','issued',false,null,now(),'SAR',
      '{"grand_total":115}'::jsonb,'2'
    );
    insert into orders.invoice_documents values ('${invoiceId}','ready');
    insert into orders.invoice_adjustments values (
      '${adjustmentId}','${invoiceId}','CN-TEST-1','credit_note',now(),11.5,'SAR'
    ), (
      '${subscriptionAdjustmentId}','${subscriptionInvoiceId}','SUB-CN-TEST-1',
      'credit_note',now(),11.5,'SAR'
    );
    insert into orders.invoice_adjustment_documents values ('${adjustmentId}','ready');
    insert into orders.invoice_adjustment_documents values ('${subscriptionAdjustmentId}','ready');
    insert into einvoice.jobs values (
      '${invoiceId}',null,'reported',null,'<Invoice/>','synthetic-qr','${unitId}'
    ), (
      '${subscriptionInvoiceId}',null,'reported',null,'<Invoice/>','synthetic-qr','${unitId}'
    ), (
      '99999999-9999-4999-8999-999999999999','${adjustmentId}','reported',
      null,'<CreditNote/>','synthetic-qr','${unitId}'
    ), (
      '88888888-8888-4888-8888-888888888888','${subscriptionAdjustmentId}',
      'reported',null,'<CreditNote/>','synthetic-qr','${unitId}'
    );
  `);
  await db.exec(migration);
  await db.query("select set_config('request.jwt.claim.sub', $1, false)", [
    ownerId,
  ]);
  return db;
}

test("delivery access is authorized, private, immutable and idempotent", async () => {
  const db = await fixture();
  try {
    const expiry = new Date(Date.now() + 4 * 60_000).toISOString();
    const requestId = "66666666-6666-4666-8666-666666666666";
    const params = [
      invoiceId,
      null,
      "download",
      "pdfa3_xml",
      requestId,
      expiry,
      null,
      null,
    ];
    const first = await db.query(
      "select public.record_invoice_document_delivery($1,$2,$3,$4,$5,$6,$7,$8) as event",
      params,
    );
    const replay = await db.query(
      "select public.record_invoice_document_delivery($1,$2,$3,$4,$5,$6,$7,$8) as event",
      params,
    );
    assert.equal(first.rows[0].event.outcome, "authorized");
    assert.equal(first.rows[0].event.duplicate, false);
    assert.equal(replay.rows[0].event.duplicate, true);
    assert.equal(
      (
        await db.query(
          "select count(*)::int as count from orders.invoice_document_delivery_events",
        )
      ).rows[0].count,
      1,
    );

    const history = await db.query(
      "select public.invoice_document_delivery_history($1,null,25) as history",
      [invoiceId],
    );
    assert.equal(history.rows[0].history.length, 1);
    assert.equal("recipient_sha256" in history.rows[0].history[0], false);
    await assert.rejects(
      db.exec(
        "update orders.invoice_document_delivery_events set intent='share'",
      ),
      /invoice document delivery history is immutable/,
    );
    await assert.rejects(
      db.exec("delete from orders.invoice_document_delivery_events"),
      /invoice document delivery history is immutable/,
    );
    assert.equal(
      (
        await db.query(
          "select has_table_privilege('authenticated','orders.invoice_document_delivery_events','select') as allowed",
        )
      ).rows[0].allowed,
      false,
    );
    assert.equal(
      (
        await db.query(
          "select has_function_privilege('authenticated','public.record_invoice_document_delivery(uuid,uuid,text,text,uuid,timestamptz,text,uuid)','execute') as allowed",
        )
      ).rows[0].allowed,
      true,
    );
    assert.equal(
      (
        await db.query(
          "select has_function_privilege('anon','public.record_invoice_document_delivery(uuid,uuid,text,text,uuid,timestamptz,text,uuid)','execute') as allowed",
        )
      ).rows[0].allowed,
      false,
    );
  } finally {
    await db.close();
  }
});

test("only a synthetic test recipient can enter the mock provider path", async () => {
  const db = await fixture();
  try {
    const requestId = "77777777-7777-4777-8777-777777777777";
    const result = await db.query(
      "select public.record_invoice_document_delivery($1,null,'mock_send','pdfa3_xml',$2,null,$3,null) as event",
      [invoiceId, requestId, "buyer@example.test"],
    );
    assert.equal(result.rows[0].event.outcome, "mocked");
    assert.equal(result.rows[0].event.provider, "mock");
    assert.equal("recipient" in result.rows[0].event, false);
    const retry = await db.query(
      "select public.record_invoice_document_delivery($1,null,'mock_send','pdfa3_xml',$2,null,$3,$4) as event",
      [
        invoiceId,
        "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
        "buyer@example.test",
        result.rows[0].event.id,
      ],
    );
    assert.equal(retry.rows[0].event.outcome, "mocked");
    assert.notEqual(retry.rows[0].event.id, result.rows[0].event.id);
    await assert.rejects(
      db.query(
        "select public.record_invoice_document_delivery($1,null,'mock_send','pdfa3_xml',$2,null,$3,null)",
        [
          invoiceId,
          "88888888-8888-4888-8888-888888888888",
          "buyer@real.example",
        ],
      ),
      /synthetic_recipient_required/,
    );
    await db.query("select set_config('request.jwt.claim.sub', $1, false)", [
      otherId,
    ]);
    await assert.rejects(
      db.query("select public.invoice_document_delivery_history($1,null,25)", [
        invoiceId,
      ]),
      /invoice not found/,
    );
  } finally {
    await db.close();
  }
});

test("credit note access follows the original invoice owner and stores the note identity", async () => {
  const db = await fixture();
  try {
    const event = await db.query(
      "select public.record_invoice_document_delivery(null,$1,'view','pdfa3_xml',$2,$3,null,null) as event",
      [
        adjustmentId,
        "99999999-9999-4999-8999-999999999999",
        new Date(Date.now() + 2 * 60_000).toISOString(),
      ],
    );
    assert.equal(event.rows[0].event.outcome, "authorized");
    const rows = await db.query(
      "select invoice_id,adjustment_id from orders.invoice_document_delivery_events",
    );
    assert.equal(rows.rows[0].invoice_id, null);
    assert.equal(rows.rows[0].adjustment_id, adjustmentId);
    const invoice = await db.query(
      "select public.my_order_invoice($1) as invoice",
      [orderId],
    );
    assert.equal(invoice.rows[0].invoice.adjustments.length, 1);
    assert.equal(
      invoice.rows[0].invoice.adjustments[0].adjustment_id,
      adjustmentId,
    );
    assert.equal(
      invoice.rows[0].invoice.adjustments[0].document_type,
      "credit_note",
    );
    await db.query("select set_config('request.jwt.claim.sub', $1, false)", [
      otherId,
    ]);
    const subscriptionInvoice = await db.query(
      "select public.invoice_document_access($1) as access",
      [subscriptionInvoiceId],
    );
    assert.equal(
      subscriptionInvoice.rows[0].access.invoice_id,
      subscriptionInvoiceId,
    );
    const subscriptionAdjustment = await db.query(
      "select public.invoice_adjustment_document_access($1) as access",
      [subscriptionAdjustmentId],
    );
    assert.equal(
      subscriptionAdjustment.rows[0].access.phase2_xml,
      "<CreditNote/>",
    );
    const subscriptionDocuments = await db.query(
      "select public.my_subscription_invoices($1) as invoices",
      [subscriptionId],
    );
    assert.equal(subscriptionDocuments.rows[0].invoices.length, 1);
    assert.equal(
      subscriptionDocuments.rows[0].invoices[0].adjustments[0].adjustment_id,
      subscriptionAdjustmentId,
    );
    const otherInvoice = await db.query(
      "select public.my_order_invoice($1) as invoice",
      [orderId],
    );
    assert.equal(otherInvoice.rows[0].invoice, null);
  } finally {
    await db.close();
  }
});
