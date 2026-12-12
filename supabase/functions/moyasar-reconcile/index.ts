import {
  amountInMinorUnits,
  env,
  isRecord,
  moyasarRequest,
  serviceFetch,
} from "../_shared/moyasar.ts";
import { paymentMatchesTransaction } from "../moyasar-verify-payment/index.ts";

type Candidate = {
  kind: "checkout" | "target" | "refund" | "refund_finalization";
  payment_id: string;
  entity_id: string;
  amount: number;
  currency_code: string;
  status: string;
  user_id?: string | null;
  prior_refunded?: number | null;
  refund_amount?: number | null;
  request_started?: boolean | null;
};

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { "Content-Type": "application/json" },
});

function safeEqual(left: string, right: string): boolean {
  let difference = left.length ^ right.length;
  for (let index = 0; index < Math.max(left.length, right.length); index++) {
    difference |= (left.charCodeAt(index) || 0) ^ (right.charCodeAt(index) || 0);
  }
  return difference === 0;
}

async function issue(paymentId: string, kind: string, details: Record<string, string> = {}) {
  await serviceFetch("/moyasar_reconciliation_issues?on_conflict=payment_id,kind", {
    method: "POST",
    headers: { Prefer: "resolution=merge-duplicates,return=minimal" },
    body: JSON.stringify({
      payment_id: paymentId,
      kind,
      details,
      last_seen_at: new Date().toISOString(),
      resolved_at: null,
    }),
  });
}

async function resolveIssue(paymentId: string, kind: string) {
  await serviceFetch(`/moyasar_reconciliation_issues?payment_id=eq.${encodeURIComponent(paymentId)}&kind=eq.${encodeURIComponent(kind)}&resolved_at=is.null`, {
    method: "PATCH",
    body: JSON.stringify({ resolved_at: new Date().toISOString() }),
  });
}

async function touch(candidate: Candidate) {
  await serviceFetch("/rpc/touch_moyasar_reconciliation", {
    method: "POST",
    body: JSON.stringify({ p_kind: candidate.kind, p_entity_id: candidate.entity_id }),
  });
}

