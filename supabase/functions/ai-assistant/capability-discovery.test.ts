import { ADMIN_AGENT_TOOLS } from "./admin-agent.ts";
import {
  buildWriteDiscoveryRequest,
  parseWriteDiscoveryReply,
} from "./capability-discovery.ts";

function assert(value: unknown, message = "assertion failed"): asserts value {
  if (!value) throw new Error(message);
}

const candidates = ADMIN_AGENT_TOOLS.filter((tool) =>
  tool.risk === "write_preview"
);

Deno.test("discovery request exposes reviewed preview metadata without business execution", () => {
  const request = buildWriteDiscoveryRequest([
    { role: "system", content: "private production prompt" },
    { role: "user", content: "Create a product" },
  ], candidates);
  assert(request.tools.length === 1);
  assert(
    request.tools[0].parameters.properties.names.items.enum.length ===
      candidates.length,
  );
  assert(request.messages.length === 2);
  assert(!JSON.stringify(request).includes("private production prompt"));
  assert(JSON.stringify(request).includes("prepare_product_creation"));
});

Deno.test("discovery parser accepts only a single reviewed selection", () => {
  const selected = parseWriteDiscoveryReply({
    calls: [{
      id: "plan",
      name: "select_write_capabilities",
      arguments:
        '{"names":["prepare_product_creation","prepare_product_creation"]}',
    }],
  }, candidates);
  assert(selected.length === 1 && selected[0] === "prepare_product_creation");
  for (
    const argumentsText of [
      '{"names":["run_sql"]}',
      '{"names":"prepare_product_creation"}',
      "not json",
    ]
  ) {
    let rejected = false;
    try {
      parseWriteDiscoveryReply({
        calls: [{
          id: "plan",
          name: "select_write_capabilities",
          arguments: argumentsText,
        }],
      }, candidates);
    } catch {
      rejected = true;
    }
    assert(rejected);
  }
});
