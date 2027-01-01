import { PGlite } from "@electric-sql/pglite";
import { pgcrypto } from "@electric-sql/pglite/contrib/pgcrypto";
import { readFile } from "node:fs/promises";
import { randomUUID } from "node:crypto";
import assert from "node:assert/strict";
import test from "node:test";

const fixture = await readFile(new URL("./fixture.sql", import.meta.url), "utf8");
const migration = await readFile(
  new URL("../../supabase/migrations/20261231210000_product_tax_engine.sql", import.meta.url),
  "utf8",
);

async function setup() {
  const db = new PGlite({ extensions: { pgcrypto } });
  await db.exec(fixture);
  await db.exec(migration);
  const staffUser = randomUUID();
  const staffId = randomUUID();
  const ownerRole = randomUUID();
  await db.query("insert into identity.roles(id,code) values($1,'owner')", [ownerRole]);
  await db.query("insert into identity.staff_members(id,user_id,status) values($1,$2,'active')", [staffId, staffUser]);
  await db.query("insert into identity.staff_roles(staff_id,role_id) values($1,$2)", [staffId, ownerRole]);
  await db.query("select set_config('test.uid',$1,false)", [staffUser]);
  await db.query(
    "insert into core.brands(id,tax_registration_status,tax_rate,tax_included,delivery_fee_taxable) values($1,'registered',15,true,false)",
    [randomUUID()],
  );
  return { db, staffUser };
}

test("product tax engine performs deterministic mixed-category inclusive and exclusive VAT", async () => {
  const { db } = await setup();
  try {
    const standard = randomUUID();
    const zero = randomUUID();
    await db.query(
      "insert into catalog.products(id,sku,name_ar,name_en) values($1,'S-1','قهوة','Coffee'),($2,'Z-1','تصدير','Export')",
      [standard, zero],
    );
    const preview = (await db.query(
      `select public.admin_preview_product_tax_assignment(array[$1]::uuid[],'Z',0,'VATEX-SA-32',
       'Synthetic export scenario',now()+interval '2 seconds') value`,
      [zero],
    )).rows[0].value;
    const effectiveAt = preview.effective_at;
    await db.query(
      `select public.admin_confirm_product_tax_assignment(array[$1]::uuid[],'Z',0,
       'VATEX-SA-32','Synthetic export scenario',$2::timestamptz,$3)`,
      [zero, effectiveAt, preview.preview_sha256],
    );

    const effective = new Date(Date.parse(effectiveAt) + 1000).toISOString();
    let inclusive;
    try {
      inclusive = (await db.query(
        `select orders.calculate_tax_breakdown(
          jsonb_build_array(
            jsonb_build_object('product_id',$1::uuid,'line_total',115),
            jsonb_build_object('product_id',$2::uuid,'line_total',100)),
          10,'[]'::jsonb,true,$3::timestamptz) value`,
        [standard, zero, effective],
      )).rows[0].value;
    } catch (error) {
      throw new Error(JSON.stringify({
        message: error.message,
        position: error.position,
        where: error.where,
        internalQuery: error.internalQuery,
        detail: error.detail,
        routine: error.routine,
      }));
    }
    assert.equal(inclusive.grand_total, 205);
    assert.equal(inclusive.discount_total, 10);
    assert.equal(inclusive.vat_amount, 14.3);
    assert.equal(inclusive.breakdown.length, 2);
    assert.equal(inclusive.breakdown.find((x) => x.category_code === "Z").vat_amount, 0);
    assert.equal(inclusive.breakdown.find((x) => x.category_code === "S").rate, 15);
    assert.equal(inclusive.lines.reduce((sum, x) => sum + x.discount, 0), 10);

    const exclusive = (await db.query(
        `select orders.calculate_tax_breakdown(
        jsonb_build_array(jsonb_build_object('product_id',$1::uuid,'line_total',100)),
        0,'[]'::jsonb,false,$2::timestamptz) value`,
      [standard, effective],
    )).rows[0].value;
    assert.equal(exclusive.taxable_base, 100);
    assert.equal(exclusive.vat_amount, 15);
    assert.equal(exclusive.grand_total, 115);

    const zeroAmount = (await db.query(
      `select orders.calculate_tax_breakdown(
        jsonb_build_array(jsonb_build_object('product_id',$1::uuid,'line_total',0)),
        0,'[]'::jsonb,true,$2::timestamptz) value`,
      [standard, effective],
    )).rows[0].value;
    assert.equal(zeroAmount.taxable_base, 0);
    assert.equal(zeroAmount.vat_amount, 0);
    assert.equal(zeroAmount.grand_total, 0);
    await assert.rejects(
      db.query(
        `select orders.calculate_tax_breakdown(
          jsonb_build_array(jsonb_build_object('product_id',$1::uuid,'line_total',1,
          'line_discount',1.01)),0,'[]'::jsonb,true,$2::timestamptz)`,
        [standard, effective],
      ),
      /line_discount_exceeds_line_total/,
    );
    await assert.rejects(
      db.query(
        `select orders.calculate_tax_breakdown(
          jsonb_build_array(jsonb_build_object('product_id',$1::uuid,'line_total',1)),
          0.001,'[]'::jsonb,true,$2::timestamptz)`,
        [standard, effective],
      ),
      /invalid_tax_calculation_input/,
    );

    const pennyInclusive = (await db.query(
      `select orders.calculate_tax_breakdown(
        jsonb_build_array(
          jsonb_build_object('product_id',$1::uuid,'line_total',0.03),
          jsonb_build_object('product_id',$1::uuid,'line_total',0.03)),
        0,'[]'::jsonb,true,$2::timestamptz) value`,
      [standard, effective],
    )).rows[0].value;
    assert.equal(pennyInclusive.taxable_base, 0.05);
    assert.equal(pennyInclusive.vat_amount, 0.01);
    assert.equal(pennyInclusive.grand_total, 0.06);
    assert.equal(pennyInclusive.breakdown[0].taxable_base, 0.05);
    assert.equal(pennyInclusive.breakdown[0].vat_amount, 0.01);
    assert.equal(
      pennyInclusive.lines.reduce((sum, line) => sum + line.taxable_base, 0),
      0.05,
    );

    const pennyRounding = (await db.query(
      `select orders.calculate_tax_breakdown(
        jsonb_build_array(jsonb_build_object('product_id',$1::uuid,'line_total',0.04)),
        0,'[]'::jsonb,true,$2::timestamptz) value`,
      [standard, effective],
    )).rows[0].value;
    assert.equal(pennyRounding.taxable_base, 0.03);
    assert.equal(pennyRounding.vat_amount, 0);
    assert.equal(pennyRounding.rounding_amount, 0.01);
    assert.equal(pennyRounding.grand_total, 0.04);

    const pennyExclusive = (await db.query(
      `select orders.calculate_tax_breakdown(
        jsonb_build_array(
          jsonb_build_object('product_id',$1::uuid,'line_total',0.03),
          jsonb_build_object('product_id',$1::uuid,'line_total',0.03)),
        0,'[]'::jsonb,false,$2::timestamptz) value`,
      [standard, effective],
    )).rows[0].value;
    assert.equal(pennyExclusive.taxable_base, 0.06);
    assert.equal(pennyExclusive.vat_amount, 0.01);
    assert.equal(pennyExclusive.grand_total, 0.07);
    assert.equal(pennyExclusive.breakdown[0].taxable_base, 0.06);
    assert.equal(pennyExclusive.breakdown[0].vat_amount, 0.01);
  } finally {
    await db.close();
  }
});

