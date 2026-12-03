// Isolated simulated payment adapter for Phase 1.3 acceptance tests.
// This is not Tap, does not contact a payment provider, and fails closed unless
// deployed to the single explicitly authorized test project.
const AUTHORIZED_PROJECT_HOST = "webzzasosevzymftgszn.supabase.co";
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store"
    }
  });
}
function env(name) {
  const value = Deno.env.get(name);
  if (!value) throw new Error("missing_configuration");
  return value;
}
function publicApiKey() {
  const direct = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY");
  if (direct) return direct;
  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ?? "{}");
    return typeof keys.default === "string" ? keys.default : "";
  } catch  {
    return "";
  }
}
function serviceRoleKey() {
  const direct = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (direct) return direct;
  try {
    const keys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
    if (typeof keys.default === "string" && keys.default.length > 0) {
      return keys.default;
    }
  } catch  {
  // Fail closed below without returning configuration values.
  }
  throw new Error("missing_configuration");
}
export async function handleRequest(req, fetcher = fetch) {
  if (req.method !== "POST") return json({
    error: "method_not_allowed"
  }, 405);
  let projectUrl;
  try {
    projectUrl = new URL(env("SUPABASE_URL"));
  } catch  {
    return json({
      error: "harness_not_configured"
    }, 503);
  }
  if (projectUrl.protocol !== "https:" || projectUrl.hostname !== AUTHORIZED_PROJECT_HOST) {
    return json({
      error: "test_project_only"
    }, 403);
  }
  const apiKey = publicApiKey();
  if (!apiKey) return json({
    error: "harness_not_configured"
  }, 503);
  const authorization = req.headers.get("authorization") ?? "";
  const bearer = /^Bearer\s+([^\s]+)$/i.exec(authorization)?.[1];
  if (!bearer) return json({
    error: "unauthorized"
  }, 401);
  let body;
  try {
    body = await req.json();
  } catch  {
    return json({
      error: "invalid_request"
    }, 400);
  }
  if (!body || typeof body !== "object" || Array.isArray(body)) {
    return json({
      error: "invalid_request"
    }, 400);
  }
  const input = body;
  if (Object.keys(input).length !== 1 || typeof input.order_id !== "string" || !UUID_RE.test(input.order_id)) {
    return json({
      error: "invalid_order_id"
    }, 400);
  }
  let authResponse;
  try {
    authResponse = await fetcher(`${projectUrl.origin}/auth/v1/user`, {
      headers: {
        apikey: apiKey,
        authorization: `Bearer ${bearer}`
      }
    });
  } catch  {
    return json({
      error: "authentication_unavailable"
    }, 503);
  }
  if (!authResponse.ok) return json({
    error: "unauthorized"
  }, 401);
  let user;
  try {
    user = await authResponse.json();
  } catch  {
    return json({
      error: "unauthorized"
    }, 401);
  }
  if (typeof user.id !== "string" || !UUID_RE.test(user.id)) {
    return json({
      error: "unauthorized"
    }, 401);
  }
  let serviceKey;
  try {
    serviceKey = serviceRoleKey();
  } catch  {
    return json({
      error: "harness_not_configured"
    }, 503);
  }
  let paymentResponse;
  try {
    paymentResponse = await fetcher(`${projectUrl.origin}/rest/v1/rpc/complete_phase13_test_payment`, {
      method: "POST",
      headers: {
        apikey: serviceKey,
        authorization: `Bearer ${serviceKey}`,
        "content-profile": "public",
        "content-type": "application/json"
      },
      body: JSON.stringify({
        p_order_id: input.order_id,
        p_actor_user_id: user.id
      })
    });
  } catch  {
    return json({
      error: "test_payment_unavailable"
    }, 503);
  }
  if (!paymentResponse.ok) {
    if (paymentResponse.status === 401 || paymentResponse.status === 403) {
      return json({
        error: "test_customer_not_authorized"
      }, 403);
    }
    if (paymentResponse.status === 404) {
      return json({
        error: "test_order_not_found"
      }, 404);
    }
    if (paymentResponse.status === 400 || paymentResponse.status === 409) {
      return json({
        error: "test_order_not_eligible"
      }, 409);
    }
    return json({
      error: "test_payment_failed"
    }, 500);
  }
  let result;
  try {
    result = await paymentResponse.json();
  } catch  {
    return json({
      error: "test_payment_failed"
    }, 500);
  }
  if (result.simulated_test_payment !== true || result.provider !== "codex_phase13_test") {
    return json({
      error: "unexpected_test_payment_result"
    }, 500);
  }
  return json({
    ...result,
    environment: "test",
    real_payment: false
  });
}
if (import.meta.main) Deno.serve((req)=>handleRequest(req));
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9waGFzZTEzLXRlc3QtcGF5bWVudC9pbmRleC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBJc29sYXRlZCBzaW11bGF0ZWQgcGF5bWVudCBhZGFwdGVyIGZvciBQaGFzZSAxLjMgYWNjZXB0YW5jZSB0ZXN0cy5cbi8vIFRoaXMgaXMgbm90IFRhcCwgZG9lcyBub3QgY29udGFjdCBhIHBheW1lbnQgcHJvdmlkZXIsIGFuZCBmYWlscyBjbG9zZWQgdW5sZXNzXG4vLyBkZXBsb3llZCB0byB0aGUgc2luZ2xlIGV4cGxpY2l0bHkgYXV0aG9yaXplZCB0ZXN0IHByb2plY3QuXG50eXBlIEpzb24gPSBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbnR5cGUgRmV0Y2hlciA9IHR5cGVvZiBmZXRjaDtcblxuY29uc3QgQVVUSE9SSVpFRF9QUk9KRUNUX0hPU1QgPSBcIndlYnp6YXNvc2V2enltZnRnc3puLnN1cGFiYXNlLmNvXCI7XG5jb25zdCBVVUlEX1JFID1cbiAgL15bMC05YS1mXXs4fS1bMC05YS1mXXs0fS1bMS04XVswLTlhLWZdezN9LVs4OWFiXVswLTlhLWZdezN9LVswLTlhLWZdezEyfSQvaTtcblxuZnVuY3Rpb24ganNvbihib2R5OiBKc29uLCBzdGF0dXMgPSAyMDApOiBSZXNwb25zZSB7XG4gIHJldHVybiBuZXcgUmVzcG9uc2UoSlNPTi5zdHJpbmdpZnkoYm9keSksIHtcbiAgICBzdGF0dXMsXG4gICAgaGVhZGVyczoge1xuICAgICAgXCJjb250ZW50LXR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uOyBjaGFyc2V0PXV0Zi04XCIsXG4gICAgICBcImNhY2hlLWNvbnRyb2xcIjogXCJuby1zdG9yZVwiLFxuICAgIH0sXG4gIH0pO1xufVxuXG5mdW5jdGlvbiBlbnYobmFtZTogc3RyaW5nKTogc3RyaW5nIHtcbiAgY29uc3QgdmFsdWUgPSBEZW5vLmVudi5nZXQobmFtZSk7XG4gIGlmICghdmFsdWUpIHRocm93IG5ldyBFcnJvcihcIm1pc3NpbmdfY29uZmlndXJhdGlvblwiKTtcbiAgcmV0dXJuIHZhbHVlO1xufVxuXG5mdW5jdGlvbiBwdWJsaWNBcGlLZXkoKTogc3RyaW5nIHtcbiAgY29uc3QgZGlyZWN0ID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfUFVCTElTSEFCTEVfS0VZXCIpID8/XG4gICAgRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfQU5PTl9LRVlcIik7XG4gIGlmIChkaXJlY3QpIHJldHVybiBkaXJlY3Q7XG4gIHRyeSB7XG4gICAgY29uc3Qga2V5cyA9IEpTT04ucGFyc2UoRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfUFVCTElTSEFCTEVfS0VZU1wiKSA/PyBcInt9XCIpO1xuICAgIHJldHVybiB0eXBlb2Yga2V5cy5kZWZhdWx0ID09PSBcInN0cmluZ1wiID8ga2V5cy5kZWZhdWx0IDogXCJcIjtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIFwiXCI7XG4gIH1cbn1cblxuZnVuY3Rpb24gc2VydmljZVJvbGVLZXkoKTogc3RyaW5nIHtcbiAgY29uc3QgZGlyZWN0ID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfU0VSVklDRV9ST0xFX0tFWVwiKTtcbiAgaWYgKGRpcmVjdCkgcmV0dXJuIGRpcmVjdDtcbiAgdHJ5IHtcbiAgICBjb25zdCBrZXlzID0gSlNPTi5wYXJzZShEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9TRUNSRVRfS0VZU1wiKSA/PyBcInt9XCIpO1xuICAgIGlmICh0eXBlb2Yga2V5cy5kZWZhdWx0ID09PSBcInN0cmluZ1wiICYmIGtleXMuZGVmYXVsdC5sZW5ndGggPiAwKSB7XG4gICAgICByZXR1cm4ga2V5cy5kZWZhdWx0O1xuICAgIH1cbiAgfSBjYXRjaCB7XG4gICAgLy8gRmFpbCBjbG9zZWQgYmVsb3cgd2l0aG91dCByZXR1cm5pbmcgY29uZmlndXJhdGlvbiB2YWx1ZXMuXG4gIH1cbiAgdGhyb3cgbmV3IEVycm9yKFwibWlzc2luZ19jb25maWd1cmF0aW9uXCIpO1xufVxuXG5leHBvcnQgYXN5bmMgZnVuY3Rpb24gaGFuZGxlUmVxdWVzdChcbiAgcmVxOiBSZXF1ZXN0LFxuICBmZXRjaGVyOiBGZXRjaGVyID0gZmV0Y2gsXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJtZXRob2Rfbm90X2FsbG93ZWRcIiB9LCA0MDUpO1xuXG4gIGxldCBwcm9qZWN0VXJsOiBVUkw7XG4gIHRyeSB7XG4gICAgcHJvamVjdFVybCA9IG5ldyBVUkwoZW52KFwiU1VQQUJBU0VfVVJMXCIpKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJoYXJuZXNzX25vdF9jb25maWd1cmVkXCIgfSwgNTAzKTtcbiAgfVxuICBpZiAoXG4gICAgcHJvamVjdFVybC5wcm90b2NvbCAhPT0gXCJodHRwczpcIiB8fFxuICAgIHByb2plY3RVcmwuaG9zdG5hbWUgIT09IEFVVEhPUklaRURfUFJPSkVDVF9IT1NUXG4gICkge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwidGVzdF9wcm9qZWN0X29ubHlcIiB9LCA0MDMpO1xuICB9XG5cbiAgY29uc3QgYXBpS2V5ID0gcHVibGljQXBpS2V5KCk7XG4gIGlmICghYXBpS2V5KSByZXR1cm4ganNvbih7IGVycm9yOiBcImhhcm5lc3Nfbm90X2NvbmZpZ3VyZWRcIiB9LCA1MDMpO1xuXG4gIGNvbnN0IGF1dGhvcml6YXRpb24gPSByZXEuaGVhZGVycy5nZXQoXCJhdXRob3JpemF0aW9uXCIpID8/IFwiXCI7XG4gIGNvbnN0IGJlYXJlciA9IC9eQmVhcmVyXFxzKyhbXlxcc10rKSQvaS5leGVjKGF1dGhvcml6YXRpb24pPy5bMV07XG4gIGlmICghYmVhcmVyKSByZXR1cm4ganNvbih7IGVycm9yOiBcInVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG5cbiAgbGV0IGJvZHk6IHVua25vd247XG4gIHRyeSB7XG4gICAgYm9keSA9IGF3YWl0IHJlcS5qc29uKCk7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiaW52YWxpZF9yZXF1ZXN0XCIgfSwgNDAwKTtcbiAgfVxuICBpZiAoIWJvZHkgfHwgdHlwZW9mIGJvZHkgIT09IFwib2JqZWN0XCIgfHwgQXJyYXkuaXNBcnJheShib2R5KSkge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiaW52YWxpZF9yZXF1ZXN0XCIgfSwgNDAwKTtcbiAgfVxuICBjb25zdCBpbnB1dCA9IGJvZHkgYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj47XG4gIGlmIChcbiAgICBPYmplY3Qua2V5cyhpbnB1dCkubGVuZ3RoICE9PSAxIHx8IHR5cGVvZiBpbnB1dC5vcmRlcl9pZCAhPT0gXCJzdHJpbmdcIiB8fFxuICAgICFVVUlEX1JFLnRlc3QoaW5wdXQub3JkZXJfaWQpXG4gICkge1xuICAgIHJldHVybiBqc29uKHsgZXJyb3I6IFwiaW52YWxpZF9vcmRlcl9pZFwiIH0sIDQwMCk7XG4gIH1cblxuICBsZXQgYXV0aFJlc3BvbnNlOiBSZXNwb25zZTtcbiAgdHJ5IHtcbiAgICBhdXRoUmVzcG9uc2UgPSBhd2FpdCBmZXRjaGVyKGAke3Byb2plY3RVcmwub3JpZ2lufS9hdXRoL3YxL3VzZXJgLCB7XG4gICAgICBoZWFkZXJzOiB7IGFwaWtleTogYXBpS2V5LCBhdXRob3JpemF0aW9uOiBgQmVhcmVyICR7YmVhcmVyfWAgfSxcbiAgICB9KTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJhdXRoZW50aWNhdGlvbl91bmF2YWlsYWJsZVwiIH0sIDUwMyk7XG4gIH1cbiAgaWYgKCFhdXRoUmVzcG9uc2Uub2spIHJldHVybiBqc29uKHsgZXJyb3I6IFwidW5hdXRob3JpemVkXCIgfSwgNDAxKTtcblxuICBsZXQgdXNlcjogSnNvbjtcbiAgdHJ5IHtcbiAgICB1c2VyID0gYXdhaXQgYXV0aFJlc3BvbnNlLmpzb24oKSBhcyBKc29uO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcInVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG4gIH1cbiAgaWYgKHR5cGVvZiB1c2VyLmlkICE9PSBcInN0cmluZ1wiIHx8ICFVVUlEX1JFLnRlc3QodXNlci5pZCkpIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcInVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG4gIH1cblxuICBsZXQgc2VydmljZUtleTogc3RyaW5nO1xuICB0cnkge1xuICAgIHNlcnZpY2VLZXkgPSBzZXJ2aWNlUm9sZUtleSgpO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcImhhcm5lc3Nfbm90X2NvbmZpZ3VyZWRcIiB9LCA1MDMpO1xuICB9XG5cbiAgbGV0IHBheW1lbnRSZXNwb25zZTogUmVzcG9uc2U7XG4gIHRyeSB7XG4gICAgcGF5bWVudFJlc3BvbnNlID0gYXdhaXQgZmV0Y2hlcihcbiAgICAgIGAke3Byb2plY3RVcmwub3JpZ2lufS9yZXN0L3YxL3JwYy9jb21wbGV0ZV9waGFzZTEzX3Rlc3RfcGF5bWVudGAsXG4gICAgICB7XG4gICAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICAgIGhlYWRlcnM6IHtcbiAgICAgICAgICBhcGlrZXk6IHNlcnZpY2VLZXksXG4gICAgICAgICAgYXV0aG9yaXphdGlvbjogYEJlYXJlciAke3NlcnZpY2VLZXl9YCxcbiAgICAgICAgICBcImNvbnRlbnQtcHJvZmlsZVwiOiBcInB1YmxpY1wiLFxuICAgICAgICAgIFwiY29udGVudC10eXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgcF9vcmRlcl9pZDogaW5wdXQub3JkZXJfaWQsXG4gICAgICAgICAgcF9hY3Rvcl91c2VyX2lkOiB1c2VyLmlkLFxuICAgICAgICB9KSxcbiAgICAgIH0sXG4gICAgKTtcbiAgfSBjYXRjaCB7XG4gICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJ0ZXN0X3BheW1lbnRfdW5hdmFpbGFibGVcIiB9LCA1MDMpO1xuICB9XG5cbiAgaWYgKCFwYXltZW50UmVzcG9uc2Uub2spIHtcbiAgICBpZiAocGF5bWVudFJlc3BvbnNlLnN0YXR1cyA9PT0gNDAxIHx8IHBheW1lbnRSZXNwb25zZS5zdGF0dXMgPT09IDQwMykge1xuICAgICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJ0ZXN0X2N1c3RvbWVyX25vdF9hdXRob3JpemVkXCIgfSwgNDAzKTtcbiAgICB9XG4gICAgaWYgKHBheW1lbnRSZXNwb25zZS5zdGF0dXMgPT09IDQwNCkge1xuICAgICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJ0ZXN0X29yZGVyX25vdF9mb3VuZFwiIH0sIDQwNCk7XG4gICAgfVxuICAgIGlmIChwYXltZW50UmVzcG9uc2Uuc3RhdHVzID09PSA0MDAgfHwgcGF5bWVudFJlc3BvbnNlLnN0YXR1cyA9PT0gNDA5KSB7XG4gICAgICByZXR1cm4ganNvbih7IGVycm9yOiBcInRlc3Rfb3JkZXJfbm90X2VsaWdpYmxlXCIgfSwgNDA5KTtcbiAgICB9XG4gICAgcmV0dXJuIGpzb24oeyBlcnJvcjogXCJ0ZXN0X3BheW1lbnRfZmFpbGVkXCIgfSwgNTAwKTtcbiAgfVxuXG4gIGxldCByZXN1bHQ6IEpzb247XG4gIHRyeSB7XG4gICAgcmVzdWx0ID0gYXdhaXQgcGF5bWVudFJlc3BvbnNlLmpzb24oKSBhcyBKc29uO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcInRlc3RfcGF5bWVudF9mYWlsZWRcIiB9LCA1MDApO1xuICB9XG4gIGlmIChcbiAgICByZXN1bHQuc2ltdWxhdGVkX3Rlc3RfcGF5bWVudCAhPT0gdHJ1ZSB8fFxuICAgIHJlc3VsdC5wcm92aWRlciAhPT0gXCJjb2RleF9waGFzZTEzX3Rlc3RcIlxuICApIHtcbiAgICByZXR1cm4ganNvbih7IGVycm9yOiBcInVuZXhwZWN0ZWRfdGVzdF9wYXltZW50X3Jlc3VsdFwiIH0sIDUwMCk7XG4gIH1cbiAgcmV0dXJuIGpzb24oeyAuLi5yZXN1bHQsIGVudmlyb25tZW50OiBcInRlc3RcIiwgcmVhbF9wYXltZW50OiBmYWxzZSB9KTtcbn1cblxuaWYgKGltcG9ydC5tZXRhLm1haW4pIERlbm8uc2VydmUoKHJlcSkgPT4gaGFuZGxlUmVxdWVzdChyZXEpKTtcbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSxxRUFBcUU7QUFDckUsZ0ZBQWdGO0FBQ2hGLDZEQUE2RDtBQUk3RCxNQUFNLDBCQUEwQjtBQUNoQyxNQUFNLFVBQ0o7QUFFRixTQUFTLEtBQUssSUFBVSxFQUFFLFNBQVMsR0FBRztFQUNwQyxPQUFPLElBQUksU0FBUyxLQUFLLFNBQVMsQ0FBQyxPQUFPO0lBQ3hDO0lBQ0EsU0FBUztNQUNQLGdCQUFnQjtNQUNoQixpQkFBaUI7SUFDbkI7RUFDRjtBQUNGO0FBRUEsU0FBUyxJQUFJLElBQVk7RUFDdkIsTUFBTSxRQUFRLEtBQUssR0FBRyxDQUFDLEdBQUcsQ0FBQztFQUMzQixJQUFJLENBQUMsT0FBTyxNQUFNLElBQUksTUFBTTtFQUM1QixPQUFPO0FBQ1Q7QUFFQSxTQUFTO0VBQ1AsTUFBTSxTQUFTLEtBQUssR0FBRyxDQUFDLEdBQUcsQ0FBQywrQkFDMUIsS0FBSyxHQUFHLENBQUMsR0FBRyxDQUFDO0VBQ2YsSUFBSSxRQUFRLE9BQU87RUFDbkIsSUFBSTtJQUNGLE1BQU0sT0FBTyxLQUFLLEtBQUssQ0FBQyxLQUFLLEdBQUcsQ0FBQyxHQUFHLENBQUMsZ0NBQWdDO0lBQ3JFLE9BQU8sT0FBTyxLQUFLLE9BQU8sS0FBSyxXQUFXLEtBQUssT0FBTyxHQUFHO0VBQzNELEVBQUUsT0FBTTtJQUNOLE9BQU87RUFDVDtBQUNGO0FBRUEsU0FBUztFQUNQLE1BQU0sU0FBUyxLQUFLLEdBQUcsQ0FBQyxHQUFHLENBQUM7RUFDNUIsSUFBSSxRQUFRLE9BQU87RUFDbkIsSUFBSTtJQUNGLE1BQU0sT0FBTyxLQUFLLEtBQUssQ0FBQyxLQUFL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
// denoCacheMetadata=17447944120592531903,17428993758327107731