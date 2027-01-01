import {
  buildZatcaPhaseOneQrPayload,
  expectedAdjustmentObjectPath,
  expectedObjectPath,
  expectedXmlObjectPath,
  isInvoiceId,
  validateInvoiceSnapshot,
} from "./contract.ts";
import { handleRequest, renderInvoice } from "./index.ts";

function assertEquals(actual: unknown, expected: unknown): void {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `Expected ${JSON.stringify(expected)}, got ${JSON.stringify(actual)}`,
    );
  }
}

function assertThrows(action: () => unknown, message: string): void {
  try {
    action();
  } catch (error) {
    if (error instanceof Error && error.message.includes(message)) return;
    throw error;
  }
  throw new Error(`Expected error containing ${message}`);
}

Deno.test("document paths are deterministic and bound to invoice snapshot identity", () => {
  const id = "123e4567-e89b-42d3-a456-426614174000";
  const hash = "a".repeat(64);
  assertEquals(
    expectedObjectPath(id, hash),
    `invoices/${id}/${hash}-pdfa3.pdf`,
  );
  assertEquals(expectedXmlObjectPath(id, hash), `invoices/${id}/${hash}.xml`);
  assertEquals(
    expectedXmlObjectPath(id, hash, true),
    `adjustments/${id}/${hash}.xml`,
  );
  assertEquals(
    expectedAdjustmentObjectPath(id, hash),
    `adjustments/${id}/${hash}-pdfa3.pdf`,
  );
  assertThrows(
    () => expectedObjectPath("../other", hash),
    "invalid_invoice_identity",
  );
  assertThrows(() => expectedObjectPath(id, "bad"), "invalid_invoice_identity");
  assertThrows(
    () => expectedAdjustmentObjectPath(id, "bad"),
    "invalid_invoice_identity",
  );
  assertEquals(isInvoiceId("../../another-invoice"), false);
});

Deno.test("registered invoices fail closed when seller legal or VAT data is missing", () => {
  const snapshot = {
    seller: {
      legal_name: "Cafe",
      vat_number: "310000000000003",
      address_en: "Riyadh",
    },
    issued_at: "2026-11-01T10:00:00Z",
    currency_code: "SAR",
    grand_total: 10,
    vat_amount: 1.30,
    lines: [{ name_ar: "قهوة", quantity: 1, unit_price: 10, line_total: 10 }],
  };
  validateInvoiceSnapshot(snapshot, "simplified");
  assertThrows(
    () =>
      validateInvoiceSnapshot(
        { ...snapshot, seller: { legal_name: "Cafe" } },
        "simplified",
      ),
    "seller_tax_configuration_missing",
  );
  assertThrows(
    () => validateInvoiceSnapshot({ ...snapshot, lines: [] }, "simplified"),
    "invoice_line_name_missing",
  );
  assertThrows(
    () =>
      validateInvoiceSnapshot({
        ...snapshot,
        seller: { legal_name: "Cafe", vat_number: "123", address_en: "Riyadh" },
      }, "simplified"),
    "seller_vat_number_invalid",
  );
  assertThrows(
    () =>
      validateInvoiceSnapshot({
        ...snapshot,
        seller: { legal_name: "Cafe", vat_number: "310000000000003" },
      }, "simplified"),
    "seller_address_missing",
  );
  validateInvoiceSnapshot(
    { ...snapshot, seller: { name_ar: "مقهى" } },
    "receipt",
  );
});

Deno.test("simplified invoice QR uses ZATCA Phase 1 five-tag TLV values", () => {
  const snapshot = {
    seller: {
      legal_name: "مقهى",
      vat_number: "310000000000003",
      address_ar: "الرياض",
    },
    issued_at: "2026-11-01T10:00:01.456Z",
    grand_total: 115,
    vat_amount: 15,
  };
  const bytes = Uint8Array.from(
    atob(buildZatcaPhaseOneQrPayload(snapshot)),
    (character) => character.charCodeAt(0),
  );
  const fields: string[] = [];
  let offset = 0;
  while (offset < bytes.length) {
    const tag = bytes[offset++];
    const length = bytes[offset++];
    if (tag !== fields.length + 1) throw new Error(`Unexpected QR tag ${tag}`);
    fields.push(new TextDecoder().decode(bytes.slice(offset, offset + length)));
    offset += length;
  }
  assertEquals(fields, [
    "مقهى",
    "310000000000003",
    "2026-11-01T10:00:01Z",
    "115.00",
    "15.00",
  ]);
});

