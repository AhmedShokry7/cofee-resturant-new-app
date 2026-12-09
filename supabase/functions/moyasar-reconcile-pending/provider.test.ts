import { reconciliationKey } from "./provider.ts";

Deno.test("requires a dedicated live reconciliation key", () => {
  let missingRejected = false;
  try {
    reconciliationKey(() => undefined);
  } catch {
    missingRejected = true;
  }
  let sandboxRejected = false;
  try {
    reconciliationKey(() => "sk_test_synthetic_fixture");
  } catch {
    sandboxRejected = true;
  }
  if (!missingRejected || !sandboxRejected) {
    throw new Error("missing or sandbox payment key was accepted");
  }
  if (reconciliationKey(() => "sk_live_synthetic_fixture") !== "sk_live_synthetic_fixture") {
    throw new Error("live reconciliation key was not accepted");
  }
});
