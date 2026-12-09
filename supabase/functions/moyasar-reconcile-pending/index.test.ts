import {
  createHandler,
  type Deps,
  type PendingIntent,
} from "./handler.ts";

const ID_A = "00000000-0000-4000-8000-000000000001";
const ID_B = "00000000-0000-4000-8000-000000000002";

function record(providerId: string | null, localStatus = "pending"): PendingIntent {
  return {
    providerId,
    localStatus,
    amount: "12.50",
    currency: "SAR",
    orderId: "00000000-0000-4000-8000-000000000100",
    orderRequired: true,
    orderExists: true,
    orderPaymentStatus: "pending",
  };
}

function fixtures(): PendingIntent[] {
  return [record(ID_A), record(ID_B), record(ID_A), record(ID_B)];
}

function deps(overrides: Partial<Deps> = {}): Deps {
  const intents = fixtures();
  const transactions = Array.from({ length: 8 }, (_, index) =>
    record(index === 0 ? ID_A : `00000000-0000-4000-8000-${String(index + 200).padStart(12, "0")}`)
  );
  return {
    getUser: () => Promise.resolve({ id: "owner-user" }),
    ownerAndLock: () => Promise.resolve("owner"),
    loadRecords: () => Promise.resolve({ intents, transactions }),
    getPayment: () => Promise.resolve({ status: "failed", amount: 1250, currency: "SAR" }),
    ...overrides,
  };
}

const request = (body: unknown = {}) => new Request("https://local.test/reconcile", {
  method: "POST",
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify(body),
});

Deno.test("rejects anonymous users and unauthorized staff before locking", async () => {
  let lockChecks = 0;
  const anonymous = createHandler(deps({ getUser: () => Promise.resolve(null) }));
  const noUser = await anonymous(request());
  if (noUser.status !== 401) throw new Error("anonymous request was not rejected");

  const staff = createHandler(deps({
    ownerAndLock: () => {
      lockChecks++;
      return Promise.resolve("forbidden");
    },
  }));
  const denied = await staff(request());
  if (denied.status !== 403 || lockChecks !== 1) {
    throw new Error("unauthorized staff was not denied");
  }
});

Deno.test("rejects oversized and caller-selected request bodies", async () => {
  const oversized = createHandler(deps());
  const large = await oversized(new Request("https://local.test/reconcile", {
    method: "POST",
    headers: { "Content-Length": "129" },
    body: "{}",
  }));
  if (large.status !== 413) throw new Error("oversized request was not rejected");

  const arbitrary = createHandler(deps());
  const selected = await arbitrary(request({ paymentId: ID_A }));
  if (selected.status !== 400) throw new Error("arbitrary payment ID was accepted");
});

Deno.test("uses fixed record cohort and deduplicates provider lookups", async () => {
  let requests = 0;
  const handler = createHandler(deps({
    getPayment: () => {
      requests++;
      return Promise.resolve({ status: "failed", amount: 1250, currency: "SAR" });
    },
  }));
  const response = await handler(request());
  const body = await response.json();
  if (response.status !== 200 || requests !== 9 || body.providerRequests !== 9) {
    throw new Error("provider IDs were not deduplicated or bounded");
  }
  if (body.results.length !== 12 || body.dependencyResolved !== false) {
    throw new Error("response did not report all anonymized records");
  }
  if (JSON.stringify(body).includes(ID_A) || JSON.stringify(body).includes("orderId")) {
    throw new Error("response leaked an identifier");
  }
});

Deno.test("refuses provider calls when the fixed cohort changes", async () => {
  let requests = 0;
  const handler = createHandler(deps({
    loadRecords: () => Promise.resolve({ intents: fixtures().slice(0, 3), transactions: fixtures() }),
    getPayment: () => {
      requests++;
      return Promise.reject(new Error("must not run"));
    },
  }));
  const response = await handler(request());
  const body = await response.json();
  if (response.status !== 409 || requests !== 0 || body.providerRequests !== 0) {
    throw new Error("changed cohort was queried");
  }
});

Deno.test("provider errors are redacted and unknown states remain unresolved", async () => {
  let call = 0;
  const handler = createHandler(deps({
    getPayment: () => {
      call++;
      if (call === 1) return Promise.reject(new Error(`secret=sk_live_hidden id=${ID_A}`));
      return Promise.resolve({ status: "new-provider-state", amount: 1250, currency: "SAR" });
    },
  }));
  const response = await handler(request());
  const text = await response.text();
  if (text.includes("sk_live_hidden") || text.includes(ID_A)) {
    throw new Error("provider error leaked sensitive data");
  }
  const body = JSON.parse(text);
  if (body.unresolvedRecords < 2 || body.paymentsWithUnknownCompletion < 2) {
    throw new Error("provider failures or unknown state were treated as resolved");
  }
});

Deno.test("serializes concurrent calls and prevents repeats per isolate", async () => {
  let providerRequests = 0;
  const handler = createHandler(deps({
    getPayment: () => {
      providerRequests++;
      return new Promise((resolve) => setTimeout(() => {
        resolve({ status: "failed", amount: 1250, currency: "SAR" });
      }, 15));
    },
  }));
  const first = handler(request());
  const second = await handler(request());
  const firstResponse = await first;
  const third = await handler(request());
  if (firstResponse.status !== 200 || second.status !== 409 || third.status !== 409 || providerRequests !== 9) {
    throw new Error("repeated or concurrent reconciliation was not blocked");
  }
});
