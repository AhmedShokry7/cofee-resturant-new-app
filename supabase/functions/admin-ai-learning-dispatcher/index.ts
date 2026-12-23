import { createDispatcherHandler } from "./dispatcher.ts";

Deno.serve(createDispatcherHandler({
  env: (name) => Deno.env.get(name),
  fetch: globalThis.fetch,
}));
