// Server-only generation and short-lived download signing for immutable invoice
// snapshots. Clients never submit a Storage path or PDF body.
import PDFDocument from "npm:pdfkit@0.21.0";
import { Buffer } from "node:buffer";
import QRCode from "npm:qrcode@1.5.4";
import { render as shapeAndReorderRtl } from "npm:bidi-shaper@0.1.2";
import regularArabicFontBase64 from "./assets/arabic_regular_font.ts";
import boldArabicFontBase64 from "./assets/arabic_bold_font.ts";
import {
  buildZatcaPhaseOneQrPayload,
  expectedAdjustmentObjectPath,
  expectedObjectPath,
  expectedXmlObjectPath,
  HASH_RE,
  isInvoiceId,
  UUID_RE,
  validateInvoiceSnapshot,
} from "./contract.ts";
import { isAuthorizedSupabaseProjectUrl } from "../_shared/supabase_project.ts";

const BUCKET = "invoice-documents";
const URL_TTL_SECONDS = 300;
const MAX_PDF_BYTES = 10 * 1024 * 1024;
const DOCUMENT_INTENTS = new Set([
  "view",
  "download",
  "share",
  "print",
  "mock_send",
  "history",
]);

type Json = Record<string, any>;
type Fetcher = typeof fetch;

function nonEmpty(value: unknown): boolean {
  return typeof value === "string" && value.trim().length > 0;
}

function env(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`missing_configuration_${name}`);
  return value;
}

function publicApiKey(): string {
  const direct = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ??
    Deno.env.get("SUPABASE_ANON_KEY");
  if (direct) return direct;
  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ?? "{}");
    return typeof keys.default === "string" ? keys.default : "";
  } catch {
    return "";
  }
}

function serviceRoleKey(): string {
  const direct = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (direct) return direct;
  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
    if (typeof keys.default === "string" && keys.default.length > 0) {
      return keys.default;
    }
  } catch {
    // The legacy environment variable is checked above; fail closed below.
  }
  throw new Error("missing_configuration_SUPABASE_SERVICE_ROLE_KEY");
}

async function rest(
  path: string,
  init: RequestInit = {},
  fetcher: Fetcher = fetch,
): Promise<any> {
  const response = await fetcher(`${env("SUPABASE_URL")}/rest/v1${path}`, {
    ...init,
    headers: {
      apikey: serviceRoleKey(),
      Authorization: `Bearer ${serviceRoleKey()}`,
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
  });
  const body = await response.text();
  if (!response.ok) throw new Error(`database_${response.status}`);
  return body ? JSON.parse(body) : null;
}

async function authorize(
  req: Request,
  documentId: string,
  adjustment: boolean,
  fetcher: Fetcher,
): Promise<Json> {
  const apiKey = publicApiKey();
  if (!apiKey) {
    throw new Error("missing_configuration_SUPABASE_PUBLISHABLE_KEY");
  }
  const token = req.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)
    ?.[1];
  if (!token) throw new Error("unauthorized");
  const auth = await fetcher(`${env("SUPABASE_URL")}/auth/v1/user`, {
    headers: { apikey: apiKey, Authorization: `Bearer ${token}` },
  });
  if (!auth.ok) throw new Error("unauthorized");
  const response = await fetcher(
    `${env("SUPABASE_URL")}/rest/v1/rpc/${
      adjustment
        ? "invoice_adjustment_document_access"
        : "invoice_document_access"
    }`,
    {
      method: "POST",
      headers: {
        apikey: apiKey,
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(
        adjustment
          ? { p_adjustment_id: documentId }
          : { p_invoice_id: documentId },
      ),
    },
  );
  const result = await response.json().catch(() => null);
  if (
    response.status === 404 || result?.code === "P0002" ||
    result?.message === "invoice not found" ||
    result?.message === "invoice adjustment not found"
  ) {
    throw new Error("invoice_not_found");
  }
  if (!response.ok) {
    if (response.status === 401 || response.status === 403) {
      throw new Error("forbidden");
    }
    throw new Error("authorization_check_failed");
  }
  return result;
}

async function claim(
  documentId: string,
  adjustment: boolean,
  fetcher: Fetcher,
): Promise<Json> {
  const result = await rest(
    adjustment
      ? "/rpc/claim_invoice_adjustment_document_generation"
      : "/rpc/claim_invoice_document_generation",
    {
      method: "POST",
      body: JSON.stringify(
        adjustment
          ? { p_adjustment_id: documentId }
          : { p_invoice_id: documentId },
      ),
    },
    fetcher,
  );
  return result as Json;
}

async function recordDelivery(
  req: Request,
  documentId: string,
  adjustment: boolean,
  intent: string,
  artifact: string,
  fetcher: Fetcher,
  expiresAt: string | null = null,
  recipient: string | null = null,
  retryOf: string | null = null,
  requestId: string = crypto.randomUUID(),
): Promise<Json> {
  const apiKey = publicApiKey();
  const token = req.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)
    ?.[1];
  if (!apiKey || !token) throw new Error("unauthorized");
  const response = await fetcher(
    `${env("SUPABASE_URL")}/rest/v1/rpc/record_invoice_document_delivery`,
    {
      method: "POST",
      headers: {
        apikey: apiKey,
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_invoice_id: adjustment ? null : documentId,
        p_adjustment_id: adjustment ? documentId : null,
        p_intent: intent,
        p_artifact: artifact,
        p_request_id: requestId,
        p_expires_at: expiresAt,
        p_recipient: recipient,
        p_retry_of: retryOf,
      }),
    },
  );
  const result = await response.json().catch(() => null);
  if (!response.ok || !result || typeof result !== "object") {
    throw new Error("delivery_audit_unavailable");
  }
  return result as Json;
}