Deno.test("test invoice QR is structure-only and uses no legal VAT identifier", () => {
  const snapshot = {
    test_only: true,
    test_run_id: "b105bd82-18df-4e6a-9b10-306d5ed5e1bc",
    test_qr_structure_only: true,
    document_watermark: "TEST ONLY — NOT A TAX INVOICE",
    seller: {
      seller_label: "TEST ONLY — NOT A LEGAL SELLER",
      address_label: "TEST ONLY — NOT A REAL ADDRESS",
      tax_identity_status: "not_a_legal_registration",
    },
    issued_at: "2026-11-24T10:00:01.456Z",
    grand_total: 115,
    vat_amount: 15,
    currency_code: "SAR",
    lines: [{
      name_en: "Test item",
      quantity: 1,
      unit_price: 100,
      line_total: 100,
    }],
  };
  validateInvoiceSnapshot(snapshot, "test_simplified");
  const bytes = Uint8Array.from(
    atob(buildZatcaPhaseOneQrPayload(snapshot)),
    (character) => character.charCodeAt(0),
  );
  const fields: string[] = [];
  let offset = 0;
  while (offset < bytes.length) {
    const tag = bytes[offset++];
    const length = bytes[offset++];
    if (tag !== fields.length + 1) throw new Error(`Unexpected QR tag ${tag}`);
    fields.push(new TextDecoder().decode(bytes.slice(offset, offset + length)));
    offset += length;
  }
  assertEquals(fields, [
    "TEST ONLY — NOT A LEGAL SELLER",
    "TEST ONLY — NOT A LEGAL VAT NUMBER",
    "2026-11-24T10:00:01Z",
    "115.00",
    "15.00",
  ]);
  assertThrows(
    () =>
      validateInvoiceSnapshot(
        { ...snapshot, test_qr_structure_only: false },
        "test_simplified",
      ),
    "invalid_test_invoice_snapshot",
  );
});

