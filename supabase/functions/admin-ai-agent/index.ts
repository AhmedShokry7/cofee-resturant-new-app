import { handleAdminAgentRequest } from "./request.ts";

Deno.serve((request) => handleAdminAgentRequest(request));
