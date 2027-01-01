import { test } from "node:test";
import assert from "node:assert/strict";
import { documentFor } from "./document.mjs";
import { FIRST_PREVIOUS_HASH, buildUbl } from "@rawasi/zatca";
import { randomUUID } from "node:crypto";
import { randomBytes } from "node:crypto";
import { keyFrom, seal, open } from "./vault.mjs";
import { dispatch } from "./dispatch.mjs";
test("production submissions remain blocked before database access", async () => {
  await assert.rejects(
    () => dispatch(null, "synthetic-branch", { environment: "production" }, null, null, null),
    /production_activation_blocked/,
  );
});
test("unit store round trip and key isolation", () => {
  const key = keyFrom(randomBytes(32).toString("base64"));
  const data = { branch: randomUUID() };
  const context = `zatca:${randomUUID()}:simulation`;
  const bytes = seal(data, key, context);
  assert.deepEqual(open(bytes, key, context), data);
  assert.throws(() => open(bytes, key, `${context}:other`));
  assert.throws(() => open(bytes, key, `zatca:${randomUUID()}:simulation`));
  assert.throws(() => open(bytes, randomBytes(32), context));
  assert.throws(() => keyFrom(""));
});
const seller = {
  name: "Test",
  vatNumber: "310000000000003",
  crNumber: "1010010000",
  address: {
    country: "SA",
    street: "street",
    district: "district",
    city: "city",
    postalCode: "12345",
    buildingNumber: "1234",
    additionalNumber: "5678",
  },
};
const s = {
  seller: { legal_name: seller.name, vat_number: seller.vatNumber },
  currency_code: "SAR",
  issued_at: "2026-12-01T21:30:00Z",
  invoice_type: "simplified",
  tax_rate: 15,
  tax_included: false,
  tax_treatment: "standard",
  tax_registration_status: "registered",
  lines: [{ name_ar: "قهوة", quantity: 2, line_total: 105 }],
  subtotal: 105,
  delivery_fee: 5,
  discount_total: 10,
  taxable_base: 100,
  vat_amount: 15,
  tax_total: 15,
  grand_total: 115,
};
function build(change = {}, adjustment = null) {
  return documentFor(
    {
      id: randomUUID(),
      invoice_number: "TEST-1",
      snapshot: { ...s, ...change },
      adjustment,
    },
    seller,
    1,
    FIRST_PREVIOUS_HASH,
  );
}
test("exclusive VAT, shipping, discount, Riyadh midnight", () => {
  const doc = build();
  assert.equal(doc.issueDate, "2026-12-02");
  assert.deepEqual(
    doc.lines.map((l) => l.net),
    [9500, 500],
  );
  assert.equal(doc.vatTotal, 1500);
});
test("inclusive VAT cumulative rounding conserves halalas", () => {
  const doc = build({
    tax_included: true,
    tax_total: 0,
    subtotal: 115,
    discount_total: 0,
    delivery_fee: 0,
    lines: [38.33, 38.33, 38.34].map((line_total) => ({
      name_ar: "قهوة",
      quantity: 1,
      line_total,
    })),
  });
  assert.deepEqual(
    doc.lines.map((l) => l.net),
    [3333, 3333, 3334],
  );
});
test("mixed-category invoice preserves line classifications, discounts and reasons", () => {
  const doc = build({
    tax_included: true,
    tax_total: 0,
    subtotal: 215,
    discount_total: 10,
    delivery_fee: 0,
    taxable_base: 190.7,
    vat_amount: 14.3,
    grand_total: 205,
    lines: [
      {
        name_ar: "قهوة",
        quantity: 1,
        line_total: 115,
        tax_snapshot: {
          category_code: "S",
          rate: 15,
          reason_code: null,
          reason_text: null,
          taxable_base: 95.35,
          vat_amount: 14.3,
          gross_total: 109.65,
        },
      },
      {
        name_ar: "توريد مؤهل",
        quantity: 1,
        line_total: 100,
        tax_snapshot: {
          category_code: "Z",
          rate: 0,
          reason_code: "VATEX-SA-32",
          reason_text: "Export of goods",
          taxable_base: 95.35,
          vat_amount: 0,
          gross_total: 95.35,
        },
      },
    ],
    tax_breakdown: {
      breakdown: [
        { category_code: "S", rate: 15, reason_code: null, reason_text: null, taxable_base: 95.35, gross_total: 109.65 },
        { category_code: "Z", rate: 0, reason_code: "VATEX-SA-32", reason_text: "Export of goods", taxable_base: 95.35, gross_total: 95.35 },
      ],
    },
  });
  assert.equal(doc.lines.length, 2);
  assert.deepEqual(doc.lines.map((line) => line.vatCategory), ["S", "Z"]);
  assert.deepEqual(doc.exemptions.Z, {
    code: "VATEX-SA-32",
    reason: "Export of goods",
  });
  assert.equal(doc.vatTotal, 1430);
  assert.equal(doc.grandTotal, 20500);
});
test("inclusive category rounding preserves the paid total with payable rounding", () => {
  const doc = build({
    tax_included: true,
    subtotal: 0.04,
    discount_total: 0,
    delivery_fee: 0,
    taxable_base: 0.03,
    vat_amount: 0,
    tax_total: 0,
    rounding_amount: 0.01,
    grand_total: 0.04,
    lines: [{
      name_ar: "قهوة",
      quantity: 1,
      line_total: 0.04,
      tax_snapshot: {
        category_code: "S",
        rate: 15,
        reason_code: null,
        reason_text: null,
        taxable_base: 0.03,
        vat_amount: 0,
        gross_total: 0.04,
      },
    }],
    tax_breakdown: {
      breakdown: [{
        category_code: "S",
        rate: 15,
        reason_code: null,
        reason_text: null,
        taxable_base: 0.03,
        vat_amount: 0,
        gross_total: 0.04,
      }],
    },
  });
  assert.equal(doc.lines[0].net, 3);
  assert.equal(doc.vatTotal, 0);
  assert.equal(doc.grandTotal, 4);
  assert.match(
    buildUbl(doc),
    /<cbc:PayableRoundingAmount currencyID="SAR">0\.01<\/cbc:PayableRoundingAmount>/,
  );
});
test("credit note category rounding preserves refund amount in UBL", () => {
  const note = {
    adjustment_type: "credit_note",
    currency_code: "SAR",
    amount: 0.04,
    vat_amount: 0,
    issued_at: s.issued_at,
    adjustment_number: "CN-ROUND-1",
    reason: "تصحيح",
  };
  const doc = build({
    tax_included: true,
    taxable_base: 0.03,
    vat_amount: 0,
    rounding_amount: 0.01,
    grand_total: 0.04,
    tax_breakdown: {
      breakdown: [{
        category_code: "S",
        rate: 15,
        reason_code: null,
        reason_text: null,
        taxable_base: 0.03,
        vat_amount: 0,
        gross_total: 0.04,
      }],
    },
  }, note);
  assert.equal(doc.grandTotal, 4);
  assert.match(
    buildUbl(doc),
    /<cbc:PayableRoundingAmount currencyID="SAR">0\.01<\/cbc:PayableRoundingAmount>/,
  );
});
test("mixed credit note preserves category totals and its payable rounding", () => {
  const note = {
    adjustment_type: "credit_note",
    currency_code: "SAR",
    amount: 22,
    vat_amount: 1.53,
    issued_at: s.issued_at,
    adjustment_number: "CN-MIXED-ROUND-1",
    reason: "تصحيح",
  };
  const doc = build({
    taxable_base: 20.46,
    vat_amount: 1.53,
    rounding_amount: 0.01,
    grand_total: 22,
    tax_breakdown: {
      breakdown: [
        {
          category_code: "S",
          rate: 15,
          reason_code: null,
          reason_text: null,
          taxable_base: 10.23,
          vat_amount: 1.53,
          gross_total: 11.77,
        },
        {
          category_code: "Z",
          rate: 0,
          reason_code: "VATEX-SA-32",
          reason_text: "Export of goods",
          taxable_base: 10.23,
          vat_amount: 0,
          gross_total: 10.23,
        },
      ],
    },
  }, note);
  assert.deepEqual(doc.lines.map((line) => line.vatCategory), ["S", "Z"]);
  assert.equal(doc.vatTotal, 153);
  assert.equal(doc.grandTotal, 2200);
  assert.match(
    buildUbl(doc),
    /<cbc:PayableRoundingAmount currencyID="SAR">0\.01<\/cbc:PayableRoundingAmount>/,
  );
});
test("a zero-rated configured charge creates its own VAT breakdown group", () => {
  const doc = build({
    tax_included: false,
    subtotal: 115,
    discount_total: 0,
    delivery_fee: 10,
    taxable_base: 110,
    vat_amount: 15,
    tax_total: 15,
    grand_total: 125,
    lines: [{
      name_ar: "قهوة",
      quantity: 1,
      line_total: 115,
      tax_snapshot: {
        category_code: "S",
        rate: 15,
        reason_code: null,
        reason_text: null,
        taxable_base: 100,
        vat_amount: 15,
        gross_total: 115,
      },
    }],
    tax_breakdown: {
      breakdown: [
        {
          category_code: "S",
          rate: 15,
          reason_code: null,
          reason_text: null,
          taxable_base: 100,
          vat_amount: 15,
          gross_total: 115,
        },
        {
          category_code: "Z",
          rate: 0,
          reason_code: "VATEX-SA-32",
          reason_text: "Export of goods",
          taxable_base: 10,
          vat_amount: 0,
          gross_total: 10,
        },
      ],
    },
  });
  assert.deepEqual(doc.lines.map((line) => line.vatCategory), ["S", "Z"]);
  assert.deepEqual(doc.exemptions.Z, {
    code: "VATEX-SA-32",
    reason: "Export of goods",
  });
});
for (const bad of [
  { test_only: true },
  { vat_amount: null },
  { grand_total: " " },
  { vat_amount: true },
  { vat_amount: 116 },
  { grand_total: 115.001 },
  { currency_code: "USD" },
  { tax_rate: 0 },
  { seller: {} },
  { invoice_type: "standard" },
  { taxable_base: 99 },
  { subtotal: 106 },
  { lines: [] },
  { issued_at: "invalid" },
]) {
  test("reject " + JSON.stringify(bad), () => assert.throws(() => build(bad)));
}
test("notes need a reason and consistent VAT", () => {
  const note = {
    adjustment_type: "credit_note",
    currency_code: "SAR",
    amount: 11.5,
    vat_amount: 1.5,
    issued_at: s.issued_at,
    adjustment_number: "CN1",
    reason: "تصحيح",
  };
  assert.equal(build({}, note).corrects.number, "TEST-1");
  assert.throws(() => build({}, { ...note, reason: "" }));
  assert.throws(() => build({}, { ...note, vat_amount: 1 }));
});
test("mixed-category credit notes preserve original categories and reconcile VAT", () => {
  const note = {
    adjustment_type: "credit_note",
    currency_code: "SAR",
    amount: 22,
    vat_amount: 1.53,
    issued_at: s.issued_at,
    adjustment_number: "CN-MIXED-1",
    reason: "Partial refund",
  };
  const doc = build({
    tax_breakdown: {
      breakdown: [
        {
          category_code: "S",
          rate: 15,
          reason_code: null,
          reason_text: null,
          taxable_base: 10.23,
          vat_amount: 1.53,
          gross_total: 11.76,
        },
        {
          category_code: "Z",
          rate: 0,
          reason_code: "VATEX-SA-32",
          reason_text: "Export of goods",
          taxable_base: 10.24,
          vat_amount: 0,
          gross_total: 10.24,
        },
      ],
    },
  }, note);
  assert.deepEqual(doc.lines.map((line) => line.vatCategory), ["S", "Z"]);
  assert.equal(doc.vatTotal, 153);
  assert.equal(doc.grandTotal, 2200);
  assert.deepEqual(doc.exemptions.Z, {
    code: "VATEX-SA-32",
    reason: "Export of goods",
  });
});
import { preflight } from "./profile.mjs";
test("simulation CSR preflight validates seller and device without transmitting", () => {
  const csr = {
    organizationUnit: "Riyadh",
    commonName: "Test Unit",
    location: "Riyadh",
    industry: "Coffee",
    serialNumber: "1-Test|2-1.0|3-123",
    invoiceType: "1100",
  };
  const p = { seller, csr };
  assert.equal(preflight(p, "simulation").csr.vatNumber, seller.vatNumber);
  assert.throws(() =>
    preflight({ ...p, csr: { ...csr, serialNumber: "" } }, "simulation"),
  );
  assert.throws(() =>
    preflight(
      {
        ...p,
        seller: { ...seller, address: { ...seller.address, street: "" } },
      },
      "simulation",
    ),
  );
});
