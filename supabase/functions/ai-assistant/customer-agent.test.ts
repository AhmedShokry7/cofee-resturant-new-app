import {
  createCustomerAgentRegistry,
  requiredCustomerEvidence,
} from "./customer-agent.ts";
import { runCapabilityAgent } from "./admin-agent.ts";

function assert(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

const branch = "123e4567-e89b-42d3-a456-426614174001";

Deno.test("customer evidence policy requires current catalog for product comparisons", () => {
  assert(
    requiredCustomerEvidence("compare two available cold drinks").includes(
      "current_products",
    ),
    "comparison needs current catalog",
  );
  assert(
    requiredCustomerEvidence("compare two available cold drinks").includes(
      "product_comparison",
    ),
    "comparison needs at least two current product rows",
  );
  assert(
    requiredCustomerEvidence("رشح مشروب بارد تحت 20 ريال").includes(
      "current_products",
    ),
    "Arabic budget needs current catalog",
  );
  assert(
    requiredCustomerEvidence("what is in my cart").includes("current_cart"),
    "cart question needs owner-scoped readback",
  );
  assert(
    requiredCustomerEvidence("ما هي ساعات العمل؟").length === 1,
    "shop policy does not need a catalog scan",
  );
});

Deno.test("customer registry binds searches to the selected branch", () => {
  const registry = createCustomerAgentRegistry(branch);
  const tool = registry.all()[0];
  assert(registry.all().length === 4, "customer-only registry");
  assert(tool.risk === "read_only", "read-only tool");
  assert(tool.rpc === "assistant_search_knowledge", "existing RPC");
  const args = tool.args({ query: "cold coffee", locale: "en" });
  assert(
    args.p_branch_id === branch && args.p_limit === 6,
    "branch-bound args",
  );
  const rows = tool.normalizeResult?.([{
    source_type: "product",
    source_id: "p1",
    title: "Cold coffee",
    body: "20 SAR",
    ignored_private_field: "secret",
  }]) as Record<string, unknown>[];
  assert(
    rows.length === 1 && !("ignored_private_field" in rows[0]),
    "projection",
  );
  let missingRejected = false;
  try {
    tool.normalizeResult?.([]);
  } catch {
    missingRejected = true;
  }
  assert(missingRejected, "empty evidence cannot ground an answer");
  const cart = registry.find("read_my_cart");
  assert(cart?.rpc === "get_my_cart_snapshot", "owner-scoped cart RPC");
  assert(cart.args({}).p_branch_id === branch, "cart branch bound");
  const summary = cart.normalizeResult?.([{
    revision: 3,
    lines: [{ product_id: branch, quantity: 2, note: "private note" }],
  }]) as Record<string, unknown>;
  const lines = summary.lines as Record<string, unknown>[];
  assert(
    summary.item_count === 2 && lines[0].product_id === branch,
    "cart readback",
  );
  assert(!("note" in lines[0]), "private note omitted");
  const products = registry.find("search_branch_products");
  assert(products?.rpc === "catalog-search", "existing catalog Edge path");
  assert(products.args({ max_price: 20 }).maxPrice === 20, "budget filter");
  assert(
    products.args({ max_price: 20 }).branchId === branch,
    "catalog branch bound",
  );
  const match = products.normalizeResult?.([{
    id: branch,
    name_en: "Cold coffee",
    effective_price: "18",
    is_available: true,
    image_url: "private image URL",
  }]) as Record<string, unknown>[];
  assert(
    match[0].effective_price === 18 && !("image_url" in match[0]),
    "price projection",
  );
  const compare = registry.find("compare_branch_products");
  assert(compare?.rpc === "catalog-search", "comparison uses live catalog");
  assert(compare?.risk === "read_only", "comparison is read only");
  assert(
    compare.args({ query: "cold drinks" }).branchId === branch,
    "comparison is branch bound",
  );
  const compared = compare.normalizeResult?.([
    {
      id: branch,
      name_en: "Cold coffee",
      effective_price: "18",
      is_available: true,
    },
    {
      id: "123e4567-e89b-42d3-a456-426614174002",
      name_en: "Iced tea",
      effective_price: 15,
      is_available: false,
    },
  ]) as Record<string, unknown>[];
  assert(
    compared.length === 2 && compared[0].effective_price === 18,
    "comparison contains current prices and availability",
  );
  let incompleteComparisonRejected = false;
  try {
    compare.normalizeResult?.([{
      id: branch,
      name_en: "Cold coffee",
      effective_price: null,
      is_available: true,
    }]);
  } catch {
    incompleteComparisonRejected = true;
  }
  assert(incompleteComparisonRejected, "comparison requires two priced rows");
});

Deno.test("customer runtime requires observed shop data before a factual answer", async () => {
  const registry = createCustomerAgentRegistry(branch);
  let turns = 0;
  let calls = 0;
  let comparisonCalls = 0;
  const failures: string[] = [];
  const result = await runCapabilityAgent([
    { role: "system", content: "Use the customer tool for current facts." },
    { role: "user", content: "Compare two cold drinks under 20 SAR" },
  ], {
    registry,
    requiredEvidence: ["current_shop_knowledge"],
    forceLiveData: true,
    onToolOutcome: (outcome) => {
      if (outcome.failureReason) failures.push(outcome.failureReason);
    },
    ask: async (messages, tools, options) => {
      turns++;
      assert(
        tools.every((tool) => tool.risk === "read_only"),
        "no admin writes",
      );
      if (turns === 1) {
        assert(options?.toolChoice === "required", "forced grounding");
        return {
          calls: [{
            id: "read-1",
            name: "search_current_shop_knowledge",
            arguments: JSON.stringify({ query: "cold drink", locale: "en" }),
          }, {
            id: "compare-1",
            name: "compare_branch_products",
            arguments: JSON.stringify({ query: "cold drinks" }),
          }],
        };
      }
      assert(
        JSON.stringify(messages).includes("Iced tea"),
        "model observes multiple current product rows before answering",
      );
      return { text: "Iced tea costs 15 SAR and cold coffee costs 18 SAR." };
    },
    execute: async (tool) => {
      calls++;
      if (tool.name === "compare_branch_products") {
        comparisonCalls++;
        return [
          {
            id: "123e4567-e89b-42d3-a456-426614174010",
            name_en: "Cold coffee",
            effective_price: 18,
            is_available: true,
          },
          {
            id: "123e4567-e89b-42d3-a456-426614174011",
            name_en: "Iced tea",
            effective_price: 15,
            is_available: true,
          },
        ];
      }
      return [{
        source_type: "article",
        source_id: "a1",
        title: "Menu",
        body: "Current drinks",
        score: 0.8,
      }];
    },
  });
  assert(
    calls === 2 && comparisonCalls === 1 && turns === 2,
    "model observed current shop and comparison results",
  );
  assert(
    result.state === "completed",
    `grounded completion: ${result.state} ${failures.join(",")}`,
  );
});

Deno.test("customer runtime observes a failed read and replans before answering", async () => {
  const registry = createCustomerAgentRegistry(branch);
  let inferenceTurns = 0;
  let toolAttempts = 0;
  const result = await runCapabilityAgent([
    { role: "user", content: "What are the current shop hours?" },
  ], {
    registry,
    requiredEvidence: ["current_shop_knowledge"],
    forceLiveData: true,
    ask: async (messages) => {
      inferenceTurns++;
      if (inferenceTurns === 1) {
        return {
          calls: [{
            id: "knowledge-first-attempt",
            name: "search_current_shop_knowledge",
            arguments: JSON.stringify({ query: "shop hours", locale: "en" }),
          }],
        };
      }
      const observed = JSON.stringify(messages);
      if (toolAttempts === 1) {
        assert(
          observed.includes("temporary_catalog_read_failure"),
          "the model receives a bounded tool failure observation",
        );
        return {
          calls: [{
            id: "knowledge-replanned-attempt",
            name: "search_current_shop_knowledge",
            arguments: JSON.stringify({ query: "opening hours", locale: "en" }),
          }],
        };
      }
      return { text: "The current shop hours are 09:00 to 21:00." };
    },
    execute: async () => {
      toolAttempts++;
      if (toolAttempts === 1) throw new Error("temporary_catalog_read_failure");
      return [{
        source_type: "article",
        source_id: "opening-hours",
        title: "Opening hours",
        body: "09:00-21:00",
        score: 0.95,
      }];
    },
  });
  const executionState = result.executionState as Record<string, unknown>;
  const recoveredSteps = executionState.recoveredSteps as string[];
  assert(
    inferenceTurns === 3 && toolAttempts === 2 &&
      result.state === "completed" &&
      recoveredSteps.includes("knowledge-first-attempt"),
    `the model replans after observing the failure and successful read: turns=${inferenceTurns}; attempts=${toolAttempts}; ${
      JSON.stringify(result)
    }`,
  );
});
