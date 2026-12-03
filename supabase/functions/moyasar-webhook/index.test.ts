import { handleRequest } from "./index.ts";

Deno.test("webhook rejects forged tokens and production events in sandbox; accepts setup without live flag", async () => {
  const previousToken = Deno.env.get("MOYASAR_WEBHOOK_SECRET_TOKEN");
  const previousMode = Deno.env.get("MOYASAR_MODE");
  const previousSecret = Deno.env.get("MOYASAR_SECRET_KEY");
  const originalFetch = globalThis.fetch;
  let verificationCalls = 0;
  Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", "unit-test-token");
  Deno.env.set("MOYASAR_MODE", "sandbox");
  Deno.env.set("MOYASAR_SECRET_KEY", "sk_test_unit-test-secret");
  globalThis.fetch = async (input, init) => {
    verificationCalls++;
    if (
      !String(input).endsWith(
        "/webhooks/11111111-1111-4111-8111-111111111111/verify",
      )
    ) {
      throw new Error("unexpected Moyasar endpoint");
    }
    if (init?.method !== "POST") throw new Error("verification must use POST");
    return Response.json({ received: true });
  };
  try {
    for (
      const [body, status] of [
        [{ type: "payment_paid", secret_token: "forged", live: false }, 401],
        [
          { type: "payment_paid", secret_token: "unit-test-token", live: true },
          403,
        ],
        [{
          type: "webhook_verification",
          secret_token: "unit-test-token",
          data: {
            webhook_id: "11111111-1111-4111-8111-111111111111",
            verification_code: "123456",
          },
        }, 200],
      ] as const
    ) {
      const result = await handleRequest(
        new Request("https://local.invalid", {
          method: "POST",
          body: JSON.stringify(body),
        }),
      );
      if (result.status !== status) {
        throw new Error(`Unexpected status ${result.status}`);
      }
      if (status === 200) {
        const answer = await result.json();
        if (answer.verification !== true) {
          throw new Error("verification was not acknowledged");
        }
      }
    }
    if (verificationCalls !== 1) {
      throw new Error(
        `Unexpected verification request count ${verificationCalls}`,
      );
    }
  } finally {
    globalThis.fetch = originalFetch;
    if (previousToken === undefined) {
      Deno.env.delete("MOYASAR_WEBHOOK_SECRET_TOKEN");
    } else Deno.env.set("MOYASAR_WEBHOOK_SECRET_TOKEN", previousToken);
    if (previousMode === undefined) Deno.env.delete("MOYASAR_MODE");
    else Deno.env.set("MOYASAR_MODE", previousMode);
    if (previousSecret === undefined) Deno.env.delete("MOYASAR_SECRET_KEY");
    else Deno.env.set("MOYASAR_SECRET_KEY", previousSecret);
  }
});
