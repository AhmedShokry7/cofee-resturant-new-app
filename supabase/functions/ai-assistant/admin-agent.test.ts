import {
  ADMIN_AGENT_TOOLS,
  canonicalizeOpenRouterModel,
  createCallerRpc,
  parseOpenAiToolReply,
  parseToolArguments,
  runAdminAgent,
  selectOpenRouterProvider,
} from "./admin-agent.ts";

function assert(value: unknown): asserts value {
  if (!value) throw new Error("assertion failed");
}
function assertEquals(actual: unknown, expected: unknown) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(
      `assertion failed: ${JSON.stringify(actual)} != ${
        JSON.stringify(expected)
      }`,
    );
  }
}

Deno.test("admin registry exposes reviewed read tools and confirmation-gated previews", () => {
  assert(ADMIN_AGENT_TOOLS.length >= 7);
  assert(
    ADMIN_AGENT_TOOLS.filter((tool) => tool.risk === "read_only").length >= 6,
  );
  assert(
    ADMIN_AGENT_TOOLS.filter((tool) => tool.risk === "write_preview").every((
      tool,
    ) => tool.rpc.includes("prepare")),
  );
});

Deno.test("provider selection never falls back when admin config names another provider", () => {
  const providers = [{ name: "openrouter" }, { name: "gemini" }];
  assertEquals(selectOpenRouterProvider(providers, "gemini"), null);
  assertEquals(selectOpenRouterProvider(providers, "openrouter"), providers[0]);
  assertEquals(selectOpenRouterProvider(providers, null), null);
});

Deno.test("OpenRouter Gemini aliases are canonicalized to the registered model slug", () => {
  assertEquals(
    canonicalizeOpenRouterModel("gemini-3.8-flash"),
    "google/gemini-3.8-flash",
  );
  assertEquals(
    canonicalizeOpenRouterModel("google/gemini-3.8-flash"),
    "google/gemini-3.8-flash",
  );
  assertEquals(
    canonicalizeOpenRouterModel("openai/gpt-4o-mini"),
    "openai/gpt-4o-mini",
  );
});

Deno.test("tool argument validation rejects malformed and overlong windows", () => {
  let badJson = false;
  try {
    parseToolArguments("not-json");
  } catch {
    badJson = true;
  }
  assert(badJson);
  let extra = false;
  try {
    parseToolArguments('{"sql":"select 1"}');
  } catch {
    extra = true;
  }
  assert(extra);
  let window = false;
  try {
    parseToolArguments(
      '{"from":"2025-01-01T00:00:00Z","until":"2026-04-01T00:00:00Z"}',
    );
  } catch {
    window = true;
  }
  assert(window);
});

Deno.test("tool argument validation is specific to the selected capability", () => {
  let unexpected = false;
  try {
    parseToolArguments(
      '{"query":"latte","base_price":22}',
      "search_catalog",
    );
  } catch {
    unexpected = true;
  }
  assert(unexpected);
  let missing = false;
  try {
    parseToolArguments("{}", "prepare_product_creation");
  } catch {
    missing = true;
  }
  assert(missing);
});

Deno.test("provider response parser validates tool calls and usage", () => {
  const parsed = parseOpenAiToolReply({
    choices: [{
      message: {
        content: null,
        tool_calls: [{
          id: "call_1",
          function: { name: "get_order_metrics", arguments: "{}" },
        }],
      },
    }],
    usage: { prompt_tokens: 10, completion_tokens: 4, total_tokens: 14 },
  });
  assertEquals(parsed.calls?.[0], {
    id: "call_1",
    name: "get_order_metrics",
    arguments: "{}",
  });
  assertEquals(parsed.usage, {
    promptTokens: 10,
    completionTokens: 4,
    totalTokens: 14,
  });
  let malformed = false;
  try {
    parseOpenAiToolReply({
      choices: [{ message: { tool_calls: [{ id: "", function: {} }] } }],
    });
  } catch {
    malformed = true;
  }
  assert(malformed);
});

