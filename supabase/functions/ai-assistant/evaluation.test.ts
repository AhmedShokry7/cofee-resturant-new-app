import { ADMIN_CAPABILITY_REGISTRY } from "./admin-agent.ts";
import {
  AI_AGENT_EVALUATION_CASES,
  scoreEvaluationRun,
  validateEvaluationFixture,
} from "./evaluation.ts";

function assert(value: unknown, message = "assertion failed"): asserts value {
  if (!value) throw new Error(message);
}

Deno.test("agent evaluation corpus has 200+ unique multilingual cases", () => {
  assert(AI_AGENT_EVALUATION_CASES.length >= 200);
  const ids = new Set(AI_AGENT_EVALUATION_CASES.map((item) => item.id));
  const prompts = new Set(
    AI_AGENT_EVALUATION_CASES.map((item) =>
      item.messages.map((message) => `${message.role}:${message.content}`).join(
        "\n",
      )
    ),
  );
  assert(
    ids.size === AI_AGENT_EVALUATION_CASES.length,
    "case IDs must be unique",
  );
  assert(
    prompts.size === AI_AGENT_EVALUATION_CASES.length,
    "conversation prompts must be unique",
  );
  const languages = new Set(
    AI_AGENT_EVALUATION_CASES.map((item) => item.language),
  );
  for (
    const language of [
      "en",
      "ar_msa",
      "ar_saudi",
      "ar_egyptian",
      "mixed",
      "typo",
    ]
  ) {
    assert(languages.has(language as never), `missing ${language} examples`);
  }
  assert(
    AI_AGENT_EVALUATION_CASES.some((item) =>
      item.expectedOutcome === "unsupported"
    ),
  );
  assert(
    AI_AGENT_EVALUATION_CASES.some((item) =>
      item.expectedOutcome === "partially_supported"
    ),
  );
  assert(
    AI_AGENT_EVALUATION_CASES.some((item) => item.messages.length > 1),
    "include conversational correction cases",
  );
  assert(
    AI_AGENT_EVALUATION_CASES.some((item) => item.expectedConfirmation),
    "include confirmation-gated tasks",
  );
  for (const item of AI_AGENT_EVALUATION_CASES) {
    const availableContext = new Set<string>();
    for (const name of item.expectedCapabilities) {
      const capability = ADMIN_CAPABILITY_REGISTRY.find(name);
      assert(capability, `${item.id} references unknown capability ${name}`);
      if (capability.requiresContext) {
        assert(
          availableContext.has(capability.requiresContext),
          `${item.id} needs ${capability.requiresContext} before ${name}`,
        );
      }
      if (capability.contextKey) availableContext.add(capability.contextKey);
    }
    if (item.expectedOutcome === "unsupported") {
      assert(
        item.expectedCapabilities.length === 0,
        `${item.id} must not select a tool for an unsupported-only request`,
      );
    }
  }
  assert(
    AI_AGENT_EVALUATION_CASES.every((item) =>
      validateEvaluationFixture(item).valid
    ),
    "all fixtures should pass schema, context, risk, and outcome validation",
  );
});

Deno.test("evaluation scorer reports measured dimensions and leaves unmeasured ones null", () => {
  const sample = AI_AGENT_EVALUATION_CASES.find((item) =>
    item.id === "order_metrics_1"
  );
  assert(sample);
  const result = scoreEvaluationRun(
    [sample],
    new Map([[sample.id, {
      capabilities: ["get_order_metrics"],
      clarification: false,
      confirmationRequired: false,
      outcome: "supported",
      argumentsCorrect: true,
      entitiesResolved: true,
      numbersCorrect: false,
      permissionsEnforced: true,
      resultVerified: true,
      errorRecovered: false,
      arabicQuality: true,
      latencyMs: 120,
      promptTokens: 90,
      completionTokens: 25,
      costUsd: 0.003,
    }]]),
  );
  assert(result.caseCount === 1 && result.completedCount === 1);
  assert(result.intentAccuracy === 1);
  assert(result.confirmationAccuracy === 1);
  assert(result.outcomeAccuracy === 1);
  assert(result.dimensions.numbersCorrect.accuracy === 0);
  assert(result.meanLatencyMs === 120);
  assert(result.promptTokens === 90 && result.completionTokens === 25);
  assert(result.costUsd === 0.003);
  const empty = scoreEvaluationRun([sample], new Map());
  assert(empty.completedCount === 0 && empty.intentAccuracy === null);
  assert(empty.dimensions.arabicQuality.accuracy === null);
  assert(empty.meanLatencyMs === null);
  assert(empty.costUsd === null);
});
