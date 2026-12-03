import { amountInMinorUnits, getUserFromRequest, moyasarApiRequest, moyasarRequest, serviceFetch, userRpc } from "../_shared/moyasar.ts";
const json = (body, status = 200)=>new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json"
    }
  });
export function normalizedStatus(status) {
  if (status === "paid" || status === "captured") return "captured";
  if (status === "failed" || status === "expired" || status === "canceled") {
    return "failed";
  }
  return "pending";
}
export function monotonicPaymentStatus(priorStatus, nextStatus) {
  const current = normalizedStatus(nextStatus);
  return priorStatus === "captured" && current !== "captured" ? "captured" : current;
}
export function paymentMatchesTransaction(payment, transaction, paymentId) {
  const currency = String(transaction?.currency_code ?? "").toUpperCase();
  return String(payment?.id ?? "") === paymentId && Number(payment?.amount) === amountInMinorUnits(transaction?.amount, currency) && String(payment?.currency ?? "").toUpperCase() === currency;
}
export async function handleRequest(req) {
  if (req.method !== "POST") return json({
    error: "Method not allowed"
  }, 405);
  const user = await getUserFromRequest(req);
  if (!user) return json({
    error: "Unauthorized"
  }, 401);
  let body;
  let savedCard = false;
  try {
    body = await req.json();
  } catch  {
    return json({
      error: "Invalid JSON"
    }, 400);
  }
  const paymentId = String(body?.paymentId ?? "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(paymentId)) {
    return json({
      error: "Invalid payment id"
    }, 400);
  }
  // Checkout payments gain a transaction when the order is finalized. Always
  // prefer the intent, including after that transaction exists, so callers
  // receive the finalized order and can finish the UI flow.
  const intents = await serviceFetch(`/moyasar_checkout_intents?select=payment_id,user_id,amount,currency_code,status,order_id&payment_id=eq.${encodeURIComponent(paymentId)}&limit=1`);
  const intent = Array.isArray(intents) ? intents[0] : null;
  const rows = intent ? [] : await serviceFetch(`/payment_transactions?select=id,order_id,subscription_id,status,amount,currency_code,provider_reference&provider=eq.moyasar&provider_reference=eq.${encodeURIComponent(paymentId)}&limit=1`);
  const tx = Array.isArray(rows) ? rows[0] : null;
  if (!intent && !tx) return json({
    error: "Payment not found"
  }, 404);
  let ownerId = null;
  if (intent) {
    ownerId = intent.user_id ?? null;
  } else if (tx.order_id) {
    const orders = await serviceFetch(`/orders?select=id,user_id&id=eq.${encodeURIComponent(tx.order_id)}`);
    ownerId = Array.isArray(orders) ? orders[0]?.user_id ?? null : null;
  } else if (tx.subscription_id) {
    const subscriptions = await serviceFetch(`/subscriptions?select=id,user_id&id=eq.${encodeURIComponent(tx.subscription_id)}`);
    ownerId = Array.isArray(subscriptions) ? subscriptions[0]?.user_id ?? null : null;
  }
  if (ownerId !== user.id) return json({
    error: "Forbidden"
  }, 403);
  if (intent?.status === "refunded") {
    return json({
      paymentId,
      status: "refunded",
      verified: false,
      orderPaymentStatus: "failed",
      finalizedOrder: null,
      savedCardStatus: "not_requested"
    });
  }
  let payment;
  try {
    payment = await moyasarRequest(paymentId);
  } catch  {
    return json({
      error: "Payment verification unavailable"
    }, 502);
  }
  if (!paymentMatchesTransaction(payment, intent ?? tx, paymentId)) {
    return json({
      error: "Payment amount, currency or reference mismatch"
    }, 409);
  }
  // A delayed verification request must never turn an already captured
  // transaction back into pending/failed. Refunds have their own ledger and
  // must not be represented by regressing the original payment.
  const priorStatus = intent ? intent.status === "finalized" ? "captured" : intent.status : tx.status;
  const status = monotonicPaymentStatus(priorStatus, payment?.status);
  const verified = status === "captured";
  const targetPaymentStatus = verified ? "paid" : status === "failed" ? "failed" : "pending";
  const now = new Date().toISOString();
  let finalizedOrder = null;
  try {
    if (intent) {
      if (intent.status !== "finalized") {
        await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(paymentId)}&status=neq.finalized`, {
          method: "PATCH",
          body: JSON.stringify({
            status,
            updated_at: now
          })
        });
      }
      if (verified) {
        finalizedOrder = await userRpc(req, "finalize_moyasar_checkout", {
          p_payment_id: paymentId
        });
      }
    } else {
      await serviceFetch(`/payment_transactions?provider=eq.moyasar&provider_reference=eq.${encodeURIComponent(paymentId)}${verified ? "" : "&status=neq.captured"}`, {
        method: "PATCH",
        body: JSON.stringify({
          status,
          verified_by_server: verified,
          paid_at: verified ? now : null,
          card_brand: payment?.source?.company ?? null,
          card_last4: String(payment?.source?.number ?? "").slice(-4) || null,
          card_holder_name: payment?.source?.name ?? null
        })
      });
    }
    if (!intent && tx.order_id) {
      const orderFilter = verified ? `id=eq.${encodeURIComponent(tx.order_id)}` : `id=eq.${encodeURIComponent(tx.order_id)}&payment_status=neq.paid`;
      await serviceFetch(`/orders?${orderFilter}`, {
        method: "PATCH",
        body: JSON.stringify({
          payment_status: targetPaymentStatus
        })
      });
    }
    if (!intent && verified && tx.subscription_id) {
      await serviceFetch("/rpc/activate_subscription", {
        method: "POST",
        body: JSON.stringify({
          p_subscription_id: tx.subscription_id,
          p_payment_reference: paymentId
        })
      });
    }
  } catch  {
    if (intent && verified) {
      // The SQL finalizer is atomic. A committed order changes the intent to
      // finalized; a captured intent with no order is safe to refund. If the
      // status read is unavailable, do not risk refunding a committed order.
      try {
        const latestRows = await serviceFetch(`/moyasar_checkout_intents?select=status,order_id&payment_id=eq.${encodeURIComponent(paymentId)}&limit=1`);
        const latest = Array.isArray(latestRows) ? latestRows[0] : null;
        if (latest?.status === "finalized" && latest.order_id) {
          finalizedOrder = await userRpc(req, "finalize_moyasar_checkout", {
            p_payment_id: paymentId
          });
        } else if (latest?.status === "captured" && !latest.order_id) {
          const refund = await moyasarApiRequest(`payments/${encodeURIComponent(paymentId)}/refund`, {
            method: "POST",
            body: JSON.stringify({})
          });
          if (Number(refund?.refunded ?? 0) >= Number(payment?.amount ?? 0)) {
            await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(paymentId)}`, {
              method: "PATCH",
              body: JSON.stringify({
                status: "refunded",
                updated_at: now
              })
            });
            return json({
              paymentId,
              status: "refunded",
              verified: false,
              orderPaymentStatus: "failed",
              finalizedOrder: null,
              savedCardStatus: "not_requested"
            });
          }
        }
      } catch  {
      // Leave the captured intent retryable for the webhook or next verify.
      }
      if (!finalizedOrder) {
        return json({
          error: "Payment captured; checkout confirmation is being retried"
        }, 503);
      }
    } else {
      return json({
        error: "Payment recorded by provider; local confirmation pending"
      }, 503);
    }
  }
  // Saving a reusable token is an optional post-payment step. It must never
  // turn a verified payment into a failed checkout if card storage is delayed.
  let savedCardStatus = "not_requested";
  if (verified && payment?.metadata?.save_card_requested === "true") {
    savedCardStatus = "token_unavailable";
    try {
      let cardSource = payment?.source ?? {};
      let tokenId = String(cardSource.token ?? "").trim();
      if (!/^token_[A-Za-z0-9_-]+$/.test(tokenId)) {
        // The regular payment response can omit the token. Moyasar exposes
        // the token created by this exact payment through the extended source
        // endpoint, which lets us persist it without trusting a client value.
        const extendedSource = await moyasarApiRequest(`payments/${encodeURIComponent(paymentId)}/source`);
        cardSource = {
          ...cardSource,
          ...extendedSource
        };
        tokenId = String(cardSource.token ?? "").trim();
      }
      if (/^token_[A-Za-z0-9_-]+$/.test(tokenId)) {
        savedCardStatus = "storage_failed";
        const existing = await serviceFetch(`/saved_card_provider?select=id&user_id=eq.${encodeURIComponent(user.id)}` + `&provider=eq.moyasar&moyasar_token_id=eq.${encodeURIComponent(tokenId)}&limit=1`);
        if (!Array.isArray(existing) || existing.length === 0) {
          const maskedNumber = String(cardSource.number ?? "");
          const last4 = maskedNumber.replace(/\D/g, "").slice(-4);
          const rows = await serviceFetch("/saved_card_provider", {
            method: "POST",
            headers: {
              "Prefer": "return=representation"
            },
            body: JSON.stringify({
              user_id: user.id,
              provider: "moyasar",
              moyasar_token_id: tokenId,
              brand: cardSource.company === "master" ? "mastercard" : cardSource.company ?? null,
              last4: last4.length === 4 ? last4 : null,
              holder_name: cardSource.name ?? null,
              is_active: true
            })
          });
          savedCard = Array.isArray(rows) && rows.length > 0;
        } else {
          savedCard = true;
        }
        savedCardStatus = savedCard ? "saved" : "storage_failed";
      }
    } catch  {
      savedCard = false;
      savedCardStatus = "storage_failed";
    }
  }
  return json({
    paymentId,
    status: payment?.status ?? "unknown",
    verified,
    savedCard,
    savedCardStatus,
    orderPaymentStatus: targetPaymentStatus,
    finalizedOrder
  });
}
if (import.meta.main) Deno.serve(handleRequest);
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9tb3lhc2FyLXZlcmlmeS1wYXltZW50L2luZGV4LnRzIl0sInNvdXJjZXNDb250ZW50IjpbImltcG9ydCB7XG4gIGFtb3VudEluTWlub3JVbml0cyxcbiAgZ2V0VXNlckZyb21SZXF1ZXN0LFxuICBtb3lhc2FyQXBpUmVxdWVzdCxcbiAgbW95YXNhclJlcXVlc3QsXG4gIHNlcnZpY2VGZXRjaCxcbiAgdXNlclJwYyxcbn0gZnJvbSBcIi4uL19zaGFyZWQvbW95YXNhci50c1wiO1xuXG5jb25zdCBqc29uID0gKGJvZHk6IHVua25vd24sIHN0YXR1cyA9IDIwMCkgPT5cbiAgbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KGJvZHkpLCB7XG4gICAgc3RhdHVzLFxuICAgIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcbiAgfSk7XG5cbmV4cG9ydCBmdW5jdGlvbiBub3JtYWxpemVkU3RhdHVzKFxuICBzdGF0dXM6IHVua25vd24sXG4pOiBcImNhcHR1cmVkXCIgfCBcImZhaWxlZFwiIHwgXCJwZW5kaW5nXCIge1xuICBpZiAoc3RhdHVzID09PSBcInBhaWRcIiB8fCBzdGF0dXMgPT09IFwiY2FwdHVyZWRcIikgcmV0dXJuIFwiY2FwdHVyZWRcIjtcbiAgaWYgKHN0YXR1cyA9PT0gXCJmYWlsZWRcIiB8fCBzdGF0dXMgPT09IFwiZXhwaXJlZFwiIHx8IHN0YXR1cyA9PT0gXCJjYW5jZWxlZFwiKSB7XG4gICAgcmV0dXJuIFwiZmFpbGVkXCI7XG4gIH1cbiAgcmV0dXJuIFwicGVuZGluZ1wiO1xufVxuXG5leHBvcnQgZnVuY3Rpb24gbW9ub3RvbmljUGF5bWVudFN0YXR1cyhcbiAgcHJpb3JTdGF0dXM6IHVua25vd24sXG4gIG5leHRTdGF0dXM6IHVua25vd24sXG4pOiBcImNhcHR1cmVkXCIgfCBcImZhaWxlZFwiIHwgXCJwZW5kaW5nXCIge1xuICBjb25zdCBjdXJyZW50ID0gbm9ybWFsaXplZFN0YXR1cyhuZXh0U3RhdHVzKTtcbiAgcmV0dXJuIHByaW9yU3RhdHVzID09PSBcImNhcHR1cmVkXCIgJiYgY3VycmVudCAhPT0gXCJjYXB0dXJlZFwiXG4gICAgPyBcImNhcHR1cmVkXCJcbiAgICA6IGN1cnJlbnQ7XG59XG5cbmV4cG9ydCBmdW5jdGlvbiBwYXltZW50TWF0Y2hlc1RyYW5zYWN0aW9uKFxuICBwYXltZW50OiBhbnksXG4gIHRyYW5zYWN0aW9uOiBhbnksXG4gIHBheW1lbnRJZDogc3RyaW5nLFxuKTogYm9vbGVhbiB7XG4gIGNvbnN0IGN1cnJlbmN5ID0gU3RyaW5nKHRyYW5zYWN0aW9uPy5jdXJyZW5jeV9jb2RlID8/IFwiXCIpLnRvVXBwZXJDYXNlKCk7XG4gIHJldHVybiBTdHJpbmcocGF5bWVudD8uaWQgPz8gXCJcIikgPT09IHBheW1lbnRJZCAmJlxuICAgIE51bWJlcihwYXltZW50Py5hbW91bnQpID09PVxuICAgICAgYW1vdW50SW5NaW5vclVuaXRzKHRyYW5zYWN0aW9uPy5hbW91bnQsIGN1cnJlbmN5KSAmJlxuICAgIFN0cmluZyhwYXltZW50Py5jdXJyZW5jeSA/PyBcIlwiKS50b1VwcGVyQ2FzZSgpID09PSBjdXJyZW5jeTtcbn1cblxuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGhhbmRsZVJlcXVlc3QocmVxOiBSZXF1ZXN0KTogUHJvbWlzZTxSZXNwb25zZT4ge1xuICBpZiAocmVxLm1ldGhvZCAhPT0gXCJQT1NUXCIpIHJldHVybiBqc29uKHsgZXJyb3I6IFwiTWV0aG9kIG5vdCBhbGxvd2VkXCIgfSwgNDA1KTtcbiAgY29uc3QgdXNlciA9IGF3YWl0IGdldFVzZXJGcm9tUmVxdWVzdChyZXEpO1xuICBpZiAoIXVzZXIpIHJldHVybiBqc29uKHsgZXJyb3I6IFwiVW5hdXRob3JpemVkXCIgfSwgNDAxKTtcbiAgbGV0IGJvZHk6IGFueTtcbiAgbGV0IHNhdmVkQ2FyZCA9IGZhbHNlO1xuICB0cnkge1xuICAgIGJvZHkgPSBhd2FpdCByZXEuanNvbigpO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcIkludmFsaWQgSlNPTlwiIH0sIDQwMCk7XG4gIH1cbiAgY29uc3QgcGF5bWVudElkID0gU3RyaW5nKGJvZHk/LnBheW1lbnRJZCA/PyBcIlwiKS50cmltKCk7XG4gIGlmICghL15bMC05YS1mLV17MzZ9JC9pLnRlc3QocGF5bWVudElkKSkge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiSW52YWxpZCBwYXltZW50IGlkXCIgfSwgNDAwKTtcbiAgfVxuXG4gIC8vIENoZWNrb3V0IHBheW1lbnRzIGdhaW4gYSB0cmFuc2FjdGlvbiB3aGVuIHRoZSBvcmRlciBpcyBmaW5hbGl6ZWQuIEFsd2F5c1xuICAvLyBwcmVmZXIgdGhlIGludGVudCwgaW5jbHVkaW5nIGFmdGVyIHRoYXQgdHJhbnNhY3Rpb24gZXhpc3RzLCBzbyBjYWxsZXJzXG4gIC8vIHJlY2VpdmUgdGhlIGZpbmFsaXplZCBvcmRlciBhbmQgY2FuIGZpbmlzaCB0aGUgVUkgZmxvdy5cbiAgY29uc3QgaW50ZW50cyA9IGF3YWl0IHNlcnZpY2VGZXRjaChcbiAgICBgL21veWFzYXJfY2hlY2tvdXRfaW50ZW50cz9zZWxlY3Q9cGF5bWVudF9pZCx1c2VyX2lkLGFtb3VudCxjdXJyZW5jeV9jb2RlLHN0YXR1cyxvcmRlcl9pZCZwYXltZW50X2lkPWVxLiR7ZW5jb2RlVVJJQ29tcG9uZW50KHBheW1lbnRJZCl9JmxpbWl0PTFgLFxuICApO1xuICBjb25zdCBpbnRlbnQ6IGFueSA9IEFycmF5LmlzQXJyYXkoaW50ZW50cykgPyBpbnRlbnRzWzBdIDogbnVsbDtcbiAgY29uc3Qgcm93cyA9IGludGVudCA/IFtdIDogYXdhaXQgc2VydmljZUZldGNoKFxuICAgIGAvcGF5bWVudF90cmFuc2FjdGlvbnM/c2VsZWN0PWlkLG9yZGVyX2lkLHN1YnNjcmlwdGlvbl9pZCxzdGF0dXMsYW1vdW50LGN1cnJlbmN5X2NvZGUscHJvdmlkZXJfcmVmZXJlbmNlJnByb3ZpZGVyPWVxLm1veWFzYXImcHJvdmlkZXJfcmVmZXJlbmNlPWVxLiR7ZW5jb2RlVVJJQ29tcG9uZW50KHBheW1lbnRJZCl9JmxpbWl0PTFgLFxuICApO1xuICBjb25zdCB0eCA9IEFycmF5LmlzQXJyYXkocm93cykgPyByb3dzWzBdIDogbnVsbDtcbiAgaWYgKCFpbnRlbnQgJiYgIXR4KSByZXR1cm4ganNvbih7IGVycm9yOiBcIlBheW1lbnQgbm90IGZvdW5kXCIgfSwgNDA0KTtcbiAgbGV0IG93bmVySWQ6IHN0cmluZyB8IG51bGwgPSBudWxsO1xuICBpZiAoaW50ZW50KSB7XG4gICAgb3duZXJJZCA9IGludGVudC51c2VyX2lkID8/IG51bGw7XG4gIH0gZWxzZSBpZiAodHgub3JkZXJfaWQpIHtcbiAgICBjb25zdCBvcmRlcnMgPSBhd2FpdCBzZXJ2aWNlRmV0Y2goXG4gICAgICBgL29yZGVycz9zZWxlY3Q9aWQsdXNlcl9pZCZpZD1lcS4ke2VuY29kZVVSSUNvbXBvbmVudCh0eC5vcmRlcl9pZCl9YCxcbiAgICApO1xuICAgIG93bmVySWQgPSBBcnJheS5pc0FycmF5KG9yZGVycykgPyBvcmRlcnNbMF0/LnVzZXJfaWQgPz8gbnVsbCA6IG51bGw7XG4gIH0gZWxzZSBpZiAodHguc3Vic2NyaXB0aW9uX2lkKSB7XG4gICAgY29uc3Qgc3Vic2NyaXB0aW9ucyA9IGF3YWl0IHNlcnZpY2VGZXRjaChcbiAgICAgIGAvc3Vic2NyaXB0aW9ucz9zZWxlY3Q9aWQsdXNlcl9pZCZpZD1lcS4ke1xuICAgICAgICBlbmNvZGVVUklDb21wb25lbnQodHguc3Vic2NyaXB0aW9uX2lkKVxuICAgICAgfWAsXG4gICAgKTtcbiAgICBvd25lcklkID0gQXJyYXkuaXNBcnJheShzdWJzY3JpcHRpb25zKVxuICAgICAgPyBzdWJzY3JpcHRpb25zWzBdPy51c2VyX2lkID8/IG51bGxcbiAgICAgIDogbnVsbDtcbiAgfVxuICBpZiAob3duZXJJZCAhPT0gdXNlci5pZCkgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJGb3JiaWRkZW5cIiB9LCA0MDMpO1xuICBpZiAoaW50ZW50Py5zdGF0dXMgPT09IFwicmVmdW5kZWRcIikge1xuICAgIHJldHVybiBqc29uKHtcbiAgICAgIHBheW1lbnRJZCxcbiAgICAgIHN0YXR1czogXCJyZWZ1bmRlZFwiLFxuICAgICAgdmVyaWZpZWQ6IGZhbHNlLFxuICAgICAgb3JkZXJQYXltZW50U3RhdHVzOiBcImZhaWxlZFwiLFxuICAgICAgZmluYWxpemVkT3JkZXI6IG51bGwsXG4gICAgICBzYXZlZENhcmRTdGF0dXM6IFwibm90X3JlcXVlc3RlZFwiLFxuICAgIH0pO1xuICB9XG5cbiAgbGV0IHBheW1lbnQ6IGFueTtcbiAgdHJ5IHtcbiAgICBwYXltZW50ID0gYXdhaXQgbW95YXNhclJlcXVlc3QocGF5bWVudElkKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJQYXltZW50IHZlcmlmaWNhdGlvbiB1bmF2YWlsYWJsZVwiIH0sIDUwMik7XG4gIH1cbiAgaWYgKCFwYXltZW50TWF0Y2hlc1RyYW5zYWN0aW9uKHBheW1lbnQsIGludGVudCA/PyB0eCwgcGF5bWVudElkKSkge1xuICAgIHJldHVybiBqc29uKFxuICAgICAgeyBlcnJvcjogXCJQYXltZW50IGFtb3VudCwgY3VycmVuY3kgb3IgcmVmZXJlbmNlIG1pc21hdGNoXCIgfSxcbiAgICAgIDQwOSxcbiAgICApO1xuICB9XG5cbiAgLy8gQSBkZWxheWVkIHZlcmlmaWNhdGlvbiByZXF1ZXN0IG11c3QgbmV2ZXIgdHVybiBhbiBhbHJlYWR5IGNhcHR1cmVkXG4gIC8vIHRyYW5zYWN0aW9uIGJhY2sgaW50byBwZW5kaW5nL2ZhaWxlZC4gUmVmdW5kcyBoYXZlIHRoZWlyIG93biBsZWRnZXIgYW5kXG4gIC8vIG11c3Qgbm90IGJlIHJlcHJlc2VudGVkIGJ5IHJlZ3Jlc3NpbmcgdGhlIG9yaWdpbmFsIHBheW1lbnQuXG4gIGNvbnN0IHByaW9yU3RhdHVzID0gaW50ZW50XG4gICAgPyBpbnRlbnQuc3RhdHVzID09PSBcImZpbmFsaXplZFwiID8gXCJjYXB0dXJlZFwiIDogaW50ZW50LnN0YXR1c1xuICAgIDogdHguc3RhdHVzO1xuICBjb25zdCBzdGF0dXMgPSBtb25vdG9uaWNQYXltZW50U3RhdHVzKHByaW9yU3RhdHVzLCBwYXltZW50Py5zdGF0dXMpO1xuICBjb25zdCB2ZXJpZmllZCA9IHN0YXR1cyA9PT0gXCJjYXB0dXJlZFwiO1xuICBjb25zdCB0YXJnZXRQYXltZW50U3RhdHVzID0gdmVyaWZpZWRcbiAgICA/IFwicGFpZFwiXG4gICAgOiBzdGF0dXMgPT09IFwiZmFpbGVkXCJcbiAgICA/IFwiZmFpbGVkXCJcbiAgICA6IFwicGVuZGluZ1wiO1xuICBjb25zdCBub3cgPSBuZXcgRGF0ZSgpLnRvSVNPU3RyaW5nKCk7XG4gIGxldCBmaW5hbGl6ZWRPcmRlcjogYW55ID0gbnVsbDtcbiAgdHJ5IHtcbiAgICBpZiAoaW50ZW50KSB7XG4gICAgICBpZiAoaW50ZW50LnN0YXR1cyAhPT0gXCJmaW5hbGl6ZWRcIikge1xuICAgICAgICBhd2FpdCBzZXJ2aWNlRmV0Y2goXG4gICAgICAgICAgYC9tb3lhc2FyX2NoZWNrb3V0X2ludGVudHM/cGF5bWVudF9pZD1lcS4ke2VuY29kZVVSSUNvbXBvbmVudChwYXltZW50SWQpfSZzdGF0dXM9bmVxLmZpbmFsaXplZGAsXG4gICAgICAgICAge1xuICAgICAgICAgICAgbWV0aG9kOiBcIlBBVENIXCIsXG4gICAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IHN0YXR1cywgdXBkYXRlZF9hdDogbm93IH0pLFxuICAgICAgICAgIH0sXG4gICAgICAgICk7XG4gICAgICB9XG4gICAgICBpZiAodmVyaWZpZWQpIHtcbiAgICAgICAgZmluYWxpemVkT3JkZXIgPSBhd2FpdCB1c2VyUnBjKHJlcSwgXCJmaW5hbGl6ZV9tb3lhc2FyX2NoZWNrb3V0XCIsIHtcbiAgICAgICAgICBwX3BheW1lbnRfaWQ6IHBheW1lbnRJZCxcbiAgICAgICAgfSk7XG4gICAgICB9XG4gICAgfSBlbHNlIHtcbiAgICAgIGF3YWl0IHNlcnZpY2VGZXRjaChcbiAgICAgICAgYC9wYXltZW50X3RyYW5zYWN0aW9ucz9wcm92aWRlcj1lcS5tb3lhc2FyJnByb3ZpZGVyX3JlZmVyZW5jZT1lcS4ke1xuICAgICAgICAgIGVuY29kZVVSSUNvbXBvbmVudChwYXltZW50SWQpXG4gICAgICAgIH0ke3ZlcmlmaWVkID8gXCJcIiA6IFwiJnN0YXR1cz1uZXEuY2FwdHVyZWRcIn1gLFxuICAgICAgICB7XG4gICAgICAgICAgbWV0aG9kOiBcIlBBVENIXCIsXG4gICAgICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgICAgc3RhdHVzLFxuICAgICAgICAgICAgdmVyaWZpZWRfYnlfc2VydmVyOiB2ZXJpZmllZCxcbiAgICAgICAgICAgIHBhaWRfYXQ6IHZlcmlmaWVkID8gbm93IDogbnVsbCxcbiAgICAgICAgICAgIGNhcmRfYnJhbmQ6IHBheW1lbnQ/LnNvdXJjZT8uY29tcGFueSA/PyBudWxsLFxuICAgICAgICAgICAgY2FyZF9sYXN0NDogU3RyaW5nKHBheW1lbnQ/LnNvdXJjZT8ubnVtYmVyID8/IFwiXCIpLnNsaWNlKC00KSB8fCBudWxsLFxuICAgICAgICAgICAgY2FyZF9ob2xkZXJfbmFtZTogcGF5bWVudD8uc291cmNlPy5uYW1lID8/IG51bGwsXG4gICAgICAgICAgfSksXG4gICAgICAgIH0sXG4gICAgICApO1xuICAgIH1cbiAgICBpZiAoIWludGVudCAmJiB0eC5vcmRlcl9pZCkge1xuICAgICAgY29uc3Qgb3JkZXJGaWx0ZXIgPSB2ZXJpZmllZFxuICAgICAgICA/IGBpZD1lcS4ke2VuY29kZVVSSUNvbXBvbmVudCh0eC5vcmRlcl9pZCl9YFxuICAgICAgICA6IGBpZD1lcS4ke2VuY29kZVVSSUNvbXBvbmVudCh0eC5vcmRlcl9pZCl9JnBheW1lbnRfc3RhdHVzPW5lcS5wYWlkYDtcbiAgICAgIGF3YWl0IHNlcnZpY2VGZXRjaChgL29yZGVycz8ke29yZGVyRmlsdGVyfWAsIHtcbiAgICAgICAgbWV0aG9kOiBcIlBBVENIXCIsXG4gICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgcGF5bWVudF9zdGF0dXM6IHRhcmdldFBheW1lbnRTdGF0dXMgfSksXG4gICAgICB9KTtcbiAgICB9XG4gICAgaWYgKCFpbnRlbnQgJiYgdmVyaWZpZWQgJiYgdHguc3Vic2NyaXB0aW9uX2lkKSB7XG4gICAgICBhd2FpdCBzZXJ2aWNlRmV0Y2goXCIvcnBjL2FjdGl2YXRlX3N1YnNjcmlwdGlvblwiLCB7XG4gICAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICBwX3N1YnNjcmlwdGlvbl9pZDogdHguc3Vic2NyaXB0aW9uX2lkLFxuICAgICAgICAgIHBfcGF5bWVudF9yZWZlcmVuY2U6IHBheW1lbnRJZCxcbiAgICAgICAgfSksXG4gICAgICB9KTtcbiAgICB9XG4gIH0gY2F0Y2gge1xuICAgIGlmIChpbnRlbnQgJiYgdmVyaWZpZWQpIHtcbiAgICAgIC8vIFRoZSBTUUwgZmluYWxpemVyIGlzIGF0b21pYy4gQSBjb21taXR0ZWQgb3JkZXIgY2hhbmdlcyB0aGUgaW50ZW50IHRvXG4gICAgICAvLyBmaW5hbGl6ZWQ7IGEgY2FwdHVyZWQgaW50ZW50IHdpdGggbm8gb3JkZXIgaXMgc2FmZSB0byByZWZ1bmQuIElmIHRoZVxuICAgICAgLy8gc3RhdHVzIHJlYWQgaXMgdW5hdmFpbGFibGUsIGRvIG5vdCByaXNrIHJlZnVuZGluZyBhIGNvbW1pdHRlZCBvcmRlci5cbiAgICAgIHRyeSB7XG4gICAgICAgIGNvbnN0IGxhdGVzdFJvd3MgPSBhd2FpdCBzZXJ2aWNlRmV0Y2goXG4gICAgICAgICAgYC9tb3lhc2FyX2NoZWNrb3V0X2ludGVudHM/c2VsZWN0PXN0YXR1cyxvcmRlcl9pZCZwYXltZW50X2lkPWVxLiR7ZW5jb2RlVVJJQ29tcG9uZW50KHBheW1lbnRJZCl9JmxpbWl0PTFgLFxuICAgICAgICApO1xuICAgICAgICBjb25zdCBsYXRlc3QgPSBBcnJheS5pc0FycmF5KGxhdGVzdFJvd3MpID8gbGF0ZXN0Um93c1swXSA6IG51bGw7XG4gICAgICAgIGlmIChsYXRlc3Q/LnN0YXR1cyA9PT0gXCJmaW5hbGl6ZWRcIiAmJiBsYXRlc3Qub3JkZXJfaWQpIHtcbiAgICAgICAgICBmaW5hbGl6ZWRPcmRlciA9IGF3YWl0IHVzZXJScGMocmVxLCBcImZpbmFsaXplX21veWFzYXJfY2hlY2tvdXRcIiwge1xuICAgICAgICAgICAgcF9wYXltZW50X2lkOiBwYXltZW50SWQsXG4gICAgICAgICAgfSk7XG4gICAgICAgIH0gZWxzZSBpZiAobGF0ZXN0Py5zdGF0dXMgPT09IFwiY2FwdHVyZWRcIiAmJiAhbGF0ZXN0Lm9yZGVyX2lkKSB7XG4gICAgICAgICAgY29uc3QgcmVmdW5kID0gYXdhaXQgbW95YXNhckFwaVJlcXVlc3QoXG4gICAgICAgICAgICBgcGF5bWVudHMvJHtlbmNvZGVVUklDb21wb25lbnQocGF5bWVudElkKX0vcmVmdW5kYCxcbiAgICAgICAgICAgIHsgbWV0aG9kOiBcIlBPU1RcIiwgYm9keTogSlNPTi5zdHJpbmdpZnkoe30pIH0sXG4gICAgICAgICAgKTtcbiAgICAgICAgICBpZiAoTnVtYmVyKHJlZnVuZD8ucmVmdW5kZWQgPz8gMCkgPj0gTnVtYmVyKHBheW1lbnQ/LmFtb3VudCA/PyAwKSkge1xuICAgICAgICAgICAgYXdhaXQgc2VydmljZUZldGNoKFxuICAgICAgICAgICAgICBgL21veWFzYXJfY2hlY2tvdXRfaW50ZW50cz9wYXltZW50X2lkPWVxLiR7ZW5jb2RlVVJJQ29tcG9uZW50KHBheW1lbnRJZCl9YCxcbiAgICAgICAgICAgICAge1xuICAgICAgICAgICAgICAgIG1ldGhvZDogXCJQQVRDSFwiLFxuICAgICAgICAgICAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHsgc3RhdHVzOiBcInJlZnVuZGVkXCIsIHVwZGF0ZWRfYXQ6IG5vdyB9KSxcbiAgICAgICAgICAgICAgfSxcbiAgICAgICAgICAgICk7XG4gICAgICAgICAgICByZXR1cm4ganNvbih7XG4gICAgICAgICAgICAgIHBheW1lbnRJZCxcbiAgICAgICAgICAgICAgc3RhdHVzOiBcInJlZnVuZGVkXCIsXG4gICAgICAgICAgICAgIHZlcmlmaWVkOiBmYWxzZSxcbiAgICAgICAgICAgICAgb3JkZXJQYXltZW50U3RhdHVzOiBcImZhaWxlZFwiLFxuICAgICAgICAgICAgICBmaW5hbGl6ZWRPcmRlcjogbnVsbCxcbiAgICAgICAgICAgICAgc2F2ZWRDYXJkU3RhdHVzOiBcIm5vdF9yZXF1ZXN0ZWRcIixcbiAgICAgICAgICAgIH0pO1xuICAgICAgICAgIH1cbiAgICAgICAgfVxuICAgICAgfSBjYXRjaCB7XG4gICAgICAgIC8vIExlYXZlIHRoZSBjYXB0dXJlZCBpbnRlbnQgcmV0cnlhYmxlIGZvciB0aGUgd2ViaG9vayBvciBuZXh0IHZlcmlmeS5cbiAgICAgIH1cbiAgICAgIGlmICghZmluYWxpemVkT3JkZXIpIHtcbiAgICAgICAgcmV0dXJuIGpzb24oe1xuICAgICAgICAgIGVycm9yOiBcIlBheW1lbnQgY2FwdHVyZWQ7IGNoZWNrb3V0IGNvbmZpcm1hdGlvbiBpcyBiZWluZyByZXRyaWVkXCIsXG4gICAgICAgIH0sIDUwMyk7XG4gICAgICB9XG4gICAgfSBlbHNlIHtcbiAgICByZXR1cm4ganNvbih7XG4gICAgICBlcnJvcjogXCJQYXltZW50IHJlY29yZGVkIGJ5IHByb3ZpZGVyOyBsb2NhbCBjb25maXJtYXRpb24gcGVuZGluZ1wiLFxuICAgIH0sIDUwMyk7XG4gICAgfVxuICB9XG4gIC8vIFNhdmluZyBhIHJldXNhYmxlIHRva2VuIGlzIGFuIG9wdGlvbmFsIHBvc3QtcGF5bWVudCBzdGVwLiBJdCBtdXN0IG5ldmVyXG4gIC8vIHR1cm4gYSB2ZXJpZmllZCBwYXltZW50IGludG8gYSBmYWlsZWQgY2hlY2tvdXQgaWYgY2FyZCBzdG9yYWdlIGlzIGRlbGF5ZWQuXG4gIGxldCBzYXZlZENhcmRTdGF0dXMgPSBcIm5vdF9yZXF1ZXN0ZWRcIjtcbiAgaWYgKHZlcmlmaWVkICYmIHBheW1lbnQ/Lm1ldGFkYXRhPy5zYXZlX2NhcmRfcmVxdWVzdGVkID09PSBcInRydWVcIikge1xuICAgIHNhdmVkQ2FyZFN0YXR1cyA9IFwidG9rZW5fdW5hdmFpbGFibGVcIjtcbiAgICB0cnkge1xuICAgICAgbGV0IGNhcmRTb3VyY2UgPSBwYXltZW50Py5zb3VyY2UgPz8ge307XG4gICAgICBsZXQgdG9rZW5JZCA9IFN0cmluZyhjYXJkU291cmNlLnRva2VuID8/IFwiXCIpLnRyaW0oKTtcbiAgICAgIGlmICghL150b2tlbl9bQS1aYS16MC05Xy1dKyQvLnRlc3QodG9rZW5JZCkpIHtcbiAgICAgICAgLy8gVGhlIHJlZ3VsYXIgcGF5bWVudCByZXNwb25zZSBjYW4gb21pdCB0aGUgdG9rZW4uIE1veWFzYXIgZXhwb3Nlc1xuICAgICAgICAvLyB0aGUgdG9rZW4gY3JlYXRlZCBieSB0aGlzIGV4YWN0IHBheW1lbnQgdGhyb3VnaCB0aGUgZXh0ZW5kZWQgc291cmNlXG4gICAgICAgIC8vIGVuZHBvaW50LCB3aGljaCBsZXRzIHVzIHBlcnNpc3QgaXQgd2l0aG91dCB0cnVzdGluZyBhIGNsaWVudCB2YWx1ZS5cbiAgICAgICAgY29uc3QgZXh0ZW5kZWRTb3VyY2UgPSBhd2FpdCBtb3lhc2FyQXBpUmVxdWVzdChcbiAgICAgICAgICBgcGF5bWVudHMvJHtlbmNvZGVVUklDb21wb25lbnQocGF5bWVudElkKX0vc291cmNlYCxcbiAgICAgICAgKTtcbiAgICAgICAgY2FyZFNvdXJjZSA9IHsgLi4uY2FyZFNvdXJjZSwgLi4uZXh0ZW5kZWRTb3VyY2UgfTtcbiAgICAgICAgdG9rZW5JZCA9IFN0cmluZyhjYXJkU291cmNlLnRva2VuID8/IFwiXCIpLnRyaW0oKTtcbiAgICAgIH1cbiAgICAgIGlmICgvXnRva2VuX1tBLVphLXowLTlfLV0rJC8udGVzdCh0b2tlbklkKSkge1xuICAgICAgICBzYXZlZENhcmRTdGF0dXMgPSBcInN0b3JhZ2VfZmFpbGVkXCI7XG4gICAgICAgIGNvbnN0IGV4aXN0aW5nID0gYXdhaXQgc2VydmljZUZldGNoKFxuICAgICAgICAgIGAvc2F2ZWRfY2FyZF9wcm92aWRlcj9zZWxlY3Q9aWQmdXNlcl9pZD1lcS4ke1xuICAgICAgICAgICAgZW5jb2RlVVJJQ29tcG9uZW50KHVzZXIuaWQpXG4gICAgICAgICAgfWAgK1xuICAgICAgICAgICAgYCZwcm92aWRlcj1lcS5tb3lhc2FyJm1veWFzYXJfdG9rZW5faWQ9ZXEuJHtcbiAgICAgICAgICAgICAgZW5jb2RlVVJJQ29tcG9uZW50KHRva2VuSWQpXG4gICAgICAgICAgICB9JmxpbWl0PTFgLFxuICAgICAgICApO1xuICAgICAgICBpZiAoIUFycmF5LmlzQXJyYXkoZXhpc3RpbmcpIHx8IGV4aXN0aW5nLmxlbmd0aCA9PT0gMCkge1xuICAgICAgICAgIGNvbnN0IG1hc2tlZE51bWJlciA9IFN0cmluZyhjYXJkU291cmNlLm51bWJlciA/PyBcIlwiKTtcbiAgICAgICAgICBjb25zdCBsYXN0NCA9IG1hc2tlZE51bWJlci5yZXBsYWNlKC9cXEQvZywgXCJcIikuc2xpY2UoLTQpO1xuICAgICAgICAgIGNvbnN0IHJvd3MgPSBhd2FpdCBzZXJ2aWNlRmV0Y2goXCIvc2F2ZWRfY2FyZF9wcm92aWRlclwiLCB7XG4gICAgICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICAgICAgaGVhZGVyczogeyBcIlByZWZlclwiOiBcInJldHVybj1yZXByZXNlbnRhdGlvblwiIH0sXG4gICAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgICAgIHVzZXJfaWQ6IHVzZXIuaWQsXG4gICAgICAgICAgICAgIHByb3ZpZGVyOiBcIm1veWFzYXJcIixcbiAgICAgICAgICAgICAgbW95YXNhcl90b2tlbl9pZDogdG9rZW5JZCxcbiAgICAgICAgICAgICAgYnJhbmQ6IGNhcmRTb3VyY2UuY29tcGFueSA9PT0gXCJtYXN0ZXJcIlxuICAgICAgICAgICAgICAgID8gXCJtYXN0ZXJjYXJkXCJcbiAgICAgICAgICAgICAgICA6IGNhcmRTb3VyY2UuY29tcGFueSA/PyBudWxsLFxuICAgICAgICAgICAgICBsYXN0NDogbGFzdDQubGVuZ3RoID09PSA0ID8gbGFzdDQgOiBudWxsLFxuICAgICAgICAgICAgICBob2xkZXJfbmFtZTogY2FyZFNvdXJjZS5uYW1lID8/IG51bGwsXG4gICAgICAgICAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICAgICAgICAgIH0pLFxuICAgICAgICAgIH0pO1xuICAgICAgICAgIHNhdmVkQ2FyZCA9IEFycmF5LmlzQXJyYXkocm93cykgJiYgcm93cy5sZW5ndGggPiAwO1xuICAgICAgICB9IGVsc2Uge1xuICAgICAgICAgIHNhdmVkQ2FyZCA9IHRydWU7XG4gICAgICAgIH1cbiAgICAgICAgc2F2ZWRDYXJkU3RhdHVzID0gc2F2ZWRDYXJkID8gXCJzYXZlZFwiIDogXCJzdG9yYWdlX2ZhaWxlZFwiO1xuICAgICAgfVxuICAgIH0gY2F0Y2gge1xuICAgICAgc2F2ZWRDYXJkID0gZmFsc2U7XG4gICAgICBzYXZlZENhcmRTdGF0dXMgPSBcInN0b3JhZ2VfZmFpbGVkXCI7XG4gICAgfVxuICB9XG4gIHJldHVybiBqc29uKHtcbiAgICBwYXltZW50SWQsXG4gICAgc3RhdHVzOiBwYXltZW50Py5zdGF0dXMgPz8gXCJ1bmtub3duXCIsXG4gICAgdmVyaWZpZWQsXG4gICAgc2F2ZWRDYXJkLFxuICAgIHNhdmVkQ2FyZFN0YXR1cyxcbiAgICBvcmRlclBheW1lbnRTdGF0dXM6IHRhcmdldFBheW1lbnRTdGF0dXMsXG4gICAgZmluYWxpemVkT3JkZXIsXG4gIH0pO1xufVxuXG5pZiAoaW1wb3J0Lm1ldGEubWFpbikgRGVuby5zZXJ2ZShoYW5kbGVSZXF1ZXN0KTtcbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSxTQUNFLGtCQUFrQixFQUNsQixrQkFBa0IsRUFDbEIsaUJBQWlCLEVBQ2pCLGNBQWMsRUFDZCxZQUFZLEVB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
// denoCacheMetadata=6957217710184481230,14958569935467962289