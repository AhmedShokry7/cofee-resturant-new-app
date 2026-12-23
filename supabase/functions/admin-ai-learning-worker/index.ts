import { handleLearningWorkerRequest } from "./worker.ts";

Deno.serve((request) => handleLearningWorkerRequest(request));
