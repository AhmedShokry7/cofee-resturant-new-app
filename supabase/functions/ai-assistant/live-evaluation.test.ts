import { runLiveFirstTurnEvaluation } from "./live-evaluation.ts";
import type { EvaluationCase } from "./evaluation.ts";

function assert(value: unknown, message = "assertion failed"): asserts value {
  if (!value) throw new Error(message);
}

const sample: EvaluationCase = {
  id: "sample_order",
  domain: "orders",
  language: "en",
  messages: [{ role: "user", content: "Find recent orders" }],
  expectedCapabilities: ["search_orders"],
  expectedClarification: false,
  expectedConfirmation: false,
  expectedOutcome: "supported",
  multiStep: false,
};

const config = {
  baseUrl: "https://openrouter.ai/api/v1",
  apiKey: "test_secret",
  model: "gemini-2.5-flash",
  maxUsd: 10,
  inputUsdPerMillion: 1,
  outputUsdPerMillion: 2,
  maxCases: 2,
};

Deno.test("live harness scores only a successful first tool turn and strips response text", async () => {
  let requests = 0;
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [sample, { ...sample, id: "multi", multiStep: true }],
    fetchImpl: (_url, init) => {
      requests++;
      const body = JSON.parse(String(init?.body));
      assert(body.model === "google/gemini-2.5-flash");
      if (body.tool_choice === "required") {
        assert(body.tools.length === 1);
        return Promise.resolve(Response.json({
          choices: [{
            message: {
              content: null,
              tool_calls: [{
                id: "selection",
                function: {
                  name: "select_write_capabilities",
                  arguments: '{"names":[]}',
                },
              }],
            },
          }],
          usage: { prompt_tokens: 30, completion_tokens: 5 },
        }));
      }
      assert(body.tool_choice === "auto");
      assert(
        body.tools.some((tool: { function: { name: string } }) =>
          tool.function.name === "search_orders"
        ),
      );
      assert(
        !body.tools.some((tool: { function: { name: string } }) =>
          tool.function.name === "prepare_product_creation"
        ),
      );
      return Promise.resolve(Response.json({
        choices: [{
          message: {
            content: "private response text",
            tool_calls: [{
              id: "call_1",
              function: {
                name: "search_orders",
                arguments: '{"query":"recent"}',
              },
            }],
          },
        }],
        usage: { prompt_tokens: 100, completion_tokens: 10 },
      }));
    },
  });
  assert(requests === 4);
  assert(report.exactSingleStepCases === 1);
  assert(report.nameAndSchemaExactSingleStepCases === 1);
  assert(report.callsWithValidArguments === 2);
  assert(report.callsWithInvalidArguments === 0);
  assert(report.eligibleSingleStepCases === 1);
  assert(report.results[1].exactSingleStep === null);
  assert(report.usageReportedCases === 2);
  assert(report.results.every((item) => !item.discoveryFallback));
  assert(report.results[0].promptTokens === 130);
  assert(!JSON.stringify(report).includes("private response text"));
  assert(!JSON.stringify(report).includes("test_secret"));
});

Deno.test("live harness stops before a request that exceeds its estimated budget", async () => {
  let requests = 0;
  const report = await runLiveFirstTurnEvaluation({
    ...config,
    maxUsd: 0.000001,
  }, {
    cases: [sample],
    fetchImpl: () => {
      requests++;
      throw new Error("should not send");
    },
  });
  assert(requests === 0);
  assert(report.stoppedForBudget);
  assert(report.casesAttempted === 0);
});

Deno.test("live harness rejects missing cap and insecure endpoint", async () => {
  for (
    const altered of [
      { ...config, maxUsd: 0 },
      { ...config, baseUrl: "http://example.test" },
    ]
  ) {
    let rejected = false;
    try {
      await runLiveFirstTurnEvaluation(altered, { cases: [sample] });
    } catch {
      rejected = true;
    }
    assert(rejected);
  }
});

Deno.test("live harness reports provider failure without retaining body", async () => {
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [sample],
    fetchImpl: () =>
      Promise.resolve(new Response("upstream secret error", { status: 429 })),
  });
  assert(report.results[0].error === "provider_http");
  assert(report.eligibleSingleStepCases === 0);
  assert(!JSON.stringify(report).includes("upstream secret"));
});

Deno.test("live harness mirrors full-registry fallback after discovery failure", async () => {
  let calls = 0;
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [sample],
    fetchImpl: (_url, init) => {
      calls++;
      if (calls === 1) {
        return Promise.resolve(new Response("secret", { status: 503 }));
      }
      const body = JSON.parse(String(init?.body));
      assert(
        body.tools.some((tool: { function: { name: string } }) =>
          tool.function.name === "prepare_product_creation"
        ),
      );
      return Promise.resolve(Response.json({
        choices: [{ message: { content: "Ask a clarification" } }],
      }));
    },
  });
  assert(calls === 2);
  assert(report.results[0].discoveryFallback);
  assert(report.results[0].error === undefined);
  assert(!JSON.stringify(report).includes("secret"));
});

Deno.test("live harness separates tool-name match from invalid arguments", async () => {
  let calls = 0;
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [sample],
    fetchImpl: () => {
      calls++;
      return Promise.resolve(Response.json({
        choices: [{
          message: {
            content: null,
            tool_calls: [{
              id: `call-${calls}`,
              function: calls === 1
                ? {
                  name: "select_write_capabilities",
                  arguments: '{"names":[]}',
                }
                : { name: "search_orders", arguments: "{invalid" },
            }],
          },
        }],
      }));
    },
  });
  assert(report.exactSingleStepCases === 1);
  assert(report.nameAndSchemaExactSingleStepCases === 0);
  assert(report.callsWithInvalidArguments === 1);
  assert(!JSON.stringify(report).includes("{invalid"));
});
