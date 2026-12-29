/** Shared, bounded execution primitives for authorized agent tool plans. */
export type RuntimeToolRisk = "read_only" | "write_preview";

export function selectAgentToolBatch<T>(
  ready: readonly T[],
  riskOf: (item: T) => RuntimeToolRisk,
): T[] {
  const reads = ready.filter((item) => riskOf(item) === "read_only");
  // Gather independent evidence before preparing a consequential action.
  // Only one preview may be created before the user reviews it.
  return reads.length > 0 ? reads : ready.slice(0, 1);
}

/** Preserve plan order while limiting outstanding tool calls. */
export async function runBoundedAgentBatch<T, R>(
  items: readonly T[],
  concurrency: number,
  execute: (item: T) => Promise<R>,
): Promise<R[]> {
  if (!Number.isInteger(concurrency) || concurrency < 1 || concurrency > 8) {
    throw new Error("invalid_agent_tool_concurrency");
  }
  const results = new Array<R>(items.length);
  let next = 0;
  await Promise.all(
    Array.from({ length: Math.min(concurrency, items.length) }, async () => {
      while (next < items.length) {
        const index = next++;
        results[index] = await execute(items[index]);
      }
    }),
  );
  return results;
}
