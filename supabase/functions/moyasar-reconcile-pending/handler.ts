export type User = { id: string };
export type PendingIntent = {
  providerId: string | null;
  localStatus: string;
  amount: string;
  currency: string;
  orderId: string | null;
  orderRequired: boolean;
  orderExists: boolean;
  orderPaymentStatus: string | null;
};
export type PendingTransaction = PendingIntent;
export type ProviderResult = {
  status: string;
  amount: number;
  currency: string;
};
export type LoadedRecords = {
  intents: PendingIntent[];
  transactions: PendingTransaction[];
};
export type Deps = {
  getUser: (request: Request) => Promise<User | null>;
  ownerAndLock: (userId: string) => Promise<"owner" | "forbidden" | "locked">;
  loadRecords: () => Promise<LoadedRecords>;
  getPayment: (id: string) => Promise<ProviderResult>;
};

const EXPECTED_INTENTS = 4;
const EXPECTED_TRANSACTIONS = 8;
const MAX_BODY_BYTES = 128;
const KNOWN_PROVIDER_STATUSES = new Set([
  "initiated", "paid", "authorized", "failed", "refunded", "captured",
  "voided", "verified", "expired",
]);

function response(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

function toMinorUnits(amount: unknown, currency: string): number {
  const code = currency.toUpperCase();
  const decimals = ["BHD", "IQD", "JOD", "KWD", "LYD", "OMR", "TND"].includes(code)
    ? 3
    : ["BIF", "CLP", "DJF", "GNF", "ISK", "JPY", "KMF", "KRW", "PYG", "RWF", "UGX", "VND", "VUV", "XAF", "XOF", "XPF"].includes(code)
    ? 0
    : 2;
  const value = Number(amount);
  return Number.isFinite(value) && value > 0 ? Math.round(value * 10 ** decimals) : 0;
}

function summarize(
  record: PendingIntent,
  provider: ProviderResult | null,
  providerError: boolean,
  label: string,
) {
  const status = provider?.status;
  const known = typeof status === "string" && KNOWN_PROVIDER_STATUSES.has(status);
  const amountMatches = Boolean(provider) &&
    provider!.amount === toMinorUnits(record.amount, record.currency) &&
    provider!.currency.toUpperCase() === record.currency.toUpperCase();
  const captured = status === "paid" || status === "captured";
  const terminalNoCapture = status === "failed" || status === "expired" || status === "voided";
  const couldStillComplete = !known || providerError || !amountMatches
    ? true
    : status === "initiated" || status === "authorized" || status === "verified";
  const localPaid = record.localStatus === "captured" || record.localStatus === "finalized";
  const localRefunded = record.localStatus === "refunded";
  const providerStateMatches = captured ? localPaid :
    status === "refunded" ? localRefunded :
    terminalNoCapture ? record.localStatus === "failed" || record.localStatus === "voided" :
    false;
  const orderExpected = record.orderRequired || captured || localPaid;
  const orderStateMatches = !orderExpected && !record.orderExists
    ? true
    : !record.orderExists || !record.orderPaymentStatus
    ? false
    : captured ? record.orderPaymentStatus === "paid"
    : terminalNoCapture ? record.orderPaymentStatus !== "paid"
    : status === "refunded" ? record.orderPaymentStatus !== "paid"
    : false;
  const unresolved = providerError || !known || !amountMatches || !record.orderExists ||
    !providerStateMatches || !orderStateMatches;
  return {
    record: label,
    localPaymentStatus: record.localStatus,
    providerStatus: providerError ? "unavailable" : known ? status : "unknown",
    captured: providerError || !known || !amountMatches ? null : captured,
    orderExists: record.orderExists,
    orderPaymentStatus: record.orderPaymentStatus ?? "missing",
    stateMatches: !unresolved,
    couldStillComplete: providerError || !known || !amountMatches
      ? "unknown"
      : couldStillComplete,
    unresolved,
  };
}

export function createHandler(deps: Deps) {
  let claimed = false;
  let busy = false;
  return async (request: Request): Promise<Response> => {
    if (request.method !== "POST") return response({ error: "method_not_allowed" }, 405);
    const contentLength = Number(request.headers.get("content-length") ?? 0);
    if (contentLength > MAX_BODY_BYTES) return response({ error: "request_too_large" }, 413);
    let body: unknown;
    try {
      const text = await request.text();
      if (new TextEncoder().encode(text).byteLength > MAX_BODY_BYTES) {
        return response({ error: "request_too_large" }, 413);
      }
      body = JSON.parse(text);
    } catch {
      return response({ error: "invalid_request" }, 400);
    }
    if (!body || typeof body !== "object" || Array.isArray(body) || Object.keys(body).length !== 0) {
      return response({ error: "request_must_be_empty" }, 400);
    }
    if (claimed || busy) return response({ error: "reconciliation_already_attempted" }, 409);
    busy = true;
    let user: User | null;
    try {
      user = await deps.getUser(request);
    } catch {
      busy = false;
      return response({ error: "authorization_unavailable" }, 503);
    }
    if (!user) {
      busy = false;
      return response({ error: "unauthorized" }, 401);
    }
    let access: "owner" | "forbidden" | "locked";
    try {
      access = await deps.ownerAndLock(user.id);
    } catch {
      busy = false;
      return response({ error: "reconciliation_unavailable" }, 503);
    }
    if (access === "forbidden") {
      busy = false;
      return response({ error: "forbidden" }, 403);
    }
    if (access === "locked") {
      busy = false;
      return response({ error: "reconciliation_unavailable" }, 409);
    }
    claimed = true;
    busy = false;

    let records: LoadedRecords;
    try {
      records = await deps.loadRecords();
    } catch {
      return response({ error: "reconciliation_unavailable", unresolved: true }, 503);
    }
    if (records.intents.length !== EXPECTED_INTENTS || records.transactions.length !== EXPECTED_TRANSACTIONS) {
      return response({
        error: "fixed_record_cohort_changed",
        expected: { intents: EXPECTED_INTENTS, transactions: EXPECTED_TRANSACTIONS },
        observed: { intents: records.intents.length, transactions: records.transactions.length },
        providerRequests: 0,
        unresolved: true,
      }, 409);
    }

    const ids = [...new Set([...records.intents, ...records.transactions]
      .map((record) => record.providerId)
      .filter((id): id is string => typeof id === "string" && /^[0-9a-f-]{36}$/i.test(id)))];
    const providerResults = new Map<string, ProviderResult>();
    const providerFailures = new Set<string>();
    for (let offset = 0; offset < ids.length; offset += 3) {
      const batch = ids.slice(offset, offset + 3);
      const results: Array<{ id: string; value?: ProviderResult; error?: boolean }> =
        await Promise.all(batch.map(async (id) => {
        try {
          return { id, value: await deps.getPayment(id) };
        } catch {
          return { id, error: true };
        }
      }));
      for (const result of results) {
        if (result.error || !result.value) providerFailures.add(result.id);
        else providerResults.set(result.id, result.value);
      }
    }

    const all = [
      ...records.intents.map((record, index) => ({ record, label: `intent-${index + 1}` })),
      ...records.transactions.map((record, index) => ({ record, label: `transaction-${index + 1}` })),
    ];
    const results = all.map(({ record, label }) => {
      const id = record.providerId;
      const provider = id ? providerResults.get(id) ?? null : null;
      const providerError = !id || !/^[0-9a-f-]{36}$/i.test(id) ||
        !provider || Boolean(id && providerFailures.has(id));
      return summarize(record, provider, providerError, label);
    });
    const unresolved = results.filter((item) => item.unresolved).length;
    const couldStillComplete = results.filter((item) => item.couldStillComplete === true).length;
    const unknownCompletion = results.filter((item) => item.couldStillComplete === "unknown").length;
    return response({
      results,
      providerRequests: ids.length,
      deduplicatedIdentifiers: ids.length,
      unresolvedRecords: unresolved,
      paymentsThatCouldStillComplete: couldStillComplete,
      paymentsWithUnknownCompletion: unknownCompletion,
      dependencyResolved: unresolved === 0 && couldStillComplete === 0,
    }, 200);
  };
}
