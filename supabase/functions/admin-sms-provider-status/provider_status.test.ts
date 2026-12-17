import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { readProviderObservation } from "./provider_status.ts";

Deno.test("unconfigured providers return honest unknown balance without network calls", async () => {
  let requests = 0;
  const result = await readProviderObservation(
    () => undefined,
    async () => {
      requests++;
      throw new Error("must not call a provider");
    },
  );
  assertEquals(result, {
    provider_name: "infobip",
    configured: false,
    availability: "unknown",
    balance: null,
    currency: null,
  });
  assertEquals(requests, 0);
});

Deno.test("Taqnyat balance request uses bearer auth and validates an active SAR account", async () => {
  let observedUrl = "";
  let observedAuthorization = "";
  const result = await readProviderObservation(
    (name) =>
      ({
        SMS_PROVIDER: "taqnyat",
        TAQNYAT_API_TOKEN: "server-only-token",
        TAQNYAT_SENDER: "VerifiedSender",
      })[name],
    async (input, init) => {
      observedUrl = String(input);
      observedAuthorization = new Headers(init?.headers).get("Authorization") ??
        "";
      return Response.json({
        statusCode: 200,
        accountStatus: "active",
        balance: "2044.000",
        currency: "SAR",
      });
    },
  );
  assertEquals(observedUrl, "https://api.taqnyat.sa/account/balance");
  assertEquals(observedAuthorization, "Bearer server-only-token");
  assertEquals(result, {
    provider_name: "taqnyat",
    configured: true,
    availability: "available",
    balance: 2044,
    currency: "SAR",
  });
});

Deno.test("Taqnyat API errors and malformed balances never become available balance", async () => {
  const env = (name: string) =>
    ({
      SMS_PROVIDER: "taqnyat",
      TAQNYAT_API_TOKEN: "server-only-token",
      TAQNYAT_SENDER: "VerifiedSender",
    })[name];
  const denied = await readProviderObservation(
    env,
    async () => new Response("{}", { status: 401 }),
  );
  assertEquals(denied.availability, "unavailable");
  assertEquals(denied.balance, null);
  const malformed = await readProviderObservation(
    env,
    async () =>
      Response.json({
        statusCode: 200,
        accountStatus: "active",
        balance: "NaN",
        currency: "SAR",
      }),
  );
  assertEquals(malformed.availability, "available");
  assertEquals(malformed.balance, null);
  assertEquals(malformed.currency, null);
});

Deno.test("Infobip credentials do not claim live balance support", async () => {
  const result = await readProviderObservation((name) =>
    ({
      SMS_PROVIDER: "infobip",
      INFOBIP_API_KEY: "server-only-key",
      INFOBIP_BASE_URL: "tenant.api.infobip.com",
    })[name]
  );
  assertEquals(result.configured, true);
  assertEquals(result.availability, "unknown");
  assertEquals(result.balance, null);
});
