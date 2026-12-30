import { createAgentWorkerHandler } from "./worker.ts";

Deno.serve(createAgentWorkerHandler({
  env: (name) => Deno.env.get(name),
  fetch: globalThis.fetch,
}));
