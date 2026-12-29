import { runBoundedAgentBatch, selectAgentToolBatch } from "./agent-runtime.ts";

function assert(condition: unknown, message: string): asserts condition {
  if (!condition) throw new Error(message);
}

Deno.test("agent batch reads evidence before a single write preview", () => {
  const ready = [
    { id: "preview-a", risk: "write_preview" as const },
    { id: "read-a", risk: "read_only" as const },
    { id: "preview-b", risk: "write_preview" as const },
    { id: "read-b", risk: "read_only" as const },
  ];
  const reads = selectAgentToolBatch(ready, (item) => item.risk);
  assert(reads.map((item) => item.id).join() === "read-a,read-b", "read order");
  const writes = selectAgentToolBatch(
    ready.filter((item) => item.risk === "write_preview"),
    (item) => item.risk,
  );
  assert(writes.length === 1 && writes[0].id === "preview-a", "one preview");
});

Deno.test("agent runtime bounds concurrent tools and keeps result order", async () => {
  let active = 0;
  let peak = 0;
  const results = await runBoundedAgentBatch([0, 1, 2, 3, 4], 2, async (id) => {
    active++;
    peak = Math.max(peak, active);
    await new Promise((resolve) => setTimeout(resolve, (4 - id) * 2));
    active--;
    return id * 10;
  });
  assert(peak === 2, "bounded parallelism");
  assert(results.join() === "0,10,20,30,40", "plan order");
});

Deno.test("agent runtime rejects unbounded concurrency", async () => {
  let rejected = false;
  try {
    await runBoundedAgentBatch([1], 0, async (value) => value);
  } catch {
    rejected = true;
  }
  assert(rejected, "invalid concurrency rejected");
});
