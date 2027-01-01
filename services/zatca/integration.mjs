import { PGlite } from "@electric-sql/pglite";
import { pgcrypto } from "@electric-sql/pglite/contrib/pgcrypto";
import { writeFile } from "node:fs/promises";
import { readFile } from "node:fs/promises";
import { randomUUID } from "node:crypto";
import assert from "node:assert/strict";
import { sampleDocument, FatooraError } from "@rawasi/zatca";
import { dispatch } from "./dispatch.mjs";

export async function integration(client, seller, unit) {
  const db = new PGlite({ extensions: { pgcrypto } });
  try {
    await db.exec(
      await readFile(new URL("./fixture.sql", import.meta.url), "utf8"),
    );
    await db.exec(
      await readFile(new URL("./queue.sql", import.meta.url), "utf8"),
    );
    await db.exec(
      await readFile(new URL("./readers.sql", import.meta.url), "utf8"),
    );
    for (const file of ["company.sql", "refund.sql"])
      await db.exec(await readFile(new URL(file, import.meta.url), "utf8"));
    const branch = randomUUID();
    await db.query(
      `insert into core.branches(id,code,name_ar,name_en,is_active,legal_name,vat_number,address)
       values($1,'SBOX','مقهى الاختبار','Sandbox Coffee',true,$2,$3,'Riyadh')`,
      [branch, seller.name, seller.vatNumber],
    );
    await db.query(
      `insert into einvoice.units(
       branch_id,environment,common_name,serial_number,organization_unit,invoice_type,
       business_activity,is_active,is_default
       ) values
       ($1,'sandbox','Synthetic sandbox EGS',$2,'Riyadh','1100','Coffee',true,true),
       ($1,'production','Synthetic production gate',$3,'Riyadh','1100','Coffee',true,false)`,
      [branch, `1-coffee|2-test|3-${randomUUID()}`, `1-coffee|2-test|3-${randomUUID()}`],
    );
    const query = async (sql) => (await db.query(sql)).rows;
    const run = (api = client) =>
      dispatch(db, branch, api, seller, unit, unit.production);
    const ids = [];
    for (const type of [
      "simplified",
      "standard",
      "receipt",
      "test_simplified",
    ]) {
      const id = randomUUID();
      ids.push(id);
      const snapshot = {
        seller: { legal_name: seller.name, vat_number: seller.vatNumber },
        invoice_type: type,
        issued_at: new Date().toISOString(),
        currency_code: "SAR",
        tax_registration_status: "registered",
        tax_treatment: "standard",
        tax_rate: 15,
        tax_included: true,
        subtotal: 120,
        discount_total: 10,
        delivery_fee: 5,
        taxable_base: 100,
        vat_amount: 15,
        tax_total: 0,
        grand_total: 115,
        lines: [
          { name_ar: "قهوة", quantity: 2, line_total: 80 },
          { name_ar: "شاي", quantity: 1, line_total: 40 },
        ],
        payments: [{ provider: "cash" }],
        buyer:
          type === "standard"
            ? sampleDocument("STANDARD_INVOICE", {}).buyer
            : null,
      };
      await db.query(
        "insert into orders.invoices(id,branch_id,invoice_number,invoice_type,test_only,snapshot,order_id) values($1,$2,$3,$4,$5,$6,$1)",
        [
          id,
          branch,
          "TEST-" + id.slice(0, 8),
          type,
          type === "test_simplified",
          JSON.stringify(snapshot),
        ],
      );
    }
    assert.equal((await query("select * from einvoice.jobs")).length, 2);
    for (const id of ids.slice(0, 2))
      for (const kind of ["credit_note", "debit_note"]) {
        const adj = randomUUID();
        await db.query(
          "insert into orders.invoice_adjustments(id,invoice_id,adjustment_number,adjustment_type,currency_code,amount,vat_amount,reason) values($1,$2,$3,$4,'SAR',11.5,1.5,$5)",
          [
            adj,
            id,
            "TEST-" + adj.slice(0, 8),
            kind,
            kind === "credit_note" ? "مرتجع جزئي" : "تصحيح السعر",
          ],
        );
      }
    let saved;
    const interrupted = {
      environment: "sandbox",
      report: async (_, doc) => {
        saved = doc;
        throw new FatooraError(0, "offline", null);
      },
    };
    assert.equal(await run(interrupted), "pending");
    await db.exec("update einvoice.jobs set due=now() where attempts=1");
    const retry = {
      environment: "sandbox",
      report: async (auth, doc) => {
        assert.deepEqual(doc, saved);
        return client.report(auth, doc);
      },
    };
    for (let i = 0; i < 6; i++) {
      const state = await run(i === 0 ? retry : client);
      console.log("Coffee queue", i + 1, state);
      if (!["reported", "cleared"].includes(state)) {
        console.log(
          (
            await query(
              "select response from einvoice.jobs where attempts>0 order by seq desc limit 1",
            )
          )[0]?.response?.errors?.map((e) => e.code),
        );
        throw new Error("unexpected_state");
      }
    }
    assert.equal(await run(), "idle");
    const jobs = await query("select * from einvoice.jobs order by seq");
    assert.deepEqual(
      jobs.map((j) => j.state),
      ["reported", "cleared", "reported", "reported", "cleared", "cleared"],
    );
    for (const [i, j] of jobs.entries()) {
      assert.ok(j.qr);
      assert.equal(Number(j.counter), i + 1);
      if (i) assert.ok(j.signed_xml.includes(jobs[i - 1].hash));
    }
    await db.query(
      "insert into orders.orders(id,branch_id,payment_status,seller_snapshot,vat_amount) values($1,$2,'paid','{}',15)",
      [ids[0], branch],
    );
    const qr = async () =>
      (
        await db.query("select public.pos_signed_invoice_qr($1) as qr", [
          ids[0],
        ])
      ).rows[0].qr;
    const access = async () =>
      (
        await db.query("select public.invoice_document_access($1) as doc", [
          ids[0],
        ])
      ).rows[0].doc;
    assert.equal(await qr(), null);
    await assert.rejects(access);
    await db.query("select set_config('test.uid',$1,false)", [randomUUID()]);
    assert.equal(await qr(), null);
    await assert.rejects(access);
    await db.query("select set_config('test.uid',$1,false)", [branch]);
    assert.equal(await qr(), jobs[0].qr);
    assert.equal((await access()).phase2_qr, jobs[0].qr);
    const summary = (
      await db.query("select payments.pos_invoice_summary($1) as doc", [ids[0]])
    ).rows[0].doc;
    assert.equal(summary.phase2_invoice_id, ids[0]);
    assert.equal(
      (
        await query(
          "select count(*) as n from einvoice.jobs where response->'warnings' <> '[]'::jsonb",
        )
      )[0].n,
      0,
    );
    const order = randomUUID();
    const buyer = sampleDocument("STANDARD_INVOICE", {}).buyer;
    const sale = async (b) =>
      (
        await db.query(
          "select public.pos_company_sale($1,snapshot,'dine_in',null,$2,null,$3::jsonb) as result from orders.invoices where id=$4",
          [branch, order, JSON.stringify(b), ids[0]],
        )
      ).rows[0].result;
    await assert.rejects(
      () => sale({ ...buyer, vatNumber: "123" }),
      /invalid_company_buyer/,
    );
    const sold = await sale(buyer);
    assert.equal(sold.phase2_test, true);
    assert.equal(sold.invoice_type, "standard");
    assert.equal((await sale(buyer)).phase2_invoice_id, order);
    await assert.rejects(
      () => sale({ ...buyer, name: "Different company" }),
      /company_invoice_conflict/,
    );
    const read = async () =>
      (
        await db.query(
          "select public.my_order_invoice($1) as doc,public.pos_signed_invoice_qr($1) as qr",
          [order],
        )
      ).rows[0];
    assert.deepEqual(await read(), { doc: null, qr: null });
    const refund = randomUUID();
    const credit = async (id, vat = 1.50) =>
      (
        await db.query(
          "select public.admin_issue_refund_credit_note($1,$2,'مرتجع جزئي') as result",
          [id, vat],
        )
      ).rows[0].result;
    await db.query(
      "insert into payments.payment_refunds values($1,$2,'pending',11.50,'SAR')",
      [refund, order],
    );
    await assert.rejects(() => credit(refund), /successful refund/);
    await db.query(
      "update payments.payment_refunds set status='succeeded' where id=$1",
      [refund],
    );
    await assert.rejects(() => credit(refund), /pending clearance/);
    assert.equal(await run(), "cleared");
    const cleared = await read();
    assert.ok(cleared.qr);
    assert.deepEqual(cleared.doc.snapshot.buyer, buyer);
    const note = await credit(refund);
    assert.equal((await credit(refund)).id, note.id);
    const excess = randomUUID();
    await db.query(
      "insert into payments.payment_refunds values($1,$2,'succeeded',115,'SAR')",
      [excess, order],
    );
    await assert.rejects(() => credit(excess, 15), /exceed/);
    assert.equal(await run(), "cleared");
    assert.equal(await run(), "idle");
    if (process.env.SANDBOX_PRINT_FIXTURE && client.environment === "sandbox")
      await writeFile(
        process.env.SANDBOX_PRINT_FIXTURE,
        JSON.stringify(cleared),
        { flag: "wx" },
      );
    console.log(
      "PASS company sale, clearance gating, partial credit, duplicate and excess guards",
    );
    const copy = async (type) => {
      const id = randomUUID();
      await db.query(
        "insert into orders.invoices(id,branch_id,invoice_number,invoice_type,snapshot) select $1,branch_id,$2,invoice_type,snapshot from orders.invoices where id=$3",
        [id, "TEST-" + id.slice(0, 8), ids[type]],
      );
      return id;
    };
    const fake = (httpStatus, status) => ({
      environment: "sandbox",
      report: async () => ({ httpStatus, status, errors: [], warnings: [] }),
      clear: async () => ({ httpStatus, status, errors: [], warnings: [] }),
    });
    const denied = await copy(0);
    assert.equal(await run(fake(400, "NOT_REPORTED")), "rejected");
    assert.equal(
      (
        await db.query("select zatca_status from orders.invoices where id=$1", [
          denied,
        ])
      ).rows[0].zatca_status,
      "rejected",
    );
    assert.equal(await run(), "idle");
    await copy(1);
    assert.equal(await run(fake(200, "CLEARED")), "review");
    await copy(0);
    assert.equal(await run(fake(429, "ERROR")), "pending");
    assert.equal(await run(fake(200, "REPORTED")), "idle");
    await assert.rejects(
      () => run({ environment: "production" }),
      /production_activation_blocked/,
    );
    console.log(
      "PASS stable retry, chain, QR, exclusions, notes, idle, authorization, POS and PDF readers, simulated rejection, invalid clearance, throttling, environment isolation",
    );
  } finally {
    await db.close();
  }
}