Deno.test("adjustment PDF uses its immutable note identity and private archive", async () => {
  const id = "123e4567-e89b-42d3-a456-426614174111";
  const hash = "b".repeat(64);
  const snapshot = {
    seller: {
      legal_name: "Synthetic Coffee Company",
      vat_number: "310122393500003",
      address_ar: "الرياض",
    },
    issued_at: "2026-12-31T08:00:00Z",
    currency_code: "SAR",
    original_invoice_number: "INV-TEST-1",
    subtotal: 10,
    discount_total: 0,
    delivery_fee: 0,
    taxable_base: 10,
    tax_rate: 15,
    vat_amount: 1.5,
    grand_total: 11.5,
    lines: [{
      name_ar: "تصحيح سعر",
      name_en: "Price correction",
      quantity: 1,
      unit_price: 10,
      line_total: 10,
      discount: 0,
    }],
  };
  const context = {
    document_id: id,
    adjustment_id: id,
    document_type: "debit_note",
    invoice_id: "123e4567-e89b-42d3-a456-426614174222",
    invoice_number: "DN-TEST-1",
    original_invoice_number: "INV-TEST-1",
    invoice_type: "simplified",
    issued_at: snapshot.issued_at,
    snapshot_sha256: hash,
    phase2_required: true,
    phase2_test: true,
    phase2_qr: "synthetic-signed-qr",
    phase2_xml: '<?xml version="1.0"?><Invoice><ID>DN-TEST-1</ID></Invoice>',
    snapshot,
  };
  const directPdf = await renderInvoice(context);
  assertEquals(
    new TextDecoder().decode(directPdf.slice(0, 8)).startsWith("%PDF-1.7"),
    true,
  );
  const uploaded: Uint8Array[] = [];
  const paths: string[] = [];
  const syntheticEnv = {
    SUPABASE_URL: "https://rvmrcmxktkfjaknohopv.supabase.co",
    SUPABASE_PUBLISHABLE_KEY: "synthetic-publishable-key",
    SUPABASE_SERVICE_ROLE_KEY: "synthetic-service-role-key",
  };
  const previous = new Map(
    Object.keys(syntheticEnv).map((key) => [key, Deno.env.get(key)]),
  );
  for (const [key, value] of Object.entries(syntheticEnv)) {
    Deno.env.set(key, value);
  }
  const fetcher: typeof fetch = async (input, init = {}) => {
    const url = new URL(input instanceof Request ? input.url : String(input));
    paths.push(url.pathname);
    if (url.pathname === "/auth/v1/user") {
      return Response.json({ id: "synthetic-admin" });
    }
    if (url.pathname.endsWith("/rpc/invoice_adjustment_document_access")) {
      return Response.json(context);
    }
    if (url.pathname.endsWith("/rpc/record_invoice_document_delivery")) {
      const body = JSON.parse(String(init.body));
      if (
        body.p_intent !== "view" || body.p_artifact !== "pdfa3_xml" ||
        body.p_expires_at == null
      ) {
        throw new Error("buyer document access was not audited with expiry");
      }
      return Response.json({
        id: "synthetic-delivery-event",
        outcome: "authorized",
      });
    }
    if (url.pathname.endsWith("/rpc/invoice_document_delivery_history")) {
      return Response.json([{
        id: "synthetic-delivery-event",
        intent: "view",
        outcome: "authorized",
      }]);
    }
    if (
      url.pathname.endsWith("/rpc/claim_invoice_adjustment_document_generation")
    ) {
      return Response.json({
        ...context,
        status: "claimed",
        object_path: `adjustments/${id}/${hash}-pdfa3.pdf`,
      });
    }
    if (
      url.pathname.endsWith(
        "/rpc/complete_invoice_adjustment_document_generation",
      )
    ) {
      return new Response(null, { status: 204 });
    }
    if (url.pathname.includes("/storage/v1/object/sign/")) {
      return Response.json({
        signedURL:
          `https://rvmrcmxktkfjaknohopv.supabase.co${url.pathname}?token=synthetic`,
      });
    }
    if (url.pathname.includes("/storage/v1/object/invoice-documents/")) {
      const body = init.body;
      if (body instanceof ArrayBuffer) uploaded.push(new Uint8Array(body));
      else if (body instanceof Uint8Array) uploaded.push(body);
      return new Response(null, { status: 201 });
    }
    return new Response("not found", { status: 404 });
  };
  try {
    const result = await handleRequest(
      new Request("https://edge.test", {
        method: "POST",
        headers: { Authorization: "Bearer synthetic-user-session" },
        body: JSON.stringify({ adjustment_id: id }),
      }),
      fetcher,
    );
    if (result.status !== 200) {
      throw new Error(
        `Expected 200, got ${result.status}: ${await result.text()}`,
      );
    }
    const body = await result.json();
    assertEquals(body.status, "ready");
    assertEquals(uploaded.length, 2);
    const pdf = uploaded.find((bytes) =>
      new TextDecoder().decode(bytes.slice(0, 5)) === "%PDF-"
    );
    const xml = uploaded.find((bytes) =>
      new TextDecoder().decode(bytes.slice(0, 5)) !== "%PDF-"
    );
    if (!pdf || !xml) throw new Error("expected archived PDF and XML");
    assertEquals(new TextDecoder().decode(xml), context.phase2_xml);
    const decodedPdf = new TextDecoder().decode(pdf);
    assertEquals(
      new TextDecoder().decode(pdf.slice(0, 8)).startsWith("%PDF-1.7"),
      true,
    );
    assertEquals(
      decodedPdf.includes("/EmbeddedFiles <<") &&
        decodedPdf.includes("/AFRelationship /Alternative"),
      true,
    );
    assertEquals(
      paths.some((path) =>
        path.endsWith("/rpc/complete_invoice_adjustment_document_generation")
      ),
      true,
    );
    assertEquals(
      body.signed_url.includes(`/adjustments/${id}/${hash}-pdfa3.pdf`),
      true,
    );
    assertEquals(
      body.xml_signed_url.includes(`/adjustments/${id}/${hash}.xml`),
      true,
    );
    assertEquals(body.delivery.outcome, "authorized");
    assertEquals(body.expires_in, 300);
    assertEquals(body.history.length, 1);
  } finally {
    for (const [key, value] of previous) {
      if (value === undefined) Deno.env.delete(key);
      else Deno.env.set(key, value);
    }
  }
});