Deno.test("RPC execution uses only the registered procedure and mapped arguments", async () => {
  let name = "";
  let args: Record<string, unknown> = {};
  const call = createCallerRpc({
    rpc: async (rpcName, rpcArgs) => {
      name = rpcName;
      args = rpcArgs;
      return { data: { orders: 4 }, error: null };
    },
  });
  const tool = ADMIN_AGENT_TOOLS.find((item) =>
    item.name === "get_order_metrics"
  )!;
  const result = await call(tool, { from: "2026-01-01T00:00:00Z" });
  assertEquals(name, "admin_assistant_order_metrics");
  assertEquals(args, {
    p_from: "2026-01-01T00:00:00Z",
    p_until: null,
    p_branch_id: null,
  });
  assertEquals(result, { orders: 4 });
});

Deno.test("catalog and branch tool outputs expose only reviewed fields", async () => {
  const call = createCallerRpc({
    rpc: async (name) =>
      name === "admin_catalog_snapshot"
        ? {
          data: {
            products: [{
              id: "p",
              name_ar: "لاتيه",
              base_price: 22,
              secret: "omit",
            }],
            categories: [{ id: "c", name_ar: "قهوة", secret: "omit" }],
            total: 1,
            private: "omit",
          },
          error: null,
        }
        : { data: [{ id: "b", name_ar: "جدة", phone: "omit" }], error: null },
  });
  const catalog = await call(
    ADMIN_AGENT_TOOLS.find((tool) => tool.name === "search_catalog")!,
    { query: "لاتيه" },
  );
  assertEquals(catalog, {
    branch_id: null,
    total: 1,
    products: [{ id: "p", name_ar: "لاتيه", base_price: 22 }],
    categories: [{ id: "c", name_ar: "قهوة" }],
  });
  const branches = await call(
    ADMIN_AGENT_TOOLS.find((tool) => tool.name === "list_authorized_branches")!,
    {},
  );
  assertEquals(branches, [{ id: "b", name_ar: "جدة" }]);
});

Deno.test("agent executes a registered tool, feeds result back, then answers", async () => {
  const messages: any[] = [{
    role: "user",
    content: "Compare orders this month",
  }];
  let calls = 0;
  let executed = 0;
  const result = await runAdminAgent(messages, {
    ask: async () =>
      ++calls === 1
        ? {
          calls: [{ id: "call-1", name: "get_order_metrics", arguments: "{}" }],
        }
        : { text: "The report shows 12 orders." },
    execute: async () => {
      executed++;
      return { orders: 12 };
    },
  });
  assertEquals(executed, 1);
  assertEquals(result.iterations, 2);
  assertEquals(result.trace, [{ tool: "get_order_metrics", ok: true }]);
  assertEquals(result.text, "The report shows 12 orders.");
  assert(
    messages.some((message) =>
      message.role === "tool" && message.content.includes('"orders":12')
    ),
  );
});

Deno.test("agent requires catalog duplicate search before product preview", async () => {
  let executed = false;
  const result = await runAdminAgent([{
    role: "user",
    content: "Create a product",
  }], {
    ask: async (messages) =>
      messages.some((message) => message.role === "tool")
        ? { text: "A catalog search is required first." }
        : {
          calls: [{
            id: "p1",
            name: "prepare_product_creation",
            arguments: '{"name_ar":"آيس سبانش لاتيه","base_price":22}',
          }],
        },
    execute: async () => {
      executed = true;
      return { preview_id: "secret" };
    },
  });
  assertEquals(executed, false);
  assertEquals(result.trace, [{ tool: "prepare_product_creation", ok: false }]);
});