test("product assignment audit is owner-gated and order snapshots are immutable", async () => {
  const { db, staffUser } = await setup();
  try {
    const product = randomUUID();
    await db.query("insert into catalog.products(id,sku,name_ar,name_en) values($1,'P-1','قهوة','Coffee')", [product]);
    const managerRole = randomUUID();
    await db.query("insert into identity.roles(id,code) values($1,'manager')", [managerRole]);
    const ownerStaff = (await db.query("select id from identity.staff_members where user_id=$1", [staffUser])).rows[0].id;
    await db.query("delete from identity.staff_roles where staff_id=$1", [ownerStaff]);
    await db.query("insert into identity.staff_roles(staff_id,role_id) values($1,$2)", [ownerStaff, managerRole]);
    await assert.rejects(
      db.query(
        `select public.admin_preview_product_tax_assignment(array[$1]::uuid[],'E',0,'VATEX-SA-30',
         'Synthetic exempt scenario',now()+interval '2 seconds')`,
        [product],
      ),
      /owner_tax_classification_approval_required/,
    );
    await db.query("delete from identity.staff_roles where staff_id=$1", [ownerStaff]);
    const ownerRole = randomUUID();
    await db.query("insert into identity.roles(id,code) values($1,'owner')", [ownerRole]);
    await db.query("insert into identity.staff_roles(staff_id,role_id) values($1,$2)", [ownerStaff, ownerRole]);
    const preview = (await db.query(
      `select public.admin_preview_product_tax_assignment(array[$1]::uuid[],'E',0,'VATEX-SA-30',
       'Synthetic exempt scenario',now()+interval '2 seconds') value`,
      [product],
    )).rows[0].value;
    await db.query(
      `select public.admin_confirm_product_tax_assignment(array[$1]::uuid[],'E',0,'VATEX-SA-30',
       'Synthetic exempt scenario',$2::timestamptz,$3)`,
      [product, preview.effective_at, preview.preview_sha256],
    );
    const audit = await db.query("select count(*)::int count from catalog.product_tax_assignment_audit where product_id=$1", [product]);
    assert.equal(audit.rows[0].count, 1);
    await assert.rejects(
      db.query("update catalog.product_tax_assignments set reason_text='Edited' where product_id=$1", [product]),
      /tax_configuration_history_is_immutable/,
    );
  } finally {
    await db.close();
  }
});