export async function reconcileCandidate(candidate: Candidate): Promise<string> {
  if (candidate.kind === "refund_finalization") {
    try {
      await serviceFetch("/rpc/finalize_moyasar_refunded_order", {
        method: "POST",
        body: JSON.stringify({ p_refund_id: candidate.entity_id }),
      });
      await resolveIssue(candidate.payment_id, "refund_finalization_failed");
      return "order_cancelled";
    } catch {
      await issue(candidate.payment_id, "refund_finalization_failed");
      return "refund_finalization_failed";
    }
  }
  let payment: unknown;
  try {
    payment = await moyasarRequest(candidate.payment_id, AbortSignal.timeout(5000));
  } catch {
    // A missing or unavailable provider response is financially unknown.
    await issue(candidate.payment_id, "provider_unavailable");
    return "unknown";
  }
  if (!paymentMatchesTransaction(payment, candidate, candidate.payment_id)) {
    await issue(candidate.payment_id, "payment_mismatch");
    return "mismatch";
  }
  await resolveIssue(candidate.payment_id, "provider_unavailable");
  await resolveIssue(candidate.payment_id, "payment_mismatch");
  const provider = payment as Record<string, unknown>;
  const status = String(provider.status ?? "");
  if (candidate.kind === "refund") {
    const expected = amountInMinorUnits(
      Number(candidate.prior_refunded ?? 0) + Number(candidate.refund_amount ?? 0),
      candidate.currency_code,
    );
    const providerRefunded = Number(provider.refunded ?? 0);
    if (providerRefunded > expected) {
      await issue(candidate.payment_id, "unexpected_refund");
      return "discrepancy";
    }
    if (expected > 0 && providerRefunded === expected) {
      if (candidate.request_started !== true) {
        await issue(candidate.payment_id, "unexpected_refund");
        return "discrepancy";
      }
      const completion = await serviceFetch("/rpc/complete_payment_refund", {
        method: "POST",
        body: JSON.stringify({
          p_refund_id: candidate.entity_id,
          p_status: "succeeded",
          p_confirmed_amount: candidate.refund_amount,
          p_provider_refund_id: null,
          p_provider_metadata: { source: "provider_reconciliation" },
        }),
      });
      if (isRecord(completion) && completion.fully_refunded === true) {
        try {
          await serviceFetch("/rpc/finalize_moyasar_refunded_order", {
            method: "POST",
            body: JSON.stringify({ p_refund_id: candidate.entity_id }),
          });
          await resolveIssue(candidate.payment_id, "refund_finalization_failed");
        } catch {
          await issue(candidate.payment_id, "refund_finalization_failed");
        }
      }
      await resolveIssue(candidate.payment_id, "refund_unconfirmed");
      return "refunded";
    }
    await issue(candidate.payment_id, "refund_unconfirmed");
    return "unknown_refund";
  }
  if (candidate.kind === "checkout") {
    if (candidate.status === "refunding") {
      const fullAmount = amountInMinorUnits(candidate.amount, candidate.currency_code);
      if (Number(provider.refunded ?? 0) === fullAmount) {
        await serviceFetch("/rpc/complete_moyasar_checkout_refund", {
          method: "POST", body: JSON.stringify({ p_payment_id: candidate.payment_id }),
        });
        await resolveIssue(candidate.payment_id, "refund_unconfirmed");
        return "refunded";
      }
      await issue(candidate.payment_id, "refund_unconfirmed");
      return "unknown_refund";
    }
    if (status === "paid" || status === "captured") {
      await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(candidate.payment_id)}&status=in.(pending,failed)`, {
        method: "PATCH", body: JSON.stringify({ status: "captured" }),
      });
      try {
        await serviceFetch("/rpc/finalize_moyasar_checkout", {
          method: "POST",
          body: JSON.stringify({
            p_payment_id: candidate.payment_id,
            p_user_id: candidate.user_id,
          }),
        });
        await resolveIssue(candidate.payment_id, "paid_unfinalized");
        return "finalized";
      } catch {
        await issue(candidate.payment_id, "paid_unfinalized");
        return "paid_unfinalized";
      }
    }
    if ((status === "failed" || status === "expired") && candidate.status === "pending") {
      await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(candidate.payment_id)}&status=eq.pending`, {
        method: "PATCH", body: JSON.stringify({ status: "failed" }),
      });
      return "failed";
    }
    if (status === "refunded") {
      await issue(candidate.payment_id, "unexpected_refund");
      return "discrepancy";
    }
    return "pending";
  }
  if (status === "paid" || status === "captured" || status === "failed" ||
      status === "expired" || status === "initiated" || status === "authorized") {
    try {
      await serviceFetch("/rpc/finalize_moyasar_target_attempt", {
        method: "POST",
        body: JSON.stringify({
          p_payment_id: candidate.payment_id,
          p_provider_status: status,
        }),
      });
      await resolveIssue(candidate.payment_id, "target_finalization_failed");
      return status === "paid" || status === "captured" ? "finalized" : status;
    } catch {
      await issue(candidate.payment_id, "target_finalization_failed");
      return "target_finalization_failed";
    }
  }
  if (status === "refunded") {
    await issue(candidate.payment_id, "unexpected_refund");
    return "discrepancy";
  }
  return "unknown";
}

export async function handleRequest(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const supplied = req.headers.get("x-reconcile-secret") ?? "";
  const expected = env("MOYASAR_RECONCILE_SECRET");
  if (!supplied || !safeEqual(supplied, expected)) {
    return json({ error: "Unauthorized" }, 401);
  }
  const raw = await serviceFetch("/rpc/moyasar_reconciliation_candidates", {
    method: "POST", body: JSON.stringify({ p_limit: 10 }),
  });
  if (!Array.isArray(raw)) return json({ error: "Invalid candidate list" }, 503);
  const results: Record<string, number> = {};
  for (const item of raw) {
    if (!isRecord(item) || !["checkout", "target", "refund", "refund_finalization"].includes(String(item.kind))) continue;
    const candidate = item as Candidate;
    try {
      const result = await reconcileCandidate(candidate);
      results[result] = (results[result] ?? 0) + 1;
    } catch {
      results.error = (results.error ?? 0) + 1;
    } finally {
      try { await touch(candidate); } catch { results.error = (results.error ?? 0) + 1; }
    }
  }
  return json({ processed: raw.length, results });
}

if (import.meta.main) Deno.serve(handleRequest);
