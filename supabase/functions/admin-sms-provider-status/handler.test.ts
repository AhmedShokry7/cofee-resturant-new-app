import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import {
  handleAdminSmsProviderStatus,
  ProviderStatusGateError,
  type SmsProviderStatusDeps,
} from "./handler.ts";
import type { ProviderObservation } from "./provider_status.ts";

const observation: ProviderObservation = {
  provider_name: "taqnyat",
  configured: true,
  availability: "available",
  balance: 1,
  currency: "SAR",
};

function makeDeps(overrides: Partial<SmsProviderStatusDeps> = {}) {
  let readCalls = 0;
  let persisted: { actorId: string; value: ProviderObservation } | null = null;
  const deps: SmsProviderStatusDeps = {
    authenticate: async () => ({ id: "owner-1" }),
    claimRefresh: async () => undefined,
    readObservation: async () => {
      readCalls++;
      return observation;
    },
    persistObservation: async (actorId, value) => {
      persisted = { actorId, value };
    },
    ...overrides,
  };
  return {
    deps,
    readCount: () => readCalls,
    persisted: () => persisted,
  };
}

function request(token = "valid-session") {
  return new Request(
    "https://project.example/functions/v1/admin-sms-provider-status",
    {
      method: "POST",
      headers: { Authorization: `Bearer ${token}` },
    },
  );
}

Deno.test("status refresh authenticates, claims permissioned budget, queries and persists", async () => {
  const actorTokens: string[] = [];
  const fixture = makeDeps({
    claimRefresh: async (actor) => {
      actorTokens.push(actor.accessToken);
    },
  });
  const response = await handleAdminSmsProviderStatus(request(), fixture.deps);
  assertEquals(response.status, 200);
  assertEquals(actorTokens, ["valid-session"]);
  assertEquals(fixture.readCount(), 1);
  assertEquals(fixture.persisted(), { actorId: "owner-1", value: observation });
  assertEquals(await response.json(), { provider_status: observation });
});

Deno.test("missing or invalid identity cannot query provider status", async () => {
  const missing = makeDeps();
  assertEquals(
    (await handleAdminSmsProviderStatus(
      new Request("https://x", { method: "POST" }),
      missing.deps,
    )).status,
    401,
  );
  const invalid = makeDeps({ authenticate: async () => null });
  assertEquals(
    (await handleAdminSmsProviderStatus(request(), invalid.deps)).status,
    401,
  );
  assertEquals(invalid.readCount(), 0);
});

Deno.test("missing settings.write permission denies before any provider call", async () => {
  const fixture = makeDeps({
    claimRefresh: async () => {
      throw new ProviderStatusGateError("forbidden");
    },
  });
  assertEquals(
    (await handleAdminSmsProviderStatus(request(), fixture.deps)).status,
    403,
  );
  assertEquals(fixture.readCount(), 0);
});

Deno.test("provider query cooldown prevents repeated external reads", async () => {
  const fixture = makeDeps({
    claimRefresh: async () => {
      throw new ProviderStatusGateError("rate_limited");
    },
  });
  assertEquals(
    (await handleAdminSmsProviderStatus(request(), fixture.deps)).status,
    429,
  );
  assertEquals(fixture.readCount(), 0);
});

Deno.test("provider credentials are not exposed and failed persistence is unavailable", async () => {
  const fixture = makeDeps({
    persistObservation: async () => {
      throw new Error("database failed");
    },
  });
  const response = await handleAdminSmsProviderStatus(request(), fixture.deps);
  assertEquals(response.status, 503);
  const body = await response.text();
  assertEquals(body.includes("valid-session"), false);
  assertEquals(body.includes("database failed"), false);
});
