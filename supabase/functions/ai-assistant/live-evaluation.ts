import {
  ADMIN_AGENT_TOOLS,
  canonicalizeOpenRouterModel,
  parseOpenAiToolReply,
  parseToolArguments,
} from "./admin-agent.ts";
import {
  AI_AGENT_EVALUATION_CASES,
  type EvaluationCase,
} from "./evaluation.ts";
import { buildAdminAgentSystemPrompt } from "./admin-agent-prompt.ts";
import {
  buildWriteDiscoveryRequest,
  parseWriteDiscoveryReply,
} from "./capability-discovery.ts";

export type LiveEvaluationConfig = {
  baseUrl: string;
  apiKey: string;
  model: string;
  maxUsd: number;
  inputUsdPerMillion: number;
  outputUsdPerMillion: number;
  maxCases: number;
  maxOutputTokens?: number;
};

export type FirstTurnResult = {
  id: string;
  domain: string;
  language: string;
  expectedCapabilities: string[];
  selectedTools: string[];
  exactSingleStep: boolean | null;
  nameAndSchemaExactSingleStep: boolean | null;
  validArgumentCalls: number;
  invalidArgumentCalls: number;
  latencyMs: number;
  promptTokens?: number;
  completionTokens?: number;
  estimatedUsageUsd?: number;
  discoveryFallback: boolean;
  discoverySelectedWrites: string[];
  error?: "provider_http" | "provider_response" | "network_error";
};

export type LiveEvaluationReport = {
  kind: "first_turn_tool_selection_only";
  generatedAt: string;
  model: string;
  casesRequested: number;
  casesAttempted: number;
  stoppedForBudget: boolean;
  budgetUsd: number;
  reservedUpperEstimateUsd: number;
  knownUsageEstimateUsd: number;
  usageReportedCases: number;
  eligibleSingleStepCases: number;
  exactSingleStepCases: number;
  nameAndSchemaExactSingleStepCases: number;
  callsWithValidArguments: number;
  callsWithInvalidArguments: number;
  results: FirstTurnResult[];
};

function positive(value: number, name: string): void {
  if (!Number.isFinite(value) || value <= 0) throw new Error(`invalid_${name}`);
}

function endpoint(raw: string): string {
  const url = new URL(raw.trim());
  if (url.protocol !== "https:") throw new Error("https_base_url_required");
  const path = url.pathname.replace(/\/+$/, "");
  url.pathname = /\/v\d+[a-z]*$/i.test(path) ? path : `${path}/v1`;
  url.search = "";
  url.hash = "";
  return `${url.toString().replace(/\/+$/, "")}/chat/completions`;
}

function usageCounts(value: unknown): { prompt?: number; completion?: number } {
  if (!value || typeof value !== "object") return {};
  const usage = value as Record<string, unknown>;
  const prompt = Number(usage.promptTokens);
  const completion = Number(usage.completionTokens);
  return {
    prompt: Number.isFinite(prompt) && prompt >= 0 ? prompt : undefined,
    completion: Number.isFinite(completion) && completion >= 0
      ? completion
      : undefined,
  };
}

function estimatedCost(
  inputTokens: number,
  outputTokens: number,
  config: LiveEvaluationConfig,
): number {
  return (inputTokens * config.inputUsdPerMillion +
    outputTokens * config.outputUsdPerMillion) / 1_000_000;
}

/**
 * Sends the production write-schema discovery and first business model turn.
 * No business executor or database connection
 * is present. Byte-size reservation with a 2x margin is an estimate, not a
 * provider billing guarantee; provider prices and hidden tokens can differ.
 */