async function deliveryHistory(
  req: Request,
  documentId: string,
  adjustment: boolean,
  fetcher: Fetcher,
): Promise<unknown[]> {
  const apiKey = publicApiKey();
  const token = req.headers.get("Authorization")?.match(/^Bearer\s+(.+)$/i)
    ?.[1];
  if (!apiKey || !token) throw new Error("unauthorized");
  const response = await fetcher(
    `${env("SUPABASE_URL")}/rest/v1/rpc/invoice_document_delivery_history`,
    {
      method: "POST",
      headers: {
        apikey: apiKey,
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        p_invoice_id: adjustment ? null : documentId,
        p_adjustment_id: adjustment ? documentId : null,
        p_limit: 25,
      }),
    },
  );
  const result = await response.json().catch(() => null);
  if (!response.ok || !Array.isArray(result)) {
    throw new Error("delivery_history_unavailable");
  }
  return result;
}

async function sign(path: string, fetcher: Fetcher): Promise<string> {
  if (
    !/^(invoices|adjustments)\/[0-9a-f-]{36}\/[0-9a-f]{64}(?:-pdfa3)?\.(?:pdf|xml)$/i
      .test(path)
  ) {
    throw new Error("invalid_stored_document_path");
  }
  const response = await fetcher(
    `${env("SUPABASE_URL")}/storage/v1/object/sign/${BUCKET}/${
      path.split("/").map(encodeURIComponent).join("/")
    }`,
    {
      method: "POST",
      headers: {
        apikey: serviceRoleKey(),
        Authorization: `Bearer ${serviceRoleKey()}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ expiresIn: URL_TTL_SECONDS }),
    },
  );
  if (!response.ok) throw new Error("document_signing_failed");
  const data = await response.json();
  const signed = data.signedURL ?? data.signedUrl;
  if (typeof signed !== "string") throw new Error("document_signing_failed");
  const normalized = signed.startsWith("/object/sign/")
    ? `/storage/v1${signed}`
    : signed;
  const projectUrl = new URL(env("SUPABASE_URL"));
  const url = new URL(normalized, projectUrl);
  if (
    url.host !== projectUrl.host ||
    !url.pathname.startsWith("/storage/v1/object/sign/")
  ) {
    throw new Error("document_signing_failed");
  }
  return url.toString();
}

async function uploadXml(
  path: string,
  xml: string,
  fetcher: Fetcher,
): Promise<void> {
  if (
    !/^(invoices|adjustments)\/[0-9a-f-]{36}\/[0-9a-f]{64}\.xml$/i.test(path) ||
    xml.length === 0 || xml.length > MAX_PDF_BYTES || xml.includes("\u0000")
  ) throw new Error("invalid_invoice_xml_archive");
  const bytes = new TextEncoder().encode(xml);
  const url = `${env("SUPABASE_URL")}/storage/v1/object/${BUCKET}/${
    path.split("/").map(encodeURIComponent).join("/")
  }`;
  const response = await fetcher(url, {
    method: "POST",
    headers: {
      apikey: serviceRoleKey(),
      Authorization: `Bearer ${serviceRoleKey()}`,
      "Content-Type": "application/xml",
      "x-upsert": "false",
      "cache-control": "private, max-age=0, no-store",
    },
    body: copyBytesToArrayBuffer(bytes),
  });
  if (response.ok) return;
  if (response.status === 409) {
    const existing = await fetcher(url, {
      headers: {
        apikey: serviceRoleKey(),
        Authorization: `Bearer ${serviceRoleKey()}`,
      },
    });
    if (!existing.ok) throw new Error("existing_invoice_xml_unavailable");
    const archived = new Uint8Array(await existing.arrayBuffer());
    if (
      archived.length !== bytes.length ||
      await sha256(archived) !== await sha256(bytes)
    ) throw new Error("invoice_xml_archive_integrity_failed");
    return;
  }
  throw new Error("invoice_xml_archive_failed");
}

async function upload(
  path: string,
  bytes: Uint8Array,
  fetcher: Fetcher,
): Promise<Uint8Array> {
  if (
    bytes.length === 0 || bytes.length > MAX_PDF_BYTES ||
    new TextDecoder().decode(bytes.slice(0, 5)) !== "%PDF-"
  ) {
    throw new Error("invalid_generated_pdf");
  }
  const url = `${env("SUPABASE_URL")}/storage/v1/object/${BUCKET}/${
    path.split("/").map(encodeURIComponent).join("/")
  }`;
  const response = await fetcher(url, {
    method: "POST",
    headers: {
      apikey: serviceRoleKey(),
      Authorization: `Bearer ${serviceRoleKey()}`,
      "Content-Type": "application/pdf",
      "x-upsert": "false",
      "cache-control": "private, max-age=0, no-store",
    },
    body: copyBytesToArrayBuffer(bytes),
  });
  if (response.ok) return bytes;
  // A prior attempt may have uploaded before failing to persist metadata. The
  // deterministic path is immutable: reuse that server-created object.
  if (response.status === 409) {
    const existing = await fetcher(url, {
      headers: {
        apikey: serviceRoleKey(),
        Authorization: `Bearer ${serviceRoleKey()}`,
      },
    });
    if (!existing.ok) throw new Error("existing_document_unavailable");
    const existingBytes = new Uint8Array(await existing.arrayBuffer());
    if (
      existingBytes.length === 0 || existingBytes.length > MAX_PDF_BYTES ||
      new TextDecoder().decode(existingBytes.slice(0, 5)) !== "%PDF-"
    ) {
      throw new Error("invalid_existing_document");
    }
    // The deterministic path is write-once. If a prior request uploaded the
    // PDF before crashing, persist metadata for that exact object rather than
    // replacing it with potentially different PDF metadata bytes.
    return existingBytes;
  }
  throw new Error("document_upload_failed");
}

async function verifyStoredObject(
  path: string,
  expectedHash: string,
  expectedLength: number,
  fetcher: Fetcher,
): Promise<void> {
  if (
    !HASH_RE.test(expectedHash) || expectedLength < 1 ||
    expectedLength > MAX_PDF_BYTES
  ) {
    throw new Error("invalid_document_metadata");
  }
  const url = `${env("SUPABASE_URL")}/storage/v1/object/${BUCKET}/${
    path.split("/").map(encodeURIComponent).join("/")
  }`;
  const stored = await fetcher(url, {
    headers: {
      apikey: serviceRoleKey(),
      Authorization: `Bearer ${serviceRoleKey()}`,
    },
  });
  if (!stored.ok) throw new Error("stored_document_unavailable");
  const bytes = new Uint8Array(await stored.arrayBuffer());
  if (
    bytes.length !== expectedLength ||
    new TextDecoder().decode(bytes.slice(0, 5)) !== "%PDF-" ||
    await sha256(bytes) !== expectedHash
  ) throw new Error("stored_document_integrity_failed");
}

export async function renderInvoice(invoice: Json): Promise<Uint8Array> {
  const snapshot = invoice.snapshot as Json;
  validateInvoiceSnapshot(snapshot, invoice.invoice_type);
  const readFont = (encoded: string): Uint8Array => {
    const binary = atob(encoded.trim());
    return Uint8Array.from(binary, (character) => character.charCodeAt(0));
  };
  const regular = readFont(regularArabicFontBase64);
  const bold = readFont(boldArabicFontBase64);
  const doc: any = new (PDFDocument as any)({
    size: "A4",
    margin: 42,
    compress: true,
    subset: "PDF/A-3b",
    pdfVersion: "1.7",
    info: {
      Title: `Invoice ${invoice.invoice_number}`,
      Subject: "Invoice generated from the issued financial snapshot",
      CreationDate: new Date(snapshot.issued_at),
      ModDate: new Date(snapshot.issued_at),
    },
  });
  const chunks: Uint8Array[] = [];
  const complete = new Promise<Uint8Array>((resolve, reject) => {
    doc.on("data", (chunk: Uint8Array) => chunks.push(new Uint8Array(chunk)));
    doc.on("end", () => {
      const total = chunks.reduce((sum, chunk) => sum + chunk.length, 0);
      const result = new Uint8Array(total);
      let offset = 0;
      for (const chunk of chunks) {
        result.set(chunk, offset);
        offset += chunk.length;
      }
      resolve(result);
    });
    doc.on("error", reject);
  });
  doc.registerFont("Arabic", regular);
  doc.registerFont("ArabicBold", bold);
  const testOnly = invoice.invoice_type === "test_simplified";
  const noteTitle = invoice.document_type === "credit_note"
    ? "إشعار دائن / Credit Note"
    : invoice.document_type === "debit_note"
    ? "إشعار مدين / Debit Note"
    : null;
  doc.font("ArabicBold").fontSize(20).text(
    shapeAndReorderRtl(
      noteTitle ??
        (testOnly
          ? "فاتورة اختبار / Test Invoice"
          : invoice.invoice_type === "receipt"
          ? "إيصال / Receipt"
          : invoice.invoice_type === "simplified"
          ? "فاتورة ضريبية مبسطة / Simplified Tax Invoice"
          : "فاتورة ضريبية / Tax Invoice"),
    ),
    { align: "center", features: [] },
  );
  if (testOnly || invoice.phase2_test) {
    doc.moveDown(0.2);
    doc.font("ArabicBold").fontSize(18).fillColor("#b00020").text(
      "TEST ONLY — NOT A TAX INVOICE",
      { align: "center", features: [] },
    );
    doc.fillColor("#000000");
  }
  doc.moveDown(0.7);
  const seller = snapshot.seller ?? {};
  const buyer = snapshot.buyer ?? {};
  const header: [string, unknown][] = [
    ["رقم المستند / Document number", invoice.invoice_number],
    ["التاريخ / Issue date", snapshot.issued_at],
    [
      "البائع / Seller",
      testOnly
        ? seller.seller_label
        : seller.legal_name || seller.name_ar || seller.name_en,
    ],
    ...(testOnly ? [] : [
      ["الرقم الضريبي / VAT number", seller.vat_number] as [string, unknown],
    ]),
    [
      "العنوان / Address",
      testOnly
        ? seller.address_label
        : seller.address_ar ?? seller.address_en ?? seller.address,
    ],
    ["العميل / Buyer", buyer.name],
    [
      "مرجع الفاتورة الأصلية / Original invoice",
      snapshot.original_invoice_number,
    ],
    ["الرقم الضريبي للمشتري / Buyer VAT", buyer.vatNumber],
    [
      "عنوان المشتري / Buyer address",
      buyer.address && typeof buyer.address === "object"
        ? [
          buyer.address.street,
          buyer.address.buildingNumber,
          buyer.address.district,
          buyer.address.city,
          buyer.address.postalCode,
          buyer.address.country,
        ].filter(Boolean).join("، ")
        : buyer.address,
    ],
    ["البريد / Email", buyer.email],
  ];
  for (const [label, value] of header) {
    if (nonEmpty(value)) writeLine(doc, `${label}: ${String(value)}`, true);
  }
  if (
    invoice.phase2_required || invoice.invoice_type === "simplified" || testOnly
  ) {
    const payload = invoice.phase2_required
      ? invoice.phase2_qr
      : buildZatcaPhaseOneQrPayload(snapshot);
    const qrBytes = await (QRCode as any).toBuffer(payload, {
      type: "png",
      errorCorrectionLevel: "M",
      margin: 1,
      width: 160,
    });
    const qrTop = doc.y;
    doc.image(qrBytes, doc.page.margins.left, qrTop, { width: 88 });
    doc.y = qrTop + 96;
  }
  doc.moveDown(0.5);
  doc.font("ArabicBold").fontSize(11).text("الأصناف / Items", {
    align: "right",
  });
  doc.moveDown(0.25);
  for (const line of snapshot.lines as Json[]) {
    const names = [line.name_ar, line.name_en].filter(nonEmpty);
    const title = [...new Set(names)].join(" / ") || line.sku || "";
    const opts = Array.isArray(line.options)
      ? line.options.map((option: Json) =>
        [...new Set([option.name_ar, option.name_en].filter(nonEmpty))].join(
          " / ",
        )
      )
        .filter(Boolean).join("، ")
      : "";
    const detail = `${title}${opts ? ` (${opts})` : ""} — ${line.quantity} × ${
      money(line.unit_price, snapshot.currency_code)
    } = ${money(line.line_total, snapshot.currency_code)}`;
    writeLine(doc, detail, false);
    if (Number(line.discount ?? 0) > 0) {
      writeLine(
        doc,
        `خصم / Discount: ${money(line.discount, snapshot.currency_code)}`,
        false,
      );
    }
  }
  doc.moveDown(0.5);
  const totals: [string, unknown][] = [
    ["المجموع / Subtotal", snapshot.subtotal],
    ["الخصم / Discount", snapshot.discount_total],
    ["رسوم التوصيل / Delivery", snapshot.delivery_fee],
    ["الوعاء الضريبي / Taxable base", snapshot.taxable_base],
    [
      `ضريبة القيمة المضافة / VAT (${snapshot.tax_rate ?? 0}%)`,
      snapshot.vat_amount,
    ],
    ["الإجمالي / Total", snapshot.grand_total],
  ];
  for (const [label, value] of totals) {
    if (value !== null && value !== undefined) {
      writeLine(
        doc,
        `${label}: ${money(value, snapshot.currency_code)}`,
        label.startsWith("الإجمالي"),
      );
    }
  }
  const payments = Array.isArray(snapshot.payments)
    ? snapshot.payments as Json[]
    : [];
  if (payments.length) {
    doc.moveDown(0.5);
    doc.font("ArabicBold").fontSize(11).text("المدفوعات / Payments", {
      align: "right",
    });
    for (const payment of payments) {
      writeLine(
        doc,
        `${payment.provider ?? ""} ${payment.provider_reference ?? ""} — ${
          money(payment.amount, snapshot.currency_code)
        } (${payment.status ?? ""})`,
        false,
      );
    }
  }
  if (nonEmpty(invoice.phase2_xml)) {
    const name = invoice.document_type === "credit_note"
      ? "credit-note.xml"
      : invoice.document_type === "debit_note"
      ? "debit-note.xml"
      : "invoice.xml";
    doc.file(Buffer.from(new TextEncoder().encode(invoice.phase2_xml)), {
      name,
      type: "application/xml",
      description: "Authoritative ZATCA signed or cleared invoice XML",
      relationship: "Alternative",
    });
  }
  doc.end();
  const bytes = await complete;
  if (bytes.length > MAX_PDF_BYTES) throw new Error("generated_pdf_too_large");
  return bytes;
}

function writeLine(doc: any, text: string, bold: boolean): void {
  if (doc.y > 755) doc.addPage();
  doc.font(bold ? "ArabicBold" : "Arabic").fontSize(bold ? 11 : 9.5)
    .text(shapeAndReorderRtl(text), {
      align: "right",
      features: [],
      lineGap: 2,
    });
}

function stableJson(value: any): string {
  if (Array.isArray(value)) return `[${value.map(stableJson).join(",")}]`;
  if (value && typeof value === "object") {
    return `{${
      Object.keys(value).sort().map((key) =>
        `${JSON.stringify(key)}:${stableJson(value[key])}`
      ).join(",")
    }}`;
  }
  return JSON.stringify(value);
}

function money(value: unknown, currency: unknown): string {
  const parsed = Number(value ?? 0);
  if (!Number.isFinite(parsed)) throw new Error("invalid_invoice_amount");
  return `${parsed.toFixed(2)} ${String(currency ?? "")}`;
}

async function sha256(bytes: Uint8Array): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    copyBytesToArrayBuffer(bytes),
  );
  return Array.from(
    new Uint8Array(digest),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
}

function copyBytesToArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const buffer = new ArrayBuffer(bytes.byteLength);
  new Uint8Array(buffer).set(bytes);
  return buffer;
}

function response(body: Json, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

export async function handleRequest(
  req: Request,
  fetcher: Fetcher = fetch,
): Promise<Response> {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders() });
  }
  if (req.method !== "POST") {
    return response({ error: "method_not_allowed" }, 405);
  }
  if (!isAuthorizedSupabaseProjectUrl(Deno.env.get("SUPABASE_URL") ?? "")) {
    return response({ error: "unapproved_backend_project" }, 503);
  }
  try {
    const body = await req.json();
    const invoiceId = typeof body.invoice_id === "string"
      ? body.invoice_id
      : "";
    const adjustmentId = typeof body.adjustment_id === "string"
      ? body.adjustment_id
      : "";
    const adjustment = adjustmentId.length > 0;
    const documentId = adjustment ? adjustmentId : invoiceId;
    if (!isInvoiceId(documentId) || (invoiceId.length > 0 && adjustment)) {
      return response({ error: "invalid_invoice_id" }, 400);
    }
    const intent = typeof body.intent === "string" ? body.intent : "view";
    if (!DOCUMENT_INTENTS.has(intent)) {
      return response({ error: "invalid_document_intent" }, 400);
    }
    const requestedArtifact = typeof body.artifact === "string"
      ? body.artifact
      : "pdfa3_xml";
    if (!new Set(["pdfa3", "xml", "pdfa3_xml"]).has(requestedArtifact)) {
      return response({ error: "invalid_document_artifact" }, 400);
    }
    const suppliedRequestId = typeof body.request_id === "string"
      ? body.request_id
      : crypto.randomUUID();
    if (!UUID_RE.test(suppliedRequestId)) {
      return response({ error: "invalid_delivery_request_id" }, 400);
    }
    const authorized = await authorize(req, documentId, adjustment, fetcher);
    if (intent === "history") {
      return response({
        status: "ready",
        history: await deliveryHistory(req, documentId, adjustment, fetcher),
      });
    }
    if (authorized.phase2_required && !nonEmpty(authorized.phase2_qr)) {
      return response({ status: "generating", retry_after_seconds: 5 }, 202);
    }
    if (
      (authorized.invoice_type === "standard" || adjustment) &&
      !nonEmpty(authorized.phase2_xml)
    ) {
      return response({ status: "generating", retry_after_seconds: 5 }, 202);
    }
    if (
      (requestedArtifact === "xml" || requestedArtifact === "pdfa3_xml") &&
      !nonEmpty(authorized.phase2_xml) && authorized.phase2_required
    ) {
      return response({ status: "generating", retry_after_seconds: 5 }, 202);
    }
    if (requestedArtifact === "xml" && !nonEmpty(authorized.phase2_xml)) {
      return response({ error: "invoice_xml_unavailable" }, 409);
    }
    const claimed = await claim(documentId, adjustment, fetcher);
    if (claimed.status === "generating") {
      return response({ status: "generating", retry_after_seconds: 5 }, 202);
    }
    let path = claimed.object_path;
    if (claimed.status === "claimed") {
      try {
        const snapshot = claimed.snapshot as Json;
        if (stableJson(snapshot) !== stableJson(authorized.snapshot)) {
          throw new Error("invoice_snapshot_mismatch");
        }
        const invoice = { ...authorized, ...claimed };
        invoice.phase2_required = authorized.phase2_required;
        invoice.phase2_test = authorized.phase2_test;
        invoice.phase2_qr = authorized.phase2_qr;
        invoice.snapshot = snapshot;
        invoice.invoice_type = authorized.invoice_type;
        invoice.invoice_number = authorized.invoice_number;
        invoice.issued_at = authorized.issued_at;
        const claimedId = adjustment
          ? claimed.adjustment_id
          : claimed.invoice_id;
        if (
          !HASH_RE.test(claimed.snapshot_sha256) || !UUID_RE.test(claimedId)
        ) {
          throw new Error("invalid_invoice_identity");
        }
        const expected = adjustment
          ? expectedAdjustmentObjectPath(claimedId, claimed.snapshot_sha256)
          : expectedObjectPath(claimedId, claimed.snapshot_sha256);
        if (path !== expected) throw new Error("invalid_storage_path");
        const bytes = await upload(path, await renderInvoice(invoice), fetcher);
        await rest(
          adjustment
            ? "/rpc/complete_invoice_adjustment_document_generation"
            : "/rpc/complete_invoice_document_generation",
          {
            method: "POST",
            body: JSON.stringify(
              adjustment
                ? {
                  p_adjustment_id: adjustmentId,
                  p_object_path: path,
                  p_content_sha256: await sha256(bytes),
                  p_content_length: bytes.length,
                }
                : {
                  p_invoice_id: invoiceId,
                  p_object_path: path,
                  p_content_sha256: await sha256(bytes),
                  p_content_length: bytes.length,
                },
            ),
          },
          fetcher,
        );
      } catch (error) {
        const code =
          error instanceof Error && /^[a-z0-9_]{1,64}$/i.test(error.message)
            ? error.message
            : "generation_failed";
        try {
          await rest(
            adjustment
              ? "/rpc/fail_invoice_adjustment_document_generation"
              : "/rpc/fail_invoice_document_generation",
            {
              method: "POST",
              body: JSON.stringify(
                adjustment
                  ? {
                    p_adjustment_id: adjustmentId,
                    p_error_code: code,
                  }
                  : {
                    p_invoice_id: invoiceId,
                    p_error_code: code,
                  },
              ),
            },
            fetcher,
          );
        } catch { /* preserve the original safe failure response */ }
        return response({ error: code }, 503);
      }
    } else if (claimed.status !== "ready") {
      return response({ error: "document_unavailable" }, 503);
    } else {
      await verifyStoredObject(
        path,
        claimed.content_sha256,
        claimed.content_length,
        fetcher,
      );
    }
    if (nonEmpty(authorized.phase2_xml)) {
      const xmlPath = expectedXmlObjectPath(
        adjustment ? authorized.adjustment_id : authorized.invoice_id,
        authorized.snapshot_sha256,
        adjustment,
      );
      await uploadXml(xmlPath, authorized.phase2_xml, fetcher);
    }
    const expected = adjustment
      ? expectedAdjustmentObjectPath(
        authorized.adjustment_id,
        authorized.snapshot_sha256,
      )
      : expectedObjectPath(authorized.invoice_id, authorized.snapshot_sha256);
    if (path !== expected) {
      return response({ error: "document_unavailable" }, 503);
    }
    const hasXml = nonEmpty(authorized.phase2_xml);
    const artifact = requestedArtifact === "pdfa3_xml" && !hasXml
      ? "pdfa3"
      : requestedArtifact;
    if (intent === "mock_send") {
      const delivery = await recordDelivery(
        req,
        documentId,
        adjustment,
        intent,
        artifact,
        fetcher,
        null,
        typeof body.recipient === "string" ? body.recipient : null,
        typeof body.retry_of === "string" ? body.retry_of : null,
        suppliedRequestId,
      );
      return response({
        status: "mocked",
        provider: "mock",
        delivery,
        history: await deliveryHistory(req, documentId, adjustment, fetcher),
      });
    }
    const signedUrl = await sign(path, fetcher);
    const xmlSignedUrl = hasXml && requestedArtifact !== "pdfa3"
      ? await sign(
        expectedXmlObjectPath(
          adjustment ? authorized.adjustment_id : authorized.invoice_id,
          authorized.snapshot_sha256,
          adjustment,
        ),
        fetcher,
      )
      : null;
    const expiresAt = new Date(Date.now() + URL_TTL_SECONDS * 1000)
      .toISOString();
    const delivery = await recordDelivery(
      req,
      documentId,
      adjustment,
      intent,
      artifact,
      fetcher,
      expiresAt,
      null,
      null,
      suppliedRequestId,
    );
    const history = await deliveryHistory(req, documentId, adjustment, fetcher);
    return response({
      status: "ready",
      signed_url: signedUrl,
      ...(xmlSignedUrl ? { xml_signed_url: xmlSignedUrl } : {}),
      expires_in: URL_TTL_SECONDS,
      delivery,
      history,
    });
  } catch (error) {
    const message = error instanceof Error ? error.message : "request_failed";
    if (message === "unauthorized") return response({ error: message }, 401);
    if (message === "forbidden" || message === "invoice_not_found") {
      return response({ error: message }, 404);
    }
    if (
      new Set([
        "authorization_check_failed",
        "delivery_audit_unavailable",
        "delivery_history_unavailable",
        "document_signing_failed",
        "invoice_xml_archive_failed",
        "invoice_xml_archive_integrity_failed",
      ]).has(message)
    ) {
      return response({ error: message }, 503);
    }
    return response({
      error: /^[a-z0-9_]{1,64}$/i.test(message) ? message : "request_failed",
    }, 400);
  }
}

function corsHeaders(): HeadersInit {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers":
      "authorization, apikey, content-type, x-client-info, x-supabase-api-version",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Max-Age": "86400",
  };
}

if (import.meta.main) {
  Deno.serve(async (req) => {
    const result = await handleRequest(req);
    const headers = new Headers(result.headers);
    for (const [key, value] of Object.entries(corsHeaders())) {
      headers.set(key, value);
    }
    return new Response(result.body, { status: result.status, headers });
  });
}
