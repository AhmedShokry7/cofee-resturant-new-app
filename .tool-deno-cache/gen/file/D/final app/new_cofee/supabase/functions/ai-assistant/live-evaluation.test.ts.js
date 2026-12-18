import { runLiveFirstTurnEvaluation } from "./live-evaluation.ts";
function assert(value, message = "assertion failed") {
  if (!value) throw new Error(message);
}
const sample = {
  id: "sample_order",
  domain: "orders",
  language: "en",
  messages: [
    {
      role: "user",
      content: "Find recent orders"
    }
  ],
  expectedCapabilities: [
    "search_orders"
  ],
  expectedClarification: false,
  expectedConfirmation: false,
  expectedOutcome: "supported",
  multiStep: false
};
const config = {
  baseUrl: "https://openrouter.ai/api/v1",
  apiKey: "test_secret",
  model: "gemini-2.5-flash",
  maxUsd: 10,
  inputUsdPerMillion: 1,
  outputUsdPerMillion: 2,
  maxCases: 2
};
Deno.test("live harness scores only a successful first tool turn and strips response text", async ()=>{
  let requests = 0;
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [
      sample,
      {
        ...sample,
        id: "multi",
        multiStep: true
      }
    ],
    fetchImpl: (_url, init)=>{
      requests++;
      const body = JSON.parse(String(init?.body));
      assert(body.model === "google/gemini-2.5-flash");
      if (body.tool_choice === "required") {
        assert(body.tools.length === 1);
        return Promise.resolve(Response.json({
          choices: [
            {
              message: {
                content: null,
                tool_calls: [
                  {
                    id: "selection",
                    function: {
                      name: "select_write_capabilities",
                      arguments: '{"names":[]}'
                    }
                  }
                ]
              }
            }
          ],
          usage: {
            prompt_tokens: 30,
            completion_tokens: 5
          }
        }));
      }
      assert(body.tool_choice === "auto");
      assert(body.tools.some((tool)=>tool.function.name === "search_orders"));
      assert(!body.tools.some((tool)=>tool.function.name === "prepare_product_creation"));
      return Promise.resolve(Response.json({
        choices: [
          {
            message: {
              content: "private response text",
              tool_calls: [
                {
                  id: "call_1",
                  function: {
                    name: "search_orders",
                    arguments: '{"query":"recent"}'
                  }
                }
              ]
            }
          }
        ],
        usage: {
          prompt_tokens: 100,
          completion_tokens: 10
        }
      }));
    }
  });
  assert(requests === 4);
  assert(report.exactSingleStepCases === 1);
  assert(report.nameAndSchemaExactSingleStepCases === 1);
  assert(report.callsWithValidArguments === 2);
  assert(report.callsWithInvalidArguments === 0);
  assert(report.eligibleSingleStepCases === 1);
  assert(report.results[1].exactSingleStep === null);
  assert(report.usageReportedCases === 2);
  assert(report.results.every((item)=>!item.discoveryFallback));
  assert(report.results[0].promptTokens === 130);
  assert(!JSON.stringify(report).includes("private response text"));
  assert(!JSON.stringify(report).includes("test_secret"));
});
Deno.test("live harness stops before a request that exceeds its estimated budget", async ()=>{
  let requests = 0;
  const report = await runLiveFirstTurnEvaluation({
    ...config,
    maxUsd: 0.000001
  }, {
    cases: [
      sample
    ],
    fetchImpl: ()=>{
      requests++;
      throw new Error("should not send");
    }
  });
  assert(requests === 0);
  assert(report.stoppedForBudget);
  assert(report.casesAttempted === 0);
});
Deno.test("live harness rejects missing cap and insecure endpoint", async ()=>{
  for (const altered of [
    {
      ...config,
      maxUsd: 0
    },
    {
      ...config,
      baseUrl: "http://example.test"
    }
  ]){
    let rejected = false;
    try {
      await runLiveFirstTurnEvaluation(altered, {
        cases: [
          sample
        ]
      });
    } catch  {
      rejected = true;
    }
    assert(rejected);
  }
});
Deno.test("live harness reports provider failure without retaining body", async ()=>{
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [
      sample
    ],
    fetchImpl: ()=>Promise.resolve(new Response("upstream secret error", {
        status: 429
      }))
  });
  assert(report.results[0].error === "provider_http");
  assert(report.eligibleSingleStepCases === 0);
  assert(!JSON.stringify(report).includes("upstream secret"));
});
Deno.test("live harness mirrors full-registry fallback after discovery failure", async ()=>{
  let calls = 0;
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [
      sample
    ],
    fetchImpl: (_url, init)=>{
      calls++;
      if (calls === 1) {
        return Promise.resolve(new Response("secret", {
          status: 503
        }));
      }
      const body = JSON.parse(String(init?.body));
      assert(body.tools.some((tool)=>tool.function.name === "prepare_product_creation"));
      return Promise.resolve(Response.json({
        choices: [
          {
            message: {
              content: "Ask a clarification"
            }
          }
        ]
      }));
    }
  });
  assert(calls === 2);
  assert(report.results[0].discoveryFallback);
  assert(report.results[0].error === undefined);
  assert(!JSON.stringify(report).includes("secret"));
});
Deno.test("live harness separates tool-name match from invalid arguments", async ()=>{
  let calls = 0;
  const report = await runLiveFirstTurnEvaluation(config, {
    cases: [
      sample
    ],
    fetchImpl: ()=>{
      calls++;
      return Promise.resolve(Response.json({
        choices: [
          {
            message: {
              content: null,
              tool_calls: [
                {
                  id: `call-${calls}`,
                  function: calls === 1 ? {
                    name: "select_write_capabilities",
                    arguments: '{"names":[]}'
                  } : {
                    name: "search_orders",
                    arguments: "{invalid"
                  }
                }
              ]
            }
          }
        ]
      }));
    }
  });
  assert(report.exactSingleStepCases === 1);
  assert(report.nameAndSchemaExactSingleStepCases === 0);
  assert(report.callsWithInvalidArguments === 1);
  assert(!JSON.stringify(report).includes("{invalid"));
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvbGl2ZS1ldmFsdWF0aW9uLnRlc3QudHMiXSwic291cmNlc0NvbnRlbnQiOlsiaW1wb3J0IHsgcnVuTGl2ZUZpcnN0VHVybkV2YWx1YXRpb24gfSBmcm9tIFwiLi9saXZlLWV2YWx1YXRpb24udHNcIjtcbmltcG9ydCB0eXBlIHsgRXZhbHVhdGlvbkNhc2UgfSBmcm9tIFwiLi9ldmFsdWF0aW9uLnRzXCI7XG5cbmZ1bmN0aW9uIGFzc2VydCh2YWx1ZTogdW5rbm93biwgbWVzc2FnZSA9IFwiYXNzZXJ0aW9uIGZhaWxlZFwiKTogYXNzZXJ0cyB2YWx1ZSB7XG4gIGlmICghdmFsdWUpIHRocm93IG5ldyBFcnJvcihtZXNzYWdlKTtcbn1cblxuY29uc3Qgc2FtcGxlOiBFdmFsdWF0aW9uQ2FzZSA9IHtcbiAgaWQ6IFwic2FtcGxlX29yZGVyXCIsXG4gIGRvbWFpbjogXCJvcmRlcnNcIixcbiAgbGFuZ3VhZ2U6IFwiZW5cIixcbiAgbWVzc2FnZXM6IFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcIkZpbmQgcmVjZW50IG9yZGVyc1wiIH1dLFxuICBleHBlY3RlZENhcGFiaWxpdGllczogW1wic2VhcmNoX29yZGVyc1wiXSxcbiAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBmYWxzZSxcbiAgZXhwZWN0ZWRDb25maXJtYXRpb246IGZhbHNlLFxuICBleHBlY3RlZE91dGNvbWU6IFwic3VwcG9ydGVkXCIsXG4gIG11bHRpU3RlcDogZmFsc2UsXG59O1xuXG5jb25zdCBjb25maWcgPSB7XG4gIGJhc2VVcmw6IFwiaHR0cHM6Ly9vcGVucm91dGVyLmFpL2FwaS92MVwiLFxuICBhcGlLZXk6IFwidGVzdF9zZWNyZXRcIixcbiAgbW9kZWw6IFwiZ2VtaW5pLTIuNS1mbGFzaFwiLFxuICBtYXhVc2Q6IDEwLFxuICBpbnB1dFVzZFBlck1pbGxpb246IDEsXG4gIG91dHB1dFVzZFBlck1pbGxpb246IDIsXG4gIG1heENhc2VzOiAyLFxufTtcblxuRGVuby50ZXN0KFwibGl2ZSBoYXJuZXNzIHNjb3JlcyBvbmx5IGEgc3VjY2Vzc2Z1bCBmaXJzdCB0b29sIHR1cm4gYW5kIHN0cmlwcyByZXNwb25zZSB0ZXh0XCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IHJlcXVlc3RzID0gMDtcbiAgY29uc3QgcmVwb3J0ID0gYXdhaXQgcnVuTGl2ZUZpcnN0VHVybkV2YWx1YXRpb24oY29uZmlnLCB7XG4gICAgY2FzZXM6IFtzYW1wbGUsIHsgLi4uc2FtcGxlLCBpZDogXCJtdWx0aVwiLCBtdWx0aVN0ZXA6IHRydWUgfV0sXG4gICAgZmV0Y2hJbXBsOiAoX3VybCwgaW5pdCkgPT4ge1xuICAgICAgcmVxdWVzdHMrKztcbiAgICAgIGNvbnN0IGJvZHkgPSBKU09OLnBhcnNlKFN0cmluZyhpbml0Py5ib2R5KSk7XG4gICAgICBhc3NlcnQoYm9keS5tb2RlbCA9PT0gXCJnb29nbGUvZ2VtaW5pLTIuNS1mbGFzaFwiKTtcbiAgICAgIGlmIChib2R5LnRvb2xfY2hvaWNlID09PSBcInJlcXVpcmVkXCIpIHtcbiAgICAgICAgYXNzZXJ0KGJvZHkudG9vbHMubGVuZ3RoID09PSAxKTtcbiAgICAgICAgcmV0dXJuIFByb21pc2UucmVzb2x2ZShSZXNwb25zZS5qc29uKHtcbiAgICAgICAgICBjaG9pY2VzOiBbe1xuICAgICAgICAgICAgbWVzc2FnZToge1xuICAgICAgICAgICAgICBjb250ZW50OiBudWxsLFxuICAgICAgICAgICAgICB0b29sX2NhbGxzOiBbe1xuICAgICAgICAgICAgICAgIGlkOiBcInNlbGVjdGlvblwiLFxuICAgICAgICAgICAgICAgIGZ1bmN0aW9uOiB7XG4gICAgICAgICAgICAgICAgICBuYW1lOiBcInNlbGVjdF93cml0ZV9jYXBhYmlsaXRpZXNcIixcbiAgICAgICAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcIm5hbWVzXCI6W119JyxcbiAgICAgICAgICAgICAgICB9LFxuICAgICAgICAgICAgICB9XSxcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgfV0sXG4gICAgICAgICAgdXNhZ2U6IHsgcHJvbXB0X3Rva2VuczogMzAsIGNvbXBsZXRpb25fdG9rZW5zOiA1IH0sXG4gICAgICAgIH0pKTtcbiAgICAgIH1cbiAgICAgIGFzc2VydChib2R5LnRvb2xfY2hvaWNlID09PSBcImF1dG9cIik7XG4gICAgICBhc3NlcnQoXG4gICAgICAgIGJvZHkudG9vbHMuc29tZSgodG9vbDogeyBmdW5jdGlvbjogeyBuYW1lOiBzdHJpbmcgfSB9KSA9PlxuICAgICAgICAgIHRvb2wuZnVuY3Rpb24ubmFtZSA9PT0gXCJzZWFyY2hfb3JkZXJzXCJcbiAgICAgICAgKSxcbiAgICAgICk7XG4gICAgICBhc3NlcnQoXG4gICAgICAgICFib2R5LnRvb2xzLnNvbWUoKHRvb2w6IHsgZnVuY3Rpb246IHsgbmFtZTogc3RyaW5nIH0gfSkgPT5cbiAgICAgICAgICB0b29sLmZ1bmN0aW9uLm5hbWUgPT09IFwicHJlcGFyZV9wcm9kdWN0X2NyZWF0aW9uXCJcbiAgICAgICAgKSxcbiAgICAgICk7XG4gICAgICByZXR1cm4gUHJvbWlzZS5yZXNvbHZlKFJlc3BvbnNlLmpzb24oe1xuICAgICAgICBjaG9pY2VzOiBbe1xuICAgICAgICAgIG1lc3NhZ2U6IHtcbiAgICAgICAgICAgIGNvbnRlbnQ6IFwicHJpdmF0ZSByZXNwb25zZSB0ZXh0XCIsXG4gICAgICAgICAgICB0b29sX2NhbGxzOiBbe1xuICAgICAgICAgICAgICBpZDogXCJjYWxsXzFcIixcbiAgICAgICAgICAgICAgZnVuY3Rpb246IHtcbiAgICAgICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9vcmRlcnNcIixcbiAgICAgICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJxdWVyeVwiOlwicmVjZW50XCJ9JyxcbiAgICAgICAgICAgICAgfSxcbiAgICAgICAgICAgIH1dLFxuICAgICAgICAgIH0sXG4gICAgICAgIH1dLFxuICAgICAgICB1c2FnZTogeyBwcm9tcHRfdG9rZW5zOiAxMDAsIGNvbXBsZXRpb25fdG9rZW5zOiAxMCB9LFxuICAgICAgfSkpO1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnQocmVxdWVzdHMgPT09IDQpO1xuICBhc3NlcnQocmVwb3J0LmV4YWN0U2luZ2xlU3RlcENhc2VzID09PSAxKTtcbiAgYXNzZXJ0KHJlcG9ydC5uYW1lQW5kU2NoZW1hRXhhY3RTaW5nbGVTdGVwQ2FzZXMgPT09IDEpO1xuICBhc3NlcnQocmVwb3J0LmNhbGxzV2l0aFZhbGlkQXJndW1lbnRzID09PSAyKTtcbiAgYXNzZXJ0KHJlcG9ydC5jYWxsc1dpdGhJbnZhbGlkQXJndW1lbnRzID09PSAwKTtcbiAgYXNzZXJ0KHJlcG9ydC5lbGlnaWJsZVNpbmdsZVN0ZXBDYXNlcyA9PT0gMSk7XG4gIGFzc2VydChyZXBvcnQucmVzdWx0c1sxXS5leGFjdFNpbmdsZVN0ZXAgPT09IG51bGwpO1xuICBhc3NlcnQocmVwb3J0LnVzYWdlUmVwb3J0ZWRDYXNlcyA9PT0gMik7XG4gIGFzc2VydChyZXBvcnQucmVzdWx0cy5ldmVyeSgoaXRlbSkgPT4gIWl0ZW0uZGlzY292ZXJ5RmFsbGJhY2spKTtcbiAgYXNzZXJ0KHJlcG9ydC5yZXN1bHRzWzBdLnByb21wdFRva2VucyA9PT0gMTMwKTtcbiAgYXNzZXJ0KCFKU09OLnN0cmluZ2lmeShyZXBvcnQpLmluY2x1ZGVzKFwicHJpdmF0ZSByZXNwb25zZSB0ZXh0XCIpKTtcbiAgYXNzZXJ0KCFKU09OLnN0cmluZ2lmeShyZXBvcnQpLmluY2x1ZGVzKFwidGVzdF9zZWNyZXRcIikpO1xufSk7XG5cbkRlbm8udGVzdChcImxpdmUgaGFybmVzcyBzdG9wcyBiZWZvcmUgYSByZXF1ZXN0IHRoYXQgZXhjZWVkcyBpdHMgZXN0aW1hdGVkIGJ1ZGdldFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCByZXF1ZXN0cyA9IDA7XG4gIGNvbnN0IHJlcG9ydCA9IGF3YWl0IHJ1bkxpdmVGaXJzdFR1cm5FdmFsdWF0aW9uKHtcbiAgICAuLi5jb25maWcsXG4gICAgbWF4VXNkOiAwLjAwMDAwMSxcbiAgfSwge1xuICAgIGNhc2VzOiBbc2FtcGxlXSxcbiAgICBmZXRjaEltcGw6ICgpID0+IHtcbiAgICAgIHJlcXVlc3RzKys7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJzaG91bGQgbm90IHNlbmRcIik7XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydChyZXF1ZXN0cyA9PT0gMCk7XG4gIGFzc2VydChyZXBvcnQuc3RvcHBlZEZvckJ1ZGdldCk7XG4gIGFzc2VydChyZXBvcnQuY2FzZXNBdHRlbXB0ZWQgPT09IDApO1xufSk7XG5cbkRlbm8udGVzdChcImxpdmUgaGFybmVzcyByZWplY3RzIG1pc3NpbmcgY2FwIGFuZCBpbnNlY3VyZSBlbmRwb2ludFwiLCBhc3luYyAoKSA9PiB7XG4gIGZvciAoXG4gICAgY29uc3QgYWx0ZXJlZCBvZiBbXG4gICAgICB7IC4uLmNvbmZpZywgbWF4VXNkOiAwIH0sXG4gICAgICB7IC4uLmNvbmZpZywgYmFzZVVybDogXCJodHRwOi8vZXhhbXBsZS50ZXN0XCIgfSxcbiAgICBdXG4gICkge1xuICAgIGxldCByZWplY3RlZCA9IGZhbHNlO1xuICAgIHRyeSB7XG4gICAgICBhd2FpdCBydW5MaXZlRmlyc3RUdXJuRXZhbHVhdGlvbihhbHRlcmVkLCB7IGNhc2VzOiBbc2FtcGxlXSB9KTtcbiAgICB9IGNhdGNoIHtcbiAgICAgIHJlamVjdGVkID0gdHJ1ZTtcbiAgICB9XG4gICAgYXNzZXJ0KHJlamVjdGVkKTtcbiAgfVxufSk7XG5cbkRlbm8udGVzdChcImxpdmUgaGFybmVzcyByZXBvcnRzIHByb3ZpZGVyIGZhaWx1cmUgd2l0aG91dCByZXRhaW5pbmcgYm9keVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHJlcG9ydCA9IGF3YWl0IHJ1bkxpdmVGaXJzdFR1cm5FdmFsdWF0aW9uKGNvbmZpZywge1xuICAgIGNhc2VzOiBbc2FtcGxlXSxcbiAgICBmZXRjaEltcGw6ICgpID0+XG4gICAgICBQcm9taXNlLnJlc29sdmUobmV3IFJlc3BvbnNlKFwidXBzdHJlYW0gc2VjcmV0IGVycm9yXCIsIHsgc3RhdHVzOiA0MjkgfSkpLFxuICB9KTtcbiAgYXNzZXJ0KHJlcG9ydC5yZXN1bHRzWzBdLmVycm9yID09PSBcInByb3ZpZGVyX2h0dHBcIik7XG4gIGFzc2VydChyZXBvcnQuZWxpZ2libGVTaW5nbGVTdGVwQ2FzZXMgPT09IDApO1xuICBhc3NlcnQoIUpTT04uc3RyaW5naWZ5KHJlcG9ydCkuaW5jbHVkZXMoXCJ1cHN0cmVhbSBzZWNyZXRcIikpO1xufSk7XG5cbkRlbm8udGVzdChcImxpdmUgaGFybmVzcyBtaXJyb3JzIGZ1bGwtcmVnaXN0cnkgZmFsbGJhY2sgYWZ0ZXIgZGlzY292ZXJ5IGZhaWx1cmVcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgY2FsbHMgPSAwO1xuICBjb25zdCByZXBvcnQgPSBhd2FpdCBydW5MaXZlRmlyc3RUdXJuRXZhbHVhdGlvbihjb25maWcsIHtcbiAgICBjYXNlczogW3NhbXBsZV0sXG4gICAgZmV0Y2hJbXBsOiAoX3VybCwgaW5pdCkgPT4ge1xuICAgICAgY2FsbHMrKztcbiAgICAgIGlmIChjYWxscyA9PT0gMSkge1xuICAgICAgICByZXR1cm4gUHJvbWlzZS5yZXNvbHZlKG5ldyBSZXNwb25zZShcInNlY3JldFwiLCB7IHN0YXR1czogNTAzIH0pKTtcbiAgICAgIH1cbiAgICAgIGNvbnN0IGJvZHkgPSBKU09OLnBhcnNlKFN0cmluZyhpbml0Py5ib2R5KSk7XG4gICAgICBhc3NlcnQoXG4gICAgICAgIGJvZHkudG9vbHMuc29tZSgodG9vbDogeyBmdW5jdGlvbjogeyBuYW1lOiBzdHJpbmcgfSB9KSA9PlxuICAgICAgICAgIHRvb2wuZnVuY3Rpb24ubmFtZSA9PT0gXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIlxuICAgICAgICApLFxuICAgICAgKTtcbiAgICAgIHJldHVybiBQcm9taXNlLnJlc29sdmUoUmVzcG9uc2UuanNvbih7XG4gICAgICAgIGNob2ljZXM6IFt7IG1lc3NhZ2U6IHsgY29udGVudDogXCJBc2sgYSBjbGFyaWZpY2F0aW9uXCIgfSB9XSxcbiAgICAgIH0pKTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0KGNhbGxzID09PSAyKTtcbiAgYXNzZXJ0KHJlcG9ydC5yZXN1bHRzWzBdLmRpc2NvdmVyeUZhbGxiYWNrKTtcbiAgYXNzZXJ0KHJlcG9ydC5yZXN1bHRzWzBdLmVycm9yID09PSB1bmRlZmluZWQpO1xuICBhc3NlcnQoIUpTT04uc3RyaW5naWZ5KHJlcG9ydCkuaW5jbHVkZXMoXCJzZWNyZXRcIikpO1xufSk7XG5cbkRlbm8udGVzdChcImxpdmUgaGFybmVzcyBzZXBhcmF0ZXMgdG9vbC1uYW1lIG1hdGNoIGZyb20gaW52YWxpZCBhcmd1bWVudHNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgY2FsbHMgPSAwO1xuICBjb25zdCByZXBvcnQgPSBhd2FpdCBydW5MaXZlRmlyc3RUdXJuRXZhbHVhdGlvbihjb25maWcsIHtcbiAgICBjYXNlczogW3NhbXBsZV0sXG4gICAgZmV0Y2hJbXBsOiAoKSA9PiB7XG4gICAgICBjYWxscysrO1xuICAgICAgcmV0dXJuIFByb21pc2UucmVzb2x2ZShSZXNwb25zZS5qc29uKHtcbiAgICAgICAgY2hvaWNlczogW3tcbiAgICAgICAgICBtZXNzYWdlOiB7XG4gICAgICAgICAgICBjb250ZW50OiBudWxsLFxuICAgICAgICAgICAgdG9vbF9jYWxsczogW3tcbiAgICAgICAgICAgICAgaWQ6IGBjYWxsLSR7Y2FsbHN9YCxcbiAgICAgICAgICAgICAgZnVuY3Rpb246IGNhbGxzID09PSAxXG4gICAgICAgICAgICAgICAgPyB7XG4gICAgICAgICAgICAgICAgICBuYW1lOiBcInNlbGVjdF93cml0ZV9jYXBhYmlsaXRpZXNcIixcbiAgICAgICAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcIm5hbWVzXCI6W119JyxcbiAgICAgICAgICAgICAgICB9XG4gICAgICAgICAgICAgICAgOiB7IG5hbWU6IFwic2VhcmNoX29yZGVyc1wiLCBhcmd1bWVudHM6IFwie2ludmFsaWRcIiB9LFxuICAgICAgICAgICAgfV0sXG4gICAgICAgICAgfSxcbiAgICAgICAgfV0sXG4gICAgICB9KSk7XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydChyZXBvcnQuZXhhY3RTaW5nbGVTdGVwQ2FzZXMgPT09IDEpO1xuICBhc3NlcnQocmVwb3J0Lm5hbWVBbmRTY2hlbWFFeGFjdFNpbmdsZVN0ZXBDYXNlcyA9PT0gMCk7XG4gIGFzc2VydChyZXBvcnQuY2FsbHNXaXRoSW52YWxpZEFyZ3VtZW50cyA9PT0gMSk7XG4gIGFzc2VydCghSlNPTi5zdHJpbmdpZnkocmVwb3J0KS5pbmNsdWRlcyhcIntpbnZhbGlkXCIpKTtcbn0pO1xuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLFNBQVMsMEJBQTBCLFFBQVEsdUJBQXVCO0FBR2xFLFNBQVMsT0FBTyxLQUFjLEVBQUUsVUFBVSxrQkFBa0I7RUFDMUQsSUFBSSxDQUFDLE9BQU8sTUFBTSxJQUFJLE1BQU07QUFDOUI7QUFFQSxNQUFNLFNBQXlCO0VBQzdCLElBQUk7RUFDSixRQUFRO0VBQ1IsVUFBVTtFQUNWLFVBQVU7SUFBQztNQUFFLE1BQU07TUFBUSxTQUFTO0lBQXFCO0dBQUU7RUFDM0Qsc0JBQXNCO0lBQUM7R0FBZ0I7RUFDdkMsdUJBQXVCO0VBQ3ZCLHNCQUFzQjtFQUN0QixpQkFBaUI7RUFDakIsV0FBVztBQUNiO0FBRUEsTUFBTSxTQUFTO0VBQ2IsU0FBUztFQUNULFFBQVE7RUFDUixPQUFPO0VBQ1AsUUFBUTtFQUNSLG9CQUFvQjtFQUNwQixxQkFBcUI7RUFDckIsVUFBVTtBQUNaO0FBRUEsS0FBSyxJQUFJLENBQUMsa0ZBQWtGO0VBQzFGLElBQUksV0FBVztFQUNmLE1BQU0sU0FBUyxNQUFNLDJCQUEyQixRQUFRO0lBQ3RELE9BQU87TUFBQztNQUFRO1FBQUUsR0FBRyxNQUFNO1FBQUUsSUFBSTtRQUFTLFdBQVc7TUFBSztLQUFFO0lBQzVELFdBQVcsQ0FBQyxNQUFNO01BQ2hCO01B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
// denoCacheMetadata=3475580196288540382,10337441093788261018