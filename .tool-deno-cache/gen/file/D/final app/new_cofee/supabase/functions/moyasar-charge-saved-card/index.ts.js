import { amountInMinorUnits, getUserFromRequest, moyasarApiRequest, moyasarRequest, serviceFetch, userRpc } from "../_shared/moyasar.ts";
const json = (body, status = 200)=>new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json"
    }
  });
export async function savedCardAttemptId(target, failedId = "") {
  const digest = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(`moyasar-saved-card:${target}:${failedId}`)));
  digest[6] = digest[6] & 0x0f | 0x50;
  digest[8] = digest[8] & 0x3f | 0x80;
  const hex = [
    ...digest.slice(0, 16)
  ].map((b)=>b.toString(16).padStart(2, "0")).join("");
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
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
  try {
    body = await req.json();
  } catch  {
    return json({
      error: "Invalid JSON"
    }, 400);
  }
  const checkout = body?.checkout;
  const savedCardId = String(body?.savedCardId ?? "").trim();
  const subscriptionId = String(body?.subscriptionId ?? "").trim();
  const validCheckout = checkout && typeof checkout === "object" && !Array.isArray(checkout);
  if (!savedCardId || !subscriptionId && !validCheckout) {
    return json({
      error: "Checkout and saved card are required"
    }, 400);
  }
  const cardRows = await serviceFetch(`/saved_card_provider?select=id,user_id,provider,moyasar_token_id,is_active` + `&id=eq.${encodeURIComponent(savedCardId)}&user_id=eq.${encodeURIComponent(user.id)}` + `&provider=eq.moyasar&limit=1`);
  const card = Array.isArray(cardRows) ? cardRows[0] : null;
  if (!card?.is_active || !String(card.moyasar_token_id ?? "")) {
    return json({
      error: "Saved card not found"
    }, 404);
  }
  if (subscriptionId) {
    if (!/^[0-9a-f-]{36}$/i.test(subscriptionId) || body?.orderId || body?.checkout) {
      return json({
        error: "Invalid subscription details"
      }, 400);
    }
    const rows = await serviceFetch(`/subscriptions?select=id,user_id,status,plan(price,currency_code)` + `&id=eq.${encodeURIComponent(subscriptionId)}&limit=1`);
    const subscription = Array.isArray(rows) ? rows[0] : null;
    if (!subscription || subscription.user_id !== user.id) {
      return json({
        error: "Subscription not found"
      }, 404);
    }
    if (subscription.status !== "pending_payment") {
      return json({
        error: "Subscription is not pending payment"
      }, 409);
    }
    const amount = Number(subscription.plan?.price ?? 0);
    const currency = String(subscription.plan?.currency_code ?? "SAR").toUpperCase();
    const minorAmount = amountInMinorUnits(amount, currency);
    if (minorAmount < 100) return json({
      error: "Invalid payment amount"
    }, 400);
    const paymentId = crypto.randomUUID();
    await serviceFetch("/payment_transactions", {
      method: "POST",
      headers: {
        "Prefer": "return=minimal"
      },
      body: JSON.stringify({
        subscription_id: subscriptionId,
        provider: "moyasar",
        provider_reference: paymentId,
        amount,
        currency_code: currency,
        status: "pending",
        verified_by_server: false
      })
    });
    try {
      const payment = await moyasarApiRequest("payments", {
        method: "POST",
        body: JSON.stringify({
          given_id: paymentId,
          amount: minorAmount,
          currency,
          description: `Saved card subscription ${subscriptionId}`,
          metadata: {
            user_id: user.id,
            subscription_id: subscriptionId
          },
          source: {
            type: "token",
            token: card.moyasar_token_id,
            "3ds": true
          }
        })
      });
      return json({
        chargeId: payment?.id ?? paymentId,
        status: payment?.status ?? "pending",
        transactionUrl: payment?.source?.transaction_url ?? null,
        requiresRedirect: Boolean(payment?.source?.transaction_url)
      });
    } catch  {
      // Keep the provider reference for verification/retry after a network
      // timeout; the provider may have accepted the charge already.
      return json({
        chargeId: paymentId,
        status: "pending",
        reused: true
      });
    }
  }
  const branchId = String(checkout.branch_id ?? "").trim();
  const lines = checkout.lines;
  const fulfillmentType = String(checkout.fulfillment_type ?? "");
  const methodCode = String(checkout.payment_method_code ?? "card").toLowerCase();
  const checkoutKey = String(checkout.idempotency_key ?? "").trim();
  const zoneId = String(checkout.delivery_zone_id ?? "").trim();
  const addressId = String(checkout.address_id ?? "").trim();
  const couponCode = String(checkout.coupon_code ?? "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(branchId) || !Array.isArray(lines) || !lines.length || lines.length > 100 || !checkoutKey || ![
    "pickup",
    "delivery"
  ].includes(fulfillmentType) || ![
    "card",
    "mada"
  ].includes(methodCode) || fulfillmentType === "delivery" && (!zoneId || !addressId)) {
    return json({
      error: "Invalid checkout details"
    }, 400);
  }
  const quoteRows = await userRpc(req, "quote_checkout", {
    p_branch_id: branchId,
    p_lines: lines,
    p_fulfillment_type: fulfillmentType,
    ...zoneId ? {
      p_delivery_zone_id: zoneId
    } : {},
    ...addressId ? {
      p_address_id: addressId
    } : {},
    ...couponCode ? {
      p_coupon_code: couponCode
    } : {}
  });
  const quote = Array.isArray(quoteRows) ? quoteRows[0] : null;
  if (!quote) return json({
    error: "Checkout quote unavailable"
  }, 409);
  const methodRows = await serviceFetch(`/payment_methods?select=id,code,is_online,is_active&code=eq.${methodCode}&limit=1`);
  const method = Array.isArray(methodRows) ? methodRows[0] : null;
  if (!method?.is_active || !method?.is_online) return json({
    error: "Payment method unavailable"
  }, 409);
  const amount = quote.grand_total;
  const currency = String(quote.currency_code ?? "SAR").toUpperCase();
  const minorAmount = amountInMinorUnits(amount, currency);
  if (minorAmount < 100) return json({
    error: "Invalid payment amount"
  }, 400);
  const oldRows = await serviceFetch(`/moyasar_checkout_intents?select=payment_id,status,amount,currency_code` + `&user_id=eq.${encodeURIComponent(user.id)}&checkout_key=eq.${encodeURIComponent(checkoutKey)}` + `&status=in.(pending,captured,finalized)&limit=1`);
  const old = Array.isArray(oldRows) ? oldRows[0] : null;
  if (old?.status === "finalized") return json({
    error: "Checkout already paid"
  }, 409);
  let paymentId = String(old?.payment_id ?? crypto.randomUUID());
  let payment;
  if (old?.status === "pending") {
    try {
      payment = await moyasarRequest(paymentId);
    } catch  {
      return json({
        chargeId: paymentId,
        status: "pending",
        reused: true
      }, 200);
    }
    if (payment?.status === "paid") {
      return json({
        chargeId: paymentId,
        status: "paid",
        reused: true
      }, 200);
    }
    if (payment?.status === "initiated") {
      return json({
        chargeId: paymentId,
        status: "initiated",
        transactionUrl: payment?.source?.transaction_url ?? null,
        requiresRedirect: Boolean(payment?.source?.transaction_url),
        reused: true
      }, 200);
    }
    if (payment?.status !== "failed") {
      return json({
        chargeId: paymentId,
        status: "pending",
        reused: true
      }, 200);
    }
    paymentId = crypto.randomUUID();
  }
  if (!old || paymentId !== String(old.payment_id)) {
    await serviceFetch("/moyasar_checkout_intents", {
      method: "POST",
      headers: {
        "Prefer": "return=minimal"
      },
      body: JSON.stringify({
        payment_id: paymentId,
        user_id: user.id,
        checkout_key: checkoutKey,
        checkout_payload: checkout,
        amount,
        currency_code: currency,
        status: "pending"
      })
    });
  }
  try {
    payment = await moyasarApiRequest("payments", {
      method: "POST",
      body: JSON.stringify({
        given_id: paymentId,
        amount: minorAmount,
        currency,
        description: `Saved card checkout ${branchId}`,
        metadata: {
          user_id: user.id
        },
        source: {
          type: "token",
          token: card.moyasar_token_id,
          "3ds": true
        }
      })
    });
    return json({
      chargeId: payment?.id ?? paymentId,
      status: payment?.status ?? "pending",
      transactionUrl: payment?.source?.transaction_url ?? null,
      requiresRedirect: Boolean(payment?.source?.transaction_url)
    });
  } catch  {
    // Reconcile by the same id on retry; never mint a second charge on timeout.
    return json({
      chargeId: paymentId,
      status: "pending",
      reused: true
    });
  }
}
if (import.meta.main) Deno.serve(handleRequest);
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9tb3lhc2FyLWNoYXJnZS1zYXZlZC1jYXJkL2luZGV4LnRzIl0sInNvdXJjZXNDb250ZW50IjpbImltcG9ydCB7XG4gIGFtb3VudEluTWlub3JVbml0cyxcbiAgZ2V0VXNlckZyb21SZXF1ZXN0LFxuICBtb3lhc2FyQXBpUmVxdWVzdCxcbiAgbW95YXNhclJlcXVlc3QsXG4gIHNlcnZpY2VGZXRjaCxcbiAgdXNlclJwYyxcbn0gZnJvbSBcIi4uL19zaGFyZWQvbW95YXNhci50c1wiO1xuXG5jb25zdCBqc29uID0gKGJvZHk6IHVua25vd24sIHN0YXR1cyA9IDIwMCkgPT4gbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KGJvZHkpLCB7XG4gIHN0YXR1cyxcbiAgaGVhZGVyczogeyBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIiB9LFxufSk7XG5cbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBzYXZlZENhcmRBdHRlbXB0SWQodGFyZ2V0OiBzdHJpbmcsIGZhaWxlZElkID0gXCJcIik6IFByb21pc2U8c3RyaW5nPiB7XG4gIGNvbnN0IGRpZ2VzdCA9IG5ldyBVaW50OEFycmF5KGF3YWl0IGNyeXB0by5zdWJ0bGUuZGlnZXN0KFxuICAgIFwiU0hBLTI1NlwiLFxuICAgIG5ldyBUZXh0RW5jb2RlcigpLmVuY29kZShgbW95YXNhci1zYXZlZC1jYXJkOiR7dGFyZ2V0fToke2ZhaWxlZElkfWApLFxuICApKTtcbiAgZGlnZXN0WzZdID0gKGRpZ2VzdFs2XSAmIDB4MGYpIHwgMHg1MDtcbiAgZGlnZXN0WzhdID0gKGRpZ2VzdFs4XSAmIDB4M2YpIHwgMHg4MDtcbiAgY29uc3QgaGV4ID0gWy4uLmRpZ2VzdC5zbGljZSgwLCAxNildLm1hcCgoYikgPT4gYi50b1N0cmluZygxNikucGFkU3RhcnQoMiwgXCIwXCIpKS5qb2luKFwiXCIpO1xuICByZXR1cm4gYCR7aGV4LnNsaWNlKDAsIDgpfS0ke2hleC5zbGljZSg4LCAxMil9LSR7aGV4LnNsaWNlKDEyLCAxNil9LSR7aGV4LnNsaWNlKDE2LCAyMCl9LSR7aGV4LnNsaWNlKDIwKX1gO1xufVxuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlUmVxdWVzdChyZXE6IFJlcXVlc3QpOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJNZXRob2Qgbm90IGFsbG93ZWRcIiB9LCA0MDUpO1xuICBjb25zdCB1c2VyID0gYXdhaXQgZ2V0VXNlckZyb21SZXF1ZXN0KHJlcSk7XG4gIGlmICghdXNlcikgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJVbmF1dGhvcml6ZWRcIiB9LCA0MDEpO1xuXG4gIGxldCBib2R5OiBhbnk7XG4gIHRyeSB7XG4gICAgYm9keSA9IGF3YWl0IHJlcS5qc29uKCk7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiSW52YWxpZCBKU09OXCIgfSwgNDAwKTtcbiAgfVxuICBjb25zdCBjaGVja291dCA9IGJvZHk/LmNoZWNrb3V0O1xuICBjb25zdCBzYXZlZENhcmRJZCA9IFN0cmluZyhib2R5Py5zYXZlZENhcmRJZCA/PyBcIlwiKS50cmltKCk7XG4gIGNvbnN0IHN1YnNjcmlwdGlvbklkID0gU3RyaW5nKGJvZHk/LnN1YnNjcmlwdGlvbklkID8/IFwiXCIpLnRyaW0oKTtcbiAgY29uc3QgdmFsaWRDaGVja291dCA9IGNoZWNrb3V0ICYmIHR5cGVvZiBjaGVja291dCA9PT0gXCJvYmplY3RcIiAmJiAhQXJyYXkuaXNBcnJheShjaGVja291dCk7XG4gIGlmICghc2F2ZWRDYXJkSWQgfHwgKCFzdWJzY3JpcHRpb25JZCAmJiAhdmFsaWRDaGVja291dCkpIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcIkNoZWNrb3V0IGFuZCBzYXZlZCBjYXJkIGFyZSByZXF1aXJlZFwiIH0sIDQwMCk7XG4gIH1cblxuICBjb25zdCBjYXJkUm93cyA9IGF3YWl0IHNlcnZpY2VGZXRjaChcbiAgICBgL3NhdmVkX2NhcmRfcHJvdmlkZXI/c2VsZWN0PWlkLHVzZXJfaWQscHJvdmlkZXIsbW95YXNhcl90b2tlbl9pZCxpc19hY3RpdmVgICtcbiAgICAgIGAmaWQ9ZXEuJHtlbmNvZGVVUklDb21wb25lbnQoc2F2ZWRDYXJkSWQpfSZ1c2VyX2lkPWVxLiR7ZW5jb2RlVVJJQ29tcG9uZW50KHVzZXIuaWQpfWAgK1xuICAgICAgYCZwcm92aWRlcj1lcS5tb3lhc2FyJmxpbWl0PTFgLFxuICApO1xuICBjb25zdCBjYXJkID0gQXJyYXkuaXNBcnJheShjYXJkUm93cykgPyBjYXJkUm93c1swXSA6IG51bGw7XG4gIGlmICghY2FyZD8uaXNfYWN0aXZlIHx8ICFTdHJpbmcoY2FyZC5tb3lhc2FyX3Rva2VuX2lkID8/IFwiXCIpKSB7XG4gICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJTYXZlZCBjYXJkIG5vdCBmb3VuZFwiIH0sIDQwNCk7XG4gIH1cblxuICBpZiAoc3Vic2NyaXB0aW9uSWQpIHtcbiAgICBpZiAoIS9eWzAtOWEtZi1dezM2fSQvaS50ZXN0KHN1YnNjcmlwdGlvbklkKSB8fCBib2R5Py5vcmRlcklkIHx8IGJvZHk/LmNoZWNrb3V0KSB7XG4gICAgICByZXR1cm4ganNvbih7IGVycm9yOiBcIkludmFsaWQgc3Vic2NyaXB0aW9uIGRldGFpbHNcIiB9LCA0MDApO1xuICAgIH1cbiAgICBjb25zdCByb3dzID0gYXdhaXQgc2VydmljZUZldGNoKFxuICAgICAgYC9zdWJzY3JpcHRpb25zP3NlbGVjdD1pZCx1c2VyX2lkLHN0YXR1cyxwbGFuKHByaWNlLGN1cnJlbmN5X2NvZGUpYCArXG4gICAgICAgIGAmaWQ9ZXEuJHtlbmNvZGVVUklDb21wb25lbnQoc3Vic2NyaXB0aW9uSWQpfSZsaW1pdD0xYCxcbiAgICApO1xuICAgIGNvbnN0IHN1YnNjcmlwdGlvbiA9IEFycmF5LmlzQXJyYXkocm93cykgPyByb3dzWzBdIDogbnVsbDtcbiAgICBpZiAoIXN1YnNjcmlwdGlvbiB8fCBzdWJzY3JpcHRpb24udXNlcl9pZCAhPT0gdXNlci5pZCkge1xuICAgICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJTdWJzY3JpcHRpb24gbm90IGZvdW5kXCIgfSwgNDA0KTtcbiAgICB9XG4gICAgaWYgKHN1YnNjcmlwdGlvbi5zdGF0dXMgIT09IFwicGVuZGluZ19wYXltZW50XCIpIHtcbiAgICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiU3Vic2NyaXB0aW9uIGlzIG5vdCBwZW5kaW5nIHBheW1lbnRcIiB9LCA0MDkpO1xuICAgIH1cbiAgICBjb25zdCBhbW91bnQgPSBOdW1iZXIoc3Vic2NyaXB0aW9uLnBsYW4/LnByaWNlID8/IDApO1xuICAgIGNvbnN0IGN1cnJlbmN5ID0gU3RyaW5nKHN1YnNjcmlwdGlvbi5wbGFuPy5jdXJyZW5jeV9jb2RlID8/IFwiU0FSXCIpLnRvVXBwZXJDYXNlKCk7XG4gICAgY29uc3QgbWlub3JBbW91bnQgPSBhbW91bnRJbk1pbm9yVW5pdHMoYW1vdW50LCBjdXJyZW5jeSk7XG4gICAgaWYgKG1pbm9yQW1vdW50IDwgMTAwKSByZXR1cm4ganNvbih7IGVycm9yOiBcIkludmFsaWQgcGF5bWVudCBhbW91bnRcIiB9LCA0MDApO1xuXG4gICAgY29uc3QgcGF5bWVudElkID0gY3J5cHRvLnJhbmRvbVVVSUQoKTtcbiAgICBhd2FpdCBzZXJ2aWNlRmV0Y2goXCIvcGF5bWVudF90cmFuc2FjdGlvbnNcIiwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGhlYWRlcnM6IHsgXCJQcmVmZXJcIjogXCJyZXR1cm49bWluaW1hbFwiIH0sXG4gICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgIHN1YnNjcmlwdGlvbl9pZDogc3Vic2NyaXB0aW9uSWQsXG4gICAgICAgIHByb3ZpZGVyOiBcIm1veWFzYXJcIixcbiAgICAgICAgcHJvdmlkZXJfcmVmZXJlbmNlOiBwYXltZW50SWQsXG4gICAgICAgIGFtb3VudCxcbiAgICAgICAgY3VycmVuY3lfY29kZTogY3VycmVuY3ksXG4gICAgICAgIHN0YXR1czogXCJwZW5kaW5nXCIsXG4gICAgICAgIHZlcmlmaWVkX2J5X3NlcnZlcjogZmFsc2UsXG4gICAgICB9KSxcbiAgICB9KTtcbiAgICB0cnkge1xuICAgICAgY29uc3QgcGF5bWVudCA9IGF3YWl0IG1veWFzYXJBcGlSZXF1ZXN0KFwicGF5bWVudHNcIiwge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgZ2l2ZW5faWQ6IHBheW1lbnRJZCxcbiAgICAgICAgICBhbW91bnQ6IG1pbm9yQW1vdW50LFxuICAgICAgICAgIGN1cnJlbmN5LFxuICAgICAgICAgIGRlc2NyaXB0aW9uOiBgU2F2ZWQgY2FyZCBzdWJzY3JpcHRpb24gJHtzdWJzY3JpcHRpb25JZH1gLFxuICAgICAgICAgIG1ldGFkYXRhOiB7IHVzZXJfaWQ6IHVzZXIuaWQsIHN1YnNjcmlwdGlvbl9pZDogc3Vic2NyaXB0aW9uSWQgfSxcbiAgICAgICAgICBzb3VyY2U6IHsgdHlwZTogXCJ0b2tlblwiLCB0b2tlbjogY2FyZC5tb3lhc2FyX3Rva2VuX2lkLCBcIjNkc1wiOiB0cnVlIH0sXG4gICAgICAgIH0pLFxuICAgICAgfSk7XG4gICAgICByZXR1cm4ganNvbih7XG4gICAgICAgIGNoYXJnZUlkOiBwYXltZW50Py5pZCA/PyBwYXltZW50SWQsXG4gICAgICAgIHN0YXR1czogcGF5bWVudD8uc3RhdHVzID8/IFwicGVuZGluZ1wiLFxuICAgICAgICB0cmFuc2FjdGlvblVybDogcGF5bWVudD8uc291cmNlPy50cmFuc2FjdGlvbl91cmwgPz8gbnVsbCxcbiAgICAgICAgcmVxdWlyZXNSZWRpcmVjdDogQm9vbGVhbihwYXltZW50Py5zb3VyY2U/LnRyYW5zYWN0aW9uX3VybCksXG4gICAgICB9KTtcbiAgICB9IGNhdGNoIHtcbiAgICAgIC8vIEtlZXAgdGhlIHByb3ZpZGVyIHJlZmVyZW5jZSBmb3IgdmVyaWZpY2F0aW9uL3JldHJ5IGFmdGVyIGEgbmV0d29ya1xuICAgICAgLy8gdGltZW91dDsgdGhlIHByb3ZpZGVyIG1heSBoYXZlIGFjY2VwdGVkIHRoZSBjaGFyZ2UgYWxyZWFkeS5cbiAgICAgIHJldHVybiBqc29uKHsgY2hhcmdlSWQ6IHBheW1lbnRJZCwgc3RhdHVzOiBcInBlbmRpbmdcIiwgcmV1c2VkOiB0cnVlIH0pO1xuICAgIH1cbiAgfVxuXG4gIGNvbnN0IGJyYW5jaElkID0gU3RyaW5nKGNoZWNrb3V0LmJyYW5jaF9pZCA/PyBcIlwiKS50cmltKCk7XG4gIGNvbnN0IGxpbmVzID0gY2hlY2tvdXQubGluZXM7XG4gIGNvbnN0IGZ1bGZpbGxtZW50VHlwZSA9IFN0cmluZyhjaGVja291dC5mdWxmaWxsbWVudF90eXBlID8/IFwiXCIpO1xuICBjb25zdCBtZXRob2RDb2RlID0gU3RyaW5nKGNoZWNrb3V0LnBheW1lbnRfbWV0aG9kX2NvZGUgPz8gXCJjYXJkXCIpLnRvTG93ZXJDYXNlKCk7XG4gIGNvbnN0IGNoZWNrb3V0S2V5ID0gU3RyaW5nKGNoZWNrb3V0LmlkZW1wb3RlbmN5X2tleSA/PyBcIlwiKS50cmltKCk7XG4gIGNvbnN0IHpvbmVJZCA9IFN0cmluZyhjaGVja291dC5kZWxpdmVyeV96b25lX2lkID8/IFwiXCIpLnRyaW0oKTtcbiAgY29uc3QgYWRkcmVzc0lkID0gU3RyaW5nKGNoZWNrb3V0LmFkZHJlc3NfaWQgPz8gXCJcIikudHJpbSgpO1xuICBjb25zdCBjb3Vwb25Db2RlID0gU3RyaW5nKGNoZWNrb3V0LmNvdXBvbl9jb2RlID8/IFwiXCIpLnRyaW0oKTtcbiAgaWYgKCEvXlswLTlhLWYtXXszNn0kL2kudGVzdChicmFuY2hJZCkgfHwgIUFycmF5LmlzQXJyYXkobGluZXMpIHx8ICFsaW5lcy5sZW5ndGggfHxcbiAgICBsaW5lcy5sZW5ndGggPiAxMDAgfHwgIWNoZWNrb3V0S2V5IHx8ICFbXCJwaWNrdXBcIiwgXCJkZWxpdmVyeVwiXS5pbmNsdWRlcyhmdWxmaWxsbWVudFR5cGUpIHx8XG4gICAgIVtcImNhcmRcIiwgXCJtYWRhXCJdLmluY2x1ZGVzKG1ldGhvZENvZGUpIHx8XG4gICAgKGZ1bGZpbGxtZW50VHlwZSA9PT0gXCJkZWxpdmVyeVwiICYmICghem9uZUlkIHx8ICFhZGRyZXNzSWQpKSkge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiSW52YWxpZCBjaGVja291dCBkZXRhaWxzXCIgfSwgNDAwKTtcbiAgfVxuXG4gIGNvbnN0IHF1b3RlUm93cyA9IGF3YWl0IHVzZXJScGMocmVxLCBcInF1b3RlX2NoZWNrb3V0XCIsIHtcbiAgICBwX2JyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgcF9saW5lczogbGluZXMsXG4gICAgcF9mdWxmaWxsbWVudF90eXBlOiBmdWxmaWxsbWVudFR5cGUsXG4gICAgLi4uKHpvbmVJZCA/IHsgcF9kZWxpdmVyeV96b25lX2lkOiB6b25lSWQgfSA6IHt9KSxcbiAgICAuLi4oYWRkcmVzc0lkID8geyBwX2FkZHJlc3NfaWQ6IGFkZHJlc3NJZCB9IDoge30pLFxuICAgIC4uLihjb3Vwb25Db2RlID8geyBwX2NvdXBvbl9jb2RlOiBjb3Vwb25Db2RlIH0gOiB7fSksXG4gIH0pO1xuICBjb25zdCBxdW90ZSA9IEFycmF5LmlzQXJyYXkocXVvdGVSb3dzKSA/IHF1b3RlUm93c1swXSA6IG51bGw7XG4gIGlmICghcXVvdGUpIHJldHVybiBqc29uKHsgZXJyb3I6IFwiQ2hlY2tvdXQgcXVvdGUgdW5hdmFpbGFibGVcIiB9LCA0MDkpO1xuICBjb25zdCBtZXRob2RSb3dzID0gYXdhaXQgc2VydmljZUZldGNoKFxuICAgIGAvcGF5bWVudF9tZXRob2RzP3NlbGVjdD1pZCxjb2RlLGlzX29ubGluZSxpc19hY3RpdmUmY29kZT1lcS4ke21ldGhvZENvZGV9JmxpbWl0PTFgLFxuICApO1xuICBjb25zdCBtZXRob2QgPSBBcnJheS5pc0FycmF5KG1ldGhvZFJvd3MpID8gbWV0aG9kUm93c1swXSA6IG51bGw7XG4gIGlmICghbWV0aG9kPy5pc19hY3RpdmUgfHwgIW1ldGhvZD8uaXNfb25saW5lKSByZXR1cm4ganNvbih7IGVycm9yOiBcIlBheW1lbnQgbWV0aG9kIHVuYXZhaWxhYmxlXCIgfSwgNDA5KTtcblxuICBjb25zdCBhbW91bnQgPSBxdW90ZS5ncmFuZF90b3RhbDtcbiAgY29uc3QgY3VycmVuY3kgPSBTdHJpbmcocXVvdGUuY3VycmVuY3lfY29kZSA/PyBcIlNBUlwiKS50b1VwcGVyQ2FzZSgpO1xuICBjb25zdCBtaW5vckFtb3VudCA9IGFtb3VudEluTWlub3JVbml0cyhhbW91bnQsIGN1cnJlbmN5KTtcbiAgaWYgKG1pbm9yQW1vdW50IDwgMTAwKSByZXR1cm4ganNvbih7IGVycm9yOiBcIkludmFsaWQgcGF5bWVudCBhbW91bnRcIiB9LCA0MDApO1xuXG4gIGNvbnN0IG9sZFJvd3MgPSBhd2FpdCBzZXJ2aWNlRmV0Y2goXG4gICAgYC9tb3lhc2FyX2NoZWNrb3V0X2ludGVudHM/c2VsZWN0PXBheW1lbnRfaWQsc3RhdHVzLGFtb3VudCxjdXJyZW5jeV9jb2RlYCArXG4gICAgICBgJnVzZXJfaWQ9ZXEuJHtlbmNvZGVVUklDb21wb25lbnQodXNlci5pZCl9JmNoZWNrb3V0X2tleT1lcS4ke2VuY29kZVVSSUNvbXBvbmVudChjaGVja291dEtleSl9YCArXG4gICAgICBgJnN0YXR1cz1pbi4ocGVuZGluZyxjYXB0dXJlZCxmaW5hbGl6ZWQpJmxpbWl0PTFgLFxuICApO1xuICBjb25zdCBvbGQgPSBBcnJheS5pc0FycmF5KG9sZFJvd3MpID8gb2xkUm93c1swXSA6IG51bGw7XG4gIGlmIChvbGQ/LnN0YXR1cyA9PT0gXCJmaW5hbGl6ZWRcIikgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJDaGVja291dCBhbHJlYWR5IHBhaWRcIiB9LCA0MDkpO1xuXG4gIGxldCBwYXltZW50SWQgPSBTdHJpbmcob2xkPy5wYXltZW50X2lkID8/IGNyeXB0by5yYW5kb21VVUlEKCkpO1xuICBsZXQgcGF5bWVudDogYW55O1xuICBpZiAob2xkPy5zdGF0dXMgPT09IFwicGVuZGluZ1wiKSB7XG4gICAgdHJ5IHtcbiAgICAgIHBheW1lbnQgPSBhd2FpdCBtb3lhc2FyUmVxdWVzdChwYXltZW50SWQpO1xuICAgIH0gY2F0Y2gge1xuICAgICAgcmV0dXJuIGpzb24oeyBjaGFyZ2VJZDogcGF5bWVudElkLCBzdGF0dXM6IFwicGVuZGluZ1wiLCByZXVzZWQ6IHRydWUgfSwgMjAwKTtcbiAgICB9XG4gICAgaWYgKHBheW1lbnQ/LnN0YXR1cyA9PT0gXCJwYWlkXCIpIHtcbiAgICAgIHJldHVybiBqc29uKHsgY2hhcmdlSWQ6IHBheW1lbnRJZCwgc3RhdHVzOiBcInBhaWRcIiwgcmV1c2VkOiB0cnVlIH0sIDIwMCk7XG4gICAgfVxuICAgIGlmIChwYXltZW50Py5zdGF0dXMgPT09IFwiaW5pdGlhdGVkXCIpIHtcbiAgICAgIHJldHVybiBqc29uKHtcbiAgICAgICAgY2hhcmdlSWQ6IHBheW1lbnRJZCxcbiAgICAgICAgc3RhdHVzOiBcImluaXRpYXRlZFwiLFxuICAgICAgICB0cmFuc2FjdGlvblVybDogcGF5bWVudD8uc291cmNlPy50cmFuc2FjdGlvbl91cmwgPz8gbnVsbCxcbiAgICAgICAgcmVxdWlyZXNSZWRpcmVjdDogQm9vbGVhbihwYXltZW50Py5zb3VyY2U/LnRyYW5zYWN0aW9uX3VybCksXG4gICAgICAgIHJldXNlZDogdHJ1ZSxcbiAgICAgIH0sIDIwMCk7XG4gICAgfVxuICAgIGlmIChwYXltZW50Py5zdGF0dXMgIT09IFwiZmFpbGVkXCIpIHtcbiAgICAgIHJldHVybiBqc29uKHsgY2hhcmdlSWQ6IHBheW1lbnRJZCwgc3RhdHVzOiBcInBlbmRpbmdcIiwgcmV1c2VkOiB0cnVlIH0sIDIwMCk7XG4gICAgfVxuICAgIHBheW1lbnRJZCA9IGNyeXB0by5yYW5kb21VVUlEKCk7XG4gIH1cblxuICBpZiAoIW9sZCB8fCBwYXltZW50SWQgIT09IFN0cmluZyhvbGQucGF5bWVudF9pZCkpIHtcbiAgICBhd2FpdCBzZXJ2aWNlRmV0Y2goXCIvbW95YXNhcl9jaGVja291dF9pbnRlbnRzXCIsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBoZWFkZXJzOiB7IFwiUHJlZmVyXCI6IFwicmV0dXJuPW1pbmltYWxcIiB9LFxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICBwYXltZW50X2lkOiBwYXltZW50SWQsXG4gICAgICAgIHVzZXJfaWQ6IHVzZXIuaWQsXG4gICAgICAgIGNoZWNrb3V0X2tleTogY2hlY2tvdXRLZXksXG4gICAgICAgIGNoZWNrb3V0X3BheWxvYWQ6IGNoZWNrb3V0LFxuICAgICAgICBhbW91bnQsXG4gICAgICAgIGN1cnJlbmN5X2NvZGU6IGN1cnJlbmN5LFxuICAgICAgICBzdGF0dXM6IFwicGVuZGluZ1wiLFxuICAgICAgfSksXG4gICAgfSk7XG4gIH1cblxuICB0cnkge1xuICAgIHBheW1lbnQgPSBhd2FpdCBtb3lhc2FyQXBpUmVxdWVzdChcInBheW1lbnRzXCIsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgIGdpdmVuX2lkOiBwYXltZW50SWQsXG4gICAgICAgIGFtb3VudDogbWlub3JBbW91bnQsXG4gICAgICAgIGN1cnJlbmN5LFxuICAgICAgICBkZXNjcmlwdGlvbjogYFNhdmVkIGNhcmQgY2hlY2tvdXQgJHticmFuY2hJZH1gLFxuICAgICAgICBtZXRhZGF0YTogeyB1c2VyX2lkOiB1c2VyLmlkIH0sXG4gICAgICAgIHNvdXJjZTogeyB0eXBlOiBcInRva2VuXCIsIHRva2VuOiBjYXJkLm1veWFzYXJfdG9rZW5faWQsIFwiM2RzXCI6IHRydWUgfSxcbiAgICAgIH0pLFxuICAgIH0pO1xuICAgIHJldHVybiBqc29uKHtcbiAgICAgIGNoYXJnZUlkOiBwYXltZW50Py5pZCA/PyBwYXltZW50SWQsXG4gICAgICBzdGF0dXM6IHBheW1lbnQ/LnN0YXR1cyA/PyBcInBlbmRpbmdcIixcbiAgICAgIHRyYW5zYWN0aW9uVXJsOiBwYXltZW50Py5zb3VyY2U/LnRyYW5zYWN0aW9uX3VybCA/PyBudWxsLFxuICAgICAgcmVxdWlyZXNSZWRpcmVjdDogQm9vbGVhbihwYXltZW50Py5zb3VyY2U/LnRyYW5zYWN0aW9uX3VybCksXG4gICAgfSk7XG4gIH0gY2F0Y2gge1xuICAgIC8vIFJlY29uY2lsZSBieSB0aGUgc2FtZSBpZCBvbiByZXRyeTsgbmV2ZXIgbWludCBhIHNlY29uZCBjaGFyZ2Ugb24gdGltZW91dC5cbiAgICByZXR1cm4ganNvbih7IGNoYXJnZUlkOiBwYXltZW50SWQsIHN0YXR1czogXCJwZW5kaW5nXCIsIHJldXNlZDogdHJ1ZSB9KTtcbiAgfVxufVxuXG5pZiAoaW1wb3J0Lm1ldGEubWFpbikgRGVuby5zZXJ2ZShoYW5kbGVSZXF1ZXN0KTtcbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSxTQUNFLGtCQUFrQixFQUNsQixrQkFBa0IsRUFDbEIsaUJBQWlCLEVBQ2pCLGNBQWMsRUFDZCxZQUFZLEVBQ1osT0FBTyxRQUNGLHdCQUF3QjtBQUUvQixNQUFNLE9BQU8sQ0FBQyxNQUFlLFNBQVMsR0FBRyxHQUFLLElBQUksU0FBUyxLQUFLLFNBQVMsQ0FBQyxPQUFPO0lBQy9FO0lBQ0EsU0FBUztNQUFFLGdCQUFnQjtJQUFtQjtFQUNoRDtBQUVBLE9BQU8sZUFBZSxtQkFBbUIsTUFBYyxFQUFFLFdBQVcsRUFBRTtFQUNwRSxNQUFNLFNBQVMsSUFBSSxXQUFXLE1BQU0sT0FBTyxNQUFNLENBQUMsTUFBTSxDQUN0RCxXQUNBLElBQUksY0FBYyxNQUFNLENBQUMsQ0FBQyxtQkFBbUIsRUFBRSxPQUFPLENBQUMsRUFBRSxVQUFVO0VBRXJFLE1BQU0sQ0FBQyxFQUFFLEdBQUcsQUFBQyxNQUFNLENBQUMsRUFBRSxHQUFHLE9BQVE7RUFDakMsTUFBTSxDQUFDLEVBQUUsR0FBRyxBQUFDLE1BQU0sQ0FBQyxFQUFFLEdBQUcsT0FBUTtFQUNqQyxNQUFNLE1BQU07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
// denoCacheMetadata=2191896809142863504,6255588566811841514