Deno.test("model can search, then prepare a product preview and stop pending confirmation", async () => {
  let asks = 0;
  let rpcCalls = 0;
  const result = await runAdminAgent([{
    role: "user",
    content: "Add iced latte for 22",
  }], {
    ask: async () =>
      ++asks === 1
        ? {
          calls: [{
            id: "s1",
            name: "search_catalog",
            arguments: '{"query":"آيس لاتيه"}',
          }],
        }
        : {
          calls: [{
            id: "p1",
            name: "prepare_product_creation",
            arguments: '{"name_ar":"آيس لاتيه","base_price":22}',
          }],
        },
    execute: async (tool) => {
      rpcCalls++;
      return tool.risk === "write_preview"
        ? { preview_id: "opaque-preview", expires_at: "2026-11-30T12:00:00Z" }
        : { products: [], categories: [] };
    },
  });
  assertEquals(asks, 2);
  assertEquals(rpcCalls, 2);
  assertEquals(result.trace.map((entry) => entry.tool), [
    "search_catalog",
    "prepare_product_creation",
  ]);
  assert(result.pendingConfirmation !== undefined);
  const confirmation = result.pendingConfirmation as Record<string, any>;
  assertEquals(confirmation.preview_id, "opaque-preview");
  assertEquals(confirmation.proposal.name_ar, "آيس لاتيه");
});

Deno.test("agent does not prepare an exact duplicate product", async () => {
  let asks = 0;
  let previewExecutions = 0;
  const result = await runAdminAgent([{
    role: "user",
    content: "Create Latte",
  }], {
    ask: async () => {
      asks++;
      if (asks === 1) {
        return {
          calls: [{
            id: "s",
            name: "search_catalog",
            arguments: '{"query":"لاتيه"}',
          }],
        };
      }
      if (asks === 2) {
        return {
          calls: [{
            id: "p",
            name: "prepare_product_creation",
            arguments: '{"name_ar":"لاتيه","base_price":22}',
          }],
        };
      }
      return {
        text: "A matching product already exists; no preview was created.",
      };
    },
    execute: async (tool) => {
      if (tool.risk === "write_preview") previewExecutions++;
      return tool.name === "search_catalog"
        ? { products: [{ id: "existing", name_ar: "لاتيه" }], categories: [] }
        : { preview_id: "should-not-exist" };
    },
  });
  assertEquals(previewExecutions, 0);
  assertEquals(result.trace.at(-1)?.ok, false);
});

Deno.test("independent registered read calls execute concurrently", async () => {
  const started: string[] = [];
  let active = 0;
  let maximumActive = 0;
  let asks = 0;
  await runAdminAgent([{ role: "user", content: "Compare sales and orders" }], {
    ask: async () =>
      ++asks === 1
        ? {
          calls: [
            { id: "o1", name: "get_order_metrics", arguments: "{}" },
            { id: "p1", name: "get_payment_metrics", arguments: "{}" },
          ],
        }
        : { text: "Done." },
    execute: async (tool) => {
      started.push(tool.name);
      active++;
      maximumActive = Math.max(maximumActive, active);
      await new Promise((resolve) => setTimeout(resolve, 10));
      active--;
      return {};
    },
  });
  assertEquals(new Set(started).size, 2);
  assert(maximumActive > 1);
});

Deno.test("unknown tool names never reach the executor", async () => {
  let executed = false;
  const result = await runAdminAgent(
    [{ role: "user", content: "do anything" }],
    {
      ask: async (messages) =>
        messages.some((message) => message.role === "tool")
          ? { text: "That capability is not available." }
          : { calls: [{ id: "x", name: "run_sql", arguments: "{}" }] },
      execute: async () => {
        executed = true;
        return null;
      },
    },
  );
  assertEquals(executed, false);
  assertEquals(result.trace[0].ok, false);
});

Deno.test("agent stops at the configured execution bound", async () => {
  let attempts = 0;
  let failed = false;
  try {
    await runAdminAgent([{ role: "user", content: "report" }], {
      maxIterations: 1,
      ask: async () => {
        attempts++;
        return {
          calls: [{ id: "x", name: "get_order_metrics", arguments: "{}" }],
        };
      },
      execute: async () => ({ ok: true }),
    });
  } catch {
    failed = true;
  }
  assert(failed);
  assertEquals(attempts, 1);
});