test("inserted order lines receive immutable tax snapshots and reconcile the order total", async () => {
  const { db } = await setup();
  try {
    const standard = randomUUID();
    const zero = randomUUID();
    const order = randomUUID();
    await db.query(
      "insert into catalog.products(id,sku,name_ar,name_en) values($1,'S-ORDER','قهوة','Coffee'),($2,'Z-ORDER','تصدير','Export')",
      [standard, zero],
    );
    const preview = (await db.query(
      `select public.admin_preview_product_tax_assignment(array[$1]::uuid[],'Z',0,'VATEX-SA-32',
       'Synthetic export scenario',now()+interval '2 seconds') value`,
      [zero],
    )).rows[0].value;
    await db.query(
      `select public.admin_confirm_product_tax_assignment(array[$1]::uuid[],'Z',0,'VATEX-SA-32',
       'Synthetic export scenario',$2::timestamptz,$3)`,
      [zero, preview.effective_at, preview.preview_sha256],
    );
    const placedAt = new Date(Date.parse(preview.effective_at) + 1000).toISOString();
    await db.query(
      `insert into orders.orders(id,user_id,branch_id,payment_status,subtotal,discount_total,
       grand_total,tax_total,tax_included_snapshot,tax_registration_status_snapshot,placed_at)
       values($1,$2,$2,'paid',215,10,205,0,true,'registered',$3::timestamptz)`,
      [order, randomUUID(), placedAt],
    );
    await db.query(
      `insert into orders.order_items(order_id,product_id,unit_price,quantity,line_total)
       values($1,$2,115,1,115),($1,$3,100,1,100)`,
      [order, standard, zero],
    );
    const saved = (await db.query(
      "select grand_total,vat_amount,taxable_base,product_tax_breakdown_snapshot from orders.orders where id=$1",
      [order],
    )).rows[0];
    assert.equal(Number(saved.grand_total), 205);
    assert.equal(Number(saved.vat_amount), 14.3);
    assert.equal(Number(saved.taxable_base), 190.7);
    assert.equal(saved.product_tax_breakdown_snapshot.lines.length, 2);
    const lineTaxes = await db.query("select tax_snapshot->>'category_code' category from orders.order_items where order_id=$1 order by product_id", [order]);
    assert.deepEqual(lineTaxes.rows.map((row) => row.category).sort(), ["S", "Z"]);

    const roundedOrder = randomUUID();
    await db.query(
      `insert into orders.orders(id,user_id,branch_id,payment_status,subtotal,discount_total,
       grand_total,tax_total,tax_included_snapshot,tax_registration_status_snapshot,placed_at)
       values($1,$2,$2,'paid',0.04,0,0.04,0,true,'registered',now())`,
      [roundedOrder, randomUUID()],
    );
    await db.query(
      `insert into orders.order_items(order_id,product_id,unit_price,quantity,line_total)
       values($1,$2,0.04,1,0.04)`,
      [roundedOrder, standard],
    );
    const roundedSaved = (await db.query(
      `select grand_total,vat_amount,taxable_base,product_tax_breakdown_snapshot,
       (select tax_snapshot from orders.order_items where order_id=o.id limit 1) line_tax
       from orders.orders o where id=$1`,
      [roundedOrder],
    )).rows[0];
    assert.equal(Number(roundedSaved.grand_total), 0.04);
    assert.equal(Number(roundedSaved.vat_amount), 0);
    assert.equal(Number(roundedSaved.taxable_base), 0.03);
    assert.equal(roundedSaved.product_tax_breakdown_snapshot.rounding_amount, 0.01);
    assert.equal(roundedSaved.line_tax.vat_amount, 0);
    assert.equal(roundedSaved.line_tax.gross_total, 0.04);
  } finally {
    await db.close();
  }
});
