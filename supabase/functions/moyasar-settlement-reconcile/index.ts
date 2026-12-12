import { env, isRecord, moyasarApiRequest, serviceFetch } from "../_shared/moyasar.ts";

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const currency = /^[A-Z]{3}$/;
const lineTypes = new Set(["payment", "refund", "void", "fee", "platform_duties", "other_duties", "chargeback", "chargeback_penalty", "installment"]);

function equal(left: string, right: string): boolean {
  let diff = left.length ^ right.length;
  for (let i = 0; i < Math.max(left.length, right.length); i++) {
    diff |= (left.charCodeAt(i) || 0) ^ (right.charCodeAt(i) || 0);
  }
  return diff === 0;
}

const integer = (v: unknown): v is number => Number.isSafeInteger(v);
const optionalInteger = (v: unknown): boolean => v == null || integer(v);
const optionalCurrency = (v: unknown): boolean => v == null || (typeof v === "string" && currency.test(v));
const date = (v: unknown): boolean => typeof v === "string" && Number.isFinite(Date.parse(v));

export function settlementFields(value: unknown): Record<string, unknown> {
  if (!isRecord(value) || typeof value.id !== "string" || !uuid.test(value.id) ||
      typeof value.currency !== "string" || !currency.test(value.currency) ||
      !optionalCurrency(value.source_currency) || !optionalCurrency(value.invoicing_currency) ||
      !integer(value.amount) || !integer(value.fee) || !integer(value.tax) ||
      !optionalInteger(value.invoicing_fee) || !optionalInteger(value.invoicing_tax) ||
      !integer(value.settlement_count) || value.settlement_count < 0 || !date(value.created_at)) {
    throw new Error("Invalid provider settlement response");
  }
  return {
    id: value.id, currency: value.currency,
    source_currency: value.source_currency ?? null,
    invoicing_currency: value.invoicing_currency ?? null,
    amount: value.amount, fee: value.fee, tax: value.tax,
    invoicing_fee: value.invoicing_fee ?? null,
    invoicing_tax: value.invoicing_tax ?? null,
    settlement_count: value.settlement_count, created_at: value.created_at,
  };
}

export function lineFields(value: unknown): Record<string, unknown> {
  if (!isRecord(value) || typeof value.payment_id !== "string" || !uuid.test(value.payment_id) ||
      typeof value.type !== "string" || !lineTypes.has(value.type) ||
      typeof value.currency !== "string" || !currency.test(value.currency) ||
      !optionalCurrency(value.source_currency) || !optionalCurrency(value.invoicing_currency) ||
      !integer(value.payment_amount) || !integer(value.amount) ||
      !integer(value.settlement_amount) || !integer(value.fee) || !integer(value.tax) ||
      !optionalInteger(value.invoicing_fee) || !optionalInteger(value.invoicing_tax) ||
      (value.transacted_at != null && !date(value.transacted_at))) {
    throw new Error("Invalid provider settlement line");
  }
  return {
    payment_id: value.payment_id, type: value.type,
    currency: value.currency, source_currency: value.source_currency ?? null,
    invoicing_currency: value.invoicing_currency ?? null,
    payment_amount: value.payment_amount, amount: value.amount,
    settlement_amount: value.settlement_amount, fee: value.fee, tax: value.tax,
    invoicing_fee: value.invoicing_fee ?? null,
    invoicing_tax: value.invoicing_tax ?? null,
    transacted_at: value.transacted_at ?? null,
  };
}

function pageData(value: unknown, field: "settlements" | "lines", page: number): {
  rows: unknown[]; next: number | null; total: number;
} {
  if (!isRecord(value) || !Array.isArray(value[field]) || !isRecord(value.meta) ||
      value.meta.current_page !== page || !integer(value.meta.total_pages) ||
      (value.meta.total_pages < page && !(page === 1 && value.meta.total_pages === 0 &&
        value[field].length === 0 && value.meta.next_page === null)) ||
      (value.meta.next_page !== null && (!integer(value.meta.next_page) ||
        value.meta.next_page !== page + 1))) {
    throw new Error("Invalid provider pagination");
  }
  return { rows: value[field], next: value.meta.next_page as number | null,
    total: value.meta.total_pages as number };
}

async function rpc(name: string, body: Record<string, unknown> = {}): Promise<unknown> {
  return await serviceFetch(`/rpc/${name}`, { method: "POST", body: JSON.stringify(body) });
}

export async function reconcileSettlement(settlement: unknown, maxPages = 10): Promise<"complete" | "partial"> {
  const fields = settlementFields(settlement);
  const id = String(fields.id);
  const next = await rpc("moyasar_settlement_next_page", { p_id: id });
  if (next === 0) return "complete";
  if (!integer(next) || next < 1) throw new Error("Invalid settlement cursor");
  let page = next;
  for (let count = 0; count < maxPages; count++, page++) {
    const response = await moyasarApiRequest(`settlements/${id}/lines?page=${page}`, {
      signal: AbortSignal.timeout(10000),
    });
    const data = pageData(response, "lines", page);
    await rpc("record_moyasar_settlement_page", {
      p_settlement: fields, p_page: page,
      p_lines: data.rows.map(lineFields), p_total_pages: data.total,
    });
    if (data.next === null) {
      await rpc("finalize_moyasar_settlement", { p_settlement_id: id });
      return "complete";
    }
  }
  return "partial";
}

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { "Content-Type": "application/json" },
});

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const supplied = req.headers.get("x-reconcile-secret") ?? "";
  if (!supplied || !equal(supplied, env("MOYASAR_RECONCILE_SECRET"))) {
    return json({ error: "Unauthorized" }, 401);
  }
  const claim = await rpc("claim_moyasar_settlement_scan");
  if (claim === null) return json({ status: "already_running" });
  if (!isRecord(claim) || typeof claim.lease_id !== "string" || !uuid.test(claim.lease_id) ||
      !integer(claim.next_page) || claim.next_page < 1 ||
      !integer(claim.next_index) || claim.next_index < 0 || !date(claim.scan_cutoff)) {
    return json({ error: "Invalid scan lease" }, 503);
  }
  const page = claim.next_page;
  try {
    const response = await moyasarApiRequest(
      `settlements?page=${page}&created%5Blt%5D=${encodeURIComponent(String(claim.scan_cutoff))}`, {
      signal: AbortSignal.timeout(10000),
    });
    const data = pageData(response, "settlements", page);
    const index = claim.next_index;
    const result = index < data.rows.length
      ? await reconcileSettlement(data.rows[index]) : "complete";
    const partial = result === "partial" ? 1 : 0;
    const completed = index < data.rows.length && !partial ? 1 : 0;
    const moreOnPage = partial > 0 || index + 1 < data.rows.length;
    const nextPage = moreOnPage ? page : data.next ?? 1;
    const nextIndex = moreOnPage ? index + (partial > 0 ? 0 : 1) : 0;
    await rpc("finish_moyasar_settlement_scan", {
      p_lease_id: claim.lease_id, p_next_page: nextPage,
      p_next_index: nextIndex,
      p_cycle_complete: !moreOnPage && data.next === null,
    });
    return json({ status: "scanned", completed, partial,
      next_page: nextPage, next_index: nextIndex });
  } catch {
    // Preserve the cursor and financial state. The lease expires for retry.
    return json({ status: "provider_or_storage_unavailable" }, 503);
  }
}

if (import.meta.main) Deno.serve(handleRequest);
