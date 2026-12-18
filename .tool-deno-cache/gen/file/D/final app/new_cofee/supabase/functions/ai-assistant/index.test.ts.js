// supabase/functions/ai-assistant/index.test.ts
//
// F2 (the counter contract as the function uses it) and F3 (what happens
// when the limiter cannot be trusted).
//
// Nothing here touches the network, the database or a provider: the counter
// RPC and the provider call are both injected.
import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { askProviderWithTools, buildRequestBody, classifyAgentRecoveryReason, consumeQuota, executeWithProviderFailover, freeBusinessInferenceProviders, freeInferenceProviders, handleRequest, isZeroCostBusinessRoute, isZeroCostToolRoute, providerPrivacyStatus, providerTestFailure, toGeminiRequest, webSourcesFrom } from "./handler.ts";
Deno.test("deterministic recovery reports the correlated provider rejection", ()=>{
  assertEquals(classifyAgentRecoveryReason([
    "deterministic_recovery"
  ], [
    {
      event: "assistant_model_request",
      providerFailure: "provider_rate_limited",
      status: 429
    }
  ]), "provider_rate_limited");
  assertEquals(classifyAgentRecoveryReason([
    "native_tool_call"
  ], [
    {
      event: "assistant_model_request",
      status: 429
    }
  ]), undefined);
});
const BRANCH = "branch";
function provider() {
  return {
    name: "configured",
    baseUrl: "https://provider.test/v1",
    apiKey: "secret-key",
    model: "test-model"
  };
}
Deno.test("tool model telemetry records safe routing, validation and usage", async ()=>{
  const originalFetch = globalThis.fetch;
  const diagnostics = [];
  const privateValue = "SENSITIVE_PRIVATE_TEST_VALUE";
  globalThis.fetch = async ()=>new Response(JSON.stringify({
      model: "resolved-test-model",
      choices: [
        {
          finish_reason: "tool_calls",
          message: {
            tool_calls: [
              {
                id: "call_1",
                type: "function",
                function: {
                  name: "search_catalog",
                  arguments: JSON.stringify({
                    query: privateValue
                  })
                }
              }
            ]
          }
        }
      ],
      usage: {
        prompt_tokens: 11,
        completion_tokens: 7,
        total_tokens: 18,
        cost: 0
      }
    }), {
      status: 200
    });
  try {
    const reply = await askProviderWithTools(provider(), [
      {
        role: "user",
        content: privateValue
      }
    ], [
      {
        name: "search_catalog",
        description: "search",
        parameters: {}
      }
    ], "auto", 64, {
      phase: "native_tool_call",
      onDiagnostic: (entry)=>diagnostics.push(entry)
    });
    assertEquals(reply.calls?.length, 1);
    assertEquals(diagnostics.length, 1);
    assertEquals(diagnostics[0].requestedModelId, "test-model");
    assertEquals(diagnostics[0].resolvedModelId, "resolved-test-model");
    assertEquals(diagnostics[0].endpoint, "https://provider.test/chat/completions");
    assertEquals(diagnostics[0].status, 200);
    assertEquals(diagnostics[0].finishReason, "tool_calls");
    assertEquals(diagnostics[0].toolCallCount, 1);
    assertEquals(diagnostics[0].responseValid, true);
    assertEquals(diagnostics[0].promptTokens, 11);
    assertEquals(diagnostics[0].completionTokens, 7);
    assertEquals(diagnostics[0].totalTokens, 18);
    assertEquals(diagnostics[0].reportedCostUsd, 0);
    assertEquals(diagnostics[0].executionPath, "model_native_plan");
    assertEquals(JSON.stringify(diagnostics).includes(privateValue), false);
  } finally{
    globalThis.fetch = originalFetch;
  }
});
Deno.test("tool model telemetry records 429 without response-body leakage", async ()=>{
  const originalFetch = globalThis.fetch;
  const diagnostics = [];
  globalThis.fetch = async ()=>new Response("private provider response", {
      status: 429,
      headers: {
        "retry-after": "12"
      }
    });
  try {
    let failure = "";
    try {
      await askProviderWithTools(provider(), [
        {
          role: "user",
          content: "private prompt"
        }
      ], [], "auto", 64, {
        phase: "structured_plan",
        onDiagnostic: (entry)=>diagnostics.push(entry)
      });
    } catch (error) {
      failure = error instanceof Error ? error.message : "";
    }
    assertEquals(failure, "provider_http_429");
    assertEquals(diagnostics.length, 1);
    assertEquals(diagnostics[0].status, 429);
    assertEquals(diagnostics[0].providerFailure, "provider_rate_limited");
    assertEquals(diagnostics[0].retryAfterSeconds, 12);
    assertEquals(diagnostics[0].executionPath, "failure");
    const diagnosticText = JSON.stringify(diagnostics);
    assertEquals(diagnosticText.includes("private provider response"), false);
    assertEquals(diagnosticText.includes("private prompt"), false);
  } finally{
    globalThis.fetch = originalFetch;
  }
});
Deno.test("tool model telemetry identifies malformed provider envelopes", async ()=>{
  const originalFetch = globalThis.fetch;
  const diagnostics = [];
  globalThis.fetch = async ()=>new Response(JSON.stringify({
      private_detail: "omit-me",
      choices: []
    }), {
      status: 200
    });
  try {
    let failure = "";
    try {
      await askProviderWithTools(provider(), [
        {
          role: "user",
          content: "private prompt"
        }
      ], [], "auto", 64, {
        phase: "native_tool_call",
        onDiagnostic: (entry)=>diagnostics.push(entry)
      });
    } catch (error) {
      failure = error instanceof Error ? error.message : "";
    }
    assertEquals(failure, "invalid_provider_response");
    assertEquals(diagnostics.length, 1);
    assertEquals(diagnostics[0].status, 200);
    assertEquals(diagnostics[0].responseValid, false);
    assertEquals(diagnostics[0].providerFailure, "invalid_provider_response");
    assertEquals(diagnostics[0].executionPath, "failure");
    assertEquals(diagnostics[0].providerResponseShape, "root=object;choices=array:0;choice=undefined;message=undefined;content=undefined;tool_calls=undefined;finish=missing");
    assertEquals(JSON.stringify(diagnostics).includes("omit-me"), false);
    assertEquals(JSON.stringify(diagnostics).includes("private prompt"), false);
  } finally{
    globalThis.fetch = originalFetch;
  }
});
Deno.test("tool model telemetry fingerprints invalid JSON without recording its body", async ()=>{
  const originalFetch = globalThis.fetch;
  const diagnostics = [];
  globalThis.fetch = async ()=>new Response("private provider HTML body", {
      status: 200,
      headers: {
        "content-type": "text/html; charset=utf-8"
      }
    });
  try {
    let failure = "";
    try {
      await askProviderWithTools(provider(), [
        {
          role: "user",
          content: "private prompt"
        }
      ], [], "auto", 64, {
        phase: "native_tool_call",
        onDiagnostic: (entry)=>diagnostics.push(entry)
      });
    } catch (error) {
      failure = error instanceof Error ? error.message : "";
    }
    assertEquals(failure, "invalid_provider_response");
    assertEquals(diagnostics[0].providerFailure, "invalid_provider_response");
    assertEquals(diagnostics[0].providerResponseShape, "root=invalid_json;content_type=text/html;body_bytes=26");
    assertEquals(JSON.stringify(diagnostics).includes("private provider HTML body"), false);
    assertEquals(JSON.stringify(diagnostics).includes("private prompt"), false);
  } finally{
    globalThis.fetch = originalFetch;
  }
});
Deno.test("tool model treats a length-truncated final answer as a failure", async ()=>{
  const originalFetch = globalThis.fetch;
  const diagnostics = [];
  globalThis.fetch = async ()=>new Response(JSON.stringify({
      model: "nvidia/nemotron-3.5-lightning:free",
      choices: [
        {
          finish_reason: "length",
          message: {
            role: "assistant",
            content: "A partial answer"
          }
        }
      ],
      usage: {
        prompt_tokens: 900,
        completion_tokens: 256,
        total_tokens: 1156
      }
    }), {
      status: 200
    });
  try {
    let failure = "";
    try {
      await askProviderWithTools(provider(), [
        {
          role: "user",
          content: "private prompt"
        }
      ], [], "auto", 256, {
        phase: "native_tool_call",
        onDiagnostic: (entry)=>diagnostics.push(entry)
      });
    } catch (error) {
      failure = error instanceof Error ? error.message : "";
    }
    assertEquals(failure, "provider_output_truncated");
    assertEquals(diagnostics.length, 1);
    assertEquals(diagnostics[0].responseValid, false);
    assertEquals(diagnostics[0].providerFailure, "provider_output_truncated");
    assertEquals(diagnostics[0].finishReason, "length");
    assertEquals(diagnostics[0].completionTokens, 256);
    assertEquals(diagnostics[0].executionPath, "failure");
    assertEquals(JSON.stringify(diagnostics).includes("partial answer"), false);
    assertEquals(JSON.stringify(diagnostics).includes("private prompt"), false);
  } finally{
    globalThis.fetch = originalFetch;
  }
});
Deno.test("tool model classifies null-content length truncation before envelope parsing", async ()=>{
  const originalFetch = globalThis.fetch;
  const diagnostics = [];
  globalThis.fetch = async ()=>new Response(JSON.stringify({
      model: "nvidia/nemotron-3.5-lightning:free",
      choices: [
        {
          finish_reason: "length",
          message: {
            role: "assistant",
            content: null
          }
        }
      ],
      usage: {
        prompt_tokens: 5000,
        completion_tokens: 768,
        total_tokens: 5768
      }
    }), {
      status: 200
    });
  try {
    let failure = "";
    try {
      await askProviderWithTools(provider(), [
        {
          role: "user",
          content: "private prompt"
        }
      ], [], "auto", 768, {
        phase: "native_tool_call",
        onDiagnostic: (entry)=>diagnostics.push(entry)
      });
    } catch (error) {
      failure = error instanceof Error ? error.message : "";
    }
    assertEquals(failure, "provider_output_truncated");
    assertEquals(diagnostics[0].providerFailure, "provider_output_truncated");
    assertEquals(diagnostics[0].providerResponseShape?.includes("content=null"), true);
    assertEquals(JSON.stringify(diagnostics).includes("private prompt"), false);
  } finally{
    globalThis.fetch = originalFetch;
  }
});
Deno.test("free inference admits only reviewed, zero-cost tool routes", ()=>{
  const providers = [
    {
      name: "gemini",
      baseUrl: "https://g.test/v1",
      apiKey: "x",
      model: "paid"
    },
    {
      name: "openrouter",
      baseUrl: "https://openrouter.ai/api/v1",
      apiKey: "x",
      model: "nvidia/nemotron-3.5-lightning:free"
    },
    {
      name: "openrouter",
      baseUrl: "https://openrouter.ai/api/v1",
      apiKey: "x",
      model: "openrouter/free"
    },
    {
      name: "openrouter",
      baseUrl: "https://openrouter.ai/api/v1",
      apiKey: "x",
      model: "nvidia/nemotron-3.5-lightning"
    }
  ];
  assertEquals(freeInferenceProviders(providers, ()=>undefined).map((entry)=>entry.model), []);
  const openRouterAck = (name)=>name === "OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED" ? "true" : undefined;
  assertEquals(freeInferenceProviders(providers, openRouterAck).map((entry)=>entry.model), [
    "nvidia/nemotron-3.5-lightning:free",
    "openrouter/free"
  ]);
  const gemini = {
    name: "gemini",
    baseUrl: "https://generativelanguage.googleapis.com/v1beta/openai",
    apiKey: "test-only",
    model: "gemini-3.8-flash"
  };
  assertEquals(isZeroCostToolRoute(gemini), false);
  assertEquals(isZeroCostToolRoute(gemini, (name)=>name === "GEMINI_FREE_TIER_CONFIRMED" || name === "GEMINI_FREE_DATA_USE_ACKNOWLEDGED" ? "true" : undefined), true);
  assertEquals(isZeroCostToolRoute({
    ...gemini,
    model: "gemini-3.5-flash"
  }, ()=>"true"), false);
  assertEquals(isZeroCostToolRoute({
    ...gemini,
    name: "groq",
    model: "openai/gpt-oss-120b"
  }, ()=>"true"), false);
});
Deno.test("provider failover cools a rejected route and stays bounded", async ()=>{
  const first = {
    name: "openrouter",
    baseUrl: "https://openrouter.ai/api/v1",
    apiKey: "test-only",
    model: "test-failover-one:free"
  };
  const second = {
    name: "openrouter",
    baseUrl: "https://openrouter.ai/api/v1",
    apiKey: "test-only",
    model: "test-failover-two:free"
  };
  let attempts = 0;
  const result = await executeWithProviderFailover([
    first,
    second
  ], async (p)=>{
    attempts++;
    if (p === first) {
      throw Object.assign(new Error("provider_http_429"), {
        retryAfterSeconds: 120
      });
    }
    return "success";
  });
  assertEquals(attempts, 2);
  assertEquals(result.provider, second);
  assertEquals(result.value, "success");
  let unavailable = false;
  try {
    await executeWithProviderFailover([
      first
    ], async ()=>{
      attempts++;
      return "unexpected";
    });
  } catch (error) {
    unavailable = error instanceof Error && error.message === "all_zero_cost_provider_routes_temporarily_unavailable";
  }
  assertEquals(unavailable, true);
  assertEquals(attempts, 2);
});
function deps(overrides = {}) {
  const diagnostics = [];
  let providerCalls = 0;
  let searchCalls = 0;
  const remembered = [];
  const base = {
    // An override replaces the whole environment, so a test can remove a
    // variable instead of inheriting it.
    env: (name)=>overrides.env ? overrides.env[name] : ({
        SUPABASE_URL: "https://project.test",
        SUPABASE_SERVICE_ROLE_KEY: "service-key"
      })[name],
    now: overrides.now ?? (()=>new Date("2026-10-20T12:00:00.000Z")),
    resolveUser: overrides.resolveUser ?? (async ()=>null),
    rpc: overrides.rpc ?? (async ()=>({
        data: [
          {
            allowed: true,
            remaining: 14
          }
        ]
      })),
    recall: overrides.recall ?? (async ()=>null),
    recordKnowledgeGap: overrides.recordKnowledgeGap,
    loadRuntimeConfig: overrides.loadRuntimeConfig,
    authorizeAdminTest: overrides.authorizeAdminTest,
    authorizeAdminAssistant: overrides.authorizeAdminAssistant,
    // Unit handler tests use an explicitly in-memory approval fixture. The
    // deployed default performs the service-role lookup and fails closed.
    isBusinessProviderPolicyApproved: overrides.isBusinessProviderPolicyApproved ?? (async ()=>true),
    isSyntheticProviderPolicyApproved: overrides.isSyntheticProviderPolicyApproved,
    remember: overrides.remember ?? (async (input)=>{
      remembered.push({
        questionKey: input.questionKey,
        answer: input.answer
      });
    }),
    providers: overrides.providers ?? (()=>[
        provider()
      ]),
    askProvider: overrides.askProvider ?? (async ()=>{
      providerCalls++;
      return {
        text: "hello"
      };
    }),
    askProviderTools: overrides.askProviderTools,
    // No search by default: a test that wants it says so, and every other test
    // proves the ordinary answer does not depend on it.
    searchWeb: overrides.searchWeb ?? (async ()=>{
      searchCalls++;
      return {
        error: "not configured",
        notConfigured: true
      };
    }),
    log: (entry)=>diagnostics.push(entry),
    quotaTimeoutMs: overrides.quotaTimeoutMs ?? 200,
    recordUsage: overrides.recordUsage
  };
  return {
    deps: base,
    diagnostics,
    providerCalls: ()=>providerCalls,
    searchCalls: ()=>searchCalls,
    remembered
  };
}
function postRequest(body = {
  messages: [
    {
      role: "user",
      content: "hello"
    }
  ]
}, headers = {}, withAddress = true) {
  return new Request("https://project.test/functions/v1/ai-assistant", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      // The platform reports the caller's address. Without it the caller
      // cannot be identified and the request is refused, which is the point
      // of the unidentified case below.
      ...withAddress ? {
        "x-forwarded-for": "203.0.113.9"
      } : {},
      ...headers
    },
    body: JSON.stringify(body)
  });
}
// ---------------------------------------------------------------------------
// F2 â€” the policy the function enforces
// ---------------------------------------------------------------------------
Deno.test("a guest is allowed 15 questions an hour and a user 60", async ()=>{
  const guest = deps({
    rpc: async ({ limit })=>({
        data: [
          {
            allowed: limit >= 15,
            remaining: limit - 1
          }
        ]
      })
  });
  const guestQuota = await consumeQuota(guest.deps, {
    kind: "guest",
    key: "guest:hash"
  });
  assertEquals(guestQuota.kind, "allow");
  const user = deps({
    rpc: async ({ limit })=>({
        data: [
          {
            allowed: true,
            remaining: limit - 1
          }
        ]
      })
  });
  const userQuota = await consumeQuota(user.deps, {
    kind: "user",
    key: "user:123"
  });
  assertEquals(userQuota.kind, "allow");
  const asked = [];
  await consumeQuota(deps({
    rpc: async ({ limit })=>{
      asked.push(limit);
      return {
        data: [
          {
            allowed: true,
            remaining: 0
          }
        ]
      };
    }
  }).deps, {
    kind: "guest",
    key: "guest:hash"
  });
  await consumeQuota(deps({
    rpc: async ({ limit })=>{
      asked.push(limit);
      return {
        data: [
          {
            allowed: true,
            remaining: 0
          }
        ]
      };
    }
  }).deps, {
    kind: "user",
    key: "user:123"
  });
  assertEquals(asked, [
    15,
    60
  ]);
});
Deno.test("a request at the limit is allowed and the next one is refused", async ()=>{
  const atLimit = deps({
    rpc: async ()=>({
        data: [
          {
            allowed: true,
            remaining: 0
          }
        ]
      })
  });
  const allowed = await consumeQuota(atLimit.deps, {
    kind: "guest",
    key: "guest:h"
  });
  assertEquals(allowed.kind, "allow");
  assertEquals(allowed.kind === "allow" ? allowed.remaining : -1, 0);
  const overLimit = deps({
    rpc: async ()=>({
        data: [
          {
            allowed: false,
            remaining: 0,
            reset_at: "2026-10-20T13:00:00.000Z"
          }
        ]
      })
  });
  const denied = await consumeQuota(overLimit.deps, {
    kind: "guest",
    key: "guest:h"
  });
  assertEquals(denied.kind, "deny");
  assertEquals(denied.kind === "deny" ? denied.remaining : -1, 0);
});
Deno.test("a refused request answers 429 with the window the counter reported", async ()=>{
  const { deps: d, diagnostics } = deps({
    rpc: async ()=>({
        data: [
          {
            allowed: false,
            remaining: 0,
            reset_at: "2026-10-20T12:30:00.000Z"
          }
        ]
      })
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 429);
  const body = await response.json();
  assertEquals(body.remaining, 0);
  assertEquals(body.retryAfterSeconds, 1800);
  assertEquals(diagnostics.some((entry)=>entry.event === "assistant_rate_limited"), true);
});
Deno.test("a guest is counted without an address the caller can pick", async ()=>{
  const asked = [];
  const { deps: d } = deps({
    rpc: async ({ bucketKey })=>{
      asked.push(bucketKey);
      return {
        data: [
          {
            allowed: true,
            remaining: 10
          }
        ]
      };
    }
  });
  await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "hello"
      }
    ]
  }, {
    "x-forwarded-for": "10.0.0.1, 203.0.113.9"
  }), d);
  await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "hello"
      }
    ]
  }, {
    "x-forwarded-for": "10.0.0.2, 203.0.113.9"
  }), d);
  assertEquals(asked.length, 2);
  assertEquals(asked[0], asked[1], "a forged header must not move the caller");
  assertEquals(asked[0].startsWith("guest:"), true);
  assertEquals(asked[0].includes("203.0.113.9"), false);
});
// ---------------------------------------------------------------------------
// F3 â€” what happens when the limiter cannot be trusted
// ---------------------------------------------------------------------------
Deno.test("a missing configuration fails closed", async ()=>{
  const { deps: d, providerCalls, diagnostics } = deps({
    env: {}
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0, "a provider request went out without a limiter");
  assertEquals(diagnostics[0]?.reason, "missing_env");
});
Deno.test("a missing service role key fails closed", async ()=>{
  const { deps: d, providerCalls, diagnostics } = deps({
    env: {
      SUPABASE_URL: "https://project.test"
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
  assertEquals(diagnostics[0]?.reason, "missing_env");
});
Deno.test("an RPC error fails closed", async ()=>{
  const { deps: d, providerCalls, diagnostics } = deps({
    rpc: async ()=>({
        error: {
          message: "boom",
          code: "P0001"
        }
      })
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
  assertEquals(diagnostics[0]?.reason, "rpc_error");
});
Deno.test("a permission failure fails closed and is reported as such", async ()=>{
  const { deps: d, providerCalls, diagnostics } = deps({
    rpc: async ()=>({
        error: {
          message: "denied",
          code: "42501"
        }
      })
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
  assertEquals(diagnostics[0]?.reason, "permission_denied");
});
Deno.test("a hanging counter fails closed instead of waiting forever", async ()=>{
  const { deps: d, providerCalls, diagnostics } = deps({
    rpc: ()=>new Promise(()=>{}),
    quotaTimeoutMs: 30
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
  assertEquals(diagnostics[0]?.reason, "rpc_timeout");
});
Deno.test("a malformed counter answer fails closed", async ()=>{
  for (const data of [
    null,
    [],
    [
      {
        allowed: "yes"
      }
    ],
    [
      {
        allowed: true
      }
    ]
  ]){
    const { deps: d, providerCalls } = deps({
      rpc: async ()=>({
          data
        })
    });
    const response = await handleRequest(postRequest(), d);
    assertEquals(response.status, 503);
    assertEquals(providerCalls(), 0);
  }
});
Deno.test("a caller without a usable address is refused, not counted", async ()=>{
  let rpcCalls = 0;
  const { deps: d, providerCalls, diagnostics } = deps({
    rpc: async ()=>{
      rpcCalls++;
      return {
        data: [
          {
            allowed: true,
            remaining: 1
          }
        ]
      };
    }
  });
  const response = await handleRequest(postRequest(undefined, {}, false), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
  assertEquals(rpcCalls, 0);
  assertEquals(diagnostics[0]?.reason, "unidentified_caller");
});
Deno.test("the failure answer is a service error, not a quota error", async ()=>{
  const { deps: d } = deps({
    rpc: async ()=>({
        error: {
          message: "x"
        }
      })
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  const body = await response.json();
  assertEquals(body.remaining, undefined);
  assert(String(body.error).length > 0);
  assertEquals(String(body.error).toLowerCase().includes("too many"), false);
});
Deno.test("the diagnostics never carry an address, a key or a message", async ()=>{
  const { deps: d, diagnostics } = deps({
    rpc: async ()=>({
        error: {
          message: "secret details"
        }
      })
  });
  await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "my card number is 4111"
      }
    ]
  }, {
    "x-forwarded-for": "203.0.113.9",
    authorization: "Bearer eyJhbGciOi.test"
  }), d);
  const serialised = JSON.stringify(diagnostics);
  assertEquals(serialised.includes("203.0.113.9"), false);
  assertEquals(serialised.includes("4111"), false);
  assertEquals(serialised.includes("eyJhbGciOi"), false);
  assertEquals(serialised.includes("service-key"), false);
  assertEquals(serialised.includes("secret-key"), false);
});
Deno.test("the client is not told which provider failed", async ()=>{
  const { deps: d } = deps({
    askProvider: async ()=>({
        error: "Provider configured failed with 429",
        status: 502
      })
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 502);
  const body = await response.json();
  assertEquals(body.details, undefined);
  assertEquals(String(body.error).includes("Provider"), false);
  assertEquals(String(body.error).toLowerCase().includes("groq"), false);
});
Deno.test("a successful provider reply records only its reported usage", async ()=>{
  const recorded = [];
  const { deps: d } = deps({
    askProvider: async ()=>({
        text: "hello",
        usage: {
          promptTokens: 12,
          completionTokens: 8,
          totalTokens: 20
        }
      }),
    recordUsage: async (providerName, model, usage, latencyMs)=>{
      recorded.push({
        provider: providerName,
        model,
        usage,
        latencyMs
      });
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  assertEquals(recorded.length, 1);
  assertEquals(recorded[0].provider, "configured");
  assertEquals(recorded[0].model, "test-model");
  assertEquals(recorded[0].usage, {
    promptTokens: 12,
    completionTokens: 8,
    totalTokens: 20
  });
  assert(typeof recorded[0].latencyMs === "number");
  assert(recorded[0].latencyMs >= 0);
});
Deno.test("a usage telemetry failure never blocks the assistant answer", async ()=>{
  const { deps: d } = deps({
    askProvider: async ()=>({
        text: "hello",
        usage: {
          totalTokens: 2
        }
      }),
    recordUsage: async ()=>{
      throw new Error("telemetry offline");
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  assertEquals((await response.json()).text, "hello");
});
Deno.test("a working limiter still answers", async ()=>{
  const { deps: d, providerCalls } = deps({
    rpc: async ()=>({
        data: [
          {
            allowed: true,
            remaining: 14
          }
        ]
      })
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.text, "hello");
  assertEquals(providerCalls(), 1);
});
Deno.test("a selected but missing channel key never falls back to environment providers", async ()=>{
  let fallbackProviderListCalls = 0;
  const { deps: d, providerCalls } = deps({
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "gemini",
        model: "m",
        base_url: "",
        system_prompt: "",
        tone: "friendly",
        max_reply_chars: 700,
        fallback_reply: "",
        use_customer_key: true,
        customer_api_key: ""
      }),
    providers: ()=>{
      fallbackProviderListCalls++;
      return [
        provider()
      ];
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
  assertEquals(fallbackProviderListCalls, 0);
});
Deno.test("customer responses use only the selected customer key", async ()=>{
  const { deps: d } = deps({
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "gemini",
        model: "customer-model",
        base_url: "",
        system_prompt: "",
        tone: "friendly",
        max_reply_chars: 700,
        fallback_reply: "",
        use_customer_key: true,
        customer_api_key: "customer-only-key",
        use_admin_key: true,
        admin_api_key: "admin-only-key"
      }),
    askProvider: async (selected)=>{
      assertEquals(selected.apiKey, "customer-only-key");
      return {
        text: "customer answer"
      };
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  assertEquals((await response.json()).text, "customer answer");
});
Deno.test("a selected channel key does not hand off to another provider after failure", async ()=>{
  const { deps: d, providerCalls } = deps({
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "gemini",
        model: "m",
        base_url: "",
        system_prompt: "",
        tone: "friendly",
        max_reply_chars: 700,
        fallback_reply: "",
        use_customer_key: true,
        customer_api_key: "selected-key"
      }),
    askProvider: async (selected)=>{
      assertEquals(selected.apiKey, "selected-key");
      return {
        error: "invalid key",
        status: 401
      };
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 502);
  assertEquals(providerCalls(), 0);
});
Deno.test("provider key test requires settings permission and never returns provider text", async ()=>{
  const { deps: d } = deps({
    authorizeAdminTest: async ()=>true,
    resolveUser: async ()=>({
        id: "staff-user-1"
      }),
    askProvider: async (provider, messages)=>{
      assertEquals(provider.apiKey, "one-time-key");
      assertEquals(messages, [
        {
          role: "user",
          content: "Reply with OK."
        }
      ]);
      return {
        text: "OK, the hidden test response"
      };
    }
  });
  const response = await handleRequest(postRequest({
    action: "test_provider_key",
    provider: "gemini",
    model: "test-model",
    apiKey: "one-time-key"
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(await response.json(), {
    ok: true,
    provider: "gemini",
    model: "test-model"
  });
});
Deno.test("provider key test is refused without settings permission", async ()=>{
  const { deps: d, providerCalls } = deps({
    authorizeAdminTest: async ()=>false
  });
  const response = await handleRequest(postRequest({
    action: "test_provider_key",
    provider: "gemini",
    model: "m",
    apiKey: "secret"
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 401);
  assertEquals(providerCalls(), 0);
});
Deno.test("admin tool test requires a real native call without executing business tools", async ()=>{
  let calls = 0;
  const { deps: d } = deps({
    authorizeAdminTest: async ()=>true,
    resolveUser: async ()=>({
        id: "staff-user-1"
      }),
    askProviderTools: async (selected, messages, tools, choice, maxTokens)=>{
      calls++;
      assertEquals(selected.apiKey, "one-time-key");
      assertEquals(messages.length, 1);
      assertEquals(tools.map((tool)=>tool.name), [
        "diagnostic_ping"
      ]);
      assertEquals(choice, "auto");
      assertEquals(maxTokens, 64);
      return {
        calls: [
          {
            id: "test-1",
            name: "diagnostic_ping",
            arguments: "{}"
          }
        ],
        usage: {
          promptTokens: 5,
          completionTokens: 2
        }
      };
    }
  });
  const response = await handleRequest(postRequest({
    action: "test_admin_tool_calling",
    channel: "customer",
    provider: "openrouter",
    model: "gemini-3-flash",
    apiKey: "one-time-key"
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  const result = await response.json();
  assertEquals(response.status, 200);
  assertEquals(result.ok, true);
  assertEquals(result.supportsNativeTools, true);
  assertEquals(result.model, "google/gemini-3-flash");
  assertEquals(typeof result.latencyMs, "number");
  assertEquals(result.apiKey, undefined);
  assertEquals(calls, 1);
});
Deno.test("admin tool test reports text-only models and refuses unauthorized callers", async ()=>{
  let calls = 0;
  const { deps: d } = deps({
    authorizeAdminTest: async ()=>true,
    resolveUser: async ()=>({
        id: "staff-user-1"
      }),
    askProviderTools: async ()=>{
      calls++;
      return {
        text: "I can do that."
      };
    }
  });
  const request = ()=>postRequest({
      action: "test_admin_tool_calling",
      provider: "gemini",
      model: "test-model",
      apiKey: "one-time-key"
    }, {
      authorization: "Bearer a.b.c"
    });
  const response = await handleRequest(request(), d);
  assertEquals(response.status, 200);
  assertEquals((await response.json()).error, "native_tool_calling_unavailable");
  assertEquals(calls, 1);
  const denied = await handleRequest(request(), deps({
    authorizeAdminTest: async ()=>false,
    askProviderTools: async ()=>{
      calls++;
      return {
        text: "unreachable"
      };
    }
  }).deps);
  assertEquals(denied.status, 401);
  assertEquals(calls, 1);
});
Deno.test("provider diagnostics fail closed before a paid call when quota is denied", async ()=>{
  let calls = 0;
  const { deps: d } = deps({
    authorizeAdminTest: async ()=>true,
    resolveUser: async ()=>({
        id: "staff-user-1"
      }),
    rpc: async ()=>({
        data: [
          {
            allowed: false,
            remaining: 0
          }
        ]
      }),
    askProviderTools: async ()=>{
      calls++;
      return {
        text: "unreachable"
      };
    }
  });
  const response = await handleRequest(postRequest({
    action: "test_admin_tool_calling",
    provider: "gemini",
    model: "test-model",
    apiKey: "one-time-key"
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 429);
  assertEquals(calls, 0);
});
Deno.test("tool diagnostic labels provider rejection without exposing response text", async ()=>{
  const { deps: d } = deps({
    authorizeAdminTest: async ()=>true,
    resolveUser: async ()=>({
        id: "staff-user-1"
      }),
    askProviderTools: async ()=>{
      throw new Error("provider_http_400");
    }
  });
  const response = await handleRequest(postRequest({
    action: "test_admin_tool_calling",
    provider: "gemini",
    model: "test-model",
    apiKey: "one-time-key"
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 502);
  const body = await response.json();
  assertEquals(body.ok, false);
  assertEquals(body.error, "provider_settings_rejected");
  assertEquals(body.errorCode, "provider_settings_rejected");
  assertEquals(response.headers.get("x-correlation-id"), body.correlationId);
});
Deno.test("early request rejection has safe code and correlation telemetry", async ()=>{
  const { deps: d, diagnostics } = deps();
  const privateValue = "PRIVATE_INVALID_REQUEST_MARKER";
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "",
        unrecognized: privateValue
      }
    ],
    assistantMode: "admin_agent",
    diagnosticMode: true
  }), d);
  const body = await response.json();
  assertEquals(response.status, 400);
  assertEquals(body.errorCode, "invalid_message_shape_or_size");
  assertEquals(response.headers.get("x-correlation-id"), body.correlationId);
  assertEquals(typeof body.correlationId, "string");
  assertEquals(diagnostics.length, 1);
  assertEquals(diagnostics[0].event, "assistant_request_rejected");
  assertEquals(diagnostics[0].correlationId, body.correlationId);
  assertEquals(diagnostics[0].status, 400);
  assertEquals(diagnostics[0].providerFailure, "invalid_message_shape_or_size");
  assertEquals(JSON.stringify(diagnostics).includes(privateValue), false);
});
Deno.test("capability registry is available only to settings administrators", async ()=>{
  const denied = await handleRequest(postRequest({
    action: "list_admin_capabilities"
  }, {
    authorization: "Bearer a.b.c"
  }), deps({
    authorizeAdminTest: async ()=>false
  }).deps);
  assertEquals(denied.status, 401);
  const allowed = await handleRequest(postRequest({
    action: "list_admin_capabilities"
  }, {
    authorization: "Bearer a.b.c"
  }), deps({
    authorizeAdminTest: async ()=>true
  }).deps);
  assertEquals(allowed.status, 200);
  const data = await allowed.json();
  assertEquals(data.total, data.capabilities.length);
  assertEquals(data.capabilities.some((item)=>item.name === "get_product_stock"), true);
  assertEquals(data.confirmationGated > 0, true);
  const targetedDraft = data.capabilities.find((item)=>item.name === "prepare_targeted_campaign_draft");
  const untargetedDraft = data.capabilities.find((item)=>item.name === "prepare_campaign_draft");
  assertEquals(targetedDraft.additionalPermissions, [
    "marketing.audience.read"
  ]);
  assertEquals(untargetedDraft.additionalPermissions, []);
});
Deno.test("evaluation fixtures are settings-gated and explicitly marked non-live", async ()=>{
  const { deps: deniedDeps, providerCalls } = deps({
    authorizeAdminTest: async ()=>false
  });
  const denied = await handleRequest(postRequest({
    action: "list_admin_evaluation_cases"
  }, {
    authorization: "Bearer a.b.c"
  }), deniedDeps);
  assertEquals(denied.status, 401);
  assertEquals(providerCalls(), 0);
  const { deps: allowedDeps, providerCalls: allowedProviderCalls } = deps({
    authorizeAdminTest: async ()=>true
  });
  const allowed = await handleRequest(postRequest({
    action: "list_admin_evaluation_cases"
  }, {
    authorization: "Bearer a.b.c"
  }), allowedDeps);
  assertEquals(allowed.status, 200);
  const payload = await allowed.json();
  assert(payload.count >= 200);
  assertEquals(payload.count, payload.cases.length);
  assertEquals(payload.source, "fixture");
  assertEquals(payload.liveModelEvaluated, false);
  assertEquals(payload.liveDatabaseEvaluated, false);
  assertEquals(allowedProviderCalls(), 0);
  const validation = await handleRequest(postRequest({
    action: "validate_admin_evaluation_case",
    caseId: "sales_then_stock_1"
  }, {
    authorization: "Bearer a.b.c"
  }), allowedDeps);
  assertEquals(validation.status, 200);
  const validationResult = await validation.json();
  assertEquals(validationResult.valid, true);
  assertEquals(validationResult.mode, "fixture_validation");
  assertEquals(validationResult.liveModelEvaluated, false);
  assertEquals(validationResult.checks.length, 4);
});
Deno.test("a signed-in customer is counted under their id", async ()=>{
  const asked = [];
  const { deps: d } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      }),
    rpc: async ({ bucketKey })=>{
      asked.push(bucketKey);
      return {
        data: [
          {
            allowed: true,
            remaining: 59
          }
        ]
      };
    }
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "hello"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(asked, [
    "user:user-123"
  ]);
});
Deno.test("a token that is present but not valid is refused", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>null
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "hello"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 401);
  assertEquals(providerCalls(), 0);
});
Deno.test("admin chat mode requires an authenticated session", async ()=>{
  const { deps: d, providerCalls } = deps();
  const response = await handleRequest(postRequest({
    assistantMode: "admin_chat",
    messages: [
      {
        role: "user",
        content: "hello"
      }
    ]
  }), d);
  assertEquals(response.status, 401);
  assertEquals(providerCalls(), 0);
});
Deno.test("live diagnostics require settings permission before inference", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "staff-123"
      }),
    authorizeAdminAssistant: async ()=>true,
    authorizeAdminTest: async ()=>false,
    env: {
      AI_FREE_ONLY: "true",
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "service-key"
    }
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    diagnosticMode: true,
    messages: [
      {
        role: "user",
        content: "ابحث عن أمريكانو"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 403);
  assertEquals((await response.json()).errorCode, "diagnostic_permission_denied");
  assertEquals(providerCalls(), 0);
});
Deno.test("live diagnostics refuse inference when free-only routing is off", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "staff-123"
      }),
    authorizeAdminAssistant: async ()=>true,
    authorizeAdminTest: async ()=>true,
    env: {
      AI_FREE_ONLY: "false",
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "service-key"
    }
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    diagnosticMode: true,
    messages: [
      {
        role: "user",
        content: "ابحث عن أمريكانو"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 503);
  assertEquals((await response.json()).errorCode, "free_inference_only_not_enforced");
  assertEquals(providerCalls(), 0);
});
Deno.test("admin inference fails closed without a durable route-specific policy acknowledgment", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "staff-test"
      }),
    authorizeAdminAssistant: async ()=>true,
    authorizeAdminTest: async ()=>true,
    isBusinessProviderPolicyApproved: async ()=>false,
    providers: ()=>[
        {
          ...provider(),
          name: "openrouter",
          model: "test/model:free"
        }
      ],
    env: {
      AI_FREE_ONLY: "true",
      OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED: "true",
      OPENROUTER_FREE_BUSINESS_DATA_USE_ACKNOWLEDGED: "true",
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "service-key"
    }
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    messages: [
      {
        role: "user",
        content: "Summarize sales"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 503);
  assertEquals(providerCalls(), 0);
});
Deno.test("synthetic diagnostics use a fixed prompt and only in-memory fixture tools", async ()=>{
  let modelRequests = 0;
  const modelInputs = [];
  const toolSets = [];
  const rpcNames = [];
  const privateMarker = "PRIVATE_OWNER_CONTEXT_SENTINEL";
  const { deps: d } = deps({
    resolveUser: async ()=>({
        id: "staff-test"
      }),
    authorizeAdminAssistant: async ()=>true,
    authorizeAdminTest: async ()=>true,
    isSyntheticProviderPolicyApproved: async ()=>true,
    providers: ()=>[
        {
          ...provider(),
          name: "openrouter",
          model: "nvidia/nemotron-3.5-lightning:free"
        }
      ],
    env: {
      AI_FREE_ONLY: "true",
      OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED: "true",
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "service-key"
    },
    rpc: async (input)=>{
      rpcNames.push(input.bucketKey);
      return {
        data: [
          {
            allowed: true,
            remaining: 5
          }
        ]
      };
    },
    askProviderTools: async (_route, messages, tools)=>{
      modelRequests++;
      modelInputs.push(JSON.stringify(messages));
      toolSets.push(tools.map((tool)=>tool.name));
      if (modelRequests === 1) {
        return {
          calls: [
            {
              id: "synthetic-search",
              name: "synthetic_search_products",
              arguments: JSON.stringify({
                query: "Saffron Latte"
              })
            }
          ]
        };
      }
      if (modelRequests === 2) {
        const productId = "123e4567-e89b-42d3-a456-426614174001";
        return {
          calls: [
            {
              id: "synthetic-sales",
              name: "synthetic_get_sales",
              arguments: JSON.stringify({
                product_id: productId,
                period: "2026-11"
              })
            },
            {
              id: "synthetic-inventory",
              name: "synthetic_get_inventory",
              arguments: JSON.stringify({
                product_id: productId
              })
            },
            {
              id: "synthetic-branches",
              name: "synthetic_compare_branches",
              arguments: "{}"
            }
          ]
        };
      }
      return {
        text: "Synthetic evidence: Riyadh sold 52 units and has 8 on hand; Jeddah sold 19 and has 41. Review Riyadh replenishment first."
      };
    }
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    diagnosticMode: true,
    syntheticDiagnostic: true,
    syntheticScenario: "cross_domain",
    messages: [
      {
        role: "assistant",
        content: privateMarker
      },
      {
        role: "user",
        content: privateMarker
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.text.includes("52 units"), true);
  assertEquals(body.task.diagnostics.dataMode, "synthetic_only");
  assertEquals(modelRequests, 3);
  assertEquals(rpcNames.length, 1); // Only the shared rate-limit counter.
  assertEquals(modelInputs.join("\n").includes(privateMarker), false);
  assertEquals(modelInputs.join("\n").includes("Synthetic Saffron Latte"), true);
  assertEquals(toolSets.flat().every((name)=>name.startsWith("synthetic_")), true);
});
Deno.test("synthetic diagnostics fail closed when synthetic-only policy approval is missing", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "staff-test"
      }),
    authorizeAdminAssistant: async ()=>true,
    authorizeAdminTest: async ()=>true,
    isSyntheticProviderPolicyApproved: async ()=>false,
    providers: ()=>[
        {
          ...provider(),
          name: "openrouter",
          model: "nvidia/nemotron-3.5-lightning:free"
        }
      ],
    env: {
      AI_FREE_ONLY: "true",
      OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED: "true",
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "service-key"
    }
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    diagnosticMode: true,
    syntheticDiagnostic: true,
    syntheticScenario: "en",
    messages: [
      {
        role: "user",
        content: "fixed scenario"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 503);
  assertEquals((await response.json()).errorCode, "synthetic_provider_policy_unapproved");
  assertEquals(providerCalls(), 0);
});
Deno.test("admin agent never uses provider keys stored in runtime config", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "owner-user"
      }),
    authorizeAdminAssistant: async ()=>true,
    env: {
      AI_FREE_ONLY: "true",
      GEMINI_FREE_TIER_CONFIRMED: "true",
      GEMINI_FREE_DATA_USE_ACKNOWLEDGED: "true",
      SUPABASE_URL: "https://project.test",
      SUPABASE_SERVICE_ROLE_KEY: "service-key"
    },
    providers: ()=>[],
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "gemini",
        model: "gemini-3.8-flash",
        base_url: "",
        system_prompt: "",
        tone: "professional",
        max_reply_chars: 700,
        fallback_reply: "",
        admin_provider: "gemini",
        admin_model: "gemini-3.8-flash",
        admin_api_key: "database-only-test-key",
        use_admin_key: true
      })
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    messages: [
      {
        role: "user",
        content: "Search products"
      }
    ]
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 503);
  assertEquals((await response.json()).error, "No verified zero-cost tool-capable provider is available");
  assertEquals(providerCalls(), 0);
});
Deno.test("admin agent rejects malformed continuation context", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "staff-123"
      }),
    authorizeAdminAssistant: async ()=>true
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_agent",
    messages: [
      {
        role: "user",
        content: "continue"
      }
    ],
    agentContext: {
      catalog_search: {
        rows: []
      }
    }
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 400);
  assertEquals(providerCalls(), 0);
});
Deno.test("admin chat uses the admin key without customer context or learning", async ()=>{
  let recallCalls = 0;
  let rememberCalls = 0;
  let searchCalls = 0;
  let gapCalls = 0;
  let modelMessages = [];
  const { deps: d } = deps({
    resolveUser: async ()=>({
        id: "staff-123"
      }),
    authorizeAdminAssistant: async ()=>true,
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "groq",
        model: "shared-model",
        base_url: "",
        system_prompt: "customer-only settings prompt",
        tone: "friendly",
        max_reply_chars: 32,
        fallback_reply: "customer-only fallback",
        use_admin_key: true,
        admin_api_key: "admin-only-key",
        customer_api_key: "customer-only-key"
      }),
    recall: async ()=>{
      recallCalls++;
      return null;
    },
    remember: async ()=>{
      rememberCalls++;
    },
    searchWeb: async ()=>{
      searchCalls++;
      return {
        error: "not configured",
        notConfigured: true
      };
    },
    recordKnowledgeGap: async ()=>{
      gapCalls++;
    },
    askProvider: async (provider, messages)=>{
      modelMessages = messages;
      assertEquals(provider.apiKey, "admin-only-key");
      return {
        text: "admin chat answer"
      };
    }
  });
  const response = await handleRequest(postRequest({
    assistantMode: "admin_chat",
    messages: [
      {
        role: "system",
        content: "admin chat prompt"
      },
      {
        role: "user",
        content: "write a product description"
      }
    ],
    questionKey: "customer-memory-key",
    learn: true,
    personal: false,
    webSearch: true,
    captureKnowledgeGap: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(recallCalls, 0);
  assertEquals(rememberCalls, 0);
  assertEquals(searchCalls, 0);
  assertEquals(gapCalls, 0);
  assertEquals(modelMessages.length, 2);
  assertEquals(modelMessages[0].content, "admin chat prompt");
  assertEquals(modelMessages.some((message)=>message.content.includes("customer-only settings prompt")), false);
  assertEquals(modelMessages.some((message)=>message.content.includes("customer-only fallback")), false);
});
Deno.test("a signed-in customer cannot select either administration assistant profile", async ()=>{
  for (const assistantMode of [
    "admin_chat",
    "admin_agent"
  ]){
    let runtimeConfigRead = false;
    const { deps: d, providerCalls } = deps({
      resolveUser: async ()=>({
          id: "customer-123"
        }),
      authorizeAdminAssistant: async ()=>false,
      loadRuntimeConfig: async ()=>{
        runtimeConfigRead = true;
        return null;
      }
    });
    const response = await handleRequest(postRequest({
      assistantMode,
      messages: [
        {
          role: "user",
          content: "show internal business data"
        }
      ],
      agentContext: {
        catalog_search: {
          rows: []
        }
      }
    }, {
      authorization: "Bearer a.b.c"
    }), d);
    assertEquals(response.status, 403);
    assertEquals(providerCalls(), 0);
    assertEquals(runtimeConfigRead, false);
  }
});
// ---------------------------------------------------------------------------
// The memory
//
// The assistant remembers what it had to ask the model, so the next customer
// who asks the same question gets the answer without a model call.
// ---------------------------------------------------------------------------
Deno.test("a remembered question is answered without the provider", async ()=>{
  const { deps: d, providerCalls } = deps({
    recall: async (key)=>key === "ايه الطقس" ? {
        answer: "مش عارف الجو",
        provider: "memory",
        topic: "learned"
      } : null
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ايه الطقس"
      }
    ],
    questionKey: "ايه الطقس"
  }), d);
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.text, "مش عارف الجو");
  assertEquals(body.provider, "memory");
  assertEquals(providerCalls(), 0);
});
Deno.test("a remembered question does not spend the provider's quota", async ()=>{
  let quotaCalls = 0;
  const { deps: d } = deps({
    recall: async ()=>({
        answer: "محفوظ",
        provider: "memory"
      }),
    rpc: async ()=>{
      quotaCalls++;
      return {
        data: [
          {
            allowed: true,
            remaining: 14
          }
        ]
      };
    }
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ايه الطقس"
      }
    ],
    questionKey: "ايه الطقس"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(quotaCalls, 0);
});
Deno.test("the answer the provider gave is remembered", async ()=>{
  const { deps: d, remembered } = deps({
    askProvider: async ()=>({
        text: "الجو اليوم بارد"
      })
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ايه الطقس"
      }
    ],
    questionKey: "ايه الطقس"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(remembered.length, 1);
  assertEquals(remembered[0].questionKey, "ايه الطقس");
  assertEquals(remembered[0].answer, "الجو اليوم بارد");
});
Deno.test("an answer that must not be reused is not remembered", async ()=>{
  const { deps: d, remembered } = deps({
    askProvider: async ()=>({
        text: "طلبك في الطريق"
      })
  });
  await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "فين طلبي"
      }
    ],
    questionKey: "فين طلبي",
    learn: false
  }), d);
  assertEquals(remembered.length, 0);
});
Deno.test("a failing memory does not stop the answer", async ()=>{
  let providerCalls = 0;
  const { deps: d } = deps({
    recall: async ()=>{
      throw new Error("the memory is down");
    },
    askProvider: async ()=>{
      providerCalls++;
      return {
        text: "hello"
      };
    }
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ايه الطقس"
      }
    ],
    questionKey: "ايه الطقس"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(providerCalls, 1);
});
Deno.test("the request carries a budget the reasoning models can use", ()=>{
  // The free models that think out loud spend most of a small budget on their
  // own reasoning, and the reply then arrives empty.
  const body = buildRequestBody({
    ...provider(),
    name: "groq",
    model: "openai/gpt-oss-120b"
  }, [
    {
      role: "user",
      content: "hello"
    }
  ]);
  assert(body.max_tokens >= 400);
  assertEquals(body.model, "openai/gpt-oss-120b");
  assertEquals(body.reasoning_effort, "low");
});
Deno.test("the reasoning hint is only sent where it is accepted", ()=>{
  const body = buildRequestBody({
    ...provider(),
    name: "gemini"
  }, [
    {
      role: "user",
      content: "hello"
    }
  ]);
  assertEquals(body.reasoning_effort, undefined);
});
Deno.test("the three free providers are tried in order and the first one answers", async ()=>{
  const asked = [];
  const { deps: d } = deps({
    providers: ()=>[
        {
          ...provider(),
          name: "groq"
        },
        {
          ...provider(),
          name: "openrouter"
        },
        {
          ...provider(),
          name: "gemini"
        }
      ],
    askProvider: async (p)=>{
      asked.push(p.name);
      return {
        text: `hello from ${p.name}`
      };
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.text, "hello from groq");
  assertEquals(body.provider, "groq");
  assertEquals(asked, [
    "groq"
  ]);
});
Deno.test("a rate-limited provider hands over to the next one", async ()=>{
  const asked = [];
  const { deps: d } = deps({
    providers: ()=>[
        {
          ...provider(),
          name: "groq"
        },
        {
          ...provider(),
          name: "openrouter"
        },
        {
          ...provider(),
          name: "gemini"
        }
      ],
    askProvider: async (p)=>{
      asked.push(p.name);
      if (p.name === "groq") return {
        error: "rate limited",
        status: 429
      };
      return {
        text: `hello from ${p.name}`
      };
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.text, "hello from openrouter");
  assertEquals(body.provider, "openrouter");
  assertEquals(asked, [
    "groq",
    "openrouter"
  ]);
});
Deno.test("the last provider answers when the first two are down", async ()=>{
  const asked = [];
  const { deps: d } = deps({
    providers: ()=>[
        {
          ...provider(),
          name: "groq"
        },
        {
          ...provider(),
          name: "openrouter"
        },
        {
          ...provider(),
          name: "gemini"
        }
      ],
    askProvider: async (p)=>{
      asked.push(p.name);
      if (p.name === "gemini") return {
        text: "hello from gemini"
      };
      return {
        error: "provider down",
        status: 503
      };
    }
  });
  const response = await handleRequest(postRequest(), d);
  assertEquals(response.status, 200);
  const body = await response.json();
  assertEquals(body.text, "hello from gemini");
  assertEquals(asked, [
    "groq",
    "openrouter",
    "gemini"
  ]);
});
Deno.test("the client is not told which provider failed", async ()=>{
  const { deps: d } = deps({
    providers: ()=>[
        {
          ...provider(),
          name: "groq"
        },
        {
          ...provider(),
          name: "openrouter"
        }
      ],
    askProvider: async (p)=>p.name === "groq" ? {
        error: "quota exhausted for secret-key",
        status: 429
      } : {
        text: "hello"
      }
  });
  const response = await handleRequest(postRequest(), d);
  const body = await response.json();
  assertEquals(response.status, 200);
  assertEquals(body.text, "hello");
  assert(!JSON.stringify(body).includes("secret-key"), "the answer must not carry the provider key or its error");
});
// ---------------------------------------------------------------------------
// The tools
//
// Requirement 4: the assistant may read the internet when the shop's own data
// does not answer, and must say which pages it read. Reading is not training,
// and the permission is one customer's, not everyone's.
// ---------------------------------------------------------------------------
Deno.test("a signed-in customer who allowed it gets the web answer with its pages", async ()=>{
  const { deps: d, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      }),
    searchWeb: async ()=>({
        text: "المقهى فتح حتى الحادية عشرة",
        sources: [
          {
            source_type: "web",
            source_id: "https://shop.test/hours",
            title: "Opening hours",
            body: "",
            score: 1,
            uri: "https://shop.test/hours"
          }
        ]
      })
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "المكان مفتاح لامتى؟"
      }
    ],
    webSearch: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  const body = await response.json();
  assertEquals(response.status, 200);
  assertEquals(body.topic, "web");
  assertEquals(body.sources.length, 1);
  assertEquals(body.sources[0].uri, "https://shop.test/hours");
  assertEquals(providerCalls(), 0, "a searched answer does not also ask a provider");
});
Deno.test("customer web search receives the selected customer Gemini key", async ()=>{
  let selectedName = null;
  let selectedKey = null;
  const { deps: d } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      }),
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "gemini",
        model: "customer-gemini-model",
        base_url: "",
        system_prompt: "",
        tone: "friendly",
        max_reply_chars: 700,
        fallback_reply: "",
        use_customer_key: true,
        customer_api_key: "customer-gemini-key"
      }),
    searchWeb: async (_messages, selected)=>{
      selectedName = selected?.name ?? null;
      selectedKey = selected?.apiKey ?? null;
      return {
        text: "web answer",
        sources: []
      };
    }
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "search the web"
      }
    ],
    webSearch: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(selectedName, "gemini");
  assertEquals(selectedKey, "customer-gemini-key");
});
Deno.test("a customer key for another provider is not reused for Gemini search", async ()=>{
  let searchCalls = 0;
  const { deps: d } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      }),
    loadRuntimeConfig: async ()=>({
        enabled: true,
        provider: "openai",
        model: "customer-openai-model",
        base_url: "https://api.openai.com/v1",
        system_prompt: "",
        tone: "friendly",
        max_reply_chars: 700,
        fallback_reply: "",
        use_customer_key: true,
        customer_api_key: "customer-openai-key"
      }),
    searchWeb: async (_messages, selected)=>{
      searchCalls++;
      assertEquals(selected?.name, "openai");
      return {
        error: "not supported",
        notConfigured: true
      };
    }
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "search the web"
      }
    ],
    webSearch: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(searchCalls, 1);
});
Deno.test("a guest is not given the search tool, whatever the body claims", async ()=>{
  const { deps: d, providerCalls, searchCalls } = deps({
    resolveUser: async ()=>null,
    searchWeb: async ()=>({
        text: "لوحة المفاتيح",
        sources: []
      })
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ابحث لي"
      }
    ],
    webSearch: true
  }), d);
  assertEquals(response.status, 200);
  assertEquals(searchCalls(), 0);
  assertEquals(providerCalls(), 1, "the ordinary answer still goes out");
});
Deno.test("a web answer is never written into the learned answers", async ()=>{
  const { deps: d, remembered } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      }),
    searchWeb: async ()=>({
        text: "من ويكيبيديا",
        sources: [
          {
            source_type: "web",
            source_id: "https://a.test/x",
            title: "A page",
            body: "",
            score: 1,
            uri: "https://a.test/x"
          }
        ]
      })
  });
  await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ايه اصل كلمة موكا؟"
      }
    ],
    questionKey: "ايه اصل كلمة موكا",
    webSearch: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(remembered, [], "a page can change tomorrow");
});
Deno.test("when there is no search provider the ordinary answer is used", async ()=>{
  const { deps: d, diagnostics, providerCalls } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      })
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ابحث لي"
      }
    ],
    webSearch: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assertEquals(providerCalls(), 1);
  const body = await response.json();
  assertEquals(body.text, "hello");
  assert(diagnostics.some((entry)=>entry.event === "assistant_web_search_unconfigured"), "the shop is told search did not exist");
});
Deno.test("a search that fails is a fall-back, not a broken chat", async ()=>{
  const { deps: d, diagnostics } = deps({
    resolveUser: async ()=>({
        id: "user-123"
      }),
    searchWeb: async ()=>({
        error: "search timed out"
      })
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "ابحث لي"
      }
    ],
    webSearch: true
  }, {
    authorization: "Bearer a.b.c"
  }), d);
  assertEquals(response.status, 200);
  assert(diagnostics.some((entry)=>entry.event === "assistant_web_search_failed"));
});
Deno.test("an answer built from one customer never touches the shared cache", async ()=>{
  const { deps: d, remembered, providerCalls } = deps({
    recall: async ()=>({
        answer: "إجابة عميل تاني",
        provider: "memory"
      })
  });
  const response = await handleRequest(postRequest({
    messages: [
      {
        role: "user",
        content: "انا بحب اللاتيه"
      }
    ],
    questionKey: "انا بحب اللاتيه",
    personal: true
  }), d);
  const body = await response.json();
  assertEquals(providerCalls(), 1, "the remembered answer is not this customer's");
  assertEquals(body.text, "hello");
  assertEquals(remembered, [], "and this answer is not the next customer's");
});
Deno.test("the search request is the conversation in the shape Gemini takes", ()=>{
  const body = toGeminiRequest([
    {
      role: "system",
      content: "أنت مساعد المتجر"
    },
    {
      role: "user",
      content: "مرحبا"
    },
    {
      role: "assistant",
      content: "أهلا"
    },
    {
      role: "user",
      content: "الموكا بكام؟"
    }
  ]);
  const json = JSON.stringify(body);
  assert(json.includes("systemInstruction"), "the shop's rules are not a user turn");
  assert(json.includes("google_search"), "without the tool there is no search");
  assertEquals(body.contents.length, 3);
});
Deno.test("only a real link is offered as a source", ()=>{
  const sources = webSourcesFrom({
    candidates: [
      {
        groundingMetadata: {
          groundingChunks: [
            {
              web: {
                uri: "https://a.test/1",
                title: "First"
              }
            },
            {
              web: {
                uri: "https://a.test/1",
                title: "First again"
              }
            },
            {
              web: {
                uri: "javascript:alert(1)",
                title: "Not a page"
              }
            },
            {
              web: {}
            },
            {
              web: {
                uri: "https://b.test/2"
              }
            }
          ]
        }
      }
    ]
  });
  assertEquals(sources.map((source)=>source.uri), [
    "https://a.test/1",
    "https://b.test/2"
  ]);
  assertEquals(sources[1].title, "https://b.test/2", "a page with no title is named by its address");
});
Deno.test("a provider key test names the real reason it failed", ()=>{
  assertEquals(providerTestFailure({
    status: 401,
    failure: "upstream_http_error"
  }).error, "provider_rejected_key");
  assertEquals(providerTestFailure({
    status: 403,
    failure: "upstream_http_error"
  }).error, "provider_rejected_key");
  assertEquals(providerTestFailure({
    status: 404,
    failure: "upstream_http_error"
  }).error, "provider_model_unavailable");
  assertEquals(providerTestFailure({
    status: 429,
    failure: "upstream_http_error"
  }).status, 429);
  const outage = providerTestFailure({
    status: 503,
    failure: "upstream_http_error"
  });
  assertEquals(outage.error, "provider_unavailable", "a 503 is an outage, not a bad key");
  assertEquals(providerTestFailure({
    failure: "timeout"
  }).error, "provider_timeout");
  assertEquals(providerTestFailure({
    failure: "network_error"
  }).error, "provider_unreachable");
  assertEquals(providerTestFailure({
    failure: "empty_response",
    status: 200
  }).error, "provider_empty_response");
});
Deno.test("provider privacy status fails closed without explicit acknowledgments", ()=>{
  const providers = [
    {
      name: "gemini",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta/openai",
      apiKey: "test-only",
      model: "gemini-3.8-flash"
    },
    {
      name: "groq",
      baseUrl: "https://api.groq.com/openai/v1",
      apiKey: "test-only",
      model: "openai/gpt-oss-120b"
    }
  ];
  const status = providerPrivacyStatus(providers, ()=>undefined);
  const gemini = status.find((entry)=>entry.provider === "gemini");
  const groq = status.find((entry)=>entry.provider === "groq");
  assertEquals(gemini?.freeOnlyEligible, false);
  assertEquals(gemini?.status, "acknowledgment_or_free_entitlement_required");
  assertEquals(groq?.freeOnlyEligible, false);
  assertEquals(groq?.status, "acknowledgment_or_free_entitlement_required");
  assertEquals(JSON.stringify(status).includes("test-only"), false);
});
Deno.test("business-data routes require explicit data classification approval", ()=>{
  const gemini = {
    name: "gemini",
    baseUrl: "https://generativelanguage.googleapis.com/v1beta/openai",
    apiKey: "test-only",
    model: "gemini-3.8-flash"
  };
  const generalTerms = (name)=>name === "GEMINI_FREE_TIER_CONFIRMED" || name === "GEMINI_FREE_DATA_USE_ACKNOWLEDGED" ? "true" : undefined;
  assertEquals(freeInferenceProviders([
    gemini
  ], generalTerms).length, 1);
  assertEquals(freeBusinessInferenceProviders([
    gemini
  ], generalTerms).length, 0);
  assertEquals(freeBusinessInferenceProviders([
    gemini
  ], (name)=>name === "GEMINI_BUSINESS_DATA_CONFIRMED_NONCONFIDENTIAL" || generalTerms(name) === "true" ? "true" : undefined).length, 1);
  const router = {
    name: "openrouter",
    baseUrl: "https://openrouter.ai/api/v1",
    apiKey: "test-only",
    model: "openrouter/free"
  };
  const routerAcknowledgments = (name)=>name === "OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED" || name === "OPENROUTER_FREE_BUSINESS_DATA_USE_ACKNOWLEDGED" ? "true" : undefined;
  assertEquals(isZeroCostBusinessRoute(router, routerAcknowledgments), false);
  assertEquals(isZeroCostBusinessRoute({
    ...router,
    model: "nvidia/nemotron-3.5-lightning:free"
  }, routerAcknowledgments), true);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvaW5kZXgudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBzdXBhYmFzZS9mdW5jdGlvbnMvYWktYXNzaXN0YW50L2luZGV4LnRlc3QudHNcbi8vXG4vLyBGMiAodGhlIGNvdW50ZXIgY29udHJhY3QgYXMgdGhlIGZ1bmN0aW9uIHVzZXMgaXQpIGFuZCBGMyAod2hhdCBoYXBwZW5zXG4vLyB3aGVuIHRoZSBsaW1pdGVyIGNhbm5vdCBiZSB0cnVzdGVkKS5cbi8vXG4vLyBOb3RoaW5nIGhlcmUgdG91Y2hlcyB0aGUgbmV0d29yaywgdGhlIGRhdGFiYXNlIG9yIGEgcHJvdmlkZXI6IHRoZSBjb3VudGVyXG4vLyBSUEMgYW5kIHRoZSBwcm92aWRlciBjYWxsIGFyZSBib3RoIGluamVjdGVkLlxuaW1wb3J0IHtcbiAgYXNzZXJ0LFxuICBhc3NlcnRFcXVhbHMsXG59IGZyb20gXCJodHRwczovL2Rlbm8ubGFuZC9zdGRAMC4yMjQuMC9hc3NlcnQvbW9kLnRzXCI7XG5pbXBvcnQge1xuICBhc2tQcm92aWRlcldpdGhUb29scyxcbiAgdHlwZSBBc3Npc3RhbnREZXBzLFxuICBidWlsZFJlcXVlc3RCb2R5LFxuICBjbGFzc2lmeUFnZW50UmVjb3ZlcnlSZWFzb24sXG4gIGNvbnN1bWVRdW90YSxcbiAgdHlwZSBEaWFnbm9zdGljLFxuICBleGVjdXRlV2l0aFByb3ZpZGVyRmFpbG92ZXIsXG4gIGZyZWVCdXNpbmVzc0luZmVyZW5jZVByb3ZpZGVycyxcbiAgZnJlZUluZmVyZW5jZVByb3ZpZGVycyxcbiAgaGFuZGxlUmVxdWVzdCxcbiAgaXNaZXJvQ29zdEJ1c2luZXNzUm91dGUsXG4gIGlzWmVyb0Nvc3RUb29sUm91dGUsXG4gIHR5cGUgUHJvdmlkZXIsXG4gIHByb3ZpZGVyUHJpdmFjeVN0YXR1cyxcbiAgcHJvdmlkZXJUZXN0RmFpbHVyZSxcbiAgdG9HZW1pbmlSZXF1ZXN0LFxuICB3ZWJTb3VyY2VzRnJvbSxcbn0gZnJvbSBcIi4vaGFuZGxlci50c1wiO1xuXG5EZW5vLnRlc3QoXCJkZXRlcm1pbmlzdGljIHJlY292ZXJ5IHJlcG9ydHMgdGhlIGNvcnJlbGF0ZWQgcHJvdmlkZXIgcmVqZWN0aW9uXCIsICgpID0+IHtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGNsYXNzaWZ5QWdlbnRSZWNvdmVyeVJlYXNvbihcbiAgICAgIFtcImRldGVybWluaXN0aWNfcmVjb3ZlcnlcIl0sXG4gICAgICBbe1xuICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfbW9kZWxfcmVxdWVzdFwiLFxuICAgICAgICBwcm92aWRlckZhaWx1cmU6IFwicHJvdmlkZXJfcmF0ZV9saW1pdGVkXCIsXG4gICAgICAgIHN0YXR1czogNDI5LFxuICAgICAgfV0sXG4gICAgKSxcbiAgICBcInByb3ZpZGVyX3JhdGVfbGltaXRlZFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2xhc3NpZnlBZ2VudFJlY292ZXJ5UmVhc29uKFxuICAgICAgW1wibmF0aXZlX3Rvb2xfY2FsbFwiXSxcbiAgICAgIFt7IGV2ZW50OiBcImFzc2lzdGFudF9tb2RlbF9yZXF1ZXN0XCIsIHN0YXR1czogNDI5IH1dLFxuICAgICksXG4gICAgdW5kZWZpbmVkLFxuICApO1xufSk7XG5cbmNvbnN0IEJSQU5DSCA9IFwiYnJhbmNoXCI7XG5cbmZ1bmN0aW9uIHByb3ZpZGVyKCk6IFByb3ZpZGVyIHtcbiAgcmV0dXJuIHtcbiAgICBuYW1lOiBcImNvbmZpZ3VyZWRcIixcbiAgICBiYXNlVXJsOiBcImh0dHBzOi8vcHJvdmlkZXIudGVzdC92MVwiLFxuICAgIGFwaUtleTogXCJzZWNyZXQta2V5XCIsXG4gICAgbW9kZWw6IFwidGVzdC1tb2RlbFwiLFxuICB9O1xufVxuXG5EZW5vLnRlc3QoXCJ0b29sIG1vZGVsIHRlbGVtZXRyeSByZWNvcmRzIHNhZmUgcm91dGluZywgdmFsaWRhdGlvbiBhbmQgdXNhZ2VcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBvcmlnaW5hbEZldGNoID0gZ2xvYmFsVGhpcy5mZXRjaDtcbiAgY29uc3QgZGlhZ25vc3RpY3M6IERpYWdub3N0aWNbXSA9IFtdO1xuICBjb25zdCBwcml2YXRlVmFsdWUgPSBcIlNFTlNJVElWRV9QUklWQVRFX1RFU1RfVkFMVUVcIjtcbiAgZ2xvYmFsVGhpcy5mZXRjaCA9IChhc3luYyAoKSA9PlxuICAgIG5ldyBSZXNwb25zZShcbiAgICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgbW9kZWw6IFwicmVzb2x2ZWQtdGVzdC1tb2RlbFwiLFxuICAgICAgICBjaG9pY2VzOiBbe1xuICAgICAgICAgIGZpbmlzaF9yZWFzb246IFwidG9vbF9jYWxsc1wiLFxuICAgICAgICAgIG1lc3NhZ2U6IHtcbiAgICAgICAgICAgIHRvb2xfY2FsbHM6IFt7XG4gICAgICAgICAgICAgIGlkOiBcImNhbGxfMVwiLFxuICAgICAgICAgICAgICB0eXBlOiBcImZ1bmN0aW9uXCIsXG4gICAgICAgICAgICAgIGZ1bmN0aW9uOiB7XG4gICAgICAgICAgICAgICAgbmFtZTogXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgICAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoeyBxdWVyeTogcHJpdmF0ZVZhbHVlIH0pLFxuICAgICAgICAgICAgICB9LFxuICAgICAgICAgICAgfV0sXG4gICAgICAgICAgfSxcbiAgICAgICAgfV0sXG4gICAgICAgIHVzYWdlOiB7XG4gICAgICAgICAgcHJvbXB0X3Rva2VuczogMTEsXG4gICAgICAgICAgY29tcGxldGlvbl90b2tlbnM6IDcsXG4gICAgICAgICAgdG90YWxfdG9rZW5zOiAxOCxcbiAgICAgICAgICBjb3N0OiAwLFxuICAgICAgICB9LFxuICAgICAgfSksXG4gICAgICB7IHN0YXR1czogMjAwIH0sXG4gICAgKSkgYXMgdHlwZW9mIGZldGNoO1xuICB0cnkge1xuICAgIGNvbnN0IHJlcGx5ID0gYXdhaXQgYXNrUHJvdmlkZXJXaXRoVG9vbHMoXG4gICAgICBwcm92aWRlcigpLFxuICAgICAgW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IHByaXZhdGVWYWx1ZSB9XSxcbiAgICAgIFt7IG5hbWU6IFwic2VhcmNoX2NhdGFsb2dcIiwgZGVzY3JpcHRpb246IFwic2VhcmNoXCIsIHBhcmFtZXRlcnM6IHt9IH1dLFxuICAgICAgXCJhdXRvXCIsXG4gICAgICA2NCxcbiAgICAgIHtcbiAgICAgICAgcGhhc2U6IFwibmF0aXZlX3Rvb2xfY2FsbFwiLFxuICAgICAgICBvbkRpYWdub3N0aWM6IChlbnRyeSkgPT4gZGlhZ25vc3RpY3MucHVzaChlbnRyeSksXG4gICAgICB9LFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKHJlcGx5LmNhbGxzPy5sZW5ndGgsIDEpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljcy5sZW5ndGgsIDEpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5yZXF1ZXN0ZWRNb2RlbElkLCBcInRlc3QtbW9kZWxcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLnJlc29sdmVkTW9kZWxJZCwgXCJyZXNvbHZlZC10ZXN0LW1vZGVsXCIpO1xuICAgIGFzc2VydEVxdWFscyhcbiAgICAgIGRpYWdub3N0aWNzWzBdLmVuZHBvaW50LFxuICAgICAgXCJodHRwczovL3Byb3ZpZGVyLnRlc3QvY2hhdC9jb21wbGV0aW9uc1wiLFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLnN0YXR1cywgMjAwKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0uZmluaXNoUmVhc29uLCBcInRvb2xfY2FsbHNcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLnRvb2xDYWxsQ291bnQsIDEpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5yZXNwb25zZVZhbGlkLCB0cnVlKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0ucHJvbXB0VG9rZW5zLCAxMSk7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLmNvbXBsZXRpb25Ub2tlbnMsIDcpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS50b3RhbFRva2VucywgMTgpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5yZXBvcnRlZENvc3RVc2QsIDApO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5leGVjdXRpb25QYXRoLCBcIm1vZGVsX25hdGl2ZV9wbGFuXCIpO1xuICAgIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShkaWFnbm9zdGljcykuaW5jbHVkZXMocHJpdmF0ZVZhbHVlKSwgZmFsc2UpO1xuICB9IGZpbmFsbHkge1xuICAgIGdsb2JhbFRoaXMuZmV0Y2ggPSBvcmlnaW5hbEZldGNoO1xuICB9XG59KTtcblxuRGVuby50ZXN0KFwidG9vbCBtb2RlbCB0ZWxlbWV0cnkgcmVjb3JkcyA0Mjkgd2l0aG91dCByZXNwb25zZS1ib2R5IGxlYWthZ2VcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBvcmlnaW5hbEZldGNoID0gZ2xvYmFsVGhpcy5mZXRjaDtcbiAgY29uc3QgZGlhZ25vc3RpY3M6IERpYWdub3N0aWNbXSA9IFtdO1xuICBnbG9iYWxUaGlzLmZldGNoID0gKGFzeW5jICgpID0+XG4gICAgbmV3IFJlc3BvbnNlKFwicHJpdmF0ZSBwcm92aWRlciByZXNwb25zZVwiLCB7XG4gICAgICBzdGF0dXM6IDQyOSxcbiAgICAgIGhlYWRlcnM6IHsgXCJyZXRyeS1hZnRlclwiOiBcIjEyXCIgfSxcbiAgICB9KSkgYXMgdHlwZW9mIGZldGNoO1xuICB0cnkge1xuICAgIGxldCBmYWlsdXJlID0gXCJcIjtcbiAgICB0cnkge1xuICAgICAgYXdhaXQgYXNrUHJvdmlkZXJXaXRoVG9vbHMoXG4gICAgICAgIHByb3ZpZGVyKCksXG4gICAgICAgIFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcInByaXZhdGUgcHJvbXB0XCIgfV0sXG4gICAgICAgIFtdLFxuICAgICAgICBcImF1dG9cIixcbiAgICAgICAgNjQsXG4gICAgICAgIHtcbiAgICAgICAgICBwaGFzZTogXCJzdHJ1Y3R1cmVkX3BsYW5cIixcbiAgICAgICAgICBvbkRpYWdub3N0aWM6IChlbnRyeSkgPT4gZGlhZ25vc3RpY3MucHVzaChlbnRyeSksXG4gICAgICAgIH0sXG4gICAgICApO1xuICAgIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgICBmYWlsdXJlID0gZXJyb3IgaW5zdGFuY2VvZiBFcnJvciA/IGVycm9yLm1lc3NhZ2UgOiBcIlwiO1xuICAgIH1cbiAgICBhc3NlcnRFcXVhbHMoZmFpbHVyZSwgXCJwcm92aWRlcl9odHRwXzQyOVwiKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3MubGVuZ3RoLCAxKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0uc3RhdHVzLCA0MjkpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5wcm92aWRlckZhaWx1cmUsIFwicHJvdmlkZXJfcmF0ZV9saW1pdGVkXCIpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5yZXRyeUFmdGVyU2Vjb25kcywgMTIpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5leGVjdXRpb25QYXRoLCBcImZhaWx1cmVcIik7XG4gICAgY29uc3QgZGlhZ25vc3RpY1RleHQgPSBKU09OLnN0cmluZ2lmeShkaWFnbm9zdGljcyk7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNUZXh0LmluY2x1ZGVzKFwicHJpdmF0ZSBwcm92aWRlciByZXNwb25zZVwiKSwgZmFsc2UpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljVGV4dC5pbmNsdWRlcyhcInByaXZhdGUgcHJvbXB0XCIpLCBmYWxzZSk7XG4gIH0gZmluYWxseSB7XG4gICAgZ2xvYmFsVGhpcy5mZXRjaCA9IG9yaWdpbmFsRmV0Y2g7XG4gIH1cbn0pO1xuXG5EZW5vLnRlc3QoXCJ0b29sIG1vZGVsIHRlbGVtZXRyeSBpZGVudGlmaWVzIG1hbGZvcm1lZCBwcm92aWRlciBlbnZlbG9wZXNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBvcmlnaW5hbEZldGNoID0gZ2xvYmFsVGhpcy5mZXRjaDtcbiAgY29uc3QgZGlhZ25vc3RpY3M6IERpYWdub3N0aWNbXSA9IFtdO1xuICBnbG9iYWxUaGlzLmZldGNoID1cbiAgICAoYXN5bmMgKCkgPT5cbiAgICAgIG5ldyBSZXNwb25zZShKU09OLnN0cmluZ2lmeSh7IHByaXZhdGVfZGV0YWlsOiBcIm9taXQtbWVcIiwgY2hvaWNlczogW10gfSksIHtcbiAgICAgICAgc3RhdHVzOiAyMDAsXG4gICAgICB9KSkgYXMgdHlwZW9mIGZldGNoO1xuICB0cnkge1xuICAgIGxldCBmYWlsdXJlID0gXCJcIjtcbiAgICB0cnkge1xuICAgICAgYXdhaXQgYXNrUHJvdmlkZXJXaXRoVG9vbHMoXG4gICAgICAgIHByb3ZpZGVyKCksXG4gICAgICAgIFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcInByaXZhdGUgcHJvbXB0XCIgfV0sXG4gICAgICAgIFtdLFxuICAgICAgICBcImF1dG9cIixcbiAgICAgICAgNjQsXG4gICAgICAgIHtcbiAgICAgICAgICBwaGFzZTogXCJuYXRpdmVfdG9vbF9jYWxsXCIsXG4gICAgICAgICAgb25EaWFnbm9zdGljOiAoZW50cnkpID0+IGRpYWdub3N0aWNzLnB1c2goZW50cnkpLFxuICAgICAgICB9LFxuICAgICAgKTtcbiAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgZmFpbHVyZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogXCJcIjtcbiAgICB9XG4gICAgYXNzZXJ0RXF1YWxzKGZhaWx1cmUsIFwiaW52YWxpZF9wcm92aWRlcl9yZXNwb25zZVwiKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3MubGVuZ3RoLCAxKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0uc3RhdHVzLCAyMDApO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5yZXNwb25zZVZhbGlkLCBmYWxzZSk7XG4gICAgYXNzZXJ0RXF1YWxzKFxuICAgICAgZGlhZ25vc3RpY3NbMF0ucHJvdmlkZXJGYWlsdXJlLFxuICAgICAgXCJpbnZhbGlkX3Byb3ZpZGVyX3Jlc3BvbnNlXCIsXG4gICAgKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0uZXhlY3V0aW9uUGF0aCwgXCJmYWlsdXJlXCIpO1xuICAgIGFzc2VydEVxdWFscyhcbiAgICAgIGRpYWdub3N0aWNzWzBdLnByb3ZpZGVyUmVzcG9uc2VTaGFwZSxcbiAgICAgIFwicm9vdD1vYmplY3Q7Y2hvaWNlcz1hcnJheTowO2Nob2ljZT11bmRlZmluZWQ7bWVzc2FnZT11bmRlZmluZWQ7Y29udGVudD11bmRlZmluZWQ7dG9vbF9jYWxscz11bmRlZmluZWQ7ZmluaXNoPW1pc3NpbmdcIixcbiAgICApO1xuICAgIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShkaWFnbm9zdGljcykuaW5jbHVkZXMoXCJvbWl0LW1lXCIpLCBmYWxzZSk7XG4gICAgYXNzZXJ0RXF1YWxzKEpTT04uc3RyaW5naWZ5KGRpYWdub3N0aWNzKS5pbmNsdWRlcyhcInByaXZhdGUgcHJvbXB0XCIpLCBmYWxzZSk7XG4gIH0gZmluYWxseSB7XG4gICAgZ2xvYmFsVGhpcy5mZXRjaCA9IG9yaWdpbmFsRmV0Y2g7XG4gIH1cbn0pO1xuXG5EZW5vLnRlc3QoXCJ0b29sIG1vZGVsIHRlbGVtZXRyeSBmaW5nZXJwcmludHMgaW52YWxpZCBKU09OIHdpdGhvdXQgcmVjb3JkaW5nIGl0cyBib2R5XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgb3JpZ2luYWxGZXRjaCA9IGdsb2JhbFRoaXMuZmV0Y2g7XG4gIGNvbnN0IGRpYWdub3N0aWNzOiBEaWFnbm9zdGljW10gPSBbXTtcbiAgZ2xvYmFsVGhpcy5mZXRjaCA9IChhc3luYyAoKSA9PlxuICAgIG5ldyBSZXNwb25zZShcInByaXZhdGUgcHJvdmlkZXIgSFRNTCBib2R5XCIsIHtcbiAgICAgIHN0YXR1czogMjAwLFxuICAgICAgaGVhZGVyczogeyBcImNvbnRlbnQtdHlwZVwiOiBcInRleHQvaHRtbDsgY2hhcnNldD11dGYtOFwiIH0sXG4gICAgfSkpIGFzIHR5cGVvZiBmZXRjaDtcbiAgdHJ5IHtcbiAgICBsZXQgZmFpbHVyZSA9IFwiXCI7XG4gICAgdHJ5IHtcbiAgICAgIGF3YWl0IGFza1Byb3ZpZGVyV2l0aFRvb2xzKFxuICAgICAgICBwcm92aWRlcigpLFxuICAgICAgICBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJwcml2YXRlIHByb21wdFwiIH1dLFxuICAgICAgICBbXSxcbiAgICAgICAgXCJhdXRvXCIsXG4gICAgICAgIDY0LFxuICAgICAgICB7XG4gICAgICAgICAgcGhhc2U6IFwibmF0aXZlX3Rvb2xfY2FsbFwiLFxuICAgICAgICAgIG9uRGlhZ25vc3RpYzogKGVudHJ5KSA9PiBkaWFnbm9zdGljcy5wdXNoKGVudHJ5KSxcbiAgICAgICAgfSxcbiAgICAgICk7XG4gICAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICAgIGZhaWx1cmUgPSBlcnJvciBpbnN0YW5jZW9mIEVycm9yID8gZXJyb3IubWVzc2FnZSA6IFwiXCI7XG4gICAgfVxuICAgIGFzc2VydEVxdWFscyhmYWlsdXJlLCBcImludmFsaWRfcHJvdmlkZXJfcmVzcG9uc2VcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLnByb3ZpZGVyRmFpbHVyZSwgXCJpbnZhbGlkX3Byb3ZpZGVyX3Jlc3BvbnNlXCIpO1xuICAgIGFzc2VydEVxdWFscyhcbiAgICAgIGRpYWdub3N0aWNzWzBdLnByb3ZpZGVyUmVzcG9uc2VTaGFwZSxcbiAgICAgIFwicm9vdD1pbnZhbGlkX2pzb247Y29udGVudF90eXBlPXRleHQvaHRtbDtib2R5X2J5dGVzPTI2XCIsXG4gICAgKTtcbiAgICBhc3NlcnRFcXVhbHMoXG4gICAgICBKU09OLnN0cmluZ2lmeShkaWFnbm9zdGljcykuaW5jbHVkZXMoXCJwcml2YXRlIHByb3ZpZGVyIEhUTUwgYm9keVwiKSxcbiAgICAgIGZhbHNlLFxuICAgICk7XG4gICAgYXNzZXJ0RXF1YWxzKEpTT04uc3RyaW5naWZ5KGRpYWdub3N0aWNzKS5pbmNsdWRlcyhcInByaXZhdGUgcHJvbXB0XCIpLCBmYWxzZSk7XG4gIH0gZmluYWxseSB7XG4gICAgZ2xvYmFsVGhpcy5mZXRjaCA9IG9yaWdpbmFsRmV0Y2g7XG4gIH1cbn0pO1xuXG5EZW5vLnRlc3QoXCJ0b29sIG1vZGVsIHRyZWF0cyBhIGxlbmd0aC10cnVuY2F0ZWQgZmluYWwgYW5zd2VyIGFzIGEgZmFpbHVyZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IG9yaWdpbmFsRmV0Y2ggPSBnbG9iYWxUaGlzLmZldGNoO1xuICBjb25zdCBkaWFnbm9zdGljczogRGlhZ25vc3RpY1tdID0gW107XG4gIGdsb2JhbFRoaXMuZmV0Y2ggPSAoYXN5bmMgKCkgPT5cbiAgICBuZXcgUmVzcG9uc2UoXG4gICAgICBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgIG1vZGVsOiBcIm52aWRpYS9uZW1vdHJvbi0zLjUtbGlnaHRuaW5nOmZyZWVcIixcbiAgICAgICAgY2hvaWNlczogW3tcbiAgICAgICAgICBmaW5pc2hfcmVhc29uOiBcImxlbmd0aFwiLFxuICAgICAgICAgIG1lc3NhZ2U6IHsgcm9sZTogXCJhc3Npc3RhbnRcIiwgY29udGVudDogXCJBIHBhcnRpYWwgYW5zd2VyXCIgfSxcbiAgICAgICAgfV0sXG4gICAgICAgIHVzYWdlOiB7XG4gICAgICAgICAgcHJvbXB0X3Rva2VuczogOTAwLFxuICAgICAgICAgIGNvbXBsZXRpb25fdG9rZW5zOiAyNTYsXG4gICAgICAgICAgdG90YWxfdG9rZW5zOiAxMTU2LFxuICAgICAgICB9LFxuICAgICAgfSksXG4gICAgICB7IHN0YXR1czogMjAwIH0sXG4gICAgKSkgYXMgdHlwZW9mIGZldGNoO1xuICB0cnkge1xuICAgIGxldCBmYWlsdXJlID0gXCJcIjtcbiAgICB0cnkge1xuICAgICAgYXdhaXQgYXNrUHJvdmlkZXJXaXRoVG9vbHMoXG4gICAgICAgIHByb3ZpZGVyKCksXG4gICAgICAgIFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcInByaXZhdGUgcHJvbXB0XCIgfV0sXG4gICAgICAgIFtdLFxuICAgICAgICBcImF1dG9cIixcbiAgICAgICAgMjU2LFxuICAgICAgICB7XG4gICAgICAgICAgcGhhc2U6IFwibmF0aXZlX3Rvb2xfY2FsbFwiLFxuICAgICAgICAgIG9uRGlhZ25vc3RpYzogKGVudHJ5KSA9PiBkaWFnbm9zdGljcy5wdXNoKGVudHJ5KSxcbiAgICAgICAgfSxcbiAgICAgICk7XG4gICAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICAgIGZhaWx1cmUgPSBlcnJvciBpbnN0YW5jZW9mIEVycm9yID8gZXJyb3IubWVzc2FnZSA6IFwiXCI7XG4gICAgfVxuICAgIGFzc2VydEVxdWFscyhmYWlsdXJlLCBcInByb3ZpZGVyX291dHB1dF90cnVuY2F0ZWRcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzLmxlbmd0aCwgMSk7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLnJlc3BvbnNlVmFsaWQsIGZhbHNlKTtcbiAgICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0ucHJvdmlkZXJGYWlsdXJlLCBcInByb3ZpZGVyX291dHB1dF90cnVuY2F0ZWRcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLmZpbmlzaFJlYXNvbiwgXCJsZW5ndGhcIik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLmNvbXBsZXRpb25Ub2tlbnMsIDI1Nik7XG4gICAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLmV4ZWN1dGlvblBhdGgsIFwiZmFpbHVyZVwiKTtcbiAgICBhc3NlcnRFcXVhbHMoSlNPTi5zdHJpbmdpZnkoZGlhZ25vc3RpY3MpLmluY2x1ZGVzKFwicGFydGlhbCBhbnN3ZXJcIiksIGZhbHNlKTtcbiAgICBhc3NlcnRFcXVhbHMoSlNPTi5zdHJpbmdpZnkoZGlhZ25vc3RpY3MpLmluY2x1ZGVzKFwicHJpdmF0ZSBwcm9tcHRcIiksIGZhbHNlKTtcbiAgfSBmaW5hbGx5IHtcbiAgICBnbG9iYWxUaGlzLmZldGNoID0gb3JpZ2luYWxGZXRjaDtcbiAgfVxufSk7XG5cbkRlbm8udGVzdChcInRvb2wgbW9kZWwgY2xhc3NpZmllcyBudWxsLWNvbnRlbnQgbGVuZ3RoIHRydW5jYXRpb24gYmVmb3JlIGVudmVsb3BlIHBhcnNpbmdcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBvcmlnaW5hbEZldGNoID0gZ2xvYmFsVGhpcy5mZXRjaDtcbiAgY29uc3QgZGlhZ25vc3RpY3M6IERpYWdub3N0aWNbXSA9IFtdO1xuICBnbG9iYWxUaGlzLmZldGNoID0gKGFzeW5jICgpID0+XG4gICAgbmV3IFJlc3BvbnNlKFxuICAgICAgSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICBtb2RlbDogXCJudmlkaWEvbmVtb3Ryb24tMy41LWxpZ2h0bmluZzpmcmVlXCIsXG4gICAgICAgIGNob2ljZXM6IFt7XG4gICAgICAgICAgZmluaXNoX3JlYXNvbjogXCJsZW5ndGhcIixcbiAgICAgICAgICBtZXNzYWdlOiB7IHJvbGU6IFwiYXNzaXN0YW50XCIsIGNvbnRlbnQ6IG51bGwgfSxcbiAgICAgICAgfV0sXG4gICAgICAgIHVzYWdlOiB7XG4gICAgICAgICAgcHJvbXB0X3Rva2VuczogNTAwMCxcbiAgICAgICAgICBjb21wbGV0aW9uX3Rva2VuczogNzY4LFxuICAgICAgICAgIHRvdGFsX3Rva2VuczogNTc2OCxcbiAgICAgICAgfSxcbiAgICAgIH0pLFxuICAgICAgeyBzdGF0dXM6IDIwMCB9LFxuICAgICkpIGFzIHR5cGVvZiBmZXRjaDtcbiAgdHJ5IHtcbiAgICBsZXQgZmFpbHVyZSA9IFwiXCI7XG4gICAgdHJ5IHtcbiAgICAgIGF3YWl0IGFza1Byb3ZpZGVyV2l0aFRvb2xzKFxuICAgICAgICBwcm92aWRlcigpLFxuICAgICAgICBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJwcml2YXRlIHByb21wdFwiIH1dLFxuICAgICAgICBbXSxcbiAgICAgICAgXCJhdXRvXCIsXG4gICAgICAgIDc2OCxcbiAgICAgICAge1xuICAgICAgICAgIHBoYXNlOiBcIm5hdGl2ZV90b29sX2NhbGxcIixcbiAgICAgICAgICBvbkRpYWdub3N0aWM6IChlbnRyeSkgPT4gZGlhZ25vc3RpY3MucHVzaChlbnRyeSksXG4gICAgICAgIH0sXG4gICAgICApO1xuICAgIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgICBmYWlsdXJlID0gZXJyb3IgaW5zdGFuY2VvZiBFcnJvciA/IGVycm9yLm1lc3NhZ2UgOiBcIlwiO1xuICAgIH1cbiAgICBhc3NlcnRFcXVhbHMoZmFpbHVyZSwgXCJwcm92aWRlcl9vdXRwdXRfdHJ1bmNhdGVkXCIpO1xuICAgIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXS5wcm92aWRlckZhaWx1cmUsIFwicHJvdmlkZXJfb3V0cHV0X3RydW5jYXRlZFwiKTtcbiAgICBhc3NlcnRFcXVhbHMoXG4gICAgICBkaWFnbm9zdGljc1swXS5wcm92aWRlclJlc3BvbnNlU2hhcGU/LmluY2x1ZGVzKFwiY29udGVudD1udWxsXCIpLFxuICAgICAgdHJ1ZSxcbiAgICApO1xuICAgIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShkaWFnbm9zdGljcykuaW5jbHVkZXMoXCJwcml2YXRlIHByb21wdFwiKSwgZmFsc2UpO1xuICB9IGZpbmFsbHkge1xuICAgIGdsb2JhbFRoaXMuZmV0Y2ggPSBvcmlnaW5hbEZldGNoO1xuICB9XG59KTtcblxuRGVuby50ZXN0KFwiZnJlZSBpbmZlcmVuY2UgYWRtaXRzIG9ubHkgcmV2aWV3ZWQsIHplcm8tY29zdCB0b29sIHJvdXRlc1wiLCAoKSA9PiB7XG4gIGNvbnN0IHByb3ZpZGVyczogUHJvdmlkZXJbXSA9IFtcbiAgICB7XG4gICAgICBuYW1lOiBcImdlbWluaVwiLFxuICAgICAgYmFzZVVybDogXCJodHRwczovL2cudGVzdC92MVwiLFxuICAgICAgYXBpS2V5OiBcInhcIixcbiAgICAgIG1vZGVsOiBcInBhaWRcIixcbiAgICB9LFxuICAgIHtcbiAgICAgIG5hbWU6IFwib3BlbnJvdXRlclwiLFxuICAgICAgYmFzZVVybDogXCJodHRwczovL29wZW5yb3V0ZXIuYWkvYXBpL3YxXCIsXG4gICAgICBhcGlLZXk6IFwieFwiLFxuICAgICAgbW9kZWw6IFwibnZpZGlhL25lbW90cm9uLTMuNS1saWdodG5pbmc6ZnJlZVwiLFxuICAgIH0sXG4gICAge1xuICAgICAgbmFtZTogXCJvcGVucm91dGVyXCIsXG4gICAgICBiYXNlVXJsOiBcImh0dHBzOi8vb3BlbnJvdXRlci5haS9hcGkvdjFcIixcbiAgICAgIGFwaUtleTogXCJ4XCIsXG4gICAgICBtb2RlbDogXCJvcGVucm91dGVyL2ZyZWVcIixcbiAgICB9LFxuICAgIHtcbiAgICAgIG5hbWU6IFwib3BlbnJvdXRlclwiLFxuICAgICAgYmFzZVVybDogXCJodHRwczovL29wZW5yb3V0ZXIuYWkvYXBpL3YxXCIsXG4gICAgICBhcGlLZXk6IFwieFwiLFxuICAgICAgbW9kZWw6IFwibnZpZGlhL25lbW90cm9uLTMuNS1saWdodG5pbmdcIixcbiAgICB9LFxuICBdO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgZnJlZUluZmVyZW5jZVByb3ZpZGVycyhwcm92aWRlcnMsICgpID0+IHVuZGVmaW5lZCkubWFwKChlbnRyeSkgPT5cbiAgICAgIGVudHJ5Lm1vZGVsXG4gICAgKSxcbiAgICBbXSxcbiAgKTtcbiAgY29uc3Qgb3BlblJvdXRlckFjayA9IChuYW1lOiBzdHJpbmcpID0+XG4gICAgbmFtZSA9PT0gXCJPUEVOUk9VVEVSX0ZSRUVfREFUQV9VU0VfQUNLTk9XTEVER0VEXCIgPyBcInRydWVcIiA6IHVuZGVmaW5lZDtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGZyZWVJbmZlcmVuY2VQcm92aWRlcnMocHJvdmlkZXJzLCBvcGVuUm91dGVyQWNrKS5tYXAoKGVudHJ5KSA9PlxuICAgICAgZW50cnkubW9kZWxcbiAgICApLFxuICAgIFtcIm52aWRpYS9uZW1vdHJvbi0zLjUtbGlnaHRuaW5nOmZyZWVcIiwgXCJvcGVucm91dGVyL2ZyZWVcIl0sXG4gICk7XG4gIGNvbnN0IGdlbWluaTogUHJvdmlkZXIgPSB7XG4gICAgbmFtZTogXCJnZW1pbmlcIixcbiAgICBiYXNlVXJsOiBcImh0dHBzOi8vZ2VuZXJhdGl2ZWxhbmd1YWdlLmdvb2dsZWFwaXMuY29tL3YxYmV0YS9vcGVuYWlcIixcbiAgICBhcGlLZXk6IFwidGVzdC1vbmx5XCIsXG4gICAgbW9kZWw6IFwiZ2VtaW5pLTMuOC1mbGFzaFwiLFxuICB9O1xuICBhc3NlcnRFcXVhbHMoaXNaZXJvQ29zdFRvb2xSb3V0ZShnZW1pbmkpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBpc1plcm9Db3N0VG9vbFJvdXRlKFxuICAgICAgZ2VtaW5pLFxuICAgICAgKG5hbWUpID0+XG4gICAgICAgIG5hbWUgPT09IFwiR0VNSU5JX0ZSRUVfVElFUl9DT05GSVJNRURcIiB8fFxuICAgICAgICAgIG5hbWUgPT09IFwiR0VNSU5JX0ZSRUVfREFUQV9VU0VfQUNLTk9XTEVER0VEXCJcbiAgICAgICAgICA/IFwidHJ1ZVwiXG4gICAgICAgICAgOiB1bmRlZmluZWQsXG4gICAgKSxcbiAgICB0cnVlLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgaXNaZXJvQ29zdFRvb2xSb3V0ZSh7IC4uLmdlbWluaSwgbW9kZWw6IFwiZ2VtaW5pLTMuNS1mbGFzaFwiIH0sICgpID0+IFwidHJ1ZVwiKSxcbiAgICBmYWxzZSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGlzWmVyb0Nvc3RUb29sUm91dGUoe1xuICAgICAgLi4uZ2VtaW5pLFxuICAgICAgbmFtZTogXCJncm9xXCIsXG4gICAgICBtb2RlbDogXCJvcGVuYWkvZ3B0LW9zcy0xMjBiXCIsXG4gICAgfSwgKCkgPT4gXCJ0cnVlXCIpLFxuICAgIGZhbHNlLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcInByb3ZpZGVyIGZhaWxvdmVyIGNvb2xzIGEgcmVqZWN0ZWQgcm91dGUgYW5kIHN0YXlzIGJvdW5kZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBmaXJzdDogUHJvdmlkZXIgPSB7XG4gICAgbmFtZTogXCJvcGVucm91dGVyXCIsXG4gICAgYmFzZVVybDogXCJodHRwczovL29wZW5yb3V0ZXIuYWkvYXBpL3YxXCIsXG4gICAgYXBpS2V5OiBcInRlc3Qtb25seVwiLFxuICAgIG1vZGVsOiBcInRlc3QtZmFpbG92ZXItb25lOmZyZWVcIixcbiAgfTtcbiAgY29uc3Qgc2Vjb25kOiBQcm92aWRlciA9IHtcbiAgICBuYW1lOiBcIm9wZW5yb3V0ZXJcIixcbiAgICBiYXNlVXJsOiBcImh0dHBzOi8vb3BlbnJvdXRlci5haS9hcGkvdjFcIixcbiAgICBhcGlLZXk6IFwidGVzdC1vbmx5XCIsXG4gICAgbW9kZWw6IFwidGVzdC1mYWlsb3Zlci10d286ZnJlZVwiLFxuICB9O1xuICBsZXQgYXR0ZW1wdHMgPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBleGVjdXRlV2l0aFByb3ZpZGVyRmFpbG92ZXIoXG4gICAgW2ZpcnN0LCBzZWNvbmRdLFxuICAgIGFzeW5jIChwKSA9PiB7XG4gICAgICBhdHRlbXB0cysrO1xuICAgICAgaWYgKHAgPT09IGZpcnN0KSB7XG4gICAgICAgIHRocm93IE9iamVjdC5hc3NpZ24obmV3IEVycm9yKFwicHJvdmlkZXJfaHR0cF80MjlcIiksIHtcbiAgICAgICAgICByZXRyeUFmdGVyU2Vjb25kczogMTIwLFxuICAgICAgICB9KTtcbiAgICAgIH1cbiAgICAgIHJldHVybiBcInN1Y2Nlc3NcIjtcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMoYXR0ZW1wdHMsIDIpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnByb3ZpZGVyLCBzZWNvbmQpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnZhbHVlLCBcInN1Y2Nlc3NcIik7XG4gIGxldCB1bmF2YWlsYWJsZSA9IGZhbHNlO1xuICB0cnkge1xuICAgIGF3YWl0IGV4ZWN1dGVXaXRoUHJvdmlkZXJGYWlsb3ZlcihbZmlyc3RdLCBhc3luYyAoKSA9PiB7XG4gICAgICBhdHRlbXB0cysrO1xuICAgICAgcmV0dXJuIFwidW5leHBlY3RlZFwiO1xuICAgIH0pO1xuICB9IGNhdGNoIChlcnJvcikge1xuICAgIHVuYXZhaWxhYmxlID0gZXJyb3IgaW5zdGFuY2VvZiBFcnJvciAmJlxuICAgICAgZXJyb3IubWVzc2FnZSA9PT0gXCJhbGxfemVyb19jb3N0X3Byb3ZpZGVyX3JvdXRlc190ZW1wb3JhcmlseV91bmF2YWlsYWJsZVwiO1xuICB9XG4gIGFzc2VydEVxdWFscyh1bmF2YWlsYWJsZSwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhhdHRlbXB0cywgMik7XG59KTtcblxudHlwZSBPdmVycmlkZXMgPSB7XG4gIGVudj86IFJlY29yZDxzdHJpbmcsIHN0cmluZz47XG4gIHJwYz86IEFzc2lzdGFudERlcHNbXCJycGNcIl07XG4gIGFza1Byb3ZpZGVyPzogQXNzaXN0YW50RGVwc1tcImFza1Byb3ZpZGVyXCJdO1xuICBhc2tQcm92aWRlclRvb2xzPzogQXNzaXN0YW50RGVwc1tcImFza1Byb3ZpZGVyVG9vbHNcIl07XG4gIHJlc29sdmVVc2VyPzogQXNzaXN0YW50RGVwc1tcInJlc29sdmVVc2VyXCJdO1xuICBub3c/OiAoKSA9PiBEYXRlO1xuICBxdW90YVRpbWVvdXRNcz86IG51bWJlcjtcbiAgcHJvdmlkZXJzPzogQXNzaXN0YW50RGVwc1tcInByb3ZpZGVyc1wiXTtcbiAgcmVjYWxsPzogQXNzaXN0YW50RGVwc1tcInJlY2FsbFwiXTtcbiAgcmVtZW1iZXI/OiBBc3Npc3RhbnREZXBzW1wicmVtZW1iZXJcIl07XG4gIHNlYXJjaFdlYj86IEFzc2lzdGFudERlcHNbXCJzZWFyY2hXZWJcIl07XG4gIHJlY29yZEtub3dsZWRnZUdhcD86IEFzc2lzdGFudERlcHNbXCJyZWNvcmRLbm93bGVkZ2VHYXBcIl07XG4gIGxvYWRSdW50aW1lQ29uZmlnPzogQXNzaXN0YW50RGVwc1tcImxvYWRSdW50aW1lQ29uZmlnXCJdO1xuICBhdXRob3JpemVBZG1pblRlc3Q/OiBBc3Npc3RhbnREZXBzW1wiYXV0aG9yaXplQWRtaW5UZXN0XCJdO1xuICBhdXRob3JpemVBZG1pbkFzc2lzdGFudD86IEFzc2lzdGFudERlcHNbXCJhdXRob3JpemVBZG1pbkFzc2lzdGFudFwiXTtcbiAgaXNCdXNpbmVzc1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQ/OlxuICAgIEFzc2lzdGFudERlcHNbXCJpc0J1c2luZXNzUHJvdmlkZXJQb2xpY3lBcHByb3ZlZFwiXTtcbiAgaXNTeW50aGV0aWNQcm92aWRlclBvbGljeUFwcHJvdmVkPzpcbiAgICBBc3Npc3RhbnREZXBzW1wiaXNTeW50aGV0aWNQcm92aWRlclBvbGljeUFwcHJvdmVkXCJdO1xuICByZWNvcmRVc2FnZT86IEFzc2lzdGFudERlcHNbXCJyZWNvcmRVc2FnZVwiXTtcbn07XG5cbmZ1bmN0aW9uIGRlcHMob3ZlcnJpZGVzOiBPdmVycmlkZXMgPSB7fSkge1xuICBjb25zdCBkaWFnbm9zdGljczogRGlhZ25vc3RpY1tdID0gW107XG4gIGxldCBwcm92aWRlckNhbGxzID0gMDtcbiAgbGV0IHNlYXJjaENhbGxzID0gMDtcbiAgY29uc3QgcmVtZW1iZXJlZDogQXJyYXk8eyBxdWVzdGlvbktleTogc3RyaW5nOyBhbnN3ZXI6IHN0cmluZyB9PiA9IFtdO1xuXG4gIGNvbnN0IGJhc2U6IEFzc2lzdGFudERlcHMgPSB7XG4gICAgLy8gQW4gb3ZlcnJpZGUgcmVwbGFjZXMgdGhlIHdob2xlIGVudmlyb25tZW50LCBzbyBhIHRlc3QgY2FuIHJlbW92ZSBhXG4gICAgLy8gdmFyaWFibGUgaW5zdGVhZCBvZiBpbmhlcml0aW5nIGl0LlxuICAgIGVudjogKG5hbWUpID0+XG4gICAgICBvdmVycmlkZXMuZW52ID8gb3ZlcnJpZGVzLmVudltuYW1lXSA6ICh7XG4gICAgICAgIFNVUEFCQVNFX1VSTDogXCJodHRwczovL3Byb2plY3QudGVzdFwiLFxuICAgICAgICBTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZOiBcInNlcnZpY2Uta2V5XCIsXG4gICAgICB9IGFzIFJlY29yZDxzdHJpbmcsIHN0cmluZz4pW25hbWVdLFxuICAgIG5vdzogb3ZlcnJpZGVzLm5vdyA/PyAoKCkgPT4gbmV3IERhdGUoXCIyMDI2LTEwLTIwVDEyOjAwOjAwLjAwMFpcIikpLFxuICAgIHJlc29sdmVVc2VyOiBvdmVycmlkZXMucmVzb2x2ZVVzZXIgPz8gKGFzeW5jICgpID0+IG51bGwpLFxuICAgIHJwYzogb3ZlcnJpZGVzLnJwYyA/P1xuICAgICAgKGFzeW5jICgpID0+ICh7IGRhdGE6IFt7IGFsbG93ZWQ6IHRydWUsIHJlbWFpbmluZzogMTQgfV0gfSkpLFxuICAgIHJlY2FsbDogb3ZlcnJpZGVzLnJlY2FsbCA/PyAoYXN5bmMgKCkgPT4gbnVsbCksXG4gICAgcmVjb3JkS25vd2xlZGdlR2FwOiBvdmVycmlkZXMucmVjb3JkS25vd2xlZGdlR2FwLFxuICAgIGxvYWRSdW50aW1lQ29uZmlnOiBvdmVycmlkZXMubG9hZFJ1bnRpbWVDb25maWcsXG4gICAgYXV0aG9yaXplQWRtaW5UZXN0OiBvdmVycmlkZXMuYXV0aG9yaXplQWRtaW5UZXN0LFxuICAgIGF1dGhvcml6ZUFkbWluQXNzaXN0YW50OiBvdmVycmlkZXMuYXV0aG9yaXplQWRtaW5Bc3Npc3RhbnQsXG4gICAgLy8gVW5pdCBoYW5kbGVyIHRlc3RzIHVzZSBhbiBleHBsaWNpdGx5IGluLW1lbW9yeSBhcHByb3ZhbCBmaXh0dXJlLiBUaGVcbiAgICAvLyBkZXBsb3llZCBkZWZhdWx0IHBlcmZvcm1zIHRoZSBzZXJ2aWNlLXJvbGUgbG9va3VwIGFuZCBmYWlscyBjbG9zZWQuXG4gICAgaXNCdXNpbmVzc1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQ6XG4gICAgICBvdmVycmlkZXMuaXNCdXNpbmVzc1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQgPz9cbiAgICAgICAgKGFzeW5jICgpID0+IHRydWUpLFxuICAgIGlzU3ludGhldGljUHJvdmlkZXJQb2xpY3lBcHByb3ZlZDpcbiAgICAgIG92ZXJyaWRlcy5pc1N5bnRoZXRpY1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQsXG4gICAgcmVtZW1iZXI6IG92ZXJyaWRlcy5yZW1lbWJlciA/P1xuICAgICAgKGFzeW5jIChpbnB1dCkgPT4ge1xuICAgICAgICByZW1lbWJlcmVkLnB1c2goe1xuICAgICAgICAgIHF1ZXN0aW9uS2V5OiBpbnB1dC5xdWVzdGlvbktleSxcbiAgICAgICAgICBhbnN3ZXI6IGlucHV0LmFuc3dlcixcbiAgICAgICAgfSk7XG4gICAgICB9KSxcbiAgICBwcm92aWRlcnM6IG92ZXJyaWRlcy5wcm92aWRlcnMgPz8gKCgpID0+IFtwcm92aWRlcigpXSksXG4gICAgYXNrUHJvdmlkZXI6IG92ZXJyaWRlcy5hc2tQcm92aWRlciA/P1xuICAgICAgKGFzeW5jICgpID0+IHtcbiAgICAgICAgcHJvdmlkZXJDYWxscysrO1xuICAgICAgICByZXR1cm4geyB0ZXh0OiBcImhlbGxvXCIgfTtcbiAgICAgIH0pLFxuICAgIGFza1Byb3ZpZGVyVG9vbHM6IG92ZXJyaWRlcy5hc2tQcm92aWRlclRvb2xzLFxuICAgIC8vIE5vIHNlYXJjaCBieSBkZWZhdWx0OiBhIHRlc3QgdGhhdCB3YW50cyBpdCBzYXlzIHNvLCBhbmQgZXZlcnkgb3RoZXIgdGVzdFxuICAgIC8vIHByb3ZlcyB0aGUgb3JkaW5hcnkgYW5zd2VyIGRvZXMgbm90IGRlcGVuZCBvbiBpdC5cbiAgICBzZWFyY2hXZWI6IG92ZXJyaWRlcy5zZWFyY2hXZWIgPz9cbiAgICAgIChhc3luYyAoKSA9PiB7XG4gICAgICAgIHNlYXJjaENhbGxzKys7XG4gICAgICAgIHJldHVybiB7IGVycm9yOiBcIm5vdCBjb25maWd1cmVkXCIsIG5vdENvbmZpZ3VyZWQ6IHRydWUgfTtcbiAgICAgIH0pLFxuICAgIGxvZzogKGVudHJ5KSA9PiBkaWFnbm9zdGljcy5wdXNoKGVudHJ5KSxcbiAgICBxdW90YVRpbWVvdXRNczogb3ZlcnJpZGVzLnF1b3RhVGltZW91dE1zID8/IDIwMCxcbiAgICByZWNvcmRVc2FnZTogb3ZlcnJpZGVzLnJlY29yZFVzYWdlLFxuICB9O1xuXG4gIHJldHVybiB7XG4gICAgZGVwczogYmFzZSxcbiAgICBkaWFnbm9zdGljcyxcbiAgICBwcm92aWRlckNhbGxzOiAoKSA9PiBwcm92aWRlckNhbGxzLFxuICAgIHNlYXJjaENhbGxzOiAoKSA9PiBzZWFyY2hDYWxscyxcbiAgICByZW1lbWJlcmVkLFxuICB9O1xufVxuXG5mdW5jdGlvbiBwb3N0UmVxdWVzdChcbiAgYm9keTogdW5rbm93biA9IHsgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcImhlbGxvXCIgfV0gfSxcbiAgaGVhZGVyczogUmVjb3JkPHN0cmluZywgc3RyaW5nPiA9IHt9LFxuICB3aXRoQWRkcmVzcyA9IHRydWUsXG4pOiBSZXF1ZXN0IHtcbiAgcmV0dXJuIG5ldyBSZXF1ZXN0KFwiaHR0cHM6Ly9wcm9qZWN0LnRlc3QvZnVuY3Rpb25zL3YxL2FpLWFzc2lzdGFudFwiLCB7XG4gICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICBoZWFkZXJzOiB7XG4gICAgICBcIkNvbnRlbnQtVHlwZVwiOiBcImFwcGxpY2F0aW9uL2pzb25cIixcbiAgICAgIC8vIFRoZSBwbGF0Zm9ybSByZXBvcnRzIHRoZSBjYWxsZXIncyBhZGRyZXNzLiBXaXRob3V0IGl0IHRoZSBjYWxsZXJcbiAgICAgIC8vIGNhbm5vdCBiZSBpZGVudGlmaWVkIGFuZCB0aGUgcmVxdWVzdCBpcyByZWZ1c2VkLCB3aGljaCBpcyB0aGUgcG9pbnRcbiAgICAgIC8vIG9mIHRoZSB1bmlkZW50aWZpZWQgY2FzZSBiZWxvdy5cbiAgICAgIC4uLih3aXRoQWRkcmVzcyA/IHsgXCJ4LWZvcndhcmRlZC1mb3JcIjogXCIyMDMuMC4xMTMuOVwiIH0gOiB7fSksXG4gICAgICAuLi5oZWFkZXJzLFxuICAgIH0sXG4gICAgYm9keTogSlNPTi5zdHJpbmdpZnkoYm9keSksXG4gIH0pO1xufVxuXG4vLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cbi8vIEYyIMOi4oKs4oCdIHRoZSBwb2xpY3kgdGhlIGZ1bmN0aW9uIGVuZm9yY2VzXG4vLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cblxuRGVuby50ZXN0KFwiYSBndWVzdCBpcyBhbGxvd2VkIDE1IHF1ZXN0aW9ucyBhbiBob3VyIGFuZCBhIHVzZXIgNjBcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBndWVzdCA9IGRlcHMoe1xuICAgIHJwYzogYXN5bmMgKHsgbGltaXQgfSkgPT4gKHtcbiAgICAgIGRhdGE6IFt7IGFsbG93ZWQ6IGxpbWl0ID49IDE1LCByZW1haW5pbmc6IGxpbWl0IC0gMSB9XSxcbiAgICB9KSxcbiAgfSk7XG4gIGNvbnN0IGd1ZXN0UXVvdGEgPSBhd2FpdCBjb25zdW1lUXVvdGEoZ3Vlc3QuZGVwcywge1xuICAgIGtpbmQ6IFwiZ3Vlc3RcIixcbiAgICBrZXk6IFwiZ3Vlc3Q6aGFzaFwiLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGd1ZXN0UXVvdGEua2luZCwgXCJhbGxvd1wiKTtcblxuICBjb25zdCB1c2VyID0gZGVwcyh7XG4gICAgcnBjOiBhc3luYyAoeyBsaW1pdCB9KSA9PiAoe1xuICAgICAgZGF0YTogW3sgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiBsaW1pdCAtIDEgfV0sXG4gICAgfSksXG4gIH0pO1xuICBjb25zdCB1c2VyUXVvdGEgPSBhd2FpdCBjb25zdW1lUXVvdGEodXNlci5kZXBzLCB7XG4gICAga2luZDogXCJ1c2VyXCIsXG4gICAga2V5OiBcInVzZXI6MTIzXCIsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHModXNlclF1b3RhLmtpbmQsIFwiYWxsb3dcIik7XG5cbiAgY29uc3QgYXNrZWQ6IG51bWJlcltdID0gW107XG4gIGF3YWl0IGNvbnN1bWVRdW90YShcbiAgICBkZXBzKHtcbiAgICAgIHJwYzogYXN5bmMgKHsgbGltaXQgfSkgPT4ge1xuICAgICAgICBhc2tlZC5wdXNoKGxpbWl0KTtcbiAgICAgICAgcmV0dXJuIHsgZGF0YTogW3sgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiAwIH1dIH07XG4gICAgICB9LFxuICAgIH0pLmRlcHMsXG4gICAgeyBraW5kOiBcImd1ZXN0XCIsIGtleTogXCJndWVzdDpoYXNoXCIgfSxcbiAgKTtcbiAgYXdhaXQgY29uc3VtZVF1b3RhKFxuICAgIGRlcHMoe1xuICAgICAgcnBjOiBhc3luYyAoeyBsaW1pdCB9KSA9PiB7XG4gICAgICAgIGFza2VkLnB1c2gobGltaXQpO1xuICAgICAgICByZXR1cm4geyBkYXRhOiBbeyBhbGxvd2VkOiB0cnVlLCByZW1haW5pbmc6IDAgfV0gfTtcbiAgICAgIH0sXG4gICAgfSkuZGVwcyxcbiAgICB7IGtpbmQ6IFwidXNlclwiLCBrZXk6IFwidXNlcjoxMjNcIiB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMoYXNrZWQsIFsxNSwgNjBdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHJlcXVlc3QgYXQgdGhlIGxpbWl0IGlzIGFsbG93ZWQgYW5kIHRoZSBuZXh0IG9uZSBpcyByZWZ1c2VkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYXRMaW1pdCA9IGRlcHMoe1xuICAgIHJwYzogYXN5bmMgKCkgPT4gKHsgZGF0YTogW3sgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiAwIH1dIH0pLFxuICB9KTtcbiAgY29uc3QgYWxsb3dlZCA9IGF3YWl0IGNvbnN1bWVRdW90YShhdExpbWl0LmRlcHMsIHtcbiAgICBraW5kOiBcImd1ZXN0XCIsXG4gICAga2V5OiBcImd1ZXN0OmhcIixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhhbGxvd2VkLmtpbmQsIFwiYWxsb3dcIik7XG4gIGFzc2VydEVxdWFscyhhbGxvd2VkLmtpbmQgPT09IFwiYWxsb3dcIiA/IGFsbG93ZWQucmVtYWluaW5nIDogLTEsIDApO1xuXG4gIGNvbnN0IG92ZXJMaW1pdCA9IGRlcHMoe1xuICAgIHJwYzogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGRhdGE6IFt7XG4gICAgICAgIGFsbG93ZWQ6IGZhbHNlLFxuICAgICAgICByZW1haW5pbmc6IDAsXG4gICAgICAgIHJlc2V0X2F0OiBcIjIwMjYtMTAtMjBUMTM6MDA6MDAuMDAwWlwiLFxuICAgICAgfV0sXG4gICAgfSksXG4gIH0pO1xuICBjb25zdCBkZW5pZWQgPSBhd2FpdCBjb25zdW1lUXVvdGEob3ZlckxpbWl0LmRlcHMsIHtcbiAgICBraW5kOiBcImd1ZXN0XCIsXG4gICAga2V5OiBcImd1ZXN0OmhcIixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhkZW5pZWQua2luZCwgXCJkZW55XCIpO1xuICBhc3NlcnRFcXVhbHMoZGVuaWVkLmtpbmQgPT09IFwiZGVueVwiID8gZGVuaWVkLnJlbWFpbmluZyA6IC0xLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHJlZnVzZWQgcmVxdWVzdCBhbnN3ZXJzIDQyOSB3aXRoIHRoZSB3aW5kb3cgdGhlIGNvdW50ZXIgcmVwb3J0ZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHtcbiAgICBycGM6IGFzeW5jICgpID0+ICh7XG4gICAgICBkYXRhOiBbe1xuICAgICAgICBhbGxvd2VkOiBmYWxzZSxcbiAgICAgICAgcmVtYWluaW5nOiAwLFxuICAgICAgICByZXNldF9hdDogXCIyMDI2LTEwLTIwVDEyOjMwOjAwLjAwMFpcIixcbiAgICAgIH1dLFxuICAgIH0pLFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QocG9zdFJlcXVlc3QoKSwgZCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQyOSk7XG4gIGNvbnN0IGJvZHkgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhib2R5LnJlbWFpbmluZywgMCk7XG4gIGFzc2VydEVxdWFscyhib2R5LnJldHJ5QWZ0ZXJTZWNvbmRzLCAxODAwKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGRpYWdub3N0aWNzLnNvbWUoKGVudHJ5KSA9PiBlbnRyeS5ldmVudCA9PT0gXCJhc3Npc3RhbnRfcmF0ZV9saW1pdGVkXCIpLFxuICAgIHRydWUsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBndWVzdCBpcyBjb3VudGVkIHdpdGhvdXQgYW4gYWRkcmVzcyB0aGUgY2FsbGVyIGNhbiBwaWNrXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYXNrZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcnBjOiBhc3luYyAoeyBidWNrZXRLZXkgfSkgPT4ge1xuICAgICAgYXNrZWQucHVzaChidWNrZXRLZXkpO1xuICAgICAgcmV0dXJuIHsgZGF0YTogW3sgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiAxMCB9XSB9O1xuICAgIH0sXG4gIH0pO1xuXG4gIGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7IG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJoZWxsb1wiIH1dIH0sXG4gICAgICB7IFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMTAuMC4wLjEsIDIwMy4wLjExMy45XCIgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7IG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJoZWxsb1wiIH1dIH0sXG4gICAgICB7IFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMTAuMC4wLjIsIDIwMy4wLjExMy45XCIgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG5cbiAgYXNzZXJ0RXF1YWxzKGFza2VkLmxlbmd0aCwgMik7XG4gIGFzc2VydEVxdWFscyhhc2tlZFswXSwgYXNrZWRbMV0sIFwiYSBmb3JnZWQgaGVhZGVyIG11c3Qgbm90IG1vdmUgdGhlIGNhbGxlclwiKTtcbiAgYXNzZXJ0RXF1YWxzKGFza2VkWzBdLnN0YXJ0c1dpdGgoXCJndWVzdDpcIiksIHRydWUpO1xuICBhc3NlcnRFcXVhbHMoYXNrZWRbMF0uaW5jbHVkZXMoXCIyMDMuMC4xMTMuOVwiKSwgZmFsc2UpO1xufSk7XG5cbi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuLy8gRjMgw6LigqzigJ0gd2hhdCBoYXBwZW5zIHdoZW4gdGhlIGxpbWl0ZXIgY2Fubm90IGJlIHRydXN0ZWRcbi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuXG5EZW5vLnRlc3QoXCJhIG1pc3NpbmcgY29uZmlndXJhdGlvbiBmYWlscyBjbG9zZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHsgZW52OiB7fSB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QocG9zdFJlcXVlc3QoKSwgZCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDUwMyk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwcm92aWRlckNhbGxzKCksXG4gICAgMCxcbiAgICBcImEgcHJvdmlkZXIgcmVxdWVzdCB3ZW50IG91dCB3aXRob3V0IGEgbGltaXRlclwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0/LnJlYXNvbiwgXCJtaXNzaW5nX2VudlwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIG1pc3Npbmcgc2VydmljZSByb2xlIGtleSBmYWlscyBjbG9zZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHtcbiAgICBlbnY6IHsgU1VQQUJBU0VfVVJMOiBcImh0dHBzOi8vcHJvamVjdC50ZXN0XCIgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG4gIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXT8ucmVhc29uLCBcIm1pc3NpbmdfZW52XCIpO1xufSk7XG5cbkRlbm8udGVzdChcImFuIFJQQyBlcnJvciBmYWlscyBjbG9zZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHtcbiAgICBycGM6IGFzeW5jICgpID0+ICh7IGVycm9yOiB7IG1lc3NhZ2U6IFwiYm9vbVwiLCBjb2RlOiBcIlAwMDAxXCIgfSB9KSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHBvc3RSZXF1ZXN0KCksIGQpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA1MDMpO1xuICBhc3NlcnRFcXVhbHMocHJvdmlkZXJDYWxscygpLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdPy5yZWFzb24sIFwicnBjX2Vycm9yXCIpO1xufSk7XG5cbkRlbm8udGVzdChcImEgcGVybWlzc2lvbiBmYWlsdXJlIGZhaWxzIGNsb3NlZCBhbmQgaXMgcmVwb3J0ZWQgYXMgc3VjaFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgcHJvdmlkZXJDYWxscywgZGlhZ25vc3RpY3MgfSA9IGRlcHMoe1xuICAgIHJwYzogYXN5bmMgKCkgPT4gKHsgZXJyb3I6IHsgbWVzc2FnZTogXCJkZW5pZWRcIiwgY29kZTogXCI0MjUwMVwiIH0gfSksXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG4gIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXT8ucmVhc29uLCBcInBlcm1pc3Npb25fZGVuaWVkXCIpO1xufSk7XG5cbkRlbm8udGVzdChcImEgaGFuZ2luZyBjb3VudGVyIGZhaWxzIGNsb3NlZCBpbnN0ZWFkIG9mIHdhaXRpbmcgZm9yZXZlclwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgcHJvdmlkZXJDYWxscywgZGlhZ25vc3RpY3MgfSA9IGRlcHMoe1xuICAgIHJwYzogKCkgPT4gbmV3IFByb21pc2UoKCkgPT4ge30pLFxuICAgIHF1b3RhVGltZW91dE1zOiAzMCxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHBvc3RSZXF1ZXN0KCksIGQpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA1MDMpO1xuICBhc3NlcnRFcXVhbHMocHJvdmlkZXJDYWxscygpLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdPy5yZWFzb24sIFwicnBjX3RpbWVvdXRcIik7XG59KTtcblxuRGVuby50ZXN0KFwiYSBtYWxmb3JtZWQgY291bnRlciBhbnN3ZXIgZmFpbHMgY2xvc2VkXCIsIGFzeW5jICgpID0+IHtcbiAgZm9yIChjb25zdCBkYXRhIG9mIFtudWxsLCBbXSwgW3sgYWxsb3dlZDogXCJ5ZXNcIiB9XSwgW3sgYWxsb3dlZDogdHJ1ZSB9XV0pIHtcbiAgICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoeyBycGM6IGFzeW5jICgpID0+ICh7IGRhdGEgfSkgfSk7XG4gICAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHBvc3RSZXF1ZXN0KCksIGQpO1xuICAgIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDUwMyk7XG4gICAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG4gIH1cbn0pO1xuXG5EZW5vLnRlc3QoXCJhIGNhbGxlciB3aXRob3V0IGEgdXNhYmxlIGFkZHJlc3MgaXMgcmVmdXNlZCwgbm90IGNvdW50ZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgcnBjQ2FsbHMgPSAwO1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHtcbiAgICBycGM6IGFzeW5jICgpID0+IHtcbiAgICAgIHJwY0NhbGxzKys7XG4gICAgICByZXR1cm4geyBkYXRhOiBbeyBhbGxvd2VkOiB0cnVlLCByZW1haW5pbmc6IDEgfV0gfTtcbiAgICB9LFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QocG9zdFJlcXVlc3QodW5kZWZpbmVkLCB7fSwgZmFsc2UpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG4gIGFzc2VydEVxdWFscyhycGNDYWxscywgMCk7XG4gIGFzc2VydEVxdWFscyhkaWFnbm9zdGljc1swXT8ucmVhc29uLCBcInVuaWRlbnRpZmllZF9jYWxsZXJcIik7XG59KTtcblxuRGVuby50ZXN0KFwidGhlIGZhaWx1cmUgYW5zd2VyIGlzIGEgc2VydmljZSBlcnJvciwgbm90IGEgcXVvdGEgZXJyb3JcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQgfSA9IGRlcHMoeyBycGM6IGFzeW5jICgpID0+ICh7IGVycm9yOiB7IG1lc3NhZ2U6IFwieFwiIH0gfSkgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkucmVtYWluaW5nLCB1bmRlZmluZWQpO1xuICBhc3NlcnQoU3RyaW5nKGJvZHkuZXJyb3IpLmxlbmd0aCA+IDApO1xuICBhc3NlcnRFcXVhbHMoU3RyaW5nKGJvZHkuZXJyb3IpLnRvTG93ZXJDYXNlKCkuaW5jbHVkZXMoXCJ0b28gbWFueVwiKSwgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSBkaWFnbm9zdGljcyBuZXZlciBjYXJyeSBhbiBhZGRyZXNzLCBhIGtleSBvciBhIG1lc3NhZ2VcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHtcbiAgICBycGM6IGFzeW5jICgpID0+ICh7IGVycm9yOiB7IG1lc3NhZ2U6IFwic2VjcmV0IGRldGFpbHNcIiB9IH0pLFxuICB9KTtcblxuICBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KFxuICAgICAgeyBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwibXkgY2FyZCBudW1iZXIgaXMgNDExMVwiIH1dIH0sXG4gICAgICB7XG4gICAgICAgIFwieC1mb3J3YXJkZWQtZm9yXCI6IFwiMjAzLjAuMTEzLjlcIixcbiAgICAgICAgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgZXlKaGJHY2lPaS50ZXN0XCIsXG4gICAgICB9LFxuICAgICksXG4gICAgZCxcbiAgKTtcblxuICBjb25zdCBzZXJpYWxpc2VkID0gSlNPTi5zdHJpbmdpZnkoZGlhZ25vc3RpY3MpO1xuICBhc3NlcnRFcXVhbHMoc2VyaWFsaXNlZC5pbmNsdWRlcyhcIjIwMy4wLjExMy45XCIpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhzZXJpYWxpc2VkLmluY2x1ZGVzKFwiNDExMVwiKSwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoc2VyaWFsaXNlZC5pbmNsdWRlcyhcImV5SmhiR2NpT2lcIiksIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKHNlcmlhbGlzZWQuaW5jbHVkZXMoXCJzZXJ2aWNlLWtleVwiKSwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoc2VyaWFsaXNlZC5pbmNsdWRlcyhcInNlY3JldC1rZXlcIiksIGZhbHNlKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgY2xpZW50IGlzIG5vdCB0b2xkIHdoaWNoIHByb3ZpZGVyIGZhaWxlZFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgYXNrUHJvdmlkZXI6IGFzeW5jICgpID0+ICh7XG4gICAgICBlcnJvcjogXCJQcm92aWRlciBjb25maWd1cmVkIGZhaWxlZCB3aXRoIDQyOVwiLFxuICAgICAgc3RhdHVzOiA1MDIsXG4gICAgfSksXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAyKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkuZGV0YWlscywgdW5kZWZpbmVkKTtcbiAgYXNzZXJ0RXF1YWxzKFN0cmluZyhib2R5LmVycm9yKS5pbmNsdWRlcyhcIlByb3ZpZGVyXCIpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhTdHJpbmcoYm9keS5lcnJvcikudG9Mb3dlckNhc2UoKS5pbmNsdWRlcyhcImdyb3FcIiksIGZhbHNlKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHN1Y2Nlc3NmdWwgcHJvdmlkZXIgcmVwbHkgcmVjb3JkcyBvbmx5IGl0cyByZXBvcnRlZCB1c2FnZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHJlY29yZGVkOiBBcnJheTx7XG4gICAgcHJvdmlkZXI6IHN0cmluZztcbiAgICBtb2RlbDogc3RyaW5nO1xuICAgIHVzYWdlPzoge1xuICAgICAgcHJvbXB0VG9rZW5zPzogbnVtYmVyO1xuICAgICAgY29tcGxldGlvblRva2Vucz86IG51bWJlcjtcbiAgICAgIHRvdGFsVG9rZW5zPzogbnVtYmVyO1xuICAgIH07XG4gICAgbGF0ZW5jeU1zPzogbnVtYmVyO1xuICB9PiA9IFtdO1xuICBjb25zdCB7IGRlcHM6IGQgfSA9IGRlcHMoe1xuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAoKSA9PiAoe1xuICAgICAgdGV4dDogXCJoZWxsb1wiLFxuICAgICAgdXNhZ2U6IHsgcHJvbXB0VG9rZW5zOiAxMiwgY29tcGxldGlvblRva2VuczogOCwgdG90YWxUb2tlbnM6IDIwIH0sXG4gICAgfSksXG4gICAgcmVjb3JkVXNhZ2U6IGFzeW5jIChwcm92aWRlck5hbWUsIG1vZGVsLCB1c2FnZSwgbGF0ZW5jeU1zKSA9PiB7XG4gICAgICByZWNvcmRlZC5wdXNoKHsgcHJvdmlkZXI6IHByb3ZpZGVyTmFtZSwgbW9kZWwsIHVzYWdlLCBsYXRlbmN5TXMgfSk7XG4gICAgfSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHBvc3RSZXF1ZXN0KCksIGQpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBhc3NlcnRFcXVhbHMocmVjb3JkZWQubGVuZ3RoLCAxKTtcbiAgYXNzZXJ0RXF1YWxzKHJlY29yZGVkWzBdLnByb3ZpZGVyLCBcImNvbmZpZ3VyZWRcIik7XG4gIGFzc2VydEVxdWFscyhyZWNvcmRlZFswXS5tb2RlbCwgXCJ0ZXN0LW1vZGVsXCIpO1xuICBhc3NlcnRFcXVhbHMocmVjb3JkZWRbMF0udXNhZ2UsIHtcbiAgICBwcm9tcHRUb2tlbnM6IDEyLFxuICAgIGNvbXBsZXRpb25Ub2tlbnM6IDgsXG4gICAgdG90YWxUb2tlbnM6IDIwLFxuICB9KTtcbiAgYXNzZXJ0KHR5cGVvZiByZWNvcmRlZFswXS5sYXRlbmN5TXMgPT09IFwibnVtYmVyXCIpO1xuICBhc3NlcnQocmVjb3JkZWRbMF0ubGF0ZW5jeU1zISA+PSAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHVzYWdlIHRlbGVtZXRyeSBmYWlsdXJlIG5ldmVyIGJsb2NrcyB0aGUgYXNzaXN0YW50IGFuc3dlclwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgYXNrUHJvdmlkZXI6IGFzeW5jICgpID0+ICh7IHRleHQ6IFwiaGVsbG9cIiwgdXNhZ2U6IHsgdG90YWxUb2tlbnM6IDIgfSB9KSxcbiAgICByZWNvcmRVc2FnZTogYXN5bmMgKCkgPT4ge1xuICAgICAgdGhyb3cgbmV3IEVycm9yKFwidGVsZW1ldHJ5IG9mZmxpbmVcIik7XG4gICAgfSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHBvc3RSZXF1ZXN0KCksIGQpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBhc3NlcnRFcXVhbHMoKGF3YWl0IHJlc3BvbnNlLmpzb24oKSkudGV4dCwgXCJoZWxsb1wiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHdvcmtpbmcgbGltaXRlciBzdGlsbCBhbnN3ZXJzXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCBwcm92aWRlckNhbGxzIH0gPSBkZXBzKHtcbiAgICBycGM6IGFzeW5jICgpID0+ICh7IGRhdGE6IFt7IGFsbG93ZWQ6IHRydWUsIHJlbWFpbmluZzogMTQgfV0gfSksXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkudGV4dCwgXCJoZWxsb1wiKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMSk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBzZWxlY3RlZCBidXQgbWlzc2luZyBjaGFubmVsIGtleSBuZXZlciBmYWxscyBiYWNrIHRvIGVudmlyb25tZW50IHByb3ZpZGVyc1wiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBmYWxsYmFja1Byb3ZpZGVyTGlzdENhbGxzID0gMDtcbiAgY29uc3QgeyBkZXBzOiBkLCBwcm92aWRlckNhbGxzIH0gPSBkZXBzKHtcbiAgICBsb2FkUnVudGltZUNvbmZpZzogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGVuYWJsZWQ6IHRydWUsXG4gICAgICBwcm92aWRlcjogXCJnZW1pbmlcIixcbiAgICAgIG1vZGVsOiBcIm1cIixcbiAgICAgIGJhc2VfdXJsOiBcIlwiLFxuICAgICAgc3lzdGVtX3Byb21wdDogXCJcIixcbiAgICAgIHRvbmU6IFwiZnJpZW5kbHlcIixcbiAgICAgIG1heF9yZXBseV9jaGFyczogNzAwLFxuICAgICAgZmFsbGJhY2tfcmVwbHk6IFwiXCIsXG4gICAgICB1c2VfY3VzdG9tZXJfa2V5OiB0cnVlLFxuICAgICAgY3VzdG9tZXJfYXBpX2tleTogXCJcIixcbiAgICB9KSxcbiAgICBwcm92aWRlcnM6ICgpID0+IHtcbiAgICAgIGZhbGxiYWNrUHJvdmlkZXJMaXN0Q2FsbHMrKztcbiAgICAgIHJldHVybiBbcHJvdmlkZXIoKV07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG4gIGFzc2VydEVxdWFscyhmYWxsYmFja1Byb3ZpZGVyTGlzdENhbGxzLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJjdXN0b21lciByZXNwb25zZXMgdXNlIG9ubHkgdGhlIHNlbGVjdGVkIGN1c3RvbWVyIGtleVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgbG9hZFJ1bnRpbWVDb25maWc6IGFzeW5jICgpID0+ICh7XG4gICAgICBlbmFibGVkOiB0cnVlLFxuICAgICAgcHJvdmlkZXI6IFwiZ2VtaW5pXCIsXG4gICAgICBtb2RlbDogXCJjdXN0b21lci1tb2RlbFwiLFxuICAgICAgYmFzZV91cmw6IFwiXCIsXG4gICAgICBzeXN0ZW1fcHJvbXB0OiBcIlwiLFxuICAgICAgdG9uZTogXCJmcmllbmRseVwiLFxuICAgICAgbWF4X3JlcGx5X2NoYXJzOiA3MDAsXG4gICAgICBmYWxsYmFja19yZXBseTogXCJcIixcbiAgICAgIHVzZV9jdXN0b21lcl9rZXk6IHRydWUsXG4gICAgICBjdXN0b21lcl9hcGlfa2V5OiBcImN1c3RvbWVyLW9ubHkta2V5XCIsXG4gICAgICB1c2VfYWRtaW5fa2V5OiB0cnVlLFxuICAgICAgYWRtaW5fYXBpX2tleTogXCJhZG1pbi1vbmx5LWtleVwiLFxuICAgIH0pLFxuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAoc2VsZWN0ZWQpID0+IHtcbiAgICAgIGFzc2VydEVxdWFscyhzZWxlY3RlZC5hcGlLZXksIFwiY3VzdG9tZXItb25seS1rZXlcIik7XG4gICAgICByZXR1cm4geyB0ZXh0OiBcImN1c3RvbWVyIGFuc3dlclwiIH07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKChhd2FpdCByZXNwb25zZS5qc29uKCkpLnRleHQsIFwiY3VzdG9tZXIgYW5zd2VyXCIpO1xufSk7XG5cbkRlbm8udGVzdChcImEgc2VsZWN0ZWQgY2hhbm5lbCBrZXkgZG9lcyBub3QgaGFuZCBvZmYgdG8gYW5vdGhlciBwcm92aWRlciBhZnRlciBmYWlsdXJlXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCBwcm92aWRlckNhbGxzIH0gPSBkZXBzKHtcbiAgICBsb2FkUnVudGltZUNvbmZpZzogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGVuYWJsZWQ6IHRydWUsXG4gICAgICBwcm92aWRlcjogXCJnZW1pbmlcIixcbiAgICAgIG1vZGVsOiBcIm1cIixcbiAgICAgIGJhc2VfdXJsOiBcIlwiLFxuICAgICAgc3lzdGVtX3Byb21wdDogXCJcIixcbiAgICAgIHRvbmU6IFwiZnJpZW5kbHlcIixcbiAgICAgIG1heF9yZXBseV9jaGFyczogNzAwLFxuICAgICAgZmFsbGJhY2tfcmVwbHk6IFwiXCIsXG4gICAgICB1c2VfY3VzdG9tZXJfa2V5OiB0cnVlLFxuICAgICAgY3VzdG9tZXJfYXBpX2tleTogXCJzZWxlY3RlZC1rZXlcIixcbiAgICB9KSxcbiAgICBhc2tQcm92aWRlcjogYXN5bmMgKHNlbGVjdGVkKSA9PiB7XG4gICAgICBhc3NlcnRFcXVhbHMoc2VsZWN0ZWQuYXBpS2V5LCBcInNlbGVjdGVkLWtleVwiKTtcbiAgICAgIHJldHVybiB7IGVycm9yOiBcImludmFsaWQga2V5XCIsIHN0YXR1czogNDAxIH07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAyKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvdmlkZXIga2V5IHRlc3QgcmVxdWlyZXMgc2V0dGluZ3MgcGVybWlzc2lvbiBhbmQgbmV2ZXIgcmV0dXJucyBwcm92aWRlciB0ZXh0XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkIH0gPSBkZXBzKHtcbiAgICBhdXRob3JpemVBZG1pblRlc3Q6IGFzeW5jICgpID0+IHRydWUsXG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInN0YWZmLXVzZXItMVwiIH0pLFxuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAocHJvdmlkZXIsIG1lc3NhZ2VzKSA9PiB7XG4gICAgICBhc3NlcnRFcXVhbHMocHJvdmlkZXIuYXBpS2V5LCBcIm9uZS10aW1lLWtleVwiKTtcbiAgICAgIGFzc2VydEVxdWFscyhtZXNzYWdlcywgW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiUmVwbHkgd2l0aCBPSy5cIiB9XSk7XG4gICAgICByZXR1cm4geyB0ZXh0OiBcIk9LLCB0aGUgaGlkZGVuIHRlc3QgcmVzcG9uc2VcIiB9O1xuICAgIH0sXG4gIH0pO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3Qoe1xuICAgICAgYWN0aW9uOiBcInRlc3RfcHJvdmlkZXJfa2V5XCIsXG4gICAgICBwcm92aWRlcjogXCJnZW1pbmlcIixcbiAgICAgIG1vZGVsOiBcInRlc3QtbW9kZWxcIixcbiAgICAgIGFwaUtleTogXCJvbmUtdGltZS1rZXlcIixcbiAgICB9LCB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKGF3YWl0IHJlc3BvbnNlLmpzb24oKSwge1xuICAgIG9rOiB0cnVlLFxuICAgIHByb3ZpZGVyOiBcImdlbWluaVwiLFxuICAgIG1vZGVsOiBcInRlc3QtbW9kZWxcIixcbiAgfSk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvdmlkZXIga2V5IHRlc3QgaXMgcmVmdXNlZCB3aXRob3V0IHNldHRpbmdzIHBlcm1pc3Npb25cIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoe1xuICAgIGF1dGhvcml6ZUFkbWluVGVzdDogYXN5bmMgKCkgPT4gZmFsc2UsXG4gIH0pO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3Qoe1xuICAgICAgYWN0aW9uOiBcInRlc3RfcHJvdmlkZXJfa2V5XCIsXG4gICAgICBwcm92aWRlcjogXCJnZW1pbmlcIixcbiAgICAgIG1vZGVsOiBcIm1cIixcbiAgICAgIGFwaUtleTogXCJzZWNyZXRcIixcbiAgICB9LCB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAxKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYWRtaW4gdG9vbCB0ZXN0IHJlcXVpcmVzIGEgcmVhbCBuYXRpdmUgY2FsbCB3aXRob3V0IGV4ZWN1dGluZyBidXNpbmVzcyB0b29sc1wiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBjYWxscyA9IDA7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgYXV0aG9yaXplQWRtaW5UZXN0OiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIHJlc29sdmVVc2VyOiBhc3luYyAoKSA9PiAoeyBpZDogXCJzdGFmZi11c2VyLTFcIiB9KSxcbiAgICBhc2tQcm92aWRlclRvb2xzOiBhc3luYyAoc2VsZWN0ZWQsIG1lc3NhZ2VzLCB0b29scywgY2hvaWNlLCBtYXhUb2tlbnMpID0+IHtcbiAgICAgIGNhbGxzKys7XG4gICAgICBhc3NlcnRFcXVhbHMoc2VsZWN0ZWQuYXBpS2V5LCBcIm9uZS10aW1lLWtleVwiKTtcbiAgICAgIGFzc2VydEVxdWFscyhtZXNzYWdlcy5sZW5ndGgsIDEpO1xuICAgICAgYXNzZXJ0RXF1YWxzKHRvb2xzLm1hcCgodG9vbCkgPT4gdG9vbC5uYW1lKSwgW1wiZGlhZ25vc3RpY19waW5nXCJdKTtcbiAgICAgIGFzc2VydEVxdWFscyhjaG9pY2UsIFwiYXV0b1wiKTtcbiAgICAgIGFzc2VydEVxdWFscyhtYXhUb2tlbnMsIDY0KTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGNhbGxzOiBbeyBpZDogXCJ0ZXN0LTFcIiwgbmFtZTogXCJkaWFnbm9zdGljX3BpbmdcIiwgYXJndW1lbnRzOiBcInt9XCIgfV0sXG4gICAgICAgIHVzYWdlOiB7IHByb21wdFRva2VuczogNSwgY29tcGxldGlvblRva2VuczogMiB9LFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFjdGlvbjogXCJ0ZXN0X2FkbWluX3Rvb2xfY2FsbGluZ1wiLFxuICAgICAgY2hhbm5lbDogXCJjdXN0b21lclwiLFxuICAgICAgcHJvdmlkZXI6IFwib3BlbnJvdXRlclwiLFxuICAgICAgbW9kZWw6IFwiZ2VtaW5pLTMtZmxhc2hcIixcbiAgICAgIGFwaUtleTogXCJvbmUtdGltZS1rZXlcIixcbiAgICB9LCB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSksXG4gICAgZCxcbiAgKTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcmVzcG9uc2UuanNvbigpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm9rLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdXBwb3J0c05hdGl2ZVRvb2xzLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5tb2RlbCwgXCJnb29nbGUvZ2VtaW5pLTMtZmxhc2hcIik7XG4gIGFzc2VydEVxdWFscyh0eXBlb2YgcmVzdWx0LmxhdGVuY3lNcywgXCJudW1iZXJcIik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuYXBpS2V5LCB1bmRlZmluZWQpO1xuICBhc3NlcnRFcXVhbHMoY2FsbHMsIDEpO1xufSk7XG5cbkRlbm8udGVzdChcImFkbWluIHRvb2wgdGVzdCByZXBvcnRzIHRleHQtb25seSBtb2RlbHMgYW5kIHJlZnVzZXMgdW5hdXRob3JpemVkIGNhbGxlcnNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgY2FsbHMgPSAwO1xuICBjb25zdCB7IGRlcHM6IGQgfSA9IGRlcHMoe1xuICAgIGF1dGhvcml6ZUFkbWluVGVzdDogYXN5bmMgKCkgPT4gdHJ1ZSxcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwic3RhZmYtdXNlci0xXCIgfSksXG4gICAgYXNrUHJvdmlkZXJUb29sczogYXN5bmMgKCkgPT4ge1xuICAgICAgY2FsbHMrKztcbiAgICAgIHJldHVybiB7IHRleHQ6IFwiSSBjYW4gZG8gdGhhdC5cIiB9O1xuICAgIH0sXG4gIH0pO1xuICBjb25zdCByZXF1ZXN0ID0gKCkgPT5cbiAgICBwb3N0UmVxdWVzdCh7XG4gICAgICBhY3Rpb246IFwidGVzdF9hZG1pbl90b29sX2NhbGxpbmdcIixcbiAgICAgIHByb3ZpZGVyOiBcImdlbWluaVwiLFxuICAgICAgbW9kZWw6IFwidGVzdC1tb2RlbFwiLFxuICAgICAgYXBpS2V5OiBcIm9uZS10aW1lLWtleVwiLFxuICAgIH0sIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHJlcXVlc3QoKSwgZCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhcbiAgICAoYXdhaXQgcmVzcG9uc2UuanNvbigpKS5lcnJvcixcbiAgICBcIm5hdGl2ZV90b29sX2NhbGxpbmdfdW5hdmFpbGFibGVcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzLCAxKTtcbiAgY29uc3QgZGVuaWVkID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICByZXF1ZXN0KCksXG4gICAgZGVwcyh7XG4gICAgICBhdXRob3JpemVBZG1pblRlc3Q6IGFzeW5jICgpID0+IGZhbHNlLFxuICAgICAgYXNrUHJvdmlkZXJUb29sczogYXN5bmMgKCkgPT4ge1xuICAgICAgICBjYWxscysrO1xuICAgICAgICByZXR1cm4geyB0ZXh0OiBcInVucmVhY2hhYmxlXCIgfTtcbiAgICAgIH0sXG4gICAgfSkuZGVwcyxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKGRlbmllZC5zdGF0dXMsIDQwMSk7XG4gIGFzc2VydEVxdWFscyhjYWxscywgMSk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvdmlkZXIgZGlhZ25vc3RpY3MgZmFpbCBjbG9zZWQgYmVmb3JlIGEgcGFpZCBjYWxsIHdoZW4gcXVvdGEgaXMgZGVuaWVkXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGNhbGxzID0gMDtcbiAgY29uc3QgeyBkZXBzOiBkIH0gPSBkZXBzKHtcbiAgICBhdXRob3JpemVBZG1pblRlc3Q6IGFzeW5jICgpID0+IHRydWUsXG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInN0YWZmLXVzZXItMVwiIH0pLFxuICAgIHJwYzogYXN5bmMgKCkgPT4gKHsgZGF0YTogW3sgYWxsb3dlZDogZmFsc2UsIHJlbWFpbmluZzogMCB9XSB9KSxcbiAgICBhc2tQcm92aWRlclRvb2xzOiBhc3luYyAoKSA9PiB7XG4gICAgICBjYWxscysrO1xuICAgICAgcmV0dXJuIHsgdGV4dDogXCJ1bnJlYWNoYWJsZVwiIH07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdCh7XG4gICAgICBhY3Rpb246IFwidGVzdF9hZG1pbl90b29sX2NhbGxpbmdcIixcbiAgICAgIHByb3ZpZGVyOiBcImdlbWluaVwiLFxuICAgICAgbW9kZWw6IFwidGVzdC1tb2RlbFwiLFxuICAgICAgYXBpS2V5OiBcIm9uZS10aW1lLWtleVwiLFxuICAgIH0sIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9KSxcbiAgICBkLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA0MjkpO1xuICBhc3NlcnRFcXVhbHMoY2FsbHMsIDApO1xufSk7XG5cbkRlbm8udGVzdChcInRvb2wgZGlhZ25vc3RpYyBsYWJlbHMgcHJvdmlkZXIgcmVqZWN0aW9uIHdpdGhvdXQgZXhwb3NpbmcgcmVzcG9uc2UgdGV4dFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgYXV0aG9yaXplQWRtaW5UZXN0OiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIHJlc29sdmVVc2VyOiBhc3luYyAoKSA9PiAoeyBpZDogXCJzdGFmZi11c2VyLTFcIiB9KSxcbiAgICBhc2tQcm92aWRlclRvb2xzOiBhc3luYyAoKSA9PiB7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJwcm92aWRlcl9odHRwXzQwMFwiKTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFjdGlvbjogXCJ0ZXN0X2FkbWluX3Rvb2xfY2FsbGluZ1wiLFxuICAgICAgcHJvdmlkZXI6IFwiZ2VtaW5pXCIsXG4gICAgICBtb2RlbDogXCJ0ZXN0LW1vZGVsXCIsXG4gICAgICBhcGlLZXk6IFwib25lLXRpbWUta2V5XCIsXG4gICAgfSwgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0pLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDUwMik7XG4gIGNvbnN0IGJvZHkgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhib2R5Lm9rLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhib2R5LmVycm9yLCBcInByb3ZpZGVyX3NldHRpbmdzX3JlamVjdGVkXCIpO1xuICBhc3NlcnRFcXVhbHMoYm9keS5lcnJvckNvZGUsIFwicHJvdmlkZXJfc2V0dGluZ3NfcmVqZWN0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhcbiAgICByZXNwb25zZS5oZWFkZXJzLmdldChcIngtY29ycmVsYXRpb24taWRcIiksXG4gICAgYm9keS5jb3JyZWxhdGlvbklkLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImVhcmx5IHJlcXVlc3QgcmVqZWN0aW9uIGhhcyBzYWZlIGNvZGUgYW5kIGNvcnJlbGF0aW9uIHRlbGVtZXRyeVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgZGlhZ25vc3RpY3MgfSA9IGRlcHMoKTtcbiAgY29uc3QgcHJpdmF0ZVZhbHVlID0gXCJQUklWQVRFX0lOVkFMSURfUkVRVUVTVF9NQVJLRVJcIjtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIG1lc3NhZ2VzOiBbe1xuICAgICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgICAgY29udGVudDogXCJcIixcbiAgICAgICAgdW5yZWNvZ25pemVkOiBwcml2YXRlVmFsdWUsXG4gICAgICB9XSxcbiAgICAgIGFzc2lzdGFudE1vZGU6IFwiYWRtaW5fYWdlbnRcIixcbiAgICAgIGRpYWdub3N0aWNNb2RlOiB0cnVlLFxuICAgIH0pLFxuICAgIGQsXG4gICk7XG4gIGNvbnN0IGJvZHkgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMCk7XG4gIGFzc2VydEVxdWFscyhib2R5LmVycm9yQ29kZSwgXCJpbnZhbGlkX21lc3NhZ2Vfc2hhcGVfb3Jfc2l6ZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLmhlYWRlcnMuZ2V0KFwieC1jb3JyZWxhdGlvbi1pZFwiKSwgYm9keS5jb3JyZWxhdGlvbklkKTtcbiAgYXNzZXJ0RXF1YWxzKHR5cGVvZiBib2R5LmNvcnJlbGF0aW9uSWQsIFwic3RyaW5nXCIpO1xuICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3MubGVuZ3RoLCAxKTtcbiAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLmV2ZW50LCBcImFzc2lzdGFudF9yZXF1ZXN0X3JlamVjdGVkXCIpO1xuICBhc3NlcnRFcXVhbHMoZGlhZ25vc3RpY3NbMF0uY29ycmVsYXRpb25JZCwgYm9keS5jb3JyZWxhdGlvbklkKTtcbiAgYXNzZXJ0RXF1YWxzKGRpYWdub3N0aWNzWzBdLnN0YXR1cywgNDAwKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGRpYWdub3N0aWNzWzBdLnByb3ZpZGVyRmFpbHVyZSxcbiAgICBcImludmFsaWRfbWVzc2FnZV9zaGFwZV9vcl9zaXplXCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShkaWFnbm9zdGljcykuaW5jbHVkZXMocHJpdmF0ZVZhbHVlKSwgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcImNhcGFiaWxpdHkgcmVnaXN0cnkgaXMgYXZhaWxhYmxlIG9ubHkgdG8gc2V0dGluZ3MgYWRtaW5pc3RyYXRvcnNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBkZW5pZWQgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHsgYWN0aW9uOiBcImxpc3RfYWRtaW5fY2FwYWJpbGl0aWVzXCIgfSwge1xuICAgICAgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIixcbiAgICB9KSxcbiAgICBkZXBzKHsgYXV0aG9yaXplQWRtaW5UZXN0OiBhc3luYyAoKSA9PiBmYWxzZSB9KS5kZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMoZGVuaWVkLnN0YXR1cywgNDAxKTtcblxuICBjb25zdCBhbGxvd2VkID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdCh7IGFjdGlvbjogXCJsaXN0X2FkbWluX2NhcGFiaWxpdGllc1wiIH0sIHtcbiAgICAgIGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIsXG4gICAgfSksXG4gICAgZGVwcyh7IGF1dGhvcml6ZUFkbWluVGVzdDogYXN5bmMgKCkgPT4gdHJ1ZSB9KS5kZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMoYWxsb3dlZC5zdGF0dXMsIDIwMCk7XG4gIGNvbnN0IGRhdGEgPSBhd2FpdCBhbGxvd2VkLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGRhdGEudG90YWwsIGRhdGEuY2FwYWJpbGl0aWVzLmxlbmd0aCk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBkYXRhLmNhcGFiaWxpdGllcy5zb21lKChpdGVtOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPikgPT5cbiAgICAgIGl0ZW0ubmFtZSA9PT0gXCJnZXRfcHJvZHVjdF9zdG9ja1wiXG4gICAgKSxcbiAgICB0cnVlLFxuICApO1xuICBhc3NlcnRFcXVhbHMoZGF0YS5jb25maXJtYXRpb25HYXRlZCA+IDAsIHRydWUpO1xuICBjb25zdCB0YXJnZXRlZERyYWZ0ID0gZGF0YS5jYXBhYmlsaXRpZXMuZmluZCgoXG4gICAgaXRlbTogUmVjb3JkPHN0cmluZywgdW5rbm93bj4sXG4gICkgPT4gaXRlbS5uYW1lID09PSBcInByZXBhcmVfdGFyZ2V0ZWRfY2FtcGFpZ25fZHJhZnRcIik7XG4gIGNvbnN0IHVudGFyZ2V0ZWREcmFmdCA9IGRhdGEuY2FwYWJpbGl0aWVzLmZpbmQoKFxuICAgIGl0ZW06IFJlY29yZDxzdHJpbmcsIHVua25vd24+LFxuICApID0+IGl0ZW0ubmFtZSA9PT0gXCJwcmVwYXJlX2NhbXBhaWduX2RyYWZ0XCIpO1xuICBhc3NlcnRFcXVhbHModGFyZ2V0ZWREcmFmdC5hZGRpdGlvbmFsUGVybWlzc2lvbnMsIFtcbiAgICBcIm1hcmtldGluZy5hdWRpZW5jZS5yZWFkXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHModW50YXJnZXRlZERyYWZ0LmFkZGl0aW9uYWxQZXJtaXNzaW9ucywgW10pO1xufSk7XG5cbkRlbm8udGVzdChcImV2YWx1YXRpb24gZml4dHVyZXMgYXJlIHNldHRpbmdzLWdhdGVkIGFuZCBleHBsaWNpdGx5IG1hcmtlZCBub24tbGl2ZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZGVuaWVkRGVwcywgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgYXV0aG9yaXplQWRtaW5UZXN0OiBhc3luYyAoKSA9PiBmYWxzZSxcbiAgfSk7XG4gIGNvbnN0IGRlbmllZCA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoeyBhY3Rpb246IFwibGlzdF9hZG1pbl9ldmFsdWF0aW9uX2Nhc2VzXCIgfSwge1xuICAgICAgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIixcbiAgICB9KSxcbiAgICBkZW5pZWREZXBzLFxuICApO1xuICBhc3NlcnRFcXVhbHMoZGVuaWVkLnN0YXR1cywgNDAxKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG5cbiAgY29uc3QgeyBkZXBzOiBhbGxvd2VkRGVwcywgcHJvdmlkZXJDYWxsczogYWxsb3dlZFByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoe1xuICAgIGF1dGhvcml6ZUFkbWluVGVzdDogYXN5bmMgKCkgPT4gdHJ1ZSxcbiAgfSk7XG4gIGNvbnN0IGFsbG93ZWQgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHsgYWN0aW9uOiBcImxpc3RfYWRtaW5fZXZhbHVhdGlvbl9jYXNlc1wiIH0sIHtcbiAgICAgIGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIsXG4gICAgfSksXG4gICAgYWxsb3dlZERlcHMsXG4gICk7XG4gIGFzc2VydEVxdWFscyhhbGxvd2VkLnN0YXR1cywgMjAwKTtcbiAgY29uc3QgcGF5bG9hZCA9IGF3YWl0IGFsbG93ZWQuanNvbigpO1xuICBhc3NlcnQocGF5bG9hZC5jb3VudCA+PSAyMDApO1xuICBhc3NlcnRFcXVhbHMocGF5bG9hZC5jb3VudCwgcGF5bG9hZC5jYXNlcy5sZW5ndGgpO1xuICBhc3NlcnRFcXVhbHMocGF5bG9hZC5zb3VyY2UsIFwiZml4dHVyZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKHBheWxvYWQubGl2ZU1vZGVsRXZhbHVhdGVkLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhwYXlsb2FkLmxpdmVEYXRhYmFzZUV2YWx1YXRlZCwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoYWxsb3dlZFByb3ZpZGVyQ2FsbHMoKSwgMCk7XG5cbiAgY29uc3QgdmFsaWRhdGlvbiA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3Qoe1xuICAgICAgYWN0aW9uOiBcInZhbGlkYXRlX2FkbWluX2V2YWx1YXRpb25fY2FzZVwiLFxuICAgICAgY2FzZUlkOiBcInNhbGVzX3RoZW5fc3RvY2tfMVwiLFxuICAgIH0sIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9KSxcbiAgICBhbGxvd2VkRGVwcyxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHZhbGlkYXRpb24uc3RhdHVzLCAyMDApO1xuICBjb25zdCB2YWxpZGF0aW9uUmVzdWx0ID0gYXdhaXQgdmFsaWRhdGlvbi5qc29uKCk7XG4gIGFzc2VydEVxdWFscyh2YWxpZGF0aW9uUmVzdWx0LnZhbGlkLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHZhbGlkYXRpb25SZXN1bHQubW9kZSwgXCJmaXh0dXJlX3ZhbGlkYXRpb25cIik7XG4gIGFzc2VydEVxdWFscyh2YWxpZGF0aW9uUmVzdWx0LmxpdmVNb2RlbEV2YWx1YXRlZCwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHModmFsaWRhdGlvblJlc3VsdC5jaGVja3MubGVuZ3RoLCA0KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHNpZ25lZC1pbiBjdXN0b21lciBpcyBjb3VudGVkIHVuZGVyIHRoZWlyIGlkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYXNrZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInVzZXItMTIzXCIgfSksXG4gICAgcnBjOiBhc3luYyAoeyBidWNrZXRLZXkgfSkgPT4ge1xuICAgICAgYXNrZWQucHVzaChidWNrZXRLZXkpO1xuICAgICAgcmV0dXJuIHsgZGF0YTogW3sgYWxsb3dlZDogdHJ1ZSwgcmVtYWluaW5nOiA1OSB9XSB9O1xuICAgIH0sXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdChcbiAgICAgIHsgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcImhlbGxvXCIgfV0gfSxcbiAgICAgIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9LFxuICAgICksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKGFza2VkLCBbXCJ1c2VyOnVzZXItMTIzXCJdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHRva2VuIHRoYXQgaXMgcHJlc2VudCBidXQgbm90IHZhbGlkIGlzIHJlZnVzZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoe1xuICAgIHJlc29sdmVVc2VyOiBhc3luYyAoKSA9PiBudWxsLFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7IG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJoZWxsb1wiIH1dIH0sXG4gICAgICB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMSk7XG4gIGFzc2VydEVxdWFscyhwcm92aWRlckNhbGxzKCksIDApO1xufSk7XG5cbkRlbm8udGVzdChcImFkbWluIGNoYXQgbW9kZSByZXF1aXJlcyBhbiBhdXRoZW50aWNhdGVkIHNlc3Npb25cIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoKTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFzc2lzdGFudE1vZGU6IFwiYWRtaW5fY2hhdFwiLFxuICAgICAgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcImhlbGxvXCIgfV0sXG4gICAgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAxKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwibGl2ZSBkaWFnbm9zdGljcyByZXF1aXJlIHNldHRpbmdzIHBlcm1pc3Npb24gYmVmb3JlIGluZmVyZW5jZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInN0YWZmLTEyM1wiIH0pLFxuICAgIGF1dGhvcml6ZUFkbWluQXNzaXN0YW50OiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIGF1dGhvcml6ZUFkbWluVGVzdDogYXN5bmMgKCkgPT4gZmFsc2UsXG4gICAgZW52OiB7XG4gICAgICBBSV9GUkVFX09OTFk6IFwidHJ1ZVwiLFxuICAgICAgU1VQQUJBU0VfVVJMOiBcImh0dHBzOi8vcHJvamVjdC50ZXN0XCIsXG4gICAgICBTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZOiBcInNlcnZpY2Uta2V5XCIsXG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdCh7XG4gICAgICBhc3Npc3RhbnRNb2RlOiBcImFkbWluX2FnZW50XCIsXG4gICAgICBkaWFnbm9zdGljTW9kZTogdHJ1ZSxcbiAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9io2K3YqyDYudmGINij2YXYsdmK2YPYp9mG2YhcIiB9XSxcbiAgICB9LCB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNDAzKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIChhd2FpdCByZXNwb25zZS5qc29uKCkpLmVycm9yQ29kZSxcbiAgICBcImRpYWdub3N0aWNfcGVybWlzc2lvbl9kZW5pZWRcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwibGl2ZSBkaWFnbm9zdGljcyByZWZ1c2UgaW5mZXJlbmNlIHdoZW4gZnJlZS1vbmx5IHJvdXRpbmcgaXMgb2ZmXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCBwcm92aWRlckNhbGxzIH0gPSBkZXBzKHtcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwic3RhZmYtMTIzXCIgfSksXG4gICAgYXV0aG9yaXplQWRtaW5Bc3Npc3RhbnQ6IGFzeW5jICgpID0+IHRydWUsXG4gICAgYXV0aG9yaXplQWRtaW5UZXN0OiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIGVudjoge1xuICAgICAgQUlfRlJFRV9PTkxZOiBcImZhbHNlXCIsXG4gICAgICBTVVBBQkFTRV9VUkw6IFwiaHR0cHM6Ly9wcm9qZWN0LnRlc3RcIixcbiAgICAgIFNVUEFCQVNFX1NFUlZJQ0VfUk9MRV9LRVk6IFwic2VydmljZS1rZXlcIixcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFzc2lzdGFudE1vZGU6IFwiYWRtaW5fYWdlbnRcIixcbiAgICAgIGRpYWdub3N0aWNNb2RlOiB0cnVlLFxuICAgICAgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcItin2KjYrdirINi52YYg2KPZhdix2YrZg9in2YbZiFwiIH1dLFxuICAgIH0sIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9KSxcbiAgICBkLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA1MDMpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgKGF3YWl0IHJlc3BvbnNlLmpzb24oKSkuZXJyb3JDb2RlLFxuICAgIFwiZnJlZV9pbmZlcmVuY2Vfb25seV9ub3RfZW5mb3JjZWRcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYWRtaW4gaW5mZXJlbmNlIGZhaWxzIGNsb3NlZCB3aXRob3V0IGEgZHVyYWJsZSByb3V0ZS1zcGVjaWZpYyBwb2xpY3kgYWNrbm93bGVkZ21lbnRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoe1xuICAgIHJlc29sdmVVc2VyOiBhc3luYyAoKSA9PiAoeyBpZDogXCJzdGFmZi10ZXN0XCIgfSksXG4gICAgYXV0aG9yaXplQWRtaW5Bc3Npc3RhbnQ6IGFzeW5jICgpID0+IHRydWUsXG4gICAgYXV0aG9yaXplQWRtaW5UZXN0OiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIGlzQnVzaW5lc3NQcm92aWRlclBvbGljeUFwcHJvdmVkOiBhc3luYyAoKSA9PiBmYWxzZSxcbiAgICBwcm92aWRlcnM6ICgpID0+IFt7XG4gICAgICAuLi5wcm92aWRlcigpLFxuICAgICAgbmFtZTogXCJvcGVucm91dGVyXCIsXG4gICAgICBtb2RlbDogXCJ0ZXN0L21vZGVsOmZyZWVcIixcbiAgICB9XSxcbiAgICBlbnY6IHtcbiAgICAgIEFJX0ZSRUVfT05MWTogXCJ0cnVlXCIsXG4gICAgICBPUEVOUk9VVEVSX0ZSRUVfREFUQV9VU0VfQUNLTk9XTEVER0VEOiBcInRydWVcIixcbiAgICAgIE9QRU5ST1VURVJfRlJFRV9CVVNJTkVTU19EQVRBX1VTRV9BQ0tOT1dMRURHRUQ6IFwidHJ1ZVwiLFxuICAgICAgU1VQQUJBU0VfVVJMOiBcImh0dHBzOi8vcHJvamVjdC50ZXN0XCIsXG4gICAgICBTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZOiBcInNlcnZpY2Uta2V5XCIsXG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdCh7XG4gICAgICBhc3Npc3RhbnRNb2RlOiBcImFkbWluX2FnZW50XCIsXG4gICAgICBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiU3VtbWFyaXplIHNhbGVzXCIgfV0sXG4gICAgfSwgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0pLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDUwMyk7XG4gIGFzc2VydEVxdWFscyhwcm92aWRlckNhbGxzKCksIDApO1xufSk7XG5cbkRlbm8udGVzdChcInN5bnRoZXRpYyBkaWFnbm9zdGljcyB1c2UgYSBmaXhlZCBwcm9tcHQgYW5kIG9ubHkgaW4tbWVtb3J5IGZpeHR1cmUgdG9vbHNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgbW9kZWxSZXF1ZXN0cyA9IDA7XG4gIGNvbnN0IG1vZGVsSW5wdXRzOiBzdHJpbmdbXSA9IFtdO1xuICBjb25zdCB0b29sU2V0czogc3RyaW5nW11bXSA9IFtdO1xuICBjb25zdCBycGNOYW1lczogc3RyaW5nW10gPSBbXTtcbiAgY29uc3QgcHJpdmF0ZU1hcmtlciA9IFwiUFJJVkFURV9PV05FUl9DT05URVhUX1NFTlRJTkVMXCI7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInN0YWZmLXRlc3RcIiB9KSxcbiAgICBhdXRob3JpemVBZG1pbkFzc2lzdGFudDogYXN5bmMgKCkgPT4gdHJ1ZSxcbiAgICBhdXRob3JpemVBZG1pblRlc3Q6IGFzeW5jICgpID0+IHRydWUsXG4gICAgaXNTeW50aGV0aWNQcm92aWRlclBvbGljeUFwcHJvdmVkOiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIHByb3ZpZGVyczogKCkgPT4gW3tcbiAgICAgIC4uLnByb3ZpZGVyKCksXG4gICAgICBuYW1lOiBcIm9wZW5yb3V0ZXJcIixcbiAgICAgIG1vZGVsOiBcIm52aWRpYS9uZW1vdHJvbi0zLjUtbGlnaHRuaW5nOmZyZWVcIixcbiAgICB9XSxcbiAgICBlbnY6IHtcbiAgICAgIEFJX0ZSRUVfT05MWTogXCJ0cnVlXCIsXG4gICAgICBPUEVOUk9VVEVSX0ZSRUVfREFUQV9VU0VfQUNLTk9XTEVER0VEOiBcInRydWVcIixcbiAgICAgIFNVUEFCQVNFX1VSTDogXCJodHRwczovL3Byb2plY3QudGVzdFwiLFxuICAgICAgU1VQQUJBU0VfU0VSVklDRV9ST0xFX0tFWTogXCJzZXJ2aWNlLWtleVwiLFxuICAgIH0sXG4gICAgcnBjOiBhc3luYyAoaW5wdXQpID0+IHtcbiAgICAgIHJwY05hbWVzLnB1c2goaW5wdXQuYnVja2V0S2V5KTtcbiAgICAgIHJldHVybiB7IGRhdGE6IFt7IGFsbG93ZWQ6IHRydWUsIHJlbWFpbmluZzogNSB9XSB9O1xuICAgIH0sXG4gICAgYXNrUHJvdmlkZXJUb29sczogYXN5bmMgKF9yb3V0ZSwgbWVzc2FnZXMsIHRvb2xzKSA9PiB7XG4gICAgICBtb2RlbFJlcXVlc3RzKys7XG4gICAgICBtb2RlbElucHV0cy5wdXNoKEpTT04uc3RyaW5naWZ5KG1lc3NhZ2VzKSk7XG4gICAgICB0b29sU2V0cy5wdXNoKHRvb2xzLm1hcCgodG9vbCkgPT4gdG9vbC5uYW1lKSk7XG4gICAgICBpZiAobW9kZWxSZXF1ZXN0cyA9PT0gMSkge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwic3ludGhldGljLXNlYXJjaFwiLFxuICAgICAgICAgICAgbmFtZTogXCJzeW50aGV0aWNfc2VhcmNoX3Byb2R1Y3RzXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgcXVlcnk6IFwiU2FmZnJvbiBMYXR0ZVwiIH0pLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgaWYgKG1vZGVsUmVxdWVzdHMgPT09IDIpIHtcbiAgICAgICAgY29uc3QgcHJvZHVjdElkID0gXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIjtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW1xuICAgICAgICAgICAge1xuICAgICAgICAgICAgICBpZDogXCJzeW50aGV0aWMtc2FsZXNcIixcbiAgICAgICAgICAgICAgbmFtZTogXCJzeW50aGV0aWNfZ2V0X3NhbGVzXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgICAgICAgIHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICAgICAgICAgICAgICBwZXJpb2Q6IFwiMjAyNi0xMVwiLFxuICAgICAgICAgICAgICB9KSxcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgICB7XG4gICAgICAgICAgICAgIGlkOiBcInN5bnRoZXRpYy1pbnZlbnRvcnlcIixcbiAgICAgICAgICAgICAgbmFtZTogXCJzeW50aGV0aWNfZ2V0X2ludmVudG9yeVwiLFxuICAgICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgcHJvZHVjdF9pZDogcHJvZHVjdElkIH0pLFxuICAgICAgICAgICAgfSxcbiAgICAgICAgICAgIHtcbiAgICAgICAgICAgICAgaWQ6IFwic3ludGhldGljLWJyYW5jaGVzXCIsXG4gICAgICAgICAgICAgIG5hbWU6IFwic3ludGhldGljX2NvbXBhcmVfYnJhbmNoZXNcIixcbiAgICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgICB9LFxuICAgICAgICAgIF0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICByZXR1cm4ge1xuICAgICAgICB0ZXh0OlxuICAgICAgICAgIFwiU3ludGhldGljIGV2aWRlbmNlOiBSaXlhZGggc29sZCA1MiB1bml0cyBhbmQgaGFzIDggb24gaGFuZDsgSmVkZGFoIHNvbGQgMTkgYW5kIGhhcyA0MS4gUmV2aWV3IFJpeWFkaCByZXBsZW5pc2htZW50IGZpcnN0LlwiLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFzc2lzdGFudE1vZGU6IFwiYWRtaW5fYWdlbnRcIixcbiAgICAgIGRpYWdub3N0aWNNb2RlOiB0cnVlLFxuICAgICAgc3ludGhldGljRGlhZ25vc3RpYzogdHJ1ZSxcbiAgICAgIHN5bnRoZXRpY1NjZW5hcmlvOiBcImNyb3NzX2RvbWFpblwiLFxuICAgICAgbWVzc2FnZXM6IFtcbiAgICAgICAgeyByb2xlOiBcImFzc2lzdGFudFwiLCBjb250ZW50OiBwcml2YXRlTWFya2VyIH0sXG4gICAgICAgIHsgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IHByaXZhdGVNYXJrZXIgfSxcbiAgICAgIF0sXG4gICAgfSwgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0pLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGNvbnN0IGJvZHkgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhib2R5LnRleHQuaW5jbHVkZXMoXCI1MiB1bml0c1wiKSwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhib2R5LnRhc2suZGlhZ25vc3RpY3MuZGF0YU1vZGUsIFwic3ludGhldGljX29ubHlcIik7XG4gIGFzc2VydEVxdWFscyhtb2RlbFJlcXVlc3RzLCAzKTtcbiAgYXNzZXJ0RXF1YWxzKHJwY05hbWVzLmxlbmd0aCwgMSk7IC8vIE9ubHkgdGhlIHNoYXJlZCByYXRlLWxpbWl0IGNvdW50ZXIuXG4gIGFzc2VydEVxdWFscyhtb2RlbElucHV0cy5qb2luKFwiXFxuXCIpLmluY2x1ZGVzKHByaXZhdGVNYXJrZXIpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBtb2RlbElucHV0cy5qb2luKFwiXFxuXCIpLmluY2x1ZGVzKFwiU3ludGhldGljIFNhZmZyb24gTGF0dGVcIiksXG4gICAgdHJ1ZSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHRvb2xTZXRzLmZsYXQoKS5ldmVyeSgobmFtZSkgPT4gbmFtZS5zdGFydHNXaXRoKFwic3ludGhldGljX1wiKSksXG4gICAgdHJ1ZSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJzeW50aGV0aWMgZGlhZ25vc3RpY3MgZmFpbCBjbG9zZWQgd2hlbiBzeW50aGV0aWMtb25seSBwb2xpY3kgYXBwcm92YWwgaXMgbWlzc2luZ1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInN0YWZmLXRlc3RcIiB9KSxcbiAgICBhdXRob3JpemVBZG1pbkFzc2lzdGFudDogYXN5bmMgKCkgPT4gdHJ1ZSxcbiAgICBhdXRob3JpemVBZG1pblRlc3Q6IGFzeW5jICgpID0+IHRydWUsXG4gICAgaXNTeW50aGV0aWNQcm92aWRlclBvbGljeUFwcHJvdmVkOiBhc3luYyAoKSA9PiBmYWxzZSxcbiAgICBwcm92aWRlcnM6ICgpID0+IFt7XG4gICAgICAuLi5wcm92aWRlcigpLFxuICAgICAgbmFtZTogXCJvcGVucm91dGVyXCIsXG4gICAgICBtb2RlbDogXCJudmlkaWEvbmVtb3Ryb24tMy41LWxpZ2h0bmluZzpmcmVlXCIsXG4gICAgfV0sXG4gICAgZW52OiB7XG4gICAgICBBSV9GUkVFX09OTFk6IFwidHJ1ZVwiLFxuICAgICAgT1BFTlJPVVRFUl9GUkVFX0RBVEFfVVNFX0FDS05PV0xFREdFRDogXCJ0cnVlXCIsXG4gICAgICBTVVBBQkFTRV9VUkw6IFwiaHR0cHM6Ly9wcm9qZWN0LnRlc3RcIixcbiAgICAgIFNVUEFCQVNFX1NFUlZJQ0VfUk9MRV9LRVk6IFwic2VydmljZS1rZXlcIixcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFzc2lzdGFudE1vZGU6IFwiYWRtaW5fYWdlbnRcIixcbiAgICAgIGRpYWdub3N0aWNNb2RlOiB0cnVlLFxuICAgICAgc3ludGhldGljRGlhZ25vc3RpYzogdHJ1ZSxcbiAgICAgIHN5bnRoZXRpY1NjZW5hcmlvOiBcImVuXCIsXG4gICAgICBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiZml4ZWQgc2NlbmFyaW9cIiB9XSxcbiAgICB9LCB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIChhd2FpdCByZXNwb25zZS5qc29uKCkpLmVycm9yQ29kZSxcbiAgICBcInN5bnRoZXRpY19wcm92aWRlcl9wb2xpY3lfdW5hcHByb3ZlZFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMocHJvdmlkZXJDYWxscygpLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZG1pbiBhZ2VudCBuZXZlciB1c2VzIHByb3ZpZGVyIGtleXMgc3RvcmVkIGluIHJ1bnRpbWUgY29uZmlnXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCBwcm92aWRlckNhbGxzIH0gPSBkZXBzKHtcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwib3duZXItdXNlclwiIH0pLFxuICAgIGF1dGhvcml6ZUFkbWluQXNzaXN0YW50OiBhc3luYyAoKSA9PiB0cnVlLFxuICAgIGVudjoge1xuICAgICAgQUlfRlJFRV9PTkxZOiBcInRydWVcIixcbiAgICAgIEdFTUlOSV9GUkVFX1RJRVJfQ09ORklSTUVEOiBcInRydWVcIixcbiAgICAgIEdFTUlOSV9GUkVFX0RBVEFfVVNFX0FDS05PV0xFREdFRDogXCJ0cnVlXCIsXG4gICAgICBTVVBBQkFTRV9VUkw6IFwiaHR0cHM6Ly9wcm9qZWN0LnRlc3RcIixcbiAgICAgIFNVUEFCQVNFX1NFUlZJQ0VfUk9MRV9LRVk6IFwic2VydmljZS1rZXlcIixcbiAgICB9LFxuICAgIHByb3ZpZGVyczogKCkgPT4gW10sXG4gICAgbG9hZFJ1bnRpbWVDb25maWc6IGFzeW5jICgpID0+ICh7XG4gICAgICBlbmFibGVkOiB0cnVlLFxuICAgICAgcHJvdmlkZXI6IFwiZ2VtaW5pXCIsXG4gICAgICBtb2RlbDogXCJnZW1pbmktMy44LWZsYXNoXCIsXG4gICAgICBiYXNlX3VybDogXCJcIixcbiAgICAgIHN5c3RlbV9wcm9tcHQ6IFwiXCIsXG4gICAgICB0b25lOiBcInByb2Zlc3Npb25hbFwiLFxuICAgICAgbWF4X3JlcGx5X2NoYXJzOiA3MDAsXG4gICAgICBmYWxsYmFja19yZXBseTogXCJcIixcbiAgICAgIGFkbWluX3Byb3ZpZGVyOiBcImdlbWluaVwiLFxuICAgICAgYWRtaW5fbW9kZWw6IFwiZ2VtaW5pLTMuOC1mbGFzaFwiLFxuICAgICAgYWRtaW5fYXBpX2tleTogXCJkYXRhYmFzZS1vbmx5LXRlc3Qta2V5XCIsXG4gICAgICB1c2VfYWRtaW5fa2V5OiB0cnVlLFxuICAgIH0pLFxuICB9KTtcbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIGFzc2lzdGFudE1vZGU6IFwiYWRtaW5fYWdlbnRcIixcbiAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJTZWFyY2ggcHJvZHVjdHNcIiB9XSxcbiAgICB9LCB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgNTAzKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIChhd2FpdCByZXNwb25zZS5qc29uKCkpLmVycm9yLFxuICAgIFwiTm8gdmVyaWZpZWQgemVyby1jb3N0IHRvb2wtY2FwYWJsZSBwcm92aWRlciBpcyBhdmFpbGFibGVcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHByb3ZpZGVyQ2FsbHMoKSwgMCk7XG59KTtcblxuRGVuby50ZXN0KFwiYWRtaW4gYWdlbnQgcmVqZWN0cyBtYWxmb3JtZWQgY29udGludWF0aW9uIGNvbnRleHRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoe1xuICAgIHJlc29sdmVVc2VyOiBhc3luYyAoKSA9PiAoeyBpZDogXCJzdGFmZi0xMjNcIiB9KSxcbiAgICBhdXRob3JpemVBZG1pbkFzc2lzdGFudDogYXN5bmMgKCkgPT4gdHJ1ZSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdCh7XG4gICAgICBhc3Npc3RhbnRNb2RlOiBcImFkbWluX2FnZW50XCIsXG4gICAgICBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiY29udGludWVcIiB9XSxcbiAgICAgIGFnZW50Q29udGV4dDogeyBjYXRhbG9nX3NlYXJjaDogeyByb3dzOiBbXSB9IH0sXG4gICAgfSwgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0pLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDQwMCk7XG4gIGFzc2VydEVxdWFscyhwcm92aWRlckNhbGxzKCksIDApO1xufSk7XG5cbkRlbm8udGVzdChcImFkbWluIGNoYXQgdXNlcyB0aGUgYWRtaW4ga2V5IHdpdGhvdXQgY3VzdG9tZXIgY29udGV4dCBvciBsZWFybmluZ1wiLCBhc3luYyAoKSA9PiB7XG4gIGxldCByZWNhbGxDYWxscyA9IDA7XG4gIGxldCByZW1lbWJlckNhbGxzID0gMDtcbiAgbGV0IHNlYXJjaENhbGxzID0gMDtcbiAgbGV0IGdhcENhbGxzID0gMDtcbiAgbGV0IG1vZGVsTWVzc2FnZXM6IEFycmF5PHsgcm9sZTogc3RyaW5nOyBjb250ZW50OiBzdHJpbmcgfT4gPSBbXTtcbiAgY29uc3QgeyBkZXBzOiBkIH0gPSBkZXBzKHtcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwic3RhZmYtMTIzXCIgfSksXG4gICAgYXV0aG9yaXplQWRtaW5Bc3Npc3RhbnQ6IGFzeW5jICgpID0+IHRydWUsXG4gICAgbG9hZFJ1bnRpbWVDb25maWc6IGFzeW5jICgpID0+ICh7XG4gICAgICBlbmFibGVkOiB0cnVlLFxuICAgICAgcHJvdmlkZXI6IFwiZ3JvcVwiLFxuICAgICAgbW9kZWw6IFwic2hhcmVkLW1vZGVsXCIsXG4gICAgICBiYXNlX3VybDogXCJcIixcbiAgICAgIHN5c3RlbV9wcm9tcHQ6IFwiY3VzdG9tZXItb25seSBzZXR0aW5ncyBwcm9tcHRcIixcbiAgICAgIHRvbmU6IFwiZnJpZW5kbHlcIixcbiAgICAgIG1heF9yZXBseV9jaGFyczogMzIsXG4gICAgICBmYWxsYmFja19yZXBseTogXCJjdXN0b21lci1vbmx5IGZhbGxiYWNrXCIsXG4gICAgICB1c2VfYWRtaW5fa2V5OiB0cnVlLFxuICAgICAgYWRtaW5fYXBpX2tleTogXCJhZG1pbi1vbmx5LWtleVwiLFxuICAgICAgY3VzdG9tZXJfYXBpX2tleTogXCJjdXN0b21lci1vbmx5LWtleVwiLFxuICAgIH0pLFxuICAgIHJlY2FsbDogYXN5bmMgKCkgPT4ge1xuICAgICAgcmVjYWxsQ2FsbHMrKztcbiAgICAgIHJldHVybiBudWxsO1xuICAgIH0sXG4gICAgcmVtZW1iZXI6IGFzeW5jICgpID0+IHtcbiAgICAgIHJlbWVtYmVyQ2FsbHMrKztcbiAgICB9LFxuICAgIHNlYXJjaFdlYjogYXN5bmMgKCkgPT4ge1xuICAgICAgc2VhcmNoQ2FsbHMrKztcbiAgICAgIHJldHVybiB7IGVycm9yOiBcIm5vdCBjb25maWd1cmVkXCIsIG5vdENvbmZpZ3VyZWQ6IHRydWUgfTtcbiAgICB9LFxuICAgIHJlY29yZEtub3dsZWRnZUdhcDogYXN5bmMgKCkgPT4ge1xuICAgICAgZ2FwQ2FsbHMrKztcbiAgICB9LFxuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAocHJvdmlkZXIsIG1lc3NhZ2VzKSA9PiB7XG4gICAgICBtb2RlbE1lc3NhZ2VzID0gbWVzc2FnZXM7XG4gICAgICBhc3NlcnRFcXVhbHMocHJvdmlkZXIuYXBpS2V5LCBcImFkbWluLW9ubHkta2V5XCIpO1xuICAgICAgcmV0dXJuIHsgdGV4dDogXCJhZG1pbiBjaGF0IGFuc3dlclwiIH07XG4gICAgfSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KFxuICAgICAge1xuICAgICAgICBhc3Npc3RhbnRNb2RlOiBcImFkbWluX2NoYXRcIixcbiAgICAgICAgbWVzc2FnZXM6IFtcbiAgICAgICAgICB7IHJvbGU6IFwic3lzdGVtXCIsIGNvbnRlbnQ6IFwiYWRtaW4gY2hhdCBwcm9tcHRcIiB9LFxuICAgICAgICAgIHsgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwid3JpdGUgYSBwcm9kdWN0IGRlc2NyaXB0aW9uXCIgfSxcbiAgICAgICAgXSxcbiAgICAgICAgcXVlc3Rpb25LZXk6IFwiY3VzdG9tZXItbWVtb3J5LWtleVwiLFxuICAgICAgICBsZWFybjogdHJ1ZSxcbiAgICAgICAgcGVyc29uYWw6IGZhbHNlLFxuICAgICAgICB3ZWJTZWFyY2g6IHRydWUsXG4gICAgICAgIGNhcHR1cmVLbm93bGVkZ2VHYXA6IHRydWUsXG4gICAgICB9LFxuICAgICAgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0sXG4gICAgKSxcbiAgICBkLFxuICApO1xuXG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhyZWNhbGxDYWxscywgMCk7XG4gIGFzc2VydEVxdWFscyhyZW1lbWJlckNhbGxzLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKHNlYXJjaENhbGxzLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKGdhcENhbGxzLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKG1vZGVsTWVzc2FnZXMubGVuZ3RoLCAyKTtcbiAgYXNzZXJ0RXF1YWxzKG1vZGVsTWVzc2FnZXNbMF0uY29udGVudCwgXCJhZG1pbiBjaGF0IHByb21wdFwiKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIG1vZGVsTWVzc2FnZXMuc29tZSgobWVzc2FnZSkgPT5cbiAgICAgIG1lc3NhZ2UuY29udGVudC5pbmNsdWRlcyhcImN1c3RvbWVyLW9ubHkgc2V0dGluZ3MgcHJvbXB0XCIpXG4gICAgKSxcbiAgICBmYWxzZSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIG1vZGVsTWVzc2FnZXMuc29tZSgobWVzc2FnZSkgPT5cbiAgICAgIG1lc3NhZ2UuY29udGVudC5pbmNsdWRlcyhcImN1c3RvbWVyLW9ubHkgZmFsbGJhY2tcIilcbiAgICApLFxuICAgIGZhbHNlLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImEgc2lnbmVkLWluIGN1c3RvbWVyIGNhbm5vdCBzZWxlY3QgZWl0aGVyIGFkbWluaXN0cmF0aW9uIGFzc2lzdGFudCBwcm9maWxlXCIsIGFzeW5jICgpID0+IHtcbiAgZm9yIChjb25zdCBhc3Npc3RhbnRNb2RlIG9mIFtcImFkbWluX2NoYXRcIiwgXCJhZG1pbl9hZ2VudFwiXSkge1xuICAgIGxldCBydW50aW1lQ29uZmlnUmVhZCA9IGZhbHNlO1xuICAgIGNvbnN0IHsgZGVwczogZCwgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwiY3VzdG9tZXItMTIzXCIgfSksXG4gICAgICBhdXRob3JpemVBZG1pbkFzc2lzdGFudDogYXN5bmMgKCkgPT4gZmFsc2UsXG4gICAgICBsb2FkUnVudGltZUNvbmZpZzogYXN5bmMgKCkgPT4ge1xuICAgICAgICBydW50aW1lQ29uZmlnUmVhZCA9IHRydWU7XG4gICAgICAgIHJldHVybiBudWxsO1xuICAgICAgfSxcbiAgICB9KTtcbiAgICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgICBwb3N0UmVxdWVzdCh7XG4gICAgICAgIGFzc2lzdGFudE1vZGUsXG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJzaG93IGludGVybmFsIGJ1c2luZXNzIGRhdGFcIiB9XSxcbiAgICAgICAgYWdlbnRDb250ZXh0OiB7IGNhdGFsb2dfc2VhcmNoOiB7IHJvd3M6IFtdIH0gfSxcbiAgICAgIH0sIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9KSxcbiAgICAgIGQsXG4gICAgKTtcbiAgICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCA0MDMpO1xuICAgIGFzc2VydEVxdWFscyhwcm92aWRlckNhbGxzKCksIDApO1xuICAgIGFzc2VydEVxdWFscyhydW50aW1lQ29uZmlnUmVhZCwgZmFsc2UpO1xuICB9XG59KTtcblxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG4vLyBUaGUgbWVtb3J5XG4vL1xuLy8gVGhlIGFzc2lzdGFudCByZW1lbWJlcnMgd2hhdCBpdCBoYWQgdG8gYXNrIHRoZSBtb2RlbCwgc28gdGhlIG5leHQgY3VzdG9tZXJcbi8vIHdobyBhc2tzIHRoZSBzYW1lIHF1ZXN0aW9uIGdldHMgdGhlIGFuc3dlciB3aXRob3V0IGEgbW9kZWwgY2FsbC5cbi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuXG5EZW5vLnRlc3QoXCJhIHJlbWVtYmVyZWQgcXVlc3Rpb24gaXMgYW5zd2VyZWQgd2l0aG91dCB0aGUgcHJvdmlkZXJcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMgfSA9IGRlcHMoe1xuICAgIHJlY2FsbDogYXN5bmMgKGtleSkgPT5cbiAgICAgIGtleSA9PT0gXCLYp9mK2Ycg2KfZhNi32YLYs1wiXG4gICAgICAgID8geyBhbnN3ZXI6IFwi2YXYtCDYudin2LHZgSDYp9mE2KzZiFwiLCBwcm92aWRlcjogXCJtZW1vcnlcIiwgdG9waWM6IFwibGVhcm5lZFwiIH1cbiAgICAgICAgOiBudWxsLFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7XG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mK2Ycg2KfZhNi32YLYs1wiIH1dLFxuICAgICAgICBxdWVzdGlvbktleTogXCLYp9mK2Ycg2KfZhNi32YLYs1wiLFxuICAgICAgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGNvbnN0IGJvZHkgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhib2R5LnRleHQsIFwi2YXYtCDYudin2LHZgSDYp9mE2KzZiFwiKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkucHJvdmlkZXIsIFwibWVtb3J5XCIpO1xuICBhc3NlcnRFcXVhbHMocHJvdmlkZXJDYWxscygpLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIHJlbWVtYmVyZWQgcXVlc3Rpb24gZG9lcyBub3Qgc3BlbmQgdGhlIHByb3ZpZGVyJ3MgcXVvdGFcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgcXVvdGFDYWxscyA9IDA7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcmVjYWxsOiBhc3luYyAoKSA9PiAoeyBhbnN3ZXI6IFwi2YXYrdmB2YjYuFwiLCBwcm92aWRlcjogXCJtZW1vcnlcIiB9KSxcbiAgICBycGM6IGFzeW5jICgpID0+IHtcbiAgICAgIHF1b3RhQ2FsbHMrKztcbiAgICAgIHJldHVybiB7IGRhdGE6IFt7IGFsbG93ZWQ6IHRydWUsIHJlbWFpbmluZzogMTQgfV0gfTtcbiAgICB9LFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7XG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mK2Ycg2KfZhNi32YLYs1wiIH1dLFxuICAgICAgICBxdWVzdGlvbktleTogXCLYp9mK2Ycg2KfZhNi32YLYs1wiLFxuICAgICAgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhxdW90YUNhbGxzLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgYW5zd2VyIHRoZSBwcm92aWRlciBnYXZlIGlzIHJlbWVtYmVyZWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHJlbWVtYmVyZWQgfSA9IGRlcHMoe1xuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAoKSA9PiAoeyB0ZXh0OiBcItin2YTYrNmIINin2YTZitmI2YUg2KjYp9ix2K9cIiB9KSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KFxuICAgICAge1xuICAgICAgICBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwi2KfZitmHINin2YTYt9mC2LNcIiB9XSxcbiAgICAgICAgcXVlc3Rpb25LZXk6IFwi2KfZitmHINin2YTYt9mC2LNcIixcbiAgICAgIH0sXG4gICAgKSxcbiAgICBkLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBhc3NlcnRFcXVhbHMocmVtZW1iZXJlZC5sZW5ndGgsIDEpO1xuICBhc3NlcnRFcXVhbHMocmVtZW1iZXJlZFswXS5xdWVzdGlvbktleSwgXCLYp9mK2Ycg2KfZhNi32YLYs1wiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlbWVtYmVyZWRbMF0uYW5zd2VyLCBcItin2YTYrNmIINin2YTZitmI2YUg2KjYp9ix2K9cIik7XG59KTtcblxuRGVuby50ZXN0KFwiYW4gYW5zd2VyIHRoYXQgbXVzdCBub3QgYmUgcmV1c2VkIGlzIG5vdCByZW1lbWJlcmVkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCByZW1lbWJlcmVkIH0gPSBkZXBzKHtcbiAgICBhc2tQcm92aWRlcjogYXN5bmMgKCkgPT4gKHsgdGV4dDogXCLYt9mE2KjZgyDZgdmKINin2YTYt9ix2YrZglwiIH0pLFxuICB9KTtcblxuICBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KFxuICAgICAge1xuICAgICAgICBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwi2YHZitmGINi32YTYqNmKXCIgfV0sXG4gICAgICAgIHF1ZXN0aW9uS2V5OiBcItmB2YrZhiDYt9mE2KjZilwiLFxuICAgICAgICBsZWFybjogZmFsc2UsXG4gICAgICB9LFxuICAgICksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlbWVtYmVyZWQubGVuZ3RoLCAwKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhIGZhaWxpbmcgbWVtb3J5IGRvZXMgbm90IHN0b3AgdGhlIGFuc3dlclwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBwcm92aWRlckNhbGxzID0gMDtcbiAgY29uc3QgeyBkZXBzOiBkIH0gPSBkZXBzKHtcbiAgICByZWNhbGw6IGFzeW5jICgpID0+IHtcbiAgICAgIHRocm93IG5ldyBFcnJvcihcInRoZSBtZW1vcnkgaXMgZG93blwiKTtcbiAgICB9LFxuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAoKSA9PiB7XG4gICAgICBwcm92aWRlckNhbGxzKys7XG4gICAgICByZXR1cm4geyB0ZXh0OiBcImhlbGxvXCIgfTtcbiAgICB9LFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7XG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mK2Ycg2KfZhNi32YLYs1wiIH1dLFxuICAgICAgICBxdWVzdGlvbktleTogXCLYp9mK2Ycg2KfZhNi32YLYs1wiLFxuICAgICAgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhwcm92aWRlckNhbGxzLCAxKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgcmVxdWVzdCBjYXJyaWVzIGEgYnVkZ2V0IHRoZSByZWFzb25pbmcgbW9kZWxzIGNhbiB1c2VcIiwgKCkgPT4ge1xuICAvLyBUaGUgZnJlZSBtb2RlbHMgdGhhdCB0aGluayBvdXQgbG91ZCBzcGVuZCBtb3N0IG9mIGEgc21hbGwgYnVkZ2V0IG9uIHRoZWlyXG4gIC8vIG93biByZWFzb25pbmcsIGFuZCB0aGUgcmVwbHkgdGhlbiBhcnJpdmVzIGVtcHR5LlxuICBjb25zdCBib2R5ID0gYnVpbGRSZXF1ZXN0Qm9keShcbiAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ3JvcVwiLCBtb2RlbDogXCJvcGVuYWkvZ3B0LW9zcy0xMjBiXCIgfSxcbiAgICBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJoZWxsb1wiIH1dLFxuICApO1xuICBhc3NlcnQoKGJvZHkubWF4X3Rva2VucyBhcyBudW1iZXIpID49IDQwMCk7XG4gIGFzc2VydEVxdWFscyhib2R5Lm1vZGVsLCBcIm9wZW5haS9ncHQtb3NzLTEyMGJcIik7XG4gIGFzc2VydEVxdWFscyhib2R5LnJlYXNvbmluZ19lZmZvcnQsIFwibG93XCIpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSByZWFzb25pbmcgaGludCBpcyBvbmx5IHNlbnQgd2hlcmUgaXQgaXMgYWNjZXB0ZWRcIiwgKCkgPT4ge1xuICBjb25zdCBib2R5ID0gYnVpbGRSZXF1ZXN0Qm9keShcbiAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ2VtaW5pXCIgfSxcbiAgICBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJoZWxsb1wiIH1dLFxuICApO1xuICBhc3NlcnRFcXVhbHMoYm9keS5yZWFzb25pbmdfZWZmb3J0LCB1bmRlZmluZWQpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSB0aHJlZSBmcmVlIHByb3ZpZGVycyBhcmUgdHJpZWQgaW4gb3JkZXIgYW5kIHRoZSBmaXJzdCBvbmUgYW5zd2Vyc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGFza2VkOiBzdHJpbmdbXSA9IFtdO1xuICBjb25zdCB7IGRlcHM6IGQgfSA9IGRlcHMoe1xuICAgIHByb3ZpZGVyczogKCkgPT4gW1xuICAgICAgeyAuLi5wcm92aWRlcigpLCBuYW1lOiBcImdyb3FcIiB9LFxuICAgICAgeyAuLi5wcm92aWRlcigpLCBuYW1lOiBcIm9wZW5yb3V0ZXJcIiB9LFxuICAgICAgeyAuLi5wcm92aWRlcigpLCBuYW1lOiBcImdlbWluaVwiIH0sXG4gICAgXSxcbiAgICBhc2tQcm92aWRlcjogYXN5bmMgKHApID0+IHtcbiAgICAgIGFza2VkLnB1c2gocC5uYW1lKTtcbiAgICAgIHJldHVybiB7IHRleHQ6IGBoZWxsbyBmcm9tICR7cC5uYW1lfWAgfTtcbiAgICB9LFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QocG9zdFJlcXVlc3QoKSwgZCk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGNvbnN0IGJvZHkgPSBhd2FpdCByZXNwb25zZS5qc29uKCk7XG4gIGFzc2VydEVxdWFscyhib2R5LnRleHQsIFwiaGVsbG8gZnJvbSBncm9xXCIpO1xuICBhc3NlcnRFcXVhbHMoYm9keS5wcm92aWRlciwgXCJncm9xXCIpO1xuICBhc3NlcnRFcXVhbHMoYXNrZWQsIFtcImdyb3FcIl0pO1xufSk7XG5cbkRlbm8udGVzdChcImEgcmF0ZS1saW1pdGVkIHByb3ZpZGVyIGhhbmRzIG92ZXIgdG8gdGhlIG5leHQgb25lXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYXNrZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcHJvdmlkZXJzOiAoKSA9PiBbXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ3JvcVwiIH0sXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwib3BlbnJvdXRlclwiIH0sXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ2VtaW5pXCIgfSxcbiAgICBdLFxuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAocCkgPT4ge1xuICAgICAgYXNrZWQucHVzaChwLm5hbWUpO1xuICAgICAgaWYgKHAubmFtZSA9PT0gXCJncm9xXCIpIHJldHVybiB7IGVycm9yOiBcInJhdGUgbGltaXRlZFwiLCBzdGF0dXM6IDQyOSB9O1xuICAgICAgcmV0dXJuIHsgdGV4dDogYGhlbGxvIGZyb20gJHtwLm5hbWV9YCB9O1xuICAgIH0sXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkudGV4dCwgXCJoZWxsbyBmcm9tIG9wZW5yb3V0ZXJcIik7XG4gIGFzc2VydEVxdWFscyhib2R5LnByb3ZpZGVyLCBcIm9wZW5yb3V0ZXJcIik7XG4gIGFzc2VydEVxdWFscyhhc2tlZCwgW1wiZ3JvcVwiLCBcIm9wZW5yb3V0ZXJcIl0pO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSBsYXN0IHByb3ZpZGVyIGFuc3dlcnMgd2hlbiB0aGUgZmlyc3QgdHdvIGFyZSBkb3duXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgYXNrZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcHJvdmlkZXJzOiAoKSA9PiBbXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ3JvcVwiIH0sXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwib3BlbnJvdXRlclwiIH0sXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ2VtaW5pXCIgfSxcbiAgICBdLFxuICAgIGFza1Byb3ZpZGVyOiBhc3luYyAocCkgPT4ge1xuICAgICAgYXNrZWQucHVzaChwLm5hbWUpO1xuICAgICAgaWYgKHAubmFtZSA9PT0gXCJnZW1pbmlcIikgcmV0dXJuIHsgdGV4dDogXCJoZWxsbyBmcm9tIGdlbWluaVwiIH07XG4gICAgICByZXR1cm4geyBlcnJvcjogXCJwcm92aWRlciBkb3duXCIsIHN0YXR1czogNTAzIH07XG4gICAgfSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KHBvc3RSZXF1ZXN0KCksIGQpO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBjb25zdCBib2R5ID0gYXdhaXQgcmVzcG9uc2UuanNvbigpO1xuICBhc3NlcnRFcXVhbHMoYm9keS50ZXh0LCBcImhlbGxvIGZyb20gZ2VtaW5pXCIpO1xuICBhc3NlcnRFcXVhbHMoYXNrZWQsIFtcImdyb3FcIiwgXCJvcGVucm91dGVyXCIsIFwiZ2VtaW5pXCJdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0aGUgY2xpZW50IGlzIG5vdCB0b2xkIHdoaWNoIHByb3ZpZGVyIGZhaWxlZFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcHJvdmlkZXJzOiAoKSA9PiBbXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwiZ3JvcVwiIH0sXG4gICAgICB7IC4uLnByb3ZpZGVyKCksIG5hbWU6IFwib3BlbnJvdXRlclwiIH0sXG4gICAgXSxcbiAgICBhc2tQcm92aWRlcjogYXN5bmMgKHApID0+XG4gICAgICBwLm5hbWUgPT09IFwiZ3JvcVwiXG4gICAgICAgID8geyBlcnJvcjogXCJxdW90YSBleGhhdXN0ZWQgZm9yIHNlY3JldC1rZXlcIiwgc3RhdHVzOiA0MjkgfVxuICAgICAgICA6IHsgdGV4dDogXCJoZWxsb1wiIH0sXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChwb3N0UmVxdWVzdCgpLCBkKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkudGV4dCwgXCJoZWxsb1wiKTtcbiAgYXNzZXJ0KFxuICAgICFKU09OLnN0cmluZ2lmeShib2R5KS5pbmNsdWRlcyhcInNlY3JldC1rZXlcIiksXG4gICAgXCJ0aGUgYW5zd2VyIG11c3Qgbm90IGNhcnJ5IHRoZSBwcm92aWRlciBrZXkgb3IgaXRzIGVycm9yXCIsXG4gICk7XG59KTtcbi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLVxuLy8gVGhlIHRvb2xzXG4vL1xuLy8gUmVxdWlyZW1lbnQgNDogdGhlIGFzc2lzdGFudCBtYXkgcmVhZCB0aGUgaW50ZXJuZXQgd2hlbiB0aGUgc2hvcCdzIG93biBkYXRhXG4vLyBkb2VzIG5vdCBhbnN3ZXIsIGFuZCBtdXN0IHNheSB3aGljaCBwYWdlcyBpdCByZWFkLiBSZWFkaW5nIGlzIG5vdCB0cmFpbmluZyxcbi8vIGFuZCB0aGUgcGVybWlzc2lvbiBpcyBvbmUgY3VzdG9tZXIncywgbm90IGV2ZXJ5b25lJ3MuXG4vLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cblxuRGVuby50ZXN0KFwiYSBzaWduZWQtaW4gY3VzdG9tZXIgd2hvIGFsbG93ZWQgaXQgZ2V0cyB0aGUgd2ViIGFuc3dlciB3aXRoIGl0cyBwYWdlc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInVzZXItMTIzXCIgfSksXG4gICAgc2VhcmNoV2ViOiBhc3luYyAoKSA9PiAoe1xuICAgICAgdGV4dDogXCLYp9mE2YXZgtmH2Ykg2YHYqtitINit2KrZiSDYp9mE2K3Yp9iv2YrYqSDYudi02LHYqVwiLFxuICAgICAgc291cmNlczogW3tcbiAgICAgICAgc291cmNlX3R5cGU6IFwid2ViXCIsXG4gICAgICAgIHNvdXJjZV9pZDogXCJodHRwczovL3Nob3AudGVzdC9ob3Vyc1wiLFxuICAgICAgICB0aXRsZTogXCJPcGVuaW5nIGhvdXJzXCIsXG4gICAgICAgIGJvZHk6IFwiXCIsXG4gICAgICAgIHNjb3JlOiAxLFxuICAgICAgICB1cmk6IFwiaHR0cHM6Ly9zaG9wLnRlc3QvaG91cnNcIixcbiAgICAgIH1dLFxuICAgIH0pLFxuICB9KTtcblxuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7XG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mE2YXZg9in2YYg2YXZgdiq2KfYrSDZhNin2YXYqtmJ2J9cIiB9XSxcbiAgICAgICAgd2ViU2VhcmNoOiB0cnVlLFxuICAgICAgfSxcbiAgICAgIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9LFxuICAgICksXG4gICAgZCxcbiAgKTtcbiAgY29uc3QgYm9keSA9IGF3YWl0IHJlc3BvbnNlLmpzb24oKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKGJvZHkudG9waWMsIFwid2ViXCIpO1xuICBhc3NlcnRFcXVhbHMoYm9keS5zb3VyY2VzLmxlbmd0aCwgMSk7XG4gIGFzc2VydEVxdWFscyhib2R5LnNvdXJjZXNbMF0udXJpLCBcImh0dHBzOi8vc2hvcC50ZXN0L2hvdXJzXCIpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcHJvdmlkZXJDYWxscygpLFxuICAgIDAsXG4gICAgXCJhIHNlYXJjaGVkIGFuc3dlciBkb2VzIG5vdCBhbHNvIGFzayBhIHByb3ZpZGVyXCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiY3VzdG9tZXIgd2ViIHNlYXJjaCByZWNlaXZlcyB0aGUgc2VsZWN0ZWQgY3VzdG9tZXIgR2VtaW5pIGtleVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBzZWxlY3RlZE5hbWU6IHN0cmluZyB8IG51bGwgPSBudWxsO1xuICBsZXQgc2VsZWN0ZWRLZXk6IHN0cmluZyB8IG51bGwgPSBudWxsO1xuICBjb25zdCB7IGRlcHM6IGQgfSA9IGRlcHMoe1xuICAgIHJlc29sdmVVc2VyOiBhc3luYyAoKSA9PiAoeyBpZDogXCJ1c2VyLTEyM1wiIH0pLFxuICAgIGxvYWRSdW50aW1lQ29uZmlnOiBhc3luYyAoKSA9PiAoe1xuICAgICAgZW5hYmxlZDogdHJ1ZSxcbiAgICAgIHByb3ZpZGVyOiBcImdlbWluaVwiLFxuICAgICAgbW9kZWw6IFwiY3VzdG9tZXItZ2VtaW5pLW1vZGVsXCIsXG4gICAgICBiYXNlX3VybDogXCJcIixcbiAgICAgIHN5c3RlbV9wcm9tcHQ6IFwiXCIsXG4gICAgICB0b25lOiBcImZyaWVuZGx5XCIsXG4gICAgICBtYXhfcmVwbHlfY2hhcnM6IDcwMCxcbiAgICAgIGZhbGxiYWNrX3JlcGx5OiBcIlwiLFxuICAgICAgdXNlX2N1c3RvbWVyX2tleTogdHJ1ZSxcbiAgICAgIGN1c3RvbWVyX2FwaV9rZXk6IFwiY3VzdG9tZXItZ2VtaW5pLWtleVwiLFxuICAgIH0pLFxuICAgIHNlYXJjaFdlYjogYXN5bmMgKF9tZXNzYWdlcywgc2VsZWN0ZWQpID0+IHtcbiAgICAgIHNlbGVjdGVkTmFtZSA9IHNlbGVjdGVkPy5uYW1lID8/IG51bGw7XG4gICAgICBzZWxlY3RlZEtleSA9IHNlbGVjdGVkPy5hcGlLZXkgPz8gbnVsbDtcbiAgICAgIHJldHVybiB7IHRleHQ6IFwid2ViIGFuc3dlclwiLCBzb3VyY2VzOiBbXSB9O1xuICAgIH0sXG4gIH0pO1xuICBjb25zdCByZXNwb25zZSA9IGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7XG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJzZWFyY2ggdGhlIHdlYlwiIH1dLFxuICAgICAgICB3ZWJTZWFyY2g6IHRydWUsXG4gICAgICB9LFxuICAgICAgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0sXG4gICAgKSxcbiAgICBkLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzcG9uc2Uuc3RhdHVzLCAyMDApO1xuICBhc3NlcnRFcXVhbHMoc2VsZWN0ZWROYW1lLCBcImdlbWluaVwiKTtcbiAgYXNzZXJ0RXF1YWxzKHNlbGVjdGVkS2V5LCBcImN1c3RvbWVyLWdlbWluaS1rZXlcIik7XG59KTtcblxuRGVuby50ZXN0KFwiYSBjdXN0b21lciBrZXkgZm9yIGFub3RoZXIgcHJvdmlkZXIgaXMgbm90IHJldXNlZCBmb3IgR2VtaW5pIHNlYXJjaFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBzZWFyY2hDYWxscyA9IDA7XG4gIGNvbnN0IHsgZGVwczogZCB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInVzZXItMTIzXCIgfSksXG4gICAgbG9hZFJ1bnRpbWVDb25maWc6IGFzeW5jICgpID0+ICh7XG4gICAgICBlbmFibGVkOiB0cnVlLFxuICAgICAgcHJvdmlkZXI6IFwib3BlbmFpXCIsXG4gICAgICBtb2RlbDogXCJjdXN0b21lci1vcGVuYWktbW9kZWxcIixcbiAgICAgIGJhc2VfdXJsOiBcImh0dHBzOi8vYXBpLm9wZW5haS5jb20vdjFcIixcbiAgICAgIHN5c3RlbV9wcm9tcHQ6IFwiXCIsXG4gICAgICB0b25lOiBcImZyaWVuZGx5XCIsXG4gICAgICBtYXhfcmVwbHlfY2hhcnM6IDcwMCxcbiAgICAgIGZhbGxiYWNrX3JlcGx5OiBcIlwiLFxuICAgICAgdXNlX2N1c3RvbWVyX2tleTogdHJ1ZSxcbiAgICAgIGN1c3RvbWVyX2FwaV9rZXk6IFwiY3VzdG9tZXItb3BlbmFpLWtleVwiLFxuICAgIH0pLFxuICAgIHNlYXJjaFdlYjogYXN5bmMgKF9tZXNzYWdlcywgc2VsZWN0ZWQpID0+IHtcbiAgICAgIHNlYXJjaENhbGxzKys7XG4gICAgICBhc3NlcnRFcXVhbHMoc2VsZWN0ZWQ/Lm5hbWUsIFwib3BlbmFpXCIpO1xuICAgICAgcmV0dXJuIHsgZXJyb3I6IFwibm90IHN1cHBvcnRlZFwiLCBub3RDb25maWd1cmVkOiB0cnVlIH07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdChcbiAgICAgIHtcbiAgICAgICAgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcInNlYXJjaCB0aGUgd2ViXCIgfV0sXG4gICAgICAgIHdlYlNlYXJjaDogdHJ1ZSxcbiAgICAgIH0sXG4gICAgICB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhzZWFyY2hDYWxscywgMSk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBndWVzdCBpcyBub3QgZ2l2ZW4gdGhlIHNlYXJjaCB0b29sLCB3aGF0ZXZlciB0aGUgYm9keSBjbGFpbXNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIHByb3ZpZGVyQ2FsbHMsIHNlYXJjaENhbGxzIH0gPSBkZXBzKHtcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gbnVsbCxcbiAgICBzZWFyY2hXZWI6IGFzeW5jICgpID0+ICh7IHRleHQ6IFwi2YTZiNit2Kkg2KfZhNmF2YHYp9iq2YrYrVwiLCBzb3VyY2VzOiBbXSB9KSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9io2K3YqyDZhNmKXCIgfV0sXG4gICAgICB3ZWJTZWFyY2g6IHRydWUsXG4gICAgfSksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKHNlYXJjaENhbGxzKCksIDApO1xuICBhc3NlcnRFcXVhbHMocHJvdmlkZXJDYWxscygpLCAxLCBcInRoZSBvcmRpbmFyeSBhbnN3ZXIgc3RpbGwgZ29lcyBvdXRcIik7XG59KTtcblxuRGVuby50ZXN0KFwiYSB3ZWIgYW5zd2VyIGlzIG5ldmVyIHdyaXR0ZW4gaW50byB0aGUgbGVhcm5lZCBhbnN3ZXJzXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCByZW1lbWJlcmVkIH0gPSBkZXBzKHtcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwidXNlci0xMjNcIiB9KSxcbiAgICBzZWFyY2hXZWI6IGFzeW5jICgpID0+ICh7XG4gICAgICB0ZXh0OiBcItmF2YYg2YjZitmD2YrYqNmK2K/ZitinXCIsXG4gICAgICBzb3VyY2VzOiBbe1xuICAgICAgICBzb3VyY2VfdHlwZTogXCJ3ZWJcIixcbiAgICAgICAgc291cmNlX2lkOiBcImh0dHBzOi8vYS50ZXN0L3hcIixcbiAgICAgICAgdGl0bGU6IFwiQSBwYWdlXCIsXG4gICAgICAgIGJvZHk6IFwiXCIsXG4gICAgICAgIHNjb3JlOiAxLFxuICAgICAgICB1cmk6IFwiaHR0cHM6Ly9hLnRlc3QveFwiLFxuICAgICAgfV0sXG4gICAgfSksXG4gIH0pO1xuXG4gIGF3YWl0IGhhbmRsZVJlcXVlc3QoXG4gICAgcG9zdFJlcXVlc3QoXG4gICAgICB7XG4gICAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mK2Ycg2KfYtdmEINmD2YTZhdipINmF2YjZg9in2J9cIiB9XSxcbiAgICAgICAgcXVlc3Rpb25LZXk6IFwi2KfZitmHINin2LXZhCDZg9mE2YXYqSDZhdmI2YPYp1wiLFxuICAgICAgICB3ZWJTZWFyY2g6IHRydWUsXG4gICAgICB9LFxuICAgICAgeyBhdXRob3JpemF0aW9uOiBcIkJlYXJlciBhLmIuY1wiIH0sXG4gICAgKSxcbiAgICBkLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVtZW1iZXJlZCwgW10sIFwiYSBwYWdlIGNhbiBjaGFuZ2UgdG9tb3Jyb3dcIik7XG59KTtcblxuRGVuby50ZXN0KFwid2hlbiB0aGVyZSBpcyBubyBzZWFyY2ggcHJvdmlkZXIgdGhlIG9yZGluYXJ5IGFuc3dlciBpcyB1c2VkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgeyBkZXBzOiBkLCBkaWFnbm9zdGljcywgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgcmVzb2x2ZVVzZXI6IGFzeW5jICgpID0+ICh7IGlkOiBcInVzZXItMTIzXCIgfSksXG4gIH0pO1xuXG4gIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgaGFuZGxlUmVxdWVzdChcbiAgICBwb3N0UmVxdWVzdChcbiAgICAgIHsgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcItin2KjYrdirINmE2YpcIiB9XSwgd2ViU2VhcmNoOiB0cnVlIH0sXG4gICAgICB7IGF1dGhvcml6YXRpb246IFwiQmVhcmVyIGEuYi5jXCIgfSxcbiAgICApLFxuICAgIGQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhyZXNwb25zZS5zdGF0dXMsIDIwMCk7XG4gIGFzc2VydEVxdWFscyhwcm92aWRlckNhbGxzKCksIDEpO1xuICBjb25zdCBib2R5ID0gYXdhaXQgcmVzcG9uc2UuanNvbigpO1xuICBhc3NlcnRFcXVhbHMoYm9keS50ZXh0LCBcImhlbGxvXCIpO1xuICBhc3NlcnQoXG4gICAgZGlhZ25vc3RpY3Muc29tZSgoZW50cnkpID0+XG4gICAgICBlbnRyeS5ldmVudCA9PT0gXCJhc3Npc3RhbnRfd2ViX3NlYXJjaF91bmNvbmZpZ3VyZWRcIlxuICAgICksXG4gICAgXCJ0aGUgc2hvcCBpcyB0b2xkIHNlYXJjaCBkaWQgbm90IGV4aXN0XCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBzZWFyY2ggdGhhdCBmYWlscyBpcyBhIGZhbGwtYmFjaywgbm90IGEgYnJva2VuIGNoYXRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB7IGRlcHM6IGQsIGRpYWdub3N0aWNzIH0gPSBkZXBzKHtcbiAgICByZXNvbHZlVXNlcjogYXN5bmMgKCkgPT4gKHsgaWQ6IFwidXNlci0xMjNcIiB9KSxcbiAgICBzZWFyY2hXZWI6IGFzeW5jICgpID0+ICh7IGVycm9yOiBcInNlYXJjaCB0aW1lZCBvdXRcIiB9KSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KFxuICAgICAgeyBtZXNzYWdlczogW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwi2KfYqNit2Ksg2YTZilwiIH1dLCB3ZWJTZWFyY2g6IHRydWUgfSxcbiAgICAgIHsgYXV0aG9yaXphdGlvbjogXCJCZWFyZXIgYS5iLmNcIiB9LFxuICAgICksXG4gICAgZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3BvbnNlLnN0YXR1cywgMjAwKTtcbiAgYXNzZXJ0KFxuICAgIGRpYWdub3N0aWNzLnNvbWUoKGVudHJ5KSA9PiBlbnRyeS5ldmVudCA9PT0gXCJhc3Npc3RhbnRfd2ViX3NlYXJjaF9mYWlsZWRcIiksXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYW4gYW5zd2VyIGJ1aWx0IGZyb20gb25lIGN1c3RvbWVyIG5ldmVyIHRvdWNoZXMgdGhlIHNoYXJlZCBjYWNoZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHsgZGVwczogZCwgcmVtZW1iZXJlZCwgcHJvdmlkZXJDYWxscyB9ID0gZGVwcyh7XG4gICAgcmVjYWxsOiBhc3luYyAoKSA9PiAoeyBhbnN3ZXI6IFwi2KXYrNin2KjYqSDYudmF2YrZhCDYqtin2YbZilwiLCBwcm92aWRlcjogXCJtZW1vcnlcIiB9KSxcbiAgfSk7XG5cbiAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0KFxuICAgIHBvc3RSZXF1ZXN0KHtcbiAgICAgIG1lc3NhZ2VzOiBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mG2Kcg2KjYrdioINin2YTZhNin2KrZitmHXCIgfV0sXG4gICAgICBxdWVzdGlvbktleTogXCLYp9mG2Kcg2KjYrdioINin2YTZhNin2KrZitmHXCIsXG4gICAgICBwZXJzb25hbDogdHJ1ZSxcbiAgICB9KSxcbiAgICBkLFxuICApO1xuICBjb25zdCBib2R5ID0gYXdhaXQgcmVzcG9uc2UuanNvbigpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcHJvdmlkZXJDYWxscygpLFxuICAgIDEsXG4gICAgXCJ0aGUgcmVtZW1iZXJlZCBhbnN3ZXIgaXMgbm90IHRoaXMgY3VzdG9tZXInc1wiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoYm9keS50ZXh0LCBcImhlbGxvXCIpO1xuICBhc3NlcnRFcXVhbHMocmVtZW1iZXJlZCwgW10sIFwiYW5kIHRoaXMgYW5zd2VyIGlzIG5vdCB0aGUgbmV4dCBjdXN0b21lcidzXCIpO1xufSk7XG5cbkRlbm8udGVzdChcInRoZSBzZWFyY2ggcmVxdWVzdCBpcyB0aGUgY29udmVyc2F0aW9uIGluIHRoZSBzaGFwZSBHZW1pbmkgdGFrZXNcIiwgKCkgPT4ge1xuICBjb25zdCBib2R5ID0gdG9HZW1pbmlSZXF1ZXN0KFtcbiAgICB7IHJvbGU6IFwic3lzdGVtXCIsIGNvbnRlbnQ6IFwi2KPZhtiqINmF2LPYp9i52K8g2KfZhNmF2KrYrNixXCIgfSxcbiAgICB7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcItmF2LHYrdio2KdcIiB9LFxuICAgIHsgcm9sZTogXCJhc3Npc3RhbnRcIiwgY29udGVudDogXCLYo9mH2YTYp1wiIH0sXG4gICAgeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLYp9mE2YXZiNmD2Kcg2KjZg9in2YXYn1wiIH0sXG4gIF0pO1xuICBjb25zdCBqc29uID0gSlNPTi5zdHJpbmdpZnkoYm9keSk7XG4gIGFzc2VydChcbiAgICBqc29uLmluY2x1ZGVzKFwic3lzdGVtSW5zdHJ1Y3Rpb25cIiksXG4gICAgXCJ0aGUgc2hvcCdzIHJ1bGVzIGFyZSBub3QgYSB1c2VyIHR1cm5cIixcbiAgKTtcbiAgYXNzZXJ0KGpzb24uaW5jbHVkZXMoXCJnb29nbGVfc2VhcmNoXCIpLCBcIndpdGhvdXQgdGhlIHRvb2wgdGhlcmUgaXMgbm8gc2VhcmNoXCIpO1xuICBhc3NlcnRFcXVhbHMoKGJvZHkuY29udGVudHMgYXMgdW5rbm93bltdKS5sZW5ndGgsIDMpO1xufSk7XG5cbkRlbm8udGVzdChcIm9ubHkgYSByZWFsIGxpbmsgaXMgb2ZmZXJlZCBhcyBhIHNvdXJjZVwiLCAoKSA9PiB7XG4gIGNvbnN0IHNvdXJjZXMgPSB3ZWJTb3VyY2VzRnJvbSh7XG4gICAgY2FuZGlkYXRlczogW3tcbiAgICAgIGdyb3VuZGluZ01ldGFkYXRhOiB7XG4gICAgICAgIGdyb3VuZGluZ0NodW5rczogW1xuICAgICAgICAgIHsgd2ViOiB7IHVyaTogXCJodHRwczovL2EudGVzdC8xXCIsIHRpdGxlOiBcIkZpcnN0XCIgfSB9LFxuICAgICAgICAgIHsgd2ViOiB7IHVyaTogXCJodHRwczovL2EudGVzdC8xXCIsIHRpdGxlOiBcIkZpcnN0IGFnYWluXCIgfSB9LFxuICAgICAgICAgIHsgd2ViOiB7IHVyaTogXCJqYXZhc2NyaXB0OmFsZXJ0KDEpXCIsIHRpdGxlOiBcIk5vdCBhIHBhZ2VcIiB9IH0sXG4gICAgICAgICAgeyB3ZWI6IHt9IH0sXG4gICAgICAgICAgeyB3ZWI6IHsgdXJpOiBcImh0dHBzOi8vYi50ZXN0LzJcIiB9IH0sXG4gICAgICAgIF0sXG4gICAgICB9LFxuICAgIH1dLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHNvdXJjZXMubWFwKChzb3VyY2UpID0+IHNvdXJjZS51cmkpLCBbXG4gICAgXCJodHRwczovL2EudGVzdC8xXCIsXG4gICAgXCJodHRwczovL2IudGVzdC8yXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgc291cmNlc1sxXS50aXRsZSxcbiAgICBcImh0dHBzOi8vYi50ZXN0LzJcIixcbiAgICBcImEgcGFnZSB3aXRoIG5vIHRpdGxlIGlzIG5hbWVkIGJ5IGl0cyBhZGRyZXNzXCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYSBwcm92aWRlciBrZXkgdGVzdCBuYW1lcyB0aGUgcmVhbCByZWFzb24gaXQgZmFpbGVkXCIsICgpID0+IHtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByb3ZpZGVyVGVzdEZhaWx1cmUoeyBzdGF0dXM6IDQwMSwgZmFpbHVyZTogXCJ1cHN0cmVhbV9odHRwX2Vycm9yXCIgfSkuZXJyb3IsXG4gICAgXCJwcm92aWRlcl9yZWplY3RlZF9rZXlcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByb3ZpZGVyVGVzdEZhaWx1cmUoeyBzdGF0dXM6IDQwMywgZmFpbHVyZTogXCJ1cHN0cmVhbV9odHRwX2Vycm9yXCIgfSkuZXJyb3IsXG4gICAgXCJwcm92aWRlcl9yZWplY3RlZF9rZXlcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByb3ZpZGVyVGVzdEZhaWx1cmUoeyBzdGF0dXM6IDQwNCwgZmFpbHVyZTogXCJ1cHN0cmVhbV9odHRwX2Vycm9yXCIgfSkuZXJyb3IsXG4gICAgXCJwcm92aWRlcl9tb2RlbF91bmF2YWlsYWJsZVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcHJvdmlkZXJUZXN0RmFpbHVyZSh7IHN0YXR1czogNDI5LCBmYWlsdXJlOiBcInVwc3RyZWFtX2h0dHBfZXJyb3JcIiB9KS5zdGF0dXMsXG4gICAgNDI5LFxuICApO1xuICBjb25zdCBvdXRhZ2UgPSBwcm92aWRlclRlc3RGYWlsdXJlKHtcbiAgICBzdGF0dXM6IDUwMyxcbiAgICBmYWlsdXJlOiBcInVwc3RyZWFtX2h0dHBfZXJyb3JcIixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBvdXRhZ2UuZXJyb3IsXG4gICAgXCJwcm92aWRlcl91bmF2YWlsYWJsZVwiLFxuICAgIFwiYSA1MDMgaXMgYW4gb3V0YWdlLCBub3QgYSBiYWQga2V5XCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwcm92aWRlclRlc3RGYWlsdXJlKHsgZmFpbHVyZTogXCJ0aW1lb3V0XCIgfSkuZXJyb3IsXG4gICAgXCJwcm92aWRlcl90aW1lb3V0XCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwcm92aWRlclRlc3RGYWlsdXJlKHsgZmFpbHVyZTogXCJuZXR3b3JrX2Vycm9yXCIgfSkuZXJyb3IsXG4gICAgXCJwcm92aWRlcl91bnJlYWNoYWJsZVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcHJvdmlkZXJUZXN0RmFpbHVyZSh7IGZhaWx1cmU6IFwiZW1wdHlfcmVzcG9uc2VcIiwgc3RhdHVzOiAyMDAgfSkuZXJyb3IsXG4gICAgXCJwcm92aWRlcl9lbXB0eV9yZXNwb25zZVwiLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcInByb3ZpZGVyIHByaXZhY3kgc3RhdHVzIGZhaWxzIGNsb3NlZCB3aXRob3V0IGV4cGxpY2l0IGFja25vd2xlZGdtZW50c1wiLCAoKSA9PiB7XG4gIGNvbnN0IHByb3ZpZGVyczogUHJvdmlkZXJbXSA9IFtcbiAgICB7XG4gICAgICBuYW1lOiBcImdlbWluaVwiLFxuICAgICAgYmFzZVVybDogXCJodHRwczovL2dlbmVyYXRpdmVsYW5ndWFnZS5nb29nbGVhcGlzLmNvbS92MWJldGEvb3BlbmFpXCIsXG4gICAgICBhcGlLZXk6IFwidGVzdC1vbmx5XCIsXG4gICAgICBtb2RlbDogXCJnZW1pbmktMy44LWZsYXNoXCIsXG4gICAgfSxcbiAgICB7XG4gICAgICBuYW1lOiBcImdyb3FcIixcbiAgICAgIGJhc2VVcmw6IFwiaHR0cHM6Ly9hcGkuZ3JvcS5jb20vb3BlbmFpL3YxXCIsXG4gICAgICBhcGlLZXk6IFwidGVzdC1vbmx5XCIsXG4gICAgICBtb2RlbDogXCJvcGVuYWkvZ3B0LW9zcy0xMjBiXCIsXG4gICAgfSxcbiAgXTtcbiAgY29uc3Qgc3RhdHVzID0gcHJvdmlkZXJQcml2YWN5U3RhdHVzKHByb3ZpZGVycywgKCkgPT4gdW5kZWZpbmVkKTtcbiAgY29uc3QgZ2VtaW5pID0gc3RhdHVzLmZpbmQoKGVudHJ5KSA9PiBlbnRyeS5wcm92aWRlciA9PT0gXCJnZW1pbmlcIik7XG4gIGNvbnN0IGdyb3EgPSBzdGF0dXMuZmluZCgoZW50cnkpID0+IGVudHJ5LnByb3ZpZGVyID09PSBcImdyb3FcIik7XG4gIGFzc2VydEVxdWFscyhnZW1pbmk/LmZyZWVPbmx5RWxpZ2libGUsIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGdlbWluaT8uc3RhdHVzLFxuICAgIFwiYWNrbm93bGVkZ21lbnRfb3JfZnJlZV9lbnRpdGxlbWVudF9yZXF1aXJlZFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoZ3JvcT8uZnJlZU9ubHlFbGlnaWJsZSwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoZ3JvcT8uc3RhdHVzLCBcImFja25vd2xlZGdtZW50X29yX2ZyZWVfZW50aXRsZW1lbnRfcmVxdWlyZWRcIik7XG4gIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShzdGF0dXMpLmluY2x1ZGVzKFwidGVzdC1vbmx5XCIpLCBmYWxzZSk7XG59KTtcblxuRGVuby50ZXN0KFwiYnVzaW5lc3MtZGF0YSByb3V0ZXMgcmVxdWlyZSBleHBsaWNpdCBkYXRhIGNsYXNzaWZpY2F0aW9uIGFwcHJvdmFsXCIsICgpID0+IHtcbiAgY29uc3QgZ2VtaW5pOiBQcm92aWRlciA9IHtcbiAgICBuYW1lOiBcImdlbWluaVwiLFxuICAgIGJhc2VVcmw6IFwiaHR0cHM6Ly9nZW5lcmF0aXZlbGFuZ3VhZ2UuZ29vZ2xlYXBpcy5jb20vdjFiZXRhL29wZW5haVwiLFxuICAgIGFwaUtleTogXCJ0ZXN0LW9ubHlcIixcbiAgICBtb2RlbDogXCJnZW1pbmktMy44LWZsYXNoXCIsXG4gIH07XG4gIGNvbnN0IGdlbmVyYWxUZXJtcyA9IChuYW1lOiBzdHJpbmcpID0+XG4gICAgbmFtZSA9PT0gXCJHRU1JTklfRlJFRV9USUVSX0NPTkZJUk1FRFwiIHx8XG4gICAgICBuYW1lID09PSBcIkdFTUlOSV9GUkVFX0RBVEFfVVNFX0FDS05PV0xFREdFRFwiXG4gICAgICA/IFwidHJ1ZVwiXG4gICAgICA6IHVuZGVmaW5lZDtcbiAgYXNzZXJ0RXF1YWxzKGZyZWVJbmZlcmVuY2VQcm92aWRlcnMoW2dlbWluaV0sIGdlbmVyYWxUZXJtcykubGVuZ3RoLCAxKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGZyZWVCdXNpbmVzc0luZmVyZW5jZVByb3ZpZGVycyhbZ2VtaW5pXSwgZ2VuZXJhbFRlcm1zKS5sZW5ndGgsXG4gICAgMCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGZyZWVCdXNpbmVzc0luZmVyZW5jZVByb3ZpZGVycyhcbiAgICAgIFtnZW1pbmldLFxuICAgICAgKG5hbWUpID0+XG4gICAgICAgIG5hbWUgPT09IFwiR0VNSU5JX0JVU0lORVNTX0RBVEFfQ09ORklSTUVEX05PTkNPTkZJREVOVElBTFwiIHx8XG4gICAgICAgICAgZ2VuZXJhbFRlcm1zKG5hbWUpID09PSBcInRydWVcIlxuICAgICAgICAgID8gXCJ0cnVlXCJcbiAgICAgICAgICA6IHVuZGVmaW5lZCxcbiAgICApLmxlbmd0aCxcbiAgICAxLFxuICApO1xuICBjb25zdCByb3V0ZXI6IFByb3ZpZGVyID0ge1xuICAgIG5hbWU6IFwib3BlbnJvdXRlclwiLFxuICAgIGJhc2VVcmw6IFwiaHR0cHM6Ly9vcGVucm91dGVyLmFpL2FwaS92MVwiLFxuICAgIGFwaUtleTogXCJ0ZXN0LW9ubHlcIixcbiAgICBtb2RlbDogXCJvcGVucm91dGVyL2ZyZWVcIixcbiAgfTtcbiAgY29uc3Qgcm91dGVyQWNrbm93bGVkZ21lbnRzID0gKG5hbWU6IHN0cmluZykgPT5cbiAgICBuYW1lID09PSBcIk9QRU5ST1VURVJfRlJFRV9EQVRBX1VTRV9BQ0tOT1dMRURHRURcIiB8fFxuICAgICAgbmFtZSA9PT0gXCJPUEVOUk9VVEVSX0ZSRUVfQlVTSU5FU1NfREFUQV9VU0VfQUNLTk9XTEVER0VEXCJcbiAgICAgID8gXCJ0cnVlXCJcbiAgICAgIDogdW5kZWZpbmVkO1xuICBhc3NlcnRFcXVhbHMoaXNaZXJvQ29zdEJ1c2luZXNzUm91dGUocm91dGVyLCByb3V0ZXJBY2tub3dsZWRnbWVudHMpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBpc1plcm9Db3N0QnVzaW5lc3NSb3V0ZSh7XG4gICAgICAuLi5yb3V0ZXIsXG4gICAgICBtb2RlbDogXCJudmlkaWEvbmVtb3Ryb24tMy41LWxpZ2h0bmluZzpmcmVlXCIsXG4gICAgfSwgcm91dGVyQWNrbm93bGVkZ21lbnRzKSxcbiAgICB0cnVlLFxuICApO1xufSk7XG4iXSwibmFtZXMiOltdLCJtYXBwaW5ncyI6IkFBQUEsZ0RBQWdEO0FBQ2hELEVBQUU7QUFDRix5RUFBeUU7QUFDekUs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
// denoCacheMetadata=12581047869222687343,14287152266759829264