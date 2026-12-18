import { env, moyasarApiRequest, moyasarRequest, serviceFetch } from "../_shared/moyasar.ts";
import { monotonicPaymentStatus, paymentMatchesTransaction } from "../moyasar-verify-payment/index.ts";
const json = (body, status = 200)=>new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json"
    }
  });
function safeEqual(left, right) {
  let difference = left.length ^ right.length;
  const length = Math.max(left.length, right.length);
  for(let index = 0; index < length; index++){
    difference |= (left.charCodeAt(index) || 0) ^ (right.charCodeAt(index) || 0);
  }
  return difference === 0;
}
export async function handleRequest(req) {
  if (req.method !== "POST") return json({
    error: "Method not allowed"
  }, 405);
  let event;
  try {
    event = await req.json();
  } catch  {
    return json({
      error: "Invalid JSON"
    }, 400);
  }
  const expectedToken = env("MOYASAR_WEBHOOK_SECRET_TOKEN");
  if (typeof event?.secret_token !== "string" || !safeEqual(event.secret_token, expectedToken)) return json({
    error: "Unauthorized"
  }, 401);
  if (event.type === "webhook_verification") {
    const webhookId = String(event?.data?.webhook_id ?? "");
    const code = String(event?.data?.verification_code ?? "");
    if (!/^[0-9a-f-]{36}$/i.test(webhookId) || !/^\d{6}$/.test(code)) {
      return json({
        error: "Invalid verification event"
      }, 400);
    }
    try {
      await moyasarApiRequest(`webhooks/${encodeURIComponent(webhookId)}/verify`, {
        method: "POST",
        body: JSON.stringify({
          code
        })
      });
      return json({
        received: true,
        verification: true
      });
    } catch  {
      return json({
        error: "Webhook verification failed"
      }, 502);
    }
  }
  const mode = env("MOYASAR_MODE");
  if (typeof event?.live !== "boolean" || event.live !== (mode === "production")) {
    return json({
      error: "Wrong payment environment"
    }, 403);
  }
  if (!String(event?.type ?? "").startsWith("payment_")) {
    return json({
      received: true,
      ignored: true
    });
  }
  const paymentId = String(event?.data?.id ?? "").trim();
  if (!/^[0-9a-f-]{36}$/i.test(paymentId)) {
    return json({
      received: true,
      ignored: true
    });
  }
  const intents = await serviceFetch(`/moyasar_checkout_intents?select=payment_id,user_id,amount,currency_code,status,order_id&payment_id=eq.${encodeURIComponent(paymentId)}&limit=1`);
  const intent = Array.isArray(intents) ? intents[0] : null;
  const rows = intent ? [] : await serviceFetch(`/payment_transactions?select=id,order_id,subscription_id,status,amount,currency_code,provider_reference&provider=eq.moyasar&provider_reference=eq.${encodeURIComponent(paymentId)}&limit=1`);
  const tx = Array.isArray(rows) ? rows[0] : null;
  if (!intent && !tx) return json({
    received: true,
    ignored: true
  });
  if (intent?.status === "refunded") {
    return json({
      received: true,
      ignored: true,
      status: "refunded"
    });
  }
  // The notification is only a prompt to reconcile. Confirm the payment with
  // Moyasar directly and bind it to the server-priced internal transaction.
  const payment = await moyasarRequest(paymentId);
  if (!paymentMatchesTransaction(payment, intent ?? tx, paymentId)) {
    return json({
      received: true,
      rejected: "payment_mismatch"
    }, 409);
  }
  const priorStatus = intent ? intent.status === "finalized" ? "captured" : intent.status : tx.status;
  const status = monotonicPaymentStatus(priorStatus, payment.status);
  const verified = status === "captured";
  const orderPaymentStatus = verified ? "paid" : status === "failed" ? "failed" : "pending";
  const eventId = String(event?.id ?? `${event.type}:${paymentId}:${event?.created_at ?? ""}`);
  if (intent) {
    if (intent.status !== "finalized") {
      await serviceFetch(`/moyasar_checkout_intents?payment_id=eq.${encodeURIComponent(paymentId)}&status=neq.finalized`, {
        method: "PATCH",
        body: JSON.stringify({
          status,
          updated_at: new Date().toISOString()
        })
      });
    }
    if (verified) {
      await serviceFetch("/rpc/finalize_moyasar_checkout", {
        method: "POST",
        body: JSON.stringify({
          p_payment_id: paymentId,
          p_user_id: intent.user_id
        })
      });
    }
  } else {
    await serviceFetch(`/payment_transactions?provider=eq.moyasar&provider_reference=eq.${encodeURIComponent(paymentId)}${verified ? "" : "&status=neq.captured"}`, {
      method: "PATCH",
      body: JSON.stringify({
        status,
        verified_by_server: verified,
        ...verified ? {
          paid_at: new Date().toISOString()
        } : {},
        card_brand: payment?.source?.company ?? null,
        card_last4: String(payment?.source?.number ?? "").slice(-4) || null,
        card_holder_name: payment?.source?.name ?? null
      })
    });
  }
  if (!intent && tx.order_id) {
    const filter = verified ? `id=eq.${encodeURIComponent(tx.order_id)}` : `id=eq.${encodeURIComponent(tx.order_id)}&payment_status=neq.paid`;
    await serviceFetch(`/orders?${filter}`, {
      method: "PATCH",
      body: JSON.stringify({
        payment_status: orderPaymentStatus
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
  // Persist only a small allowlist. The provider payload can contain a saved
  // token and is deliberately never written to the event table.
  try {
    await serviceFetch("/payment_events", {
      method: "POST",
      body: JSON.stringify({
        provider: "moyasar",
        event_id: eventId,
        charge_id: paymentId,
        payload: {
          type: event.type,
          payment_id: paymentId,
          status: payment.status,
          amount: payment.amount,
          currency: payment.currency
        }
      })
    });
  } catch (error) {
    if (!String(error).includes("23505")) throw error;
  }
  return json({
    received: true,
    status: payment.status
  });
}
if (import.meta.main) Deno.serve(handleRequest);
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9tb3lhc2FyLXdlYmhvb2svaW5kZXgudHMiXSwic291cmNlc0NvbnRlbnQiOlsiaW1wb3J0IHsgZW52LCBtb3lhc2FyQXBpUmVxdWVzdCwgbW95YXNhclJlcXVlc3QsIHNlcnZpY2VGZXRjaCB9IGZyb20gXCIuLi9fc2hhcmVkL21veWFzYXIudHNcIjtcbmltcG9ydCB7XG4gIG1vbm90b25pY1BheW1lbnRTdGF0dXMsXG4gIHBheW1lbnRNYXRjaGVzVHJhbnNhY3Rpb24sXG59IGZyb20gXCIuLi9tb3lhc2FyLXZlcmlmeS1wYXltZW50L2luZGV4LnRzXCI7XG5cbmNvbnN0IGpzb24gPSAoYm9keTogdW5rbm93biwgc3RhdHVzID0gMjAwKSA9PlxuICBuZXcgUmVzcG9uc2UoSlNPTi5zdHJpbmdpZnkoYm9keSksIHtcbiAgICBzdGF0dXMsXG4gICAgaGVhZGVyczogeyBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIiB9LFxuICB9KTtcblxuZnVuY3Rpb24gc2FmZUVxdWFsKGxlZnQ6IHN0cmluZywgcmlnaHQ6IHN0cmluZyk6IGJvb2xlYW4ge1xuICBsZXQgZGlmZmVyZW5jZSA9IGxlZnQubGVuZ3RoIF4gcmlnaHQubGVuZ3RoO1xuICBjb25zdCBsZW5ndGggPSBNYXRoLm1heChsZWZ0Lmxlbmd0aCwgcmlnaHQubGVuZ3RoKTtcbiAgZm9yIChsZXQgaW5kZXggPSAwOyBpbmRleCA8IGxlbmd0aDsgaW5kZXgrKykge1xuICAgIGRpZmZlcmVuY2UgfD0gKGxlZnQuY2hhckNvZGVBdChpbmRleCkgfHwgMCkgXlxuICAgICAgKHJpZ2h0LmNoYXJDb2RlQXQoaW5kZXgpIHx8IDApO1xuICB9XG4gIHJldHVybiBkaWZmZXJlbmNlID09PSAwO1xufVxuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlUmVxdWVzdChyZXE6IFJlcXVlc3QpOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJNZXRob2Qgbm90IGFsbG93ZWRcIiB9LCA0MDUpO1xuICBsZXQgZXZlbnQ6IGFueTtcbiAgdHJ5IHtcbiAgICBldmVudCA9IGF3YWl0IHJlcS5qc29uKCk7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiSW52YWxpZCBKU09OXCIgfSwgNDAwKTtcbiAgfVxuXG4gIGNvbnN0IGV4cGVjdGVkVG9rZW4gPSBlbnYoXCJNT1lBU0FSX1dFQkhPT0tfU0VDUkVUX1RPS0VOXCIpO1xuICBpZiAoXG4gICAgdHlwZW9mIGV2ZW50Py5zZWNyZXRfdG9rZW4gIT09IFwic3RyaW5nXCIgfHxcbiAgICAhc2FmZUVxdWFsKGV2ZW50LnNlY3JldF90b2tlbiwgZXhwZWN0ZWRUb2tlbilcbiAgKSByZXR1cm4ganNvbih7IGVycm9yOiBcIlVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG5cbiAgaWYgKGV2ZW50LnR5cGUgPT09IFwid2ViaG9va192ZXJpZmljYXRpb25cIikge1xuICAgIGNvbnN0IHdlYmhvb2tJZCA9IFN0cmluZyhldmVudD8uZGF0YT8ud2ViaG9va19pZCA/PyBcIlwiKTtcbiAgICBjb25zdCBjb2RlID0gU3RyaW5nKGV2ZW50Py5kYXRhPy52ZXJpZmljYXRpb25fY29kZSA/PyBcIlwiKTtcbiAgICBpZiAoIS9eWzAtOWEtZi1dezM2fSQvaS50ZXN0KHdlYmhvb2tJZCkgfHwgIS9eXFxkezZ9JC8udGVzdChjb2RlKSkge1xuICAgICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJJbnZhbGlkIHZlcmlmaWNhdGlvbiBldmVudFwiIH0sIDQwMCk7XG4gICAgfVxuICAgIHRyeSB7XG4gICAgICBhd2FpdCBtb3lhc2FyQXBpUmVxdWVzdChgd2ViaG9va3MvJHtlbmNvZGVVUklDb21wb25lbnQod2ViaG9va0lkKX0vdmVyaWZ5YCwge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IGNvZGUgfSksXG4gICAgICB9KTtcbiAgICAgIHJldHVybiBqc29uKHsgcmVjZWl2ZWQ6IHRydWUsIHZlcmlmaWNhdGlvbjogdHJ1ZSB9KTtcbiAgICB9IGNhdGNoIHtcbiAgICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiV2ViaG9vayB2ZXJpZmljYXRpb24gZmFpbGVkXCIgfSwgNTAyKTtcbiAgICB9XG4gIH1cbiAgY29uc3QgbW9kZSA9IGVudihcIk1PWUFTQVJfTU9ERVwiKTtcbiAgaWYgKFxuICAgIHR5cGVvZiBldmVudD8ubGl2ZSAhPT0gXCJib29sZWFuXCIgfHwgZXZlbnQubGl2ZSAhPT0gKG1vZGUgPT09IFwicHJvZHVjdGlvblwiKVxuICApIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcIldyb25nIHBheW1lbnQgZW52aXJvbm1lbnRcIiB9LCA0MDMpO1xuICB9XG4gIGlmICghU3RyaW5nKGV2ZW50Py50eXBlID8/IFwiXCIpLnN0YXJ0c1dpdGgoXCJwYXltZW50X1wiKSkge1xuICAgIHJldHVybiBqc29uKHsgcmVjZWl2ZWQ6IHRydWUsIGlnbm9yZWQ6IHRydWUgfSk7XG4gIH1cblxuICBjb25zdCBwYXltZW50SWQgPSBTdHJpbmcoZXZlbnQ/LmRhdGE/LmlkID8/IFwiXCIpLnRyaW0oKTtcbiAgaWYgKCEvXlswLTlhLWYtXXszNn0kL2kudGVzdChwYXltZW50SWQpKSB7XG4gICAgcmV0dXJuIGpzb24oeyByZWNlaXZlZDogdHJ1ZSwgaWdub3JlZDogdHJ1ZSB9KTtcbiAgfVxuICBjb25zdCBpbnRlbnRzID0gYXdhaXQgc2VydmljZUZldGNoKFxuICAgIGAvbW95YXNhcl9jaGVja291dF9pbnRlbnRzP3NlbGVjdD1wYXltZW50X2lkLHVzZXJfaWQsYW1vdW50LGN1cnJlbmN5X2NvZGUsc3RhdHVzLG9yZGVyX2lkJnBheW1lbnRfaWQ9ZXEuJHtlbmNvZGVVUklDb21wb25lbnQocGF5bWVudElkKX0mbGltaXQ9MWAsXG4gICk7XG4gIGNvbnN0IGludGVudDogYW55ID0gQXJyYXkuaXNBcnJheShpbnRlbnRzKSA/IGludGVudHNbMF0gOiBudWxsO1xuICBjb25zdCByb3dzID0gaW50ZW50ID8gW10gOiBhd2FpdCBzZXJ2aWNlRmV0Y2goXG4gICAgYC9wYXltZW50X3RyYW5zYWN0aW9ucz9zZWxlY3Q9aWQsb3JkZXJfaWQsc3Vic2NyaXB0aW9uX2lkLHN0YXR1cyxhbW91bnQsY3VycmVuY3lfY29kZSxwcm92aWRlcl9yZWZlcmVuY2UmcHJvdmlkZXI9ZXEubW95YXNhciZwcm92aWRlcl9yZWZlcmVuY2U9ZXEuJHtlbmNvZGVVUklDb21wb25lbnQocGF5bWVudElkKX0mbGltaXQ9MWAsXG4gICk7XG4gIGNvbnN0IHR4ID0gQXJyYXkuaXNBcnJheShyb3dzKSA/IHJvd3NbMF0gOiBudWxsO1xuICBpZiAoIWludGVudCAmJiAhdHgpIHJldHVybiBqc29uKHsgcmVjZWl2ZWQ6IHRydWUsIGlnbm9yZWQ6IHRydWUgfSk7XG4gIGlmIChpbnRlbnQ/LnN0YXR1cyA9PT0gXCJyZWZ1bmRlZFwiKSB7XG4gICAgcmV0dXJuIGpzb24oeyByZWNlaXZlZDogdHJ1ZSwgaWdub3JlZDogdHJ1ZSwgc3RhdHVzOiBcInJlZnVuZGVkXCIgfSk7XG4gIH1cblxuICAvLyBUaGUgbm90aWZpY2F0aW9uIGlzIG9ubHkgYSBwcm9tcHQgdG8gcmVjb25jaWxlLiBDb25maXJtIHRoZSBwYXltZW50IHdpdGhcbiAgLy8gTW95YXNhciBkaXJlY3RseSBhbmQgYmluZCBpdCB0byB0aGUgc2VydmVyLXByaWNlZCBpbnRlcm5hbCB0cmFuc2FjdGlvbi5cbiAgY29uc3QgcGF5bWVudCA9IGF3YWl0IG1veWFzYXJSZXF1ZXN0KHBheW1lbnRJZCk7XG4gIGlmICghcGF5bWVudE1hdGNoZXNUcmFuc2FjdGlvbihwYXltZW50LCBpbnRlbnQgPz8gdHgsIHBheW1lbnRJZCkpIHtcbiAgICByZXR1cm4ganNvbih7IHJlY2VpdmVkOiB0cnVlLCByZWplY3RlZDogXCJwYXltZW50X21pc21hdGNoXCIgfSwgNDA5KTtcbiAgfVxuICBjb25zdCBwcmlvclN0YXR1cyA9IGludGVudFxuICAgID8gaW50ZW50LnN0YXR1cyA9PT0gXCJmaW5hbGl6ZWRcIiA/IFwiY2FwdHVyZWRcIiA6IGludGVudC5zdGF0dXNcbiAgICA6IHR4LnN0YXR1cztcbiAgY29uc3Qgc3RhdHVzID0gbW9ub3RvbmljUGF5bWVudFN0YXR1cyhwcmlvclN0YXR1cywgcGF5bWVudC5zdGF0dXMpO1xuICBjb25zdCB2ZXJpZmllZCA9IHN0YXR1cyA9PT0gXCJjYXB0dXJlZFwiO1xuICBjb25zdCBvcmRlclBheW1lbnRTdGF0dXMgPSB2ZXJpZmllZFxuICAgID8gXCJwYWlkXCJcbiAgICA6IHN0YXR1cyA9PT0gXCJmYWlsZWRcIlxuICAgID8gXCJmYWlsZWRcIlxuICAgIDogXCJwZW5kaW5nXCI7XG4gIGNvbnN0IGV2ZW50SWQgPSBTdHJpbmcoXG4gICAgZXZlbnQ/LmlkID8/IGAke2V2ZW50LnR5cGV9OiR7cGF5bWVudElkfToke2V2ZW50Py5jcmVhdGVkX2F0ID8/IFwiXCJ9YCxcbiAgKTtcblxuICBpZiAoaW50ZW50KSB7XG4gICAgaWYgKGludGVudC5zdGF0dXMgIT09IFwiZmluYWxpemVkXCIpIHtcbiAgICAgIGF3YWl0IHNlcnZpY2VGZXRjaChcbiAgICAgICAgYC9tb3lhc2FyX2NoZWNrb3V0X2ludGVudHM/cGF5bWVudF9pZD1lcS4ke2VuY29kZVVSSUNvbXBvbmVudChwYXltZW50SWQpfSZzdGF0dXM9bmVxLmZpbmFsaXplZGAsXG4gICAgICAgIHtcbiAgICAgICAgICBtZXRob2Q6IFwiUEFUQ0hcIixcbiAgICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IHN0YXR1cywgdXBkYXRlZF9hdDogbmV3IERhdGUoKS50b0lTT1N0cmluZygpIH0pLFxuICAgICAgICB9LFxuICAgICAgKTtcbiAgICB9XG4gICAgaWYgKHZlcmlmaWVkKSB7XG4gICAgICBhd2FpdCBzZXJ2aWNlRmV0Y2goXCIvcnBjL2ZpbmFsaXplX21veWFzYXJfY2hlY2tvdXRcIiwge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgcF9wYXltZW50X2lkOiBwYXltZW50SWQsXG4gICAgICAgICAgcF91c2VyX2lkOiBpbnRlbnQudXNlcl9pZCxcbiAgICAgICAgfSksXG4gICAgICB9KTtcbiAgICB9XG4gIH0gZWxzZSB7XG4gICAgYXdhaXQgc2VydmljZUZldGNoKFxuICAgICAgYC9wYXltZW50X3RyYW5zYWN0aW9ucz9wcm92aWRlcj1lcS5tb3lhc2FyJnByb3ZpZGVyX3JlZmVyZW5jZT1lcS4ke1xuICAgICAgICBlbmNvZGVVUklDb21wb25lbnQocGF5bWVudElkKVxuICAgICAgfSR7dmVyaWZpZWQgPyBcIlwiIDogXCImc3RhdHVzPW5lcS5jYXB0dXJlZFwifWAsXG4gICAgICB7XG4gICAgICAgIG1ldGhvZDogXCJQQVRDSFwiLFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgc3RhdHVzLFxuICAgICAgICAgIHZlcmlmaWVkX2J5X3NlcnZlcjogdmVyaWZpZWQsXG4gICAgICAgICAgLi4uKHZlcmlmaWVkID8geyBwYWlkX2F0OiBuZXcgRGF0ZSgpLnRvSVNPU3RyaW5nKCkgfSA6IHt9KSxcbiAgICAgICAgICBjYXJkX2JyYW5kOiBwYXltZW50Py5zb3VyY2U/LmNvbXBhbnkgPz8gbnVsbCxcbiAgICAgICAgICBjYXJkX2xhc3Q0OiBTdHJpbmcocGF5bWVudD8uc291cmNlPy5udW1iZXIgPz8gXCJcIikuc2xpY2UoLTQpIHx8IG51bGwsXG4gICAgICAgICAgY2FyZF9ob2xkZXJfbmFtZTogcGF5bWVudD8uc291cmNlPy5uYW1lID8/IG51bGwsXG4gICAgICAgIH0pLFxuICAgICAgfSxcbiAgICApO1xuICB9XG4gIGlmICghaW50ZW50ICYmIHR4Lm9yZGVyX2lkKSB7XG4gICAgY29uc3QgZmlsdGVyID0gdmVyaWZpZWRcbiAgICAgID8gYGlkPWVxLiR7ZW5jb2RlVVJJQ29tcG9uZW50KHR4Lm9yZGVyX2lkKX1gXG4gICAgICA6IGBpZD1lcS4ke2VuY29kZVVSSUNvbXBvbmVudCh0eC5vcmRlcl9pZCl9JnBheW1lbnRfc3RhdHVzPW5lcS5wYWlkYDtcbiAgICBhd2FpdCBzZXJ2aWNlRmV0Y2goYC9vcmRlcnM/JHtmaWx0ZXJ9YCwge1xuICAgICAgbWV0aG9kOiBcIlBBVENIXCIsXG4gICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7IHBheW1lbnRfc3RhdHVzOiBvcmRlclBheW1lbnRTdGF0dXMgfSksXG4gICAgfSk7XG4gIH1cbiAgaWYgKCFpbnRlbnQgJiYgdmVyaWZpZWQgJiYgdHguc3Vic2NyaXB0aW9uX2lkKSB7XG4gICAgYXdhaXQgc2VydmljZUZldGNoKFwiL3JwYy9hY3RpdmF0ZV9zdWJzY3JpcHRpb25cIiwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGJvZHk6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgcF9zdWJzY3JpcHRpb25faWQ6IHR4LnN1YnNjcmlwdGlvbl9pZCxcbiAgICAgICAgcF9wYXltZW50X3JlZmVyZW5jZTogcGF5bWVudElkLFxuICAgICAgfSksXG4gICAgfSk7XG4gIH1cbiAgLy8gUGVyc2lzdCBvbmx5IGEgc21hbGwgYWxsb3dsaXN0LiBUaGUgcHJvdmlkZXIgcGF5bG9hZCBjYW4gY29udGFpbiBhIHNhdmVkXG4gIC8vIHRva2VuIGFuZCBpcyBkZWxpYmVyYXRlbHkgbmV2ZXIgd3JpdHRlbiB0byB0aGUgZXZlbnQgdGFibGUuXG4gIHRyeSB7XG4gICAgYXdhaXQgc2VydmljZUZldGNoKFwiL3BheW1lbnRfZXZlbnRzXCIsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgIHByb3ZpZGVyOiBcIm1veWFzYXJcIixcbiAgICAgICAgZXZlbnRfaWQ6IGV2ZW50SWQsXG4gICAgICAgIGNoYXJnZV9pZDogcGF5bWVudElkLFxuICAgICAgICBwYXlsb2FkOiB7XG4gICAgICAgICAgdHlwZTogZXZlbnQudHlwZSxcbiAgICAgICAgICBwYXltZW50X2lkOiBwYXltZW50SWQsXG4gICAgICAgICAgc3RhdHVzOiBwYXltZW50LnN0YXR1cyxcbiAgICAgICAgICBhbW91bnQ6IHBheW1lbnQuYW1vdW50LFxuICAgICAgICAgIGN1cnJlbmN5OiBwYXltZW50LmN1cnJlbmN5LFxuICAgICAgICB9LFxuICAgICAgfSksXG4gICAgfSk7XG4gIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgaWYgKCFTdHJpbmcoZXJyb3IpLmluY2x1ZGVzKFwiMjM1MDVcIikpIHRocm93IGVycm9yO1xuICB9XG4gIHJldHVybiBqc29uKHsgcmVjZWl2ZWQ6IHRydWUsIHN0YXR1czogcGF5bWVudC5zdGF0dXMgfSk7XG59XG5cbmlmIChpbXBvcnQubWV0YS5tYWluKSBEZW5vLnNlcnZlKGhhbmRsZVJlcXVlc3QpO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLFNBQVMsR0FBRyxFQUFFLGlCQUFpQixFQUFFLGNBQWMsRUFBRSxZQUFZLFFBQVEsd0JBQXdCO0FBQzdGLFNBQ0Usc0JBQXNCLEVBQ3RCLHlCQUF5QixRQUNwQixxQ0FBcUM7QUFFNUMsTUFBTSxPQUFPLENBQUMsTUFBZSxTQUFTLEdBQUcsR0FDdkMsSUFBSSxTQUFTLEtBQUssU0FBUyxDQUFDLE9BQU87SUFDakM7SUFDQSxTQUFTO01BQUUsZ0JBQWdCO0lBQW1CO0VBQ2hEO0FBRUYsU0FBUyxVQUFVLElBQVksRUFBRSxLQUFhO0VBQzVDLElBQUksYUFBYSxLQUFLLE1BQU0sR0FBRyxNQUFNLE1BQU07RUFDM0MsTUFBTSxTQUFTLEtBQUssR0FBRyxDQUFDLEtBQUssTUFBTSxFQUFFLE1BQU0sTUFBTTtFQUNqRCxJQUFLLElBQUksUUFBUSxHQUFHLFFBQVEsUUFBUSxRQUFTO0lBQzNDLGNBQWMsQ0FBQyxLQUFLLFVBQVUsQ0FBQyxVQUFVLENBQUMsSUFDeEMsQ0FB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
// denoCacheMetadata=728292346690840762,14360522622540241323