export async function runLiveFirstTurnEvaluation(
  config: LiveEvaluationConfig,
  options: {
    cases?: EvaluationCase[];
    fetchImpl?: typeof fetch;
    now?: () => number;
  } = {},
): Promise<LiveEvaluationReport> {
  positive(config.maxUsd, "max_usd");
  positive(config.inputUsdPerMillion, "input_rate");
  positive(config.outputUsdPerMillion, "output_rate");
  positive(config.maxCases, "max_cases");
  if (!Number.isInteger(config.maxCases)) throw new Error("invalid_max_cases");
  const maxOutputTokens = config.maxOutputTokens ?? 256;
  if (
    !Number.isInteger(maxOutputTokens) || maxOutputTokens < 1 ||
    maxOutputTokens > 700
  ) throw new Error("invalid_max_output_tokens");
  if (!config.apiKey.trim() || !config.model.trim()) {
    throw new Error("missing_provider_configuration");
  }
  const url = endpoint(config.baseUrl);
  const model = url.includes("openrouter.ai/")
    ? canonicalizeOpenRouterModel(config.model)
    : config.model.trim();
  const cases = (options.cases ?? AI_AGENT_EVALUATION_CASES).slice(
    0,
    config.maxCases,
  );
  const fetchImpl = options.fetchImpl ?? fetch;
  const now = options.now ?? Date.now;
  const results: FirstTurnResult[] = [];
  let reservedUpperEstimateUsd = 0;
  let knownUsageEstimateUsd = 0;
  let usageReportedCases = 0;
  let stoppedForBudget = false;
  for (const item of cases) {
    const conversation = [
      { role: "system" as const, content: buildAdminAgentSystemPrompt() },
      ...item.messages,
    ];
    const writeCandidates = ADMIN_AGENT_TOOLS.filter((tool) =>
      tool.risk === "write_preview"
    );
    const discovery = buildWriteDiscoveryRequest(conversation, writeCandidates);
    const providerBody = (
      messages: Array<{ role: string; content: string }>,
      tools: Array<{ name: string; description: string; parameters: unknown }>,
      choice: "auto" | "required",
      outputTokens: number,
    ) =>
      JSON.stringify({
        model,
        messages,
        tools: tools.map((tool) => ({
          type: "function",
          function: {
            name: tool.name,
            description: tool.description,
            parameters: tool.parameters,
          },
        })),
        tool_choice: choice,
        parallel_tool_calls: true,
        temperature: 0.1,
        max_tokens: outputTokens,
      });
    const discoveryBody = providerBody(
      discovery.messages,
      discovery.tools,
      "required",
      256,
    );
    const fullFirstBody = providerBody(
      conversation,
      ADMIN_AGENT_TOOLS,
      "auto",
      maxOutputTokens,
    );
    const reservation = estimatedCost(
      (new TextEncoder().encode(discoveryBody).length +
        new TextEncoder().encode(fullFirstBody).length) * 2,
      256 + maxOutputTokens,
      config,
    );
    if (reservedUpperEstimateUsd + reservation > config.maxUsd) {
      stoppedForBudget = true;
      break;
    }
    reservedUpperEstimateUsd += reservation;
    const result: FirstTurnResult = {
      id: item.id,
      domain: item.domain,
      language: item.language,
      expectedCapabilities: item.expectedCapabilities,
      selectedTools: [],
      exactSingleStep: null,
      nameAndSchemaExactSingleStep: null,
      validArgumentCalls: 0,
      invalidArgumentCalls: 0,
      latencyMs: 0,
      discoveryFallback: false,
      discoverySelectedWrites: [],
    };
    const started = now();
    try {
      let selectedTools = ADMIN_AGENT_TOOLS;
      let discoveryUsage: { prompt?: number; completion?: number } = {};
      try {
        const discoveryResponse = await fetchImpl(url, {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${config.apiKey}`,
          },
          body: discoveryBody,
          signal: AbortSignal.timeout(25_000),
        });
        if (!discoveryResponse.ok) throw new Error("discovery_http");
        const reply = parseOpenAiToolReply(await discoveryResponse.json());
        const names = parseWriteDiscoveryReply(reply, writeCandidates);
        result.discoverySelectedWrites = names;
        const selectedNames = new Set(names);
        selectedTools = ADMIN_AGENT_TOOLS.filter((tool) =>
          tool.risk === "read_only" || selectedNames.has(tool.name)
        );
        discoveryUsage = usageCounts(reply.usage);
      } catch {
        result.discoveryFallback = true;
      }
      const body = providerBody(
        conversation,
        selectedTools,
        "auto",
        maxOutputTokens,
      );
      const response = await fetchImpl(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${config.apiKey}`,
        },
        body,
        signal: AbortSignal.timeout(25_000),
      });
      if (!response.ok) {
        result.error = "provider_http";
      } else {
        try {
          const reply = parseOpenAiToolReply(await response.json());
          result.selectedTools = (reply.calls ?? []).map((call) => call.name);
          for (const call of reply.calls ?? []) {
            try {
              parseToolArguments(call.arguments, call.name);
              result.validArgumentCalls++;
            } catch {
              result.invalidArgumentCalls++;
            }
          }
          if (!item.multiStep && item.expectedCapabilities.length <= 1) {
            result.exactSingleStep = result.selectedTools.length ===
                item.expectedCapabilities.length &&
              result.selectedTools.every((tool) =>
                item.expectedCapabilities.includes(tool)
              );
            result.nameAndSchemaExactSingleStep = result.exactSingleStep &&
              result.invalidArgumentCalls === 0;
          }
          const usage = usageCounts(reply.usage);
          if (
            usage.prompt !== undefined && usage.completion !== undefined &&
            discoveryUsage.prompt !== undefined &&
            discoveryUsage.completion !== undefined
          ) {
            result.promptTokens = usage.prompt + discoveryUsage.prompt;
            result.completionTokens = usage.completion +
              discoveryUsage.completion;
            result.estimatedUsageUsd = estimatedCost(
              result.promptTokens,
              result.completionTokens,
              config,
            );
            knownUsageEstimateUsd += result.estimatedUsageUsd;
            usageReportedCases++;
          }
        } catch {
          result.error = "provider_response";
        }
      }
    } catch {
      result.error = "network_error";
    } finally {
      result.latencyMs = Math.max(0, now() - started);
      results.push(result);
    }
  }
  const eligible = results.filter((result) =>
    result.exactSingleStep !== null && !result.error
  );
  return {
    kind: "first_turn_tool_selection_only",
    generatedAt: new Date().toISOString(),
    model,
    casesRequested: cases.length,
    casesAttempted: results.length,
    stoppedForBudget,
    budgetUsd: config.maxUsd,
    reservedUpperEstimateUsd,
    knownUsageEstimateUsd,
    usageReportedCases,
    eligibleSingleStepCases: eligible.length,
    exactSingleStepCases: eligible.filter((result) => result.exactSingleStep)
      .length,
    nameAndSchemaExactSingleStepCases:
      eligible.filter((result) => result.nameAndSchemaExactSingleStep).length,
    callsWithValidArguments: results.reduce(
      (sum, result) => sum + result.validArgumentCalls,
      0,
    ),
    callsWithInvalidArguments: results.reduce(
      (sum, result) => sum + result.invalidArgumentCalls,
      0,
    ),
    results,
  };
}

if (import.meta.main) {
  const env = (name: string) => Deno.env.get(name) ?? "";
  const report = await runLiveFirstTurnEvaluation({
    baseUrl: env("AI_EVAL_BASE_URL"),
    apiKey: env("AI_EVAL_API_KEY"),
    model: env("AI_EVAL_MODEL"),
    maxUsd: Number(env("AI_EVAL_MAX_USD")),
    inputUsdPerMillion: Number(env("AI_EVAL_INPUT_USD_PER_M")),
    outputUsdPerMillion: Number(env("AI_EVAL_OUTPUT_USD_PER_M")),
    maxCases: Number(env("AI_EVAL_MAX_CASES")),
  });
  // Structured output excludes prompts, raw responses, and the provider key.
  console.log(JSON.stringify(report, null, 2));
}
