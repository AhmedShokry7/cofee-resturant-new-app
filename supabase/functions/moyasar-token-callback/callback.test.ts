import {
  buildMoyasarAppReturnUrl,
  moyasarCallbackResponse,
} from "./callback.ts";

Deno.test("Moyasar callback redirects to the customer app scheme", async () => {
  const response = moyasarCallbackResponse(
    "https://project.supabase.co/functions/v1/moyasar-token-callback" +
      "?id=fixture_123&status=paid&message=approved&token=drop-me",
  );

  if (response.status !== 302) throw new Error("expected HTTP redirect");
  if (response.headers.get("cache-control") !== "no-store") {
    throw new Error("callback must not be cached");
  }
  const location = response.headers.get("location");
  if (!location) throw new Error("redirect target is missing");
  const target = new URL(location);
  if (
    target.protocol !== "com.newcoffee.customer:" ||
    target.hostname !== "moyasar-return" ||
    target.searchParams.get("id") !== "fixture_123" ||
    target.searchParams.get("status") !== "paid" ||
    target.searchParams.get("message") !== "approved" ||
    target.searchParams.has("token")
  ) throw new Error("redirect target did not match the allowlist");
  await response.body?.cancel();
});

Deno.test("callback query values are encoded as app link parameters", () => {
  const target = new URL(
    buildMoyasarAppReturnUrl(
      "https://project.supabase.co/functions/v1/moyasar-token-callback" +
        "?id=charge%2F123&status=failed&extra=ignored",
    ),
  );
  if (target.searchParams.get("id") !== "charge/123") {
    throw new Error("charge id was not preserved");
  }
  if (target.searchParams.get("status") !== "failed") {
    throw new Error("status was not preserved");
  }
  if (target.searchParams.has("extra")) {
    throw new Error("unapproved query value was forwarded");
  }
});
