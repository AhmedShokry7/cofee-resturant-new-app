// Run with deno run supabase/tests/invoice_qr_audit.ts. No network or database.
import {
  buildZatcaPhaseOneQrPayload,
  validateInvoiceSnapshot,
} from "../functions/invoice-documents/contract.ts";

const invoice = {
  seller: {
    legal_name: "مقهى تجريبي",
    vat_number: "310000000000003",
    address_ar: "الرياض",
  },
  issued_at: "2026-11-01T13:00:00+03:00",
  currency_code: "SAR",
  lines: [{ name_ar: "قهوة", quantity: 1, total: 115 }],
  grand_total: 115,
  vat_amount: 15,
};

function encode(change: Record<string, unknown>) {
  const snapshot = { ...invoice, ...change };
  validateInvoiceSnapshot(snapshot, "simplified");
  return buildZatcaPhaseOneQrPayload(snapshot);
}

const bytes = Uint8Array.from(atob(encode({})), (c) => c.charCodeAt(0));
let cursor = 0;
let tag = 0;
for (
  const expected of [
    invoice.seller.legal_name,
    invoice.seller.vat_number,
    "2026-11-01T10:00:00Z",
    "115.00",
    "15.00",
  ]
) {
  if (bytes[cursor++] !== ++tag) throw new Error("Unexpected TLV tag");
  const size = bytes[cursor++];
  const value = new TextDecoder().decode(bytes.slice(cursor, cursor + size));
  if (value !== expected) throw new Error("Wrong value for tag " + tag);
  cursor += size;
}
console.log("PASS Arabic TLV, UTC and totals");

const cases = {
  missingVAT: { vat_amount: undefined },
  negativeVAT: { vat_amount: -1 },
  nullVAT: { vat_amount: null },
  blankTotal: { grand_total: " " },
  booleanVAT: { vat_amount: true },
  excessiveVAT: { vat_amount: 116 },
  invalidDate: { issued_at: "invalid" },
  missingAddress: { seller: { ...invoice.seller, address_ar: "" } },
};
for (const [name, change] of Object.entries(cases)) {
  try {
    encode(change);
    console.error("FAIL accepted", name);
    Deno.exitCode = 1;
  } catch (error) {
    if (
      !(error instanceof Error) || ![
        "invalid_invoice_amount",
        "seller_tax_configuration_missing",
        "seller_address_missing",
      ].includes(error.message)
    ) throw error;
    console.log("PASS rejected", name);
  }
}
