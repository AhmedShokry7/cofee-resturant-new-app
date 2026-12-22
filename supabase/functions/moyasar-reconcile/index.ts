import {
  amountInMinorUnits,
  assertPaidCheckout,
  isTerminalFailure,
  providerRefunded,
  targetStatus,
  isRecord,
  MoyasarApiError,
  moyasarRequest,
  serviceFetch,
} from "../_shared/moyasar.ts";
import {
  expireUnsubmittedCheckoutIntent,
  paymentMatchesTransaction,
} from "../moyasar-verify-payment/index.ts";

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

async function consumeTicket(req: Request): Promise<boolean> {
  const ticket = req.headers.get("x-moyasar-ticket");
  if (!ticket || !/^[0-9a-f]{64}$/.test(ticket)) return false;
  try {
    return (await serviceFetch("/rpc/consume_moyasar_ticket", {
      method: "POST",
      body: JSON.stringify({ p_worker: "reconcile", p_ticket: ticket }),
    })) === true;
  } catch {
    return false;
  }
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
  } catch (error) {
    if (
      candidate.kind === "checkout" && error instanceof MoyasarApiError &&
      error.status === 404
    ) {
      try {
        if (await expireUnsubmittedCheckoutIntent(candidate.payment_id)) {
          return "failed_unsubmitted";
        }
      } catch {
        // A database error keeps the attempt unknown; it is never released.
      }
    }
    // Outages and recent/unproven missing responses remain financially unknown.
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
    const prior = amountInMinorUnits(candidate.prior_refunded, candidate.currency_code);
    const requested = amountInMinorUnits(candidate.refund_amount, candidate.currency_code);
    const expected = prior + requested;
    const providerRefunded = provider.refunded;
    if (!requested || !Number.isSafeInteger(expected) ||
        (prior === 0 && Number(candidate.prior_refunded) !== 0) ||
        typeof providerRefunded !== "number" || !Number.isSafeInteger(providerRefunded) ||
        expected > amountInMinorUnits(candidate.amount, candidate.currency_code) ||
        providerRefunded < prior || providerRefunded > expected) {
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
      if (provider.refunded === fullAmount) {
        await serviceFetch("/rpc/complete_moyasar_checkout_refund", {
          method: "POST", body: JSON.stringify({ p_payment_id: candidate.payment_id }),
        });
        await resolveIssue(candidate.payment_id, "refund_unconfirmed");
        return "refunded";
      }
      await issue(candidate.payment_id, "refund_unconfirmed");
      return "unknown_refund";
    }
    if (providerRefunded(provider)) {
      await issue(candidate.payment_id, "unexpected_refund");
      return "discrepancy";
    }
    if (status === "paid" || status === "captured") {
      await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(candidate.payment_id)}&status=in.(pending,failed)`, {
        method: "PATCH", body: JSON.stringify({ status: "captured" }),
      });
      try {
        const order = await serviceFetch("/rpc/finalize_moyasar_checkout", {
          method: "POST",
          body: JSON.stringify({
            p_payment_id: candidate.payment_id,
            p_user_id: candidate.user_id,
          }),
        });
        assertPaidCheckout(order, candidate);
        await resolveIssue(candidate.payment_id, "paid_unfinalized");
        return "finalized";
      } catch {
        await issue(candidate.payment_id, "paid_unfinalized");
        return "paid_unfinalized";
      }
    }
    if (isTerminalFailure(status) && candidate.status === "pending") {
      await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(candidate.payment_id)}&status=eq.pending`, {
        method: "PATCH", body: JSON.stringify({ status: "failed" }),
      });
      return "failed";
    }
    return "pending";
  }
  if (providerRefunded(provider)) {
    await issue(candidate.payment_id, "unexpected_refund");
    return "discrepancy";
  }
  const providerStatus = targetStatus(status);
  if (providerStatus) {
    try {
      const result = await serviceFetch("/rpc/finalize_moyasar_target_attempt", {
        method: "POST",
        body: JSON.stringify({
          p_payment_id: candidate.payment_id,
          p_provider_status: providerStatus,
        }),
      });
      if (["paid", "captured"].includes(status) &&
          (result?.status !== "captured" || Boolean(result.order_id) === Boolean(result.subscription_id))) {
        throw new Error("Invalid payment target confirmation");
      }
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
  if (!await consumeTicket(req)) {
    return json({ error: "Unauthorized" }, 401);
  }
  const runId = await serviceFetch("/rpc/start_moyasar_worker_run", {
    method: "POST", body: JSON.stringify({ p_worker: "reconcile" }),
  }).catch(() => null);
  if (typeof runId !== "string") return json({ error: "Worker evidence unavailable" }, 503);
  try {
    const raw = await serviceFetch("/rpc/moyasar_reconciliation_candidates", {
      method: "POST", body: JSON.stringify({ p_limit: 10 }),
    });
    if (!Array.isArray(raw)) throw new Error("Invalid candidate list");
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
    await serviceFetch("/rpc/finish_moyasar_worker_run", {
      method: "POST",
      body: JSON.stringify({ p_id: runId, p_outcome: results.error ? "failed" : "succeeded",
        p_item_count: raw.length, p_failure_class: results.error ? "partial_result" : null }),
    });
    return json({ processed: raw.length, results });
  } catch {
    await serviceFetch("/rpc/finish_moyasar_worker_run", {
      method: "POST", body: JSON.stringify({ p_id: runId, p_outcome: "failed",
        p_failure_class: "execution_error" }),
    }).catch(() => null);
    return json({ error: "Worker execution unavailable" }, 503);
  }
}

if (import.meta.main) Deno.serve(handleRequest);
