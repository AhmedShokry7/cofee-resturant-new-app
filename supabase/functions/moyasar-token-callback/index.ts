import { moyasarCallbackResponse } from "./callback.ts";

Deno.serve((request) => moyasarCallbackResponse(request.url));
