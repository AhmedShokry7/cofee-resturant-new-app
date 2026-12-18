import { createCapabilityRegistry } from "./capability-registry.ts";

function assert(value: unknown): asserts value {
  if (!value) throw new Error("assertion failed");
}

const read = {
  name: "read_sales",
  description: "Read authorized sales metrics.",
  parameters: { type: "object", properties: {} },
  permission: "sales.read",
  risk: "read_only" as const,
  rpc: "admin_sales_metrics",
  domain: "sales",
  args: () => ({}),
};
const preview = {
  name: "prepare_campaign",
  description: "Prepare a campaign draft preview.",
  parameters: { type: "object", properties: {} },
  permission: "marketing.write",
  risk: "write_preview" as const,
  rpc: "admin_campaign_preview",
  domain: "marketing",
  args: () => ({}),
};

Deno.test("capability registry supports metadata based discovery", () => {
  const registry = createCapabilityRegistry([read, preview]);
  assert(registry.all().length === 2);
  assert(registry.find("read_sales")?.name === read.name);
  assert(registry.discover({ domain: "marketing" })[0]?.name === preview.name);
  assert(registry.discover({ risk: "read_only" })[0]?.name === read.name);
  assert(
    registry.discover({ permission: "marketing.write" })[0]?.name ===
      preview.name,
  );
  assert(registry.discover({ domain: "sales" })[0]?.name === read.name);
});

Deno.test("capability registry rejects duplicate and malformed entries", () => {
  let duplicateRejected = false;
  try {
    createCapabilityRegistry([read, read]);
  } catch {
    duplicateRejected = true;
  }
  assert(duplicateRejected);
  let invalidNameRejected = false;
  try {
    createCapabilityRegistry([{ ...read, name: "Bad Name" }]);
  } catch {
    invalidNameRejected = true;
  }
  assert(invalidNameRejected);
});
