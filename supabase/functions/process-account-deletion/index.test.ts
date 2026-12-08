import { assertEquals } from "jsr:@std/assert";
import { handleProcessAccountDeletion } from "./handler.ts";
import type { AccountDeletionDependencies } from "./handler.ts";

const requestId = "11111111-1111-4111-8111-111111111111";
const subjectId = "22222222-2222-4222-8222-222222222222";
const caller = { id: "33333333-3333-4333-8333-333333333333", client: "caller" };

function harness(options: { authenticated?: boolean; claim?: string | null } = {}) {
  const calls: string[] = [];
  const deps: AccountDeletionDependencies<string> = {
    authenticate: async (token) => {
      calls.push(`authenticate:${token}`);
      return options.authenticated === false ? null : caller;
    },
    claimRequest: async (client, id) => {
      calls.push(`claim:${client}:${id}`);
      return options.claim === undefined ? subjectId : options.claim;
    },
    signOut: async (id) => { calls.push(`signout:${id}`); },
    // A spy only. This deliberately cannot call Supabase Auth or delete data.
    deleteUser: async (id) => { calls.push(`deleteUser:${id}`); },
    finishRequest: async (_id, subject, error) => {
      calls.push(`finish:${subject}:${error ?? "complete"}`);
    },
  };
  return { deps, calls };
}

function request(body: unknown, options: { method?: string; auth?: string | null } = {}) {
  const headers = new Headers({ "content-type": "application/json" });
  if (options.auth !== null) headers.set("authorization", options.auth ?? "Bearer test-token");
  return new Request("https://example.test/process-account-deletion", {
    method: options.method ?? "POST",
    headers,
    body: options.method === "GET" ? undefined : JSON.stringify(body),
  });
}

Deno.test("unauthenticated requests never claim or delete an account", async () => {
  const { deps, calls } = harness({ authenticated: false });
  const response = await handleProcessAccountDeletion(request({ request_id: requestId }), deps);
  assertEquals(response.status, 401);
  assertEquals(calls, ["authenticate:test-token"]);
});

Deno.test("invalid request ids never reach the deletion claim", async () => {
  const { deps, calls } = harness();
  const response = await handleProcessAccountDeletion(request({ request_id: "not-a-uuid" }), deps);
  assertEquals(response.status, 400);
  assertEquals(calls, ["authenticate:test-token"]);
});

Deno.test("a denied admin claim never invokes sign-out or deletion", async () => {
  const { deps, calls } = harness({ claim: null });
  const response = await handleProcessAccountDeletion(request({ request_id: requestId }), deps);
  assertEquals(response.status, 403);
  assertEquals(calls, [
    "authenticate:test-token",
    `claim:caller:${requestId}`,
  ]);
});

Deno.test("authorized processing uses the claimed subject and ordered mocked calls", async () => {
  const { deps, calls } = harness();
  const response = await handleProcessAccountDeletion(request({ request_id: requestId }), deps);
  assertEquals(response.status, 200);
  assertEquals(await response.json(), { status: "completed" });
  assertEquals(calls, [
    "authenticate:test-token",
    `claim:caller:${requestId}`,
    `signout:${subjectId}`,
    `deleteUser:${subjectId}`,
    `finish:${subjectId}:complete`,
  ]);
});

Deno.test("oversized payloads are rejected before claim or deletion", async () => {
  const { deps, calls } = harness();
  const response = await handleProcessAccountDeletion(
    new Request("https://example.test/process-account-deletion", {
      method: "POST",
      headers: { authorization: "Bearer test-token", "content-length": "4097" },
      body: "{}",
    }),
    deps,
  );
  assertEquals(response.status, 400);
  assertEquals(calls, ["authenticate:test-token"]);
});
