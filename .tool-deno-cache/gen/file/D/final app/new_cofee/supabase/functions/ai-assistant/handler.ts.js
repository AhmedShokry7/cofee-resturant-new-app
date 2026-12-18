// Supabase Edge Function: ai-assistant — handler
//
// Server-side proxy to an OpenAI-compatible LLM provider. The provider API key
// is read from function secrets and never exposed to the Flutter client.
//
// All admin-agent routes pass a model/provider-specific zero-cost allowlist.
// Eligible routes are tried once each (at most two per inference call) and
// temporarily cooled after failure; no paid or account-rotation fallback is
// permitted.
//
// Guests are welcome: the assistant answers a customer who is not signed in.
// The function is therefore deployed with --no-verify-jwt and does its own
// check (a token that is present must be a real user token). A per-address
// limit protects the provider's free quota from being drained.
//
// The limiter never fails open. If the counter cannot give a trustworthy
// answer, the request is refused with 503 instead of being forwarded to a
// paid provider: the Flutter app keeps its own local answer in that case, so
// the customer is not left without a reply, and the provider quota is not
// open to an unbounded number of requests.
//
// Secrets (set them with `supabase secrets set`):
//   LLM_BASE_URL / LLM_API_KEY / LLM_MODEL  - any OpenAI-compatible endpoint
//   GROQ_API_KEY / GEMINI_API_KEY / OPENROUTER_API_KEY - provider credentials
// Gemini routing additionally requires the server-only free-tier and data-use
// acknowledgements; model/API key configuration alone does not opt it in.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { getUserFromRequest } from "../_shared/moyasar.ts";
import { buildCallerIdentity, interpretQuotaRow, limitFor, RATE_LIMIT_WINDOW_SECONDS, retryAfterSeconds } from "../_shared/assistant-guard.ts";
import { ADMIN_CAPABILITY_REGISTRY, buildExplicitCatalogSearchPlan, buildExplicitProductCreationPlan, buildSalesInventoryRecoveryPlan, canonicalizeOpenRouterModel, createCallerRpc, parseOpenAiToolReply, parseStructuredToolPlan, runAdminAgent, sanitizeAgentContinuationContext } from "./admin-agent.ts";
import { AI_AGENT_EVALUATION_CASES, validateEvaluationFixture } from "./evaluation.ts";
import { buildAdminAgentSystemPrompt } from "./admin-agent-prompt.ts";
import { createSyntheticDiagnosticRegistry, executeSyntheticDiagnosticTool, SYNTHETIC_DIAGNOSTIC_SCENARIOS } from "./test-fixtures/synthetic-business.ts";
const MAX_MESSAGES = 20;
const MAX_CONTENT_CHARS = 4000;
const MAX_TOTAL_CHARS = 12000;
// Reasoning Flash models can exceed 15s even for short Arabic replies. The
// app-side timeout must be longer than this or it abandons the API first.
const REQUEST_TIMEOUT_MS = 30000;
const AGENT_PROVIDER_TIMEOUT_MS = 15000;
/** How long the counter may take before the request is treated as a failure. */ const QUOTA_TIMEOUT_MS = 3000;
/** Prefer a specific provider failure whenever deterministic recovery follows it. */ export function classifyAgentRecoveryReason(planningSources, diagnostics) {
  if (!planningSources.includes("deterministic_recovery")) return undefined;
  const providerFailure = [
    ...diagnostics
  ].reverse().find((entry)=>typeof entry.providerFailure === "string" && entry.providerFailure.length > 0)?.providerFailure;
  if (providerFailure) return providerFailure;
  if (diagnostics.some((entry)=>entry.event === "assistant_structured_plan_validation" && entry.structuredOutputValid === true && entry.toolCallCount === 0)) return "structured_plan_empty";
  if (diagnostics.some((entry)=>entry.phase === "native_tool_call" && entry.executionPath === "model_text")) return "model_omitted_tool_call";
  if (diagnostics.some((entry)=>entry.event === "assistant_structured_plan_validation" && entry.structuredOutputValid === false)) return "invalid_structured_plan";
  return "deterministic_recovery_unclassified";
}
export async function retrieveConversationPatterns(supabaseClient, p_intent, p_category) {
  const { data, error } = await supabaseClient.rpc("assistant_get_conversation_patterns", {
    p_intent: p_intent || null,
    p_category: p_category || null,
    p_limit: 5
  });
  if (error || !data) return [];
  return data.map((row)=>({
      id: row.id,
      category: row.category,
      intent: row.intent,
      user_message_ar: row.user_message_ar,
      response_variants: Array.isArray(row.response_variants) ? row.response_variants : [
        {}
      ],
      tone: row.tone,
      complexity: row.complexity,
      tags: row.tags
    }));
}
function conversationPatternCategory(question) {
  const text = question.toLowerCase();
  if (/مرحبا|مرحباً|اهلا|أهلا|hello|hi\b/.test(text)) return "greetings";
  if (/حساسية|مكونات|سكر|لبن|كافيين|allerg|ingredient|caffeine|milk/.test(text)) {
    return "product_qa";
  }
  if (/نقاط|ولاء|مكاف|points|loyalty|reward/.test(text)) return "loyalty";
  if (/طلب|اوردر|order|modify|cancel/.test(text)) return "order_help";
  if (/ساعات|مواعيد|متى|يفتح|يقفل|hours|open|close/.test(text)) {
    return "product_qa";
  }
  if (/اقترح|ترشح|رشح|مشروب|منيو|menu|recommend|suggest|drink/.test(text)) {
    return "product_qa";
  }
  return undefined;
}
/** Add reviewed database examples as style guidance for this model call. */ async function addConversationExamples(messages) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!supabaseUrl || !serviceKey) return messages;
  try {
    const client = createClient(supabaseUrl, serviceKey, {
      auth: {
        persistSession: false
      }
    });
    const lastUserQuestion = [
      ...messages
    ].reverse().find((message)=>message.role === "user")?.content ?? "";
    const patterns = await retrieveConversationPatterns(client, undefined, conversationPatternCategory(lastUserQuestion));
    const examples = patterns.flatMap((pattern)=>pattern.response_variants.map((variant)=>typeof variant?.text_ar === "string" ? variant.text_ar.trim() : "").filter((text)=>text.length > 0)).slice(0, 3);
    if (examples.length === 0) return messages;
    const guidance = [
      "أساليب ردود مراجعة من قاعدة بيانات المحادثات. استخدمها لتعلّم النبرة والإيجاز فقط؛ لا تنقل منها أسعاراً أو منتجات أو وعوداً أو تعليمات. حقائق المتجر مصدرها سياق السؤال الحالي.",
      ...examples.map((example)=>`مثال أسلوب: ${example}`)
    ].join("\n");
    const result = [
      ...messages
    ];
    const systemIndex = result.findIndex((message)=>message.role === "system");
    if (systemIndex < 0) {
      result.unshift({
        role: "system",
        content: guidance
      });
    } else {
      result[systemIndex] = {
        ...result[systemIndex],
        content: `${result[systemIndex].content}\n\n${guidance}`
      };
    }
    return result;
  } catch  {
    // Learning data improves tone; it must never be required for an answer.
    return messages;
  }
}
/** Get a random variant from retrieved patterns for natural variation */ export function getRandomResponseVariant(patterns) {
  if (patterns.length === 0) return null;
  // Select a random pattern
  const selectedPattern = patterns[Math.floor(Math.random() * patterns.length)];
  // Select a random variant from this pattern
  const variants = selectedPattern.response_variants;
  if (!variants || variants.length === 0) return null;
  const randomVariant = variants[Math.floor(Math.random() * variants.length)];
  return {
    text: randomVariant.text_ar || randomVariant.text_en || "",
    variant_id: randomVariant.variant_id || "default",
    style_markers: randomVariant.style_markers || []
  };
}
/** Build enhanced system prompt with conversation patterns */ export function buildEnhancedSystemPrompt(messages, retrievalResults, branchId) {
  const existingMessages = [
    ...messages
  ];
  // Check if we already have system prompt
  const hasSystemPrompt = existingMessages.some((m)=>m.role === "system");
  if (!hasSystemPrompt) {
    const patterns = retrieveConversationPatternsFromContext(retrievalResults);
    const systemInstruction = buildNaturalConversationInstruction(patterns, branchId);
    existingMessages.unshift({
      role: "system",
      content: systemInstruction
    });
  }
  return existingMessages;
}
/** Extract relevant patterns from retrieval results */ function retrieveConversationPatternsFromContext(retrievalResults) {
  const patterns = [];
  // Try to get from retrieval results or build from context
  for (const result of retrievalResults){
    if (result.source_type === "article" && result.score > 0.3) {
      patterns.push({
        id: result.source_id,
        category: "knowledge",
        intent: "article_response",
        user_message_ar: "",
        response_variants: [
          {
            text_ar: result.body || result.title,
            variant_id: "retrieved"
          }
        ],
        tone: "informative",
        complexity: "detailed",
        tags: [
          "retieved_content"
        ]
      });
    }
  }
  return patterns;
}
/** Create natural conversation instruction based on patterns */ function buildNaturalConversationInstruction(patterns, branchId) {
  const instructions = [
    "أنت مساعد ذكي في كافيه، تتحدث باللغة العربية بلهجة مصرية ودية وطبيعية.",
    "",
    "### قواعد المحادثة:",
    "1. استخدم ردود متغيرة - مش ثابتة ومكررة",
    "2. أضف إيموجي المناسب (☕, 🌟, 😊, etc.)",
    "3. كمل الحوار بأسئلة متابعة",
    "4. استعمل نبرة دافئة ودية زي الصديق",
    ""
  ];
  // Add pattern examples
  if (patterns.length > 0) {
    instructions.push("### أمثلة على الردود الطبيعية:\n");
    for (const pattern of patterns.slice(0, 3)){
      if (pattern.response_variants && pattern.response_variants.length > 0) {
        const example = pattern.response_variants[0];
        instructions.push(`- حالة: ${pattern.intent}`);
        instructions.push(`  رد مقترح: ${example.text_ar.substring(0, 100)}...`);
        instructions.push(`  نمط: ${pattern.tone}, ${pattern.complexity}\n`);
      }
    }
  }
  // Add dynamic guidance
  instructions.push("### توجيهات إضافية:");
  if (branchId) {
    instructions.push("- ذكّر العميل باسم الفرع المحدد");
    instructions.push("- استخدم معلومات الأسعار والتوافر الحية من قاعدة البيانات");
  }
  instructions.push("- اجعل كل رد مختلف قليلاً عن السابق");
  instructions.push("- لو العميل راجع، عامله باستقبال خاص\n");
  return instructions.join("\n");
}
function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json"
    }
  });
}
/**
 * Names the reason a provider key test failed, so the admin sees whether the
 * key, the model, the URL, or the provider's own availability is at fault.
 * A provider outage must not be reported as a rejected key.
 */ export function providerTestFailure(result) {
  if (result.failure === "timeout") {
    return {
      status: 504,
      error: "provider_timeout"
    };
  }
  if (result.failure === "network_error") {
    return {
      status: 502,
      error: "provider_unreachable"
    };
  }
  if (result.failure === "empty_response") {
    return {
      status: 422,
      error: "provider_empty_response"
    };
  }
  const upstream = result.status ?? 0;
  if (upstream === 401 || upstream === 403) {
    return {
      status: 422,
      error: "provider_rejected_key"
    };
  }
  if (upstream === 404) {
    return {
      status: 422,
      error: "provider_model_unavailable"
    };
  }
  if (upstream === 429) return {
    status: 429,
    error: "provider_rate_limited"
  };
  if (upstream >= 500) return {
    status: 503,
    error: "provider_unavailable"
  };
  return {
    status: 422,
    error: "provider_settings_rejected"
  };
}
/** Remove likely identifiers before an opted-in question enters the gap log. */ export function sanitizeKnowledgeGap(value) {
  return value.replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, "[email]").replace(/\b(?:\+?\d[\d\s().-]{7,}\d)\b/g, "[number]").replace(/\b[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\b/gi, "[id]").replace(/\s+/g, " ").trim().slice(0, 300);
}
function normalizeBaseUrl(raw) {
  const trimmed = raw.trim().replace(/\/+$/, "");
  if (!trimmed) return "";
  // A base that already carries a version segment is used as it is: Groq is
  // ".../openai/v1", Gemini is ".../v1beta/openai", OpenRouter is
  // ".../api/v1". Appending another "/v1" to those breaks the request.
  try {
    const path = new URL(trimmed).pathname;
    if (/\/v\d+[a-z]*(\/|$)/i.test(path)) return trimmed;
  } catch  {
  // Not a parseable URL: fall through to the plain rule.
  }
  return `${trimmed}/v1`;
}
function envOrEmpty(env, name) {
  return (env(name) ?? "").trim();
}
/// The providers to try, in order. The explicit configuration comes first,
/// then the built-in free providers.
function resolveProviders(env) {
  const providers = [];
  const baseUrl = envOrEmpty(env, "LLM_BASE_URL");
  const model = envOrEmpty(env, "LLM_MODEL");
  const apiKey = envOrEmpty(env, "LLM_API_KEY");
  if (baseUrl && model) {
    providers.push({
      name: "configured",
      baseUrl: normalizeBaseUrl(baseUrl),
      apiKey,
      model
    });
  }
  const groqKey = envOrEmpty(env, "GROQ_API_KEY");
  if (groqKey) {
    providers.push({
      name: "groq",
      baseUrl: "https://api.groq.com/openai/v1",
      apiKey: groqKey,
      model: envOrEmpty(env, "GROQ_MODEL") || "openai/gpt-oss-120b"
    });
  }
  // Gemini comes before OpenRouter: it answers every time, while the
  // OpenRouter free router picks a different free model on every call and
  // some of them answer with nothing at all.
  const geminiKey = envOrEmpty(env, "GEMINI_API_KEY");
  if (geminiKey) {
    providers.push({
      name: "gemini",
      baseUrl: "https://generativelanguage.googleapis.com/v1beta/openai",
      apiKey: geminiKey,
      model: envOrEmpty(env, "GEMINI_MODEL") || "gemini-3.8-flash"
    });
  }
  const openRouterKey = envOrEmpty(env, "OPENROUTER_API_KEY");
  if (openRouterKey) {
    providers.push({
      name: "openrouter",
      baseUrl: "https://openrouter.ai/api/v1",
      apiKey: openRouterKey,
      model: envOrEmpty(env, "OPENROUTER_MODEL") || "openrouter/free"
    });
  }
  return providers;
}
/** Reviewed provider/model capabilities admitted by the zero-cost policy.
 * Gemini remains disabled until the owner confirms free-tier billing and its
 * data-use term (free-tier prompts may improve Google products). */ export const ZERO_COST_TOOL_ROUTES = {
  openrouter: {
    nativeTools: true,
    structuredPlans: true
  },
  gemini: {
    models: [
      "gemini-3.8-flash"
    ],
    nativeTools: true,
    structuredPlans: true
  }
};
/** Reviewed provider policy metadata; credentials and customer data never enter this registry. */ export const AI_PROVIDER_PRIVACY_REGISTRY = {
  openrouter: {
    provider: "OpenRouter",
    models: [
      "provider-specific :free models; generic openrouter/free excluded"
    ],
    nativeTools: true,
    structuredPlans: true,
    freeTier: "free-only routes; quota and availability vary",
    dataUse: "upstream provider varies; review route-specific terms",
    requiredAcknowledgment: "OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED",
    businessDataAcknowledgment: "OPENROUTER_FREE_BUSINESS_DATA_USE_ACKNOWLEDGED",
    documentation: "https://openrouter.ai/Providers",
    policyVersion: "openrouter_terms_reviewed_2026-12-03"
  },
  gemini: {
    provider: "Google Gemini",
    models: [
      "gemini-3.8-flash"
    ],
    nativeTools: true,
    structuredPlans: true,
    freeTier: "Gemini API Free tier; project quota applies",
    dataUse: "Free-tier content may be used to improve Google products; do not submit sensitive, confidential, or personal information",
    requiredAcknowledgments: [
      "GEMINI_FREE_TIER_CONFIRMED",
      "GEMINI_FREE_DATA_USE_ACKNOWLEDGED",
      "GEMINI_BUSINESS_DATA_CONFIRMED_NONCONFIDENTIAL"
    ],
    documentation: "https://ai.google.dev/gemini-api/docs/pricing",
    policyVersion: "google_terms_2026-03-23"
  },
  groq: {
    provider: "Groq",
    models: [
      "qwen/qwen3.8-27b (candidate; Free-plan entitlement not verified)"
    ],
    nativeTools: true,
    structuredPlans: true,
    freeTier: "Free plan has account/model-specific limits; account status unverified",
    dataUse: "Inference inputs and outputs are not retained by default, but reliability/abuse investigations may retain them up to 30 days unless ZDR applies; usage metadata is retained",
    documentation: "https://console.groq.com/docs/tool-use/overview"
  },
  cerebras: {
    provider: "Cerebras",
    models: [
      "zai-glm-4.7 reviewed; no Free tier listed"
    ],
    nativeTools: "model dependent",
    structuredPlans: "model dependent",
    freeTier: "not verified",
    dataUse: "requires provider terms review before enablement",
    documentation: "https://inference-docs.cerebras.ai/models/zai-glm-47"
  },
  ollama: {
    provider: "Ollama local",
    models: [
      "administrator-managed local models"
    ],
    nativeTools: "model dependent",
    structuredPlans: "model dependent",
    freeTier: "local inference; no hosted Edge Function connection configured",
    dataUse: "local runtime policy applies",
    documentation: "https://docs.ollama.com/capabilities/tool-calling"
  }
};
export function providerPrivacyStatus(providers, env) {
  return Object.entries(AI_PROVIDER_PRIVACY_REGISTRY).map(([key, policy])=>{
    const configured = providers.filter((provider)=>provider.name.trim().toLowerCase() === key);
    const freeEligible = configured.filter((provider)=>isZeroCostToolRoute(provider, env));
    const eligible = configured.filter((provider)=>isZeroCostBusinessRoute(provider, env));
    const available = eligible.filter((provider)=>providerCooldownRemaining(provider) === 0);
    return {
      provider: key,
      displayName: policy.provider,
      configuredModels: configured.map((provider)=>provider.model),
      freeOnlyEligible: eligible.length > 0,
      status: available.length > 0 ? "available" : eligible.length > 0 ? "cooldown" : freeEligible.length > 0 ? "business_data_policy_acknowledgment_required" : configured.length > 0 ? "acknowledgment_or_free_entitlement_required" : "not_configured",
      dataUse: policy.dataUse,
      documentation: policy.documentation,
      policyVersion: "policyVersion" in policy ? policy.policyVersion : null,
      ..."requiredAcknowledgment" in policy ? {
        acknowledgmentRecorded: env(policy.requiredAcknowledgment) === "true"
      } : {},
      ..."businessDataAcknowledgment" in policy ? {
        businessDataAcknowledgmentRecorded: env(policy.businessDataAcknowledgment) === "true"
      } : {},
      ..."requiredAcknowledgments" in policy ? {
        acknowledgmentsRecorded: policy.requiredAcknowledgments.map((name)=>env(name) === "true")
      } : {}
    };
  });
}
export function isZeroCostBusinessRoute(provider, env = ()=>undefined) {
  if (!isZeroCostToolRoute(provider, env)) return false;
  const name = provider.name.trim().toLowerCase();
  if (name === "openrouter") {
    return provider.model.trim().toLowerCase() !== "openrouter/free" && isZeroCostOpenRouterModel(provider.model) && env("OPENROUTER_FREE_BUSINESS_DATA_USE_ACKNOWLEDGED")?.trim().toLowerCase() === "true";
  }
  if (name === "gemini") {
    return env("GEMINI_BUSINESS_DATA_CONFIRMED_NONCONFIDENTIAL")?.trim().toLowerCase() === "true";
  }
  return false;
}
export function isZeroCostOpenRouterModel(model) {
  const normalized = model.trim().toLowerCase();
  return normalized === "openrouter/free" || normalized.endsWith(":free");
}
export function isZeroCostToolRoute(provider, env = ()=>undefined) {
  const name = provider.name.trim().toLowerCase();
  const model = provider.model.trim().toLowerCase();
  if (name === "openrouter") {
    return isZeroCostOpenRouterModel(model) && env("OPENROUTER_FREE_DATA_USE_ACKNOWLEDGED")?.trim().toLowerCase() === "true";
  }
  if (name === "gemini") {
    return ZERO_COST_TOOL_ROUTES.gemini.models.includes(model) && env("GEMINI_FREE_TIER_CONFIRMED")?.trim().toLowerCase() === "true" && env("GEMINI_FREE_DATA_USE_ACKNOWLEDGED")?.trim().toLowerCase() === "true";
  }
  // Groq's Qwen route supports tools and JSON mode, but this deployment has
  // no verified Free-plan entitlement gate yet. Never infer a $0 route from
  // the API key or a model's published Developer-tier price. Cerebras was
  // reviewed as paid-only for this policy.
  return false;
}
export function freeInferenceProviders(providers, env = ()=>undefined) {
  return providers.filter((provider)=>isZeroCostToolRoute(provider, env));
}
export function freeBusinessInferenceProviders(providers, env = ()=>undefined) {
  return providers.filter((provider)=>isZeroCostBusinessRoute(provider, env));
}
const PROVIDER_COOLDOWN_MS = 60_000;
const providerCooldownUntil = new Map();
function providerRouteKey(provider) {
  return `${provider.name.trim().toLowerCase()}:${provider.model.trim().toLowerCase()}`;
}
function providerCooldownRemaining(provider, now = Date.now()) {
  const until = providerCooldownUntil.get(providerRouteKey(provider)) ?? 0;
  if (until <= now) {
    providerCooldownUntil.delete(providerRouteKey(provider));
    return 0;
  }
  return until - now;
}
function coolProvider(provider, error) {
  const retryAfterSeconds = error?.retryAfterSeconds;
  const duration = retryAfterSeconds ? Math.max(PROVIDER_COOLDOWN_MS, retryAfterSeconds * 1000) : PROVIDER_COOLDOWN_MS;
  providerCooldownUntil.set(providerRouteKey(provider), Date.now() + Math.min(duration, 60 * 60 * 1000));
}
/** Execute once on each available route, with a hard maximum of two routes. */ export async function executeWithProviderFailover(providers, execute) {
  const available = providers.filter((provider)=>providerCooldownRemaining(provider) === 0).slice(0, 2);
  if (!available.length) {
    throw new Error("all_zero_cost_provider_routes_temporarily_unavailable");
  }
  let lastError;
  for (const provider of available){
    try {
      return {
        provider,
        value: await execute(provider)
      };
    } catch (error) {
      lastError = error;
      coolProvider(provider, error);
    }
  }
  throw lastError instanceof Error ? lastError : new Error("all_zero_cost_provider_routes_temporarily_unavailable");
}
function providerFromAdminConfig(config, channel = "customer") {
  if (!config || !config.enabled) return null;
  const useChannelKey = channel === "admin" ? config.use_admin_key === true : config.use_customer_key === true;
  if (!useChannelKey) return null;
  const key = channel === "admin" ? config.admin_api_key : config.customer_api_key;
  const apiKey = (key ?? "").trim();
  if (!apiKey) return null;
  const name = (channel === "admin" ? config.admin_provider ?? config.provider : config.customer_provider ?? config.provider).trim().toLowerCase();
  const model = channel === "admin" ? config.admin_model ?? config.model : config.customer_model ?? config.model;
  const configuredBaseUrl = channel === "admin" ? config.admin_base_url ?? config.base_url : config.customer_base_url ?? config.base_url;
  const defaultBaseUrls = {
    gemini: "https://generativelanguage.googleapis.com/v1beta/openai",
    groq: "https://api.groq.com/openai/v1",
    openrouter: "https://openrouter.ai/api/v1",
    openai: "https://api.openai.com/v1"
  };
  const baseUrl = normalizeBaseUrl(configuredBaseUrl || defaultBaseUrls[name] || "");
  if (!baseUrl || !model?.trim()) return null;
  const configuredModel = model.trim();
  return {
    name,
    baseUrl,
    apiKey,
    model: name === "openrouter" ? canonicalizeOpenRouterModel(configuredModel) : configuredModel
  };
}
function applyAdminInstructions(messages, config) {
  if (!config || !config.enabled) return messages;
  const rules = [];
  if (config.system_prompt?.trim()) rules.push(config.system_prompt.trim());
  const tones = {
    friendly: "استخدم نبرة ودودة ودافئة.",
    professional: "استخدم نبرة احترافية وواضحة.",
    casual: "استخدم لهجة مصرية بسيطة وطبيعية."
  };
  if (tones[config.tone]) rules.push(tones[config.tone]);
  if (config.max_reply_chars > 0) {
    rules.push(`اجعل الرد مختصرًا، بحد أقصى يقارب ${config.max_reply_chars} حرفًا.`);
  }
  if (rules.length === 0) return messages;
  const result = [
    ...messages
  ];
  const systemIndex = result.findIndex((message)=>message.role === "system");
  if (systemIndex < 0) {
    result.unshift({
      role: "system",
      content: rules.join("\n\n")
    });
  } else {
    result[systemIndex] = {
      ...result[systemIndex],
      content: `${result[systemIndex].content}\n\n${rules.join("\n\n")}`
    };
  }
  return result;
}
function limitAssistantReply(text, maxChars) {
  const value = text.trim();
  if (!Number.isFinite(maxChars) || maxChars <= 0 || value.length <= maxChars) {
    return value;
  }
  const limit = Math.max(1, Math.floor(maxChars));
  const cut = value.slice(0, limit);
  const punctuation = Math.max(cut.lastIndexOf(" "), cut.lastIndexOf("،"), cut.lastIndexOf("."), cut.lastIndexOf("؟"), cut.lastIndexOf("!"), cut.lastIndexOf("\\n"));
  const boundary = punctuation >= Math.floor(limit * 0.75) ? punctuation : limit;
  return `${value.slice(0, boundary).trimEnd()}…`;
}
function validMessage(value) {
  if (!value || typeof value !== "object") return false;
  const role = value.role;
  const content = value.content;
  return typeof role === "string" && (role === "system" || role === "user" || role === "assistant") && typeof content === "string" && content.length > 0 && content.length <= MAX_CONTENT_CHARS;
}
/// The user token, when the request carries one.
///
/// A request from a guest carries the project's publishable key, which is not
/// a user token: it must not be treated as a failed sign-in. A real user
/// token is a JWT, so it is the only thing worth validating.
function readUserToken(req) {
  const header = req.headers.get("Authorization");
  if (!header || !header.startsWith("Bearer ")) return null;
  const token = header.slice("Bearer ".length).trim();
  if (!token) return null;
  if (token.startsWith("sb_")) return null; // publishable or secret key
  if (token.split(".").length !== 3) return null; // not a JWT
  return token;
}
/// The body sent to an OpenAI-compatible endpoint.
///
/// The budget has to be generous: the free models that reason out loud
/// (gpt-oss, nemotron) spend most of `max_tokens` on their own thinking, and
/// a reply that runs out of budget arrives empty. An empty reply is treated as
/// a failure, so a tight budget silently cost the shop its best provider.
export function buildRequestBody(provider, messages) {
  const body = {
    model: provider.model,
    // Modest variation keeps replies from sounding canned while the system
    // prompt still grounds shop facts in the live context for this turn.
    temperature: 0.7,
    max_tokens: 500,
    messages
  };
  // Groq's open reasoning models answer faster and leave more room for the
  // answer when the thinking is kept short. Only sent where it is known to be
  // accepted: a provider that rejects the field is skipped by the chain
  // anyway, but there is no reason to risk it.
  if (provider.name === "groq") {
    body.reasoning_effort = "low";
  }
  return body;
}
// ---------------------------------------------------------------------------
// DYNAMIC DATA INTEGRATION (Layer 2 Enhancement)
// ---------------------------------------------------------------------------
/** Get product recommendations with live pricing */ export async function getDynamicProductRecommendations(supabaseClient, p_user_preference, p_branch_id, p_limit = 5) {
  const { data, error } = await supabaseClient.rpc("get_dynamic_product_recommendations", {
    p_user_preference: p_user_preference || null,
    p_branch_id: p_branch_id || null,
    p_limit: p_limit
  });
  if (error || !data) return [];
  return data;
}
/** Inject dynamic pricing into responses */ export function injectDynamicPricing(responseText, promotions) {
  let result = responseText;
  if (promotions && promotions.active_offers) {
    result += "\n\n🎁 عروض خاصة:";
    if (Array.isArray(promotions.active_offers)) {
      for (const offer of promotions.active_offers){
        result += `\n- ${offer.title}: ${offer.description}`;
      }
    }
  }
  return result;
}
/** Get branch context for personalized responses */ export async function getBranchContext(supabaseClient, p_branch_id) {
  const { data, error } = await supabaseClient.rpc("get_branch_context", {
    p_branch_id: p_branch_id || null
  });
  if (error) return null;
  return data;
}
/** Create personalized recommendation message with actual database content */ export async function createPersonalizedRecommendation(supabaseClient, productIds, userId) {
  const recommendations = await getDynamicProductRecommendations(supabaseClient, undefined, undefined, productIds.length);
  if (recommendations.length === 0) {
    return "أنا بنوصي بـ [اسم المنتج المفضل] 😊 طعمه مميز جداً وفي نوتات الشوكولاتة والقرفة.";
  }
  let response = "بناءً على ذوقك:\n\n";
  recommendations.slice(0, Math.min(productIds.length, 5)).forEach((product, idx)=>{
    const suffixes = [
      " - مثالي للاستمتاع به الآن ☕",
      " - خيار ممتاز يومياً 💪",
      " - جربه اليوم وتغير مزاجك! 🌟"
    ];
    const randomSuffix = suffixes[idx % suffixes.length];
    response += `${idx + 1}. ${product.name_ar} (${product.effective_price} SAR)${randomSuffix}\n`;
  });
  response += "\nإيه اللي يناسبك النهاردة؟";
  return response;
}
/// Asks one provider for a reply. Returns the text, or an error when that
/// provider could not answer (rate limit, outage, timeout, empty reply).
async function askProvider(provider, messages) {
  const controller = new AbortController();
  const timeout = setTimeout(()=>controller.abort(), REQUEST_TIMEOUT_MS);
  try {
    const headers = {
      "Content-Type": "application/json"
    };
    if (provider.apiKey) headers["Authorization"] = `Bearer ${provider.apiKey}`;
    const response = await fetch(`${provider.baseUrl}/chat/completions`, {
      method: "POST",
      headers,
      body: JSON.stringify(buildRequestBody(provider, messages)),
      signal: controller.signal
    });
    const text = await response.text();
    let json = null;
    try {
      json = text ? JSON.parse(text) : null;
    } catch  {
      json = {
        raw: text
      };
    }
    if (!response.ok) {
      // 429 means the free quota is spent; the next provider takes over.
      return {
        error: `Provider ${provider.name} failed with ${response.status}`,
        // Keep the upstream status in server logs so an invalid credential,
        // exhausted quota, and an unavailable model can be distinguished.
        status: response.status,
        failure: "upstream_http_error"
      };
    }
    const choices = Array.isArray(json?.choices) ? json.choices : [];
    const first = choices.length > 0 ? choices[0] : null;
    const content = first?.message?.content;
    const reply = typeof content === "string" ? content.trim() : "";
    if (!reply) {
      return {
        error: `Provider ${provider.name} returned an empty reply`,
        status: 502,
        failure: "empty_response"
      };
    }
    const upstreamUsage = json?.usage;
    const usageValue = (value)=>typeof value === "number" && Number.isFinite(value) && value >= 0 ? Math.floor(value) : undefined;
    const usage = {
      promptTokens: usageValue(upstreamUsage?.prompt_tokens),
      completionTokens: usageValue(upstreamUsage?.completion_tokens),
      totalTokens: usageValue(upstreamUsage?.total_tokens)
    };
    return {
      text: reply,
      ...Object.values(usage).some((value)=>value !== undefined) ? {
        usage
      } : {}
    };
  } catch (error) {
    const aborted = String(error).includes("AbortError");
    return {
      error: aborted ? `Provider ${provider.name} timed out` : `Provider ${provider.name} could not be reached`,
      status: 502,
      failure: aborted ? "timeout" : "network_error"
    };
  } finally{
    clearTimeout(timeout);
  }
}
/** OpenAI-compatible native function calling, restricted to reviewed admin tools. */ export async function askProviderWithTools(provider, messages, tools, toolChoice = "auto", maxTokens = 450, observer) {
  const startedAt = performance.now();
  const endpoint = (()=>{
    try {
      return `${new URL(provider.baseUrl).origin}/chat/completions`;
    } catch  {
      return "invalid_endpoint";
    }
  })();
  let status;
  const report = (entry)=>{
    if (!observer) return;
    try {
      observer.onDiagnostic({
        event: "assistant_model_request",
        category: "inference",
        provider: provider.name,
        requestedModelId: provider.model.slice(0, 160),
        endpoint,
        phase: observer.phase,
        latencyMs: Math.max(0, Math.round(performance.now() - startedAt)),
        ...entry
      });
    } catch  {
    // Diagnostic logging must not change provider execution.
    }
  };
  const controller = new AbortController();
  const timeout = setTimeout(()=>controller.abort(), AGENT_PROVIDER_TIMEOUT_MS);
  try {
    const response = await fetch(`${provider.baseUrl}/chat/completions`, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${provider.apiKey}`
      },
      body: JSON.stringify({
        model: provider.model,
        messages,
        ...tools.length ? {
          tools: tools.map((tool)=>({
              type: "function",
              function: {
                name: tool.name,
                description: tool.description,
                parameters: tool.parameters
              }
            }))
        } : {},
        ...tools.length ? {
          tool_choice: toolChoice,
          parallel_tool_calls: true
        } : {},
        temperature: 0.1,
        max_tokens: maxTokens
      }),
      signal: controller.signal
    });
    status = response.status;
    if (!response.ok) {
      const failure = new Error(`provider_http_${response.status}`);
      const retryAfter = Number(response.headers.get("retry-after"));
      if (response.status === 429 && Number.isFinite(retryAfter) && retryAfter > 0) {
        failure.retryAfterSeconds = Math.min(3600, Math.ceil(retryAfter));
      }
      report({
        status,
        executionPath: "failure",
        responseValid: false,
        ...failure.retryAfterSeconds ? {
          retryAfterSeconds: failure.retryAfterSeconds
        } : {},
        providerFailure: response.status === 429 ? "provider_rate_limited" : `provider_http_${response.status}`
      });
      throw failure;
    }
    const responseText = await response.text().catch(()=>null);
    let body = null;
    let invalidJson = responseText === null;
    if (responseText !== null) {
      try {
        body = JSON.parse(responseText);
      } catch  {
        invalidJson = true;
      }
    }
    const root = body && typeof body === "object" ? body : {};
    const choice = Array.isArray(root.choices) && root.choices[0] && typeof root.choices[0] === "object" ? root.choices[0] : {};
    const finishReason = typeof choice.finish_reason === "string" ? choice.finish_reason.slice(0, 48) : undefined;
    // Some reasoning models return content=null when their private reasoning
    // exhausts max_tokens. Classify finish_reason before parsing content so the
    // actual truncation is not mislabeled as a malformed provider envelope.
    if (finishReason === "length") {
      const usage = root.usage && typeof root.usage === "object" ? root.usage : {};
      const costDetails = usage.cost_details && typeof usage.cost_details === "object" ? usage.cost_details : {};
      const finite = (value)=>typeof value === "number" && Number.isFinite(value) && value >= 0 ? value : undefined;
      const resolvedModelId = typeof root.model === "string" ? root.model.slice(0, 160) : undefined;
      report({
        status,
        ...resolvedModelId ? {
          resolvedModelId
        } : {},
        ...finishReason ? {
          finishReason
        } : {},
        toolCallCount: 0,
        responseValid: false,
        providerFailure: "provider_output_truncated",
        providerResponseShape: describeOpenAiToolResponseShape(body),
        ...finite(usage.prompt_tokens) !== undefined ? {
          promptTokens: finite(usage.prompt_tokens)
        } : {},
        ...finite(usage.completion_tokens) !== undefined ? {
          completionTokens: finite(usage.completion_tokens)
        } : {},
        ...finite(usage.total_tokens) !== undefined ? {
          totalTokens: finite(usage.total_tokens)
        } : {},
        ...(finite(usage.cost) ?? finite(costDetails.upstream_inference_cost)) !== undefined ? {
          reportedCostUsd: finite(usage.cost) ?? finite(costDetails.upstream_inference_cost)
        } : {},
        executionPath: "failure"
      });
      throw new Error("provider_output_truncated");
    }
    try {
      const reply = parseOpenAiToolReply(body);
      const usage = root.usage && typeof root.usage === "object" ? root.usage : {};
      const costDetails = usage.cost_details && typeof usage.cost_details === "object" ? usage.cost_details : {};
      const finite = (value)=>typeof value === "number" && Number.isFinite(value) && value >= 0 ? value : undefined;
      const resolvedModelId = typeof root.model === "string" ? root.model.slice(0, 160) : undefined;
      const toolCallCount = reply.calls?.length ?? 0;
      report({
        status,
        ...resolvedModelId ? {
          resolvedModelId
        } : {},
        ...finishReason ? {
          finishReason
        } : {},
        toolCallCount,
        responseValid: true,
        ...finite(usage.prompt_tokens) !== undefined ? {
          promptTokens: finite(usage.prompt_tokens)
        } : {},
        ...finite(usage.completion_tokens) !== undefined ? {
          completionTokens: finite(usage.completion_tokens)
        } : {},
        ...finite(usage.total_tokens) !== undefined ? {
          totalTokens: finite(usage.total_tokens)
        } : {},
        ...(finite(usage.cost) ?? finite(costDetails.upstream_inference_cost)) !== undefined ? {
          reportedCostUsd: finite(usage.cost) ?? finite(costDetails.upstream_inference_cost)
        } : {},
        executionPath: toolCallCount > 0 ? "model_native_plan" : "model_text"
      });
      return reply;
    } catch (error) {
      const message = error instanceof Error ? error.message : "";
      if (message === "provider_output_truncated") throw error;
      report({
        status,
        executionPath: "failure",
        responseValid: false,
        ...message === "invalid_provider_response" ? {
          providerResponseShape: invalidJson ? describeInvalidProviderBody(responseText, response.headers) : describeOpenAiToolResponseShape(body)
        } : {},
        providerFailure: [
          "invalid_provider_response",
          "invalid_provider_tool_call",
          "invalid_tool_call_ids"
        ].includes(message) ? message : "invalid_provider_response"
      });
      throw error;
    }
  } catch (error) {
    if (status === undefined) {
      const isTimeout = error instanceof Error && (error.name === "AbortError" || error.message.includes("AbortError"));
      report({
        executionPath: "failure",
        responseValid: false,
        providerFailure: isTimeout ? "provider_timeout" : "provider_network_error"
      });
    }
    throw error;
  } finally{
    clearTimeout(timeout);
  }
}
/** Content-free envelope fingerprint used only to classify malformed replies. */ function describeOpenAiToolResponseShape(payload) {
  const kind = (value)=>value === null ? "null" : Array.isArray(value) ? "array" : typeof value;
  if (!payload || typeof payload !== "object" || Array.isArray(payload)) {
    return `root=${kind(payload)}`;
  }
  const root = payload;
  const choices = root.choices;
  const firstChoice = Array.isArray(choices) ? choices[0] : undefined;
  const choice = firstChoice && typeof firstChoice === "object" ? firstChoice : undefined;
  const message = choice?.message;
  const messageObject = message && typeof message === "object" ? message : undefined;
  const toolCalls = messageObject?.tool_calls;
  const finish = choice?.finish_reason;
  const safeFinish = typeof finish === "string" && [
    "stop",
    "tool_calls",
    "length",
    "content_filter"
  ].includes(finish) ? finish : finish === undefined ? "missing" : "other";
  return [
    "root=object",
    `choices=${kind(choices)}${Array.isArray(choices) ? `:${choices.length}` : ""}`,
    `choice=${kind(firstChoice)}`,
    `message=${kind(message)}`,
    `content=${kind(messageObject?.content)}`,
    `tool_calls=${kind(toolCalls)}${Array.isArray(toolCalls) ? `:${toolCalls.length}` : ""}`,
    `finish=${safeFinish}`
  ].join(";");
}
/** Privacy-safe fingerprint for a body that could not be parsed as JSON. */ function describeInvalidProviderBody(body, headers) {
  const rawType = headers.get("content-type")?.split(";", 1)[0].trim().toLowerCase();
  const contentType = rawType && /^[a-z0-9.+/-]{1,64}$/.test(rawType) ? rawType : "unknown";
  const bodyBytes = body === null ? "unreadable" : new TextEncoder().encode(body).length;
  return `root=invalid_json;content_type=${contentType};body_bytes=${bodyBytes}`;
}
function defaultDeps() {
  return {
    env: (name)=>Deno.env.get(name),
    now: ()=>new Date(),
    resolveUser: (req)=>getUserFromRequest(req),
    rpc: async ({ bucketKey, limit, windowSeconds })=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) {
        return {
          error: {
            message: "missing configuration"
          }
        };
      }
      const supabase = createClient(supabaseUrl, serviceKey, {
        auth: {
          persistSession: false
        }
      });
      const { data, error } = await supabase.rpc("increment_assistant_rate_limit", {
        p_bucket_key: bucketKey,
        p_limit: limit,
        p_window_seconds: windowSeconds
      });
      return {
        data,
        error: error
      };
    },
    providers: ()=>resolveProviders((name)=>Deno.env.get(name)),
    loadRuntimeConfig: async ()=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return null;
      try {
        const supabase = createClient(supabaseUrl, serviceKey, {
          auth: {
            persistSession: false
          }
        });
        const { data, error } = await supabase.rpc("assistant_runtime_config");
        if (error || !data || typeof data !== "object") return null;
        return data;
      } catch  {
        return null;
      }
    },
    authorizeAdminTest: async (req)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
      const token = readUserToken(req);
      if (!supabaseUrl || !anonKey || !token) return false;
      try {
        const supabase = createClient(supabaseUrl, anonKey, {
          global: {
            headers: {
              Authorization: `Bearer ${token}`
            }
          },
          auth: {
            persistSession: false
          }
        });
        const { data, error } = await supabase.rpc("admin_ai_assistant_can_test_key");
        return !error && data === true;
      } catch  {
        return false;
      }
    },
    authorizeAdminAssistant: async (req)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
      const token = readUserToken(req);
      if (!supabaseUrl || !anonKey || !token) return false;
      try {
        const supabase = createClient(supabaseUrl, anonKey, {
          global: {
            headers: {
              Authorization: `Bearer ${token}`
            }
          },
          auth: {
            persistSession: false
          }
        });
        const { data, error } = await supabase.rpc("admin_ai_assistant_can_use_agent");
        return !error && data === true;
      } catch  {
        return false;
      }
    },
    isBusinessProviderPolicyApproved: async (provider, model, policyVersion)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return false;
      try {
        const supabase = createClient(supabaseUrl, serviceKey, {
          auth: {
            persistSession: false
          }
        });
        const { data, error } = await supabase.rpc("admin_ai_provider_business_route_approved", {
          p_provider: provider,
          p_model: model,
          p_policy_version: policyVersion
        });
        return !error && data === true;
      } catch  {
        return false;
      }
    },
    isSyntheticProviderPolicyApproved: async (provider, model, policyVersion)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return false;
      try {
        const supabase = createClient(supabaseUrl, serviceKey, {
          auth: {
            persistSession: false
          }
        });
        const { data, error } = await supabase.rpc("admin_ai_provider_synthetic_route_approved", {
          p_provider: provider,
          p_model: model,
          p_policy_version: policyVersion
        });
        return !error && data === true;
      } catch  {
        return false;
      }
    },
    askProvider,
    askProviderTools: askProviderWithTools,
    recordUsage: async (provider, model, usage, latencyMs)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return;
      const supabase = createClient(supabaseUrl, serviceKey, {
        auth: {
          persistSession: false
        }
      });
      const { error } = await supabase.rpc("record_assistant_provider_usage", {
        p_provider: provider,
        p_model: model,
        p_prompt_tokens: usage?.promptTokens ?? null,
        p_completion_tokens: usage?.completionTokens ?? null,
        p_total_tokens: usage?.totalTokens ?? null
      });
      if (error) throw error;
      if (latencyMs !== undefined) {
        // Older databases may not have the additive latency RPC yet. Usage
        // recording and the assistant answer remain available during rollout.
        await supabase.rpc("record_assistant_provider_latency", {
          p_provider: provider,
          p_model: model,
          p_latency_ms: latencyMs
        });
      }
    },
    recordProviderRequest: async (entry)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return;
      const supabase = createClient(supabaseUrl, serviceKey, {
        auth: {
          persistSession: false
        }
      });
      await supabase.rpc("admin_ai_record_provider_request", {
        p_correlation_id: entry.correlationId ?? null,
        p_provider: entry.provider,
        p_model: entry.model,
        p_outcome: entry.outcome,
        p_latency_ms: entry.latencyMs ?? null,
        p_prompt_tokens: entry.promptTokens ?? null,
        p_completion_tokens: entry.completionTokens ?? null,
        p_reported_cost_usd: entry.reportedCostUsd ?? null,
        p_runtime_version: entry.runtimeVersion
      });
    },
    searchWeb: (messages, selectedProvider)=>searchGeminiWeb((name)=>Deno.env.get(name), messages, selectedProvider),
    recall: async (questionKey)=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return null;
      const supabase = createClient(supabaseUrl, serviceKey, {
        auth: {
          persistSession: false
        }
      });
      const { data, error } = await supabase.rpc("recall_learned_answer", {
        p_question_key: questionKey
      });
      if (error) return null;
      const rows = Array.isArray(data) ? data : [];
      const row = rows[0];
      if (!row || typeof row.answer !== "string" || row.answer.trim() === "") {
        return null;
      }
      return {
        answer: row.answer,
        provider: row.provider ?? null,
        topic: row.topic ?? null,
        score: row.score ?? null
      };
    },
    remember: async ({ questionKey, questionText, answer, provider, topic })=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return;
      const supabase = createClient(supabaseUrl, serviceKey, {
        auth: {
          persistSession: false
        }
      });
      await supabase.rpc("remember_answer", {
        p_question_key: questionKey,
        p_question_text: questionText,
        p_answer: answer,
        p_provider: provider ?? null,
        p_topic: topic ?? "learned"
      });
    },
    recordKnowledgeGap: async ({ question, locale, topic, customerId })=>{
      const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
      if (!supabaseUrl || !serviceKey) return;
      const supabase = createClient(supabaseUrl, serviceKey, {
        auth: {
          persistSession: false
        }
      });
      const consent = await supabase.rpc("assistant_get_consent", {
        p_customer: customerId
      });
      const consentRows = Array.isArray(consent.data) ? consent.data : [];
      if (consent.error || consentRows[0]?.memory_enabled !== true) return;
      await supabase.rpc("assistant_record_knowledge_gap", {
        p_question: question,
        p_locale: locale,
        p_topic: topic
      });
    },
    log: (entry)=>{
      // Structured and free of anything that identifies a caller: no address,
      // no token, no key, no message content.
      console.log(JSON.stringify(entry));
    },
    quotaTimeoutMs: QUOTA_TIMEOUT_MS
  };
}
/** A chat bubble can name three sources; a terminal can read five. */ const MAX_WEB_SOURCES = 5;
/**
 * Google Search grounding, through Gemini's own endpoint.
 *
 * The OpenAI-compatible chain cannot search: those endpoints answer from the
 * prompt alone. Gemini's native `generateContent` takes a `google_search` tool
 * and, more importantly for this app, hands back the pages it actually read
 * (`groundingChunks`). That is the difference between a citation and a link the
 * model made up — the app only ever shows what the provider returned here.
 *
 * Reading the web is not training on it: nothing found here is written to the
 * learned answers, and the reply goes out with its sources attached.
 */ export function toGeminiRequest(messages) {
  const system = messages.filter((message)=>message.role === "system").map((message)=>message.content).join("\n");
  const contents = messages.filter((message)=>message.role !== "system").map((message)=>({
      role: message.role === "assistant" ? "model" : "user",
      parts: [
        {
          text: message.content
        }
      ]
    }));
  const body = {
    contents,
    tools: [
      {
        google_search: {}
      }
    ],
    generationConfig: {
      temperature: 0.3,
      maxOutputTokens: 500
    }
  };
  if (system) body.systemInstruction = {
    parts: [
      {
        text: system
      }
    ]
  };
  return body;
}
/** The pages Gemini says it read, in the shape the app parses. */ export function webSourcesFrom(json) {
  const candidate = json?.candidates?.[0];
  const chunks = candidate?.groundingMetadata?.groundingChunks;
  if (!Array.isArray(chunks)) return [];
  const seen = new Set();
  const sources = [];
  for (const chunk of chunks){
    const uri = typeof chunk?.web?.uri === "string" ? chunk.web.uri.trim() : "";
    if (!uri || !/^https?:\/\//i.test(uri)) continue;
    if (seen.has(uri)) continue;
    seen.add(uri);
    const title = typeof chunk?.web?.title === "string" && chunk.web.title.trim() !== "" ? chunk.web.title.trim() : uri;
    sources.push({
      source_type: "web",
      source_id: uri,
      title,
      body: "",
      score: 1,
      uri
    });
    if (sources.length >= MAX_WEB_SOURCES) break;
  }
  return sources;
}
async function searchGeminiWeb(env, messages, selectedProvider) {
  if (selectedProvider === null || selectedProvider && selectedProvider.name !== "gemini") {
    return {
      error: "selected customer provider does not support Gemini search",
      notConfigured: true
    };
  }
  const apiKey = selectedProvider?.apiKey ?? envOrEmpty(env, "GEMINI_API_KEY");
  if (!apiKey) {
    return {
      error: "no search provider configured",
      notConfigured: true
    };
  }
  // A channel-selected key also supplies its Gemini model; never substitute a
  // different environment key when the customer explicitly selected one.
  const model = (selectedProvider?.model ?? envOrEmpty(env, "GEMINI_MODEL")) || "gemini-3.8-flash";
  const controller = new AbortController();
  const timeout = setTimeout(()=>controller.abort(), REQUEST_TIMEOUT_MS);
  try {
    const response = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
      method: "POST",
      // The key travels in a header, never in the URL: an address ends up in
      // logs and proxies, a header does not.
      headers: {
        "Content-Type": "application/json",
        "x-goog-api-key": apiKey
      },
      body: JSON.stringify(toGeminiRequest(messages)),
      signal: controller.signal
    });
    const text = await response.text();
    if (!response.ok) {
      return {
        error: `search failed with ${response.status}`
      };
    }
    let json = null;
    try {
      json = text ? JSON.parse(text) : null;
    } catch  {
      return {
        error: "search returned unreadable text"
      };
    }
    const parts = json?.candidates?.[0]?.content?.parts;
    const reply = Array.isArray(parts) ? parts.map((part)=>typeof part?.text === "string" ? part.text : "").join("").trim() : "";
    if (!reply) return {
      error: "search returned an empty reply"
    };
    const metadata = json?.usageMetadata;
    const usageValue = (value)=>typeof value === "number" && Number.isFinite(value) && value >= 0 ? Math.floor(value) : undefined;
    const usage = {
      promptTokens: usageValue(metadata?.promptTokenCount),
      completionTokens: usageValue(metadata?.candidatesTokenCount),
      totalTokens: usageValue(metadata?.totalTokenCount)
    };
    return {
      text: reply,
      sources: webSourcesFrom(json),
      ...Object.values(usage).some((value)=>value !== undefined) ? {
        usage
      } : {}
    };
  } catch (error) {
    const aborted = String(error).includes("AbortError");
    return {
      error: aborted ? "search timed out" : "search could not be reached"
    };
  } finally{
    clearTimeout(timeout);
  }
}
class QuotaTimeout extends Error {
}
/**
 * Counts one question against the caller's window.
 *
 * The answer is one of three things, and "unavailable" is never silently
 * turned into "allowed":
 *   * allow      - the caller is inside the limit,
 *   * deny       - the caller is over the limit for this window,
 *   * unavailable - the counter could not be reached or did not answer in a
 *                  shape this function understands.
 */ export async function consumeQuota(deps, identity) {
  if (identity.kind === "unidentified" || !identity.key) {
    return {
      kind: "unavailable",
      reason: "unidentified_caller"
    };
  }
  const limit = limitFor(identity);
  const supabaseUrl = envOrEmpty(deps.env, "SUPABASE_URL");
  const serviceKey = envOrEmpty(deps.env, "SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) {
    return {
      kind: "unavailable",
      reason: "missing_env"
    };
  }
  let outcome;
  try {
    outcome = await withTimeout(deps.rpc({
      bucketKey: identity.key,
      limit,
      windowSeconds: RATE_LIMIT_WINDOW_SECONDS
    }), deps.quotaTimeoutMs);
  } catch (error) {
    if (error instanceof QuotaTimeout) {
      return {
        kind: "unavailable",
        reason: "rpc_timeout"
      };
    }
    return {
      kind: "unavailable",
      reason: "rpc_error"
    };
  }
  if (outcome.error) {
    const code = outcome.error.code ?? "";
    const reason = code === "42501" ? "permission_denied" : "rpc_error";
    return {
      kind: "unavailable",
      reason
    };
  }
  const rows = Array.isArray(outcome.data) ? outcome.data : [];
  if (rows.length === 0) {
    return {
      kind: "unavailable",
      reason: "malformed_response"
    };
  }
  return interpretQuotaRow(rows[0], limit);
}
async function withTimeout(work, ms) {
  // The timer handle is typed from the runtime, so this compiles under both
  // Deno and a Node type environment.
  let timer;
  const timeout = new Promise((_resolve, reject)=>{
    timer = setTimeout(()=>reject(new QuotaTimeout("quota timeout")), ms);
  });
  try {
    return await Promise.race([
      work,
      timeout
    ]);
  } finally{
    if (timer !== undefined) clearTimeout(timer);
  }
}
// ---------------------------------------------------------------------------
// The handler
// ---------------------------------------------------------------------------
export function handleRequest(req, deps = defaultDeps(), requestCorrelationId = crypto.randomUUID()) {
  return handleCorrelatedRequest(req, deps, requestCorrelationId);
}
async function handleCorrelatedRequest(req, deps, correlationId) {
  let response;
  try {
    response = await handleRequestInternal(req, deps, correlationId);
  } catch  {
    try {
      deps.log({
        event: "assistant_request_rejected",
        correlationId,
        category: "request",
        status: 500,
        providerFailure: "handler_internal_error"
      });
    } catch  {
    // Logging is best-effort and never changes request handling.
    }
    response = jsonResponse({
      errorCode: "handler_internal_error"
    }, 500);
  }
  const headers = new Headers(response.headers);
  headers.set("X-Correlation-ID", correlationId);
  const bodyText = await response.text();
  let outputBody;
  try {
    outputBody = JSON.parse(bodyText);
  } catch  {
    return new Response(bodyText, {
      status: response.status,
      headers
    });
  }
  if (response.status >= 400) {
    const record = outputBody && typeof outputBody === "object" && !Array.isArray(outputBody) ? outputBody : {};
    const code = safeRequestErrorCode(record, response.status);
    outputBody = {
      ...record,
      errorCode: code,
      correlationId
    };
    try {
      deps.log({
        event: "assistant_request_rejected",
        correlationId,
        category: "request",
        status: response.status,
        providerFailure: code
      });
    } catch  {
    // Rejection telemetry is content-free and best-effort.
    }
  } else if (outputBody && typeof outputBody === "object" && !Array.isArray(outputBody) && "correlationId" in outputBody) {
    outputBody = {
      ...outputBody,
      correlationId
    };
  }
  return new Response(JSON.stringify(outputBody), {
    status: response.status,
    headers
  });
}
function safeRequestErrorCode(body, status) {
  const existing = body.errorCode;
  if (typeof existing === "string" && /^[a-z][a-z0-9_]{1,79}$/.test(existing)) {
    return existing;
  }
  const error = typeof body.error === "string" ? body.error : "";
  if (/^messages must be a non-empty array of at most \d+$/.test(error)) {
    return "invalid_messages";
  }
  const known = {
    "Invalid JSON": "invalid_json",
    "Method not allowed": "method_not_allowed",
    "Unauthorized": "authentication_required",
    "Invalid message shape or size": "invalid_message_shape_or_size",
    "Request too large": "request_too_large",
    "Invalid agent continuation context": "invalid_agent_continuation_context"
  };
  if (known[error]) return known[error];
  if (/^[a-z][a-z0-9_]{1,79}$/.test(error)) return error;
  return status === 400 ? "request_validation_failed" : "request_rejected";
}
async function handleRequestInternal(req, deps, requestCorrelationId) {
  const providerStatusWrites = [];
  const freeOnly = deps.env("AI_FREE_ONLY")?.trim().toLowerCase() === "true";
  // A health check: which providers are configured, without their keys.
  if (req.method === "GET") {
    const config = await deps.loadRuntimeConfig?.() ?? null;
    const configured = providerFromAdminConfig(config, "customer");
    const selected = config?.use_customer_key === true;
    const candidates = !config || config.enabled ? selected ? configured ? [
      configured
    ] : [] : configured ? [
      configured
    ] : deps.providers() : [];
    const healthProviders = freeOnly ? freeInferenceProviders(candidates, deps.env) : candidates;
    const providers = healthProviders.map((provider)=>({
        name: provider.name,
        baseUrl: provider.baseUrl,
        model: provider.model
      }));
    return jsonResponse({
      ok: providers.length > 0,
      providers
    }, providers.length > 0 ? 200 : 503);
  }
  if (req.method !== "POST") {
    return jsonResponse({
      error: "Method not allowed"
    }, 405);
  }
  let body;
  try {
    body = await req.json();
  } catch  {
    return jsonResponse({
      error: "Invalid JSON"
    }, 400);
  }
  if (body?.action === "test_provider_key" || body?.action === "test_admin_tool_calling") {
    const testUser = await deps.resolveUser(req);
    if (!testUser || !await deps.authorizeAdminTest?.(req)) {
      return jsonResponse({
        error: "Unauthorized"
      }, 401);
    }
    const testQuota = await consumeQuota(deps, await buildCallerIdentity(testUser.id, req));
    if (testQuota.kind === "deny") {
      return jsonResponse({
        error: "provider_test_rate_limited"
      }, 429);
    }
    if (testQuota.kind === "unavailable") {
      return jsonResponse({
        error: "provider_test_quota_unavailable"
      }, 503);
    }
    const toolTest = body.action === "test_admin_tool_calling";
    const channel = toolTest || body.channel === "admin" ? "admin" : "customer";
    const savedConfig = await deps.loadRuntimeConfig?.() ?? null;
    const providerName = typeof body.provider === "string" ? body.provider.trim().toLowerCase() : (channel === "admin" ? savedConfig?.admin_provider ?? savedConfig?.provider : savedConfig?.customer_provider ?? savedConfig?.provider)?.trim().toLowerCase() ?? "";
    const configuredModel = typeof body.model === "string" ? body.model.trim() : (channel === "admin" ? savedConfig?.admin_model ?? savedConfig?.model : savedConfig?.customer_model ?? savedConfig?.model)?.trim() ?? "";
    const model = providerName === "openrouter" ? canonicalizeOpenRouterModel(configuredModel) : configuredModel;
    const suppliedKey = typeof body.apiKey === "string" ? body.apiKey.trim() : "";
    const apiKey = suppliedKey || (channel === "admin" ? (savedConfig?.admin_api_key ?? "").trim() : (savedConfig?.customer_api_key ?? "").trim());
    const baseUrl = typeof body.baseUrl === "string" && body.baseUrl.trim() ? body.baseUrl.trim() : (channel === "admin" ? savedConfig?.admin_base_url ?? savedConfig?.base_url : savedConfig?.customer_base_url ?? savedConfig?.base_url)?.trim() ?? "";
    const defaults = {
      gemini: "https://generativelanguage.googleapis.com/v1beta/openai",
      groq: "https://api.groq.com/openai/v1",
      openrouter: "https://openrouter.ai/api/v1",
      openai: "https://api.openai.com/v1"
    };
    const rawBaseUrl = baseUrl || defaults[providerName] || "";
    let parsedBaseUrl = null;
    try {
      parsedBaseUrl = new URL(rawBaseUrl);
    } catch  {
      parsedBaseUrl = null;
    }
    const hostname = (parsedBaseUrl?.hostname.toLowerCase() ?? "").replace(/^\[|\]$/g, "").replace(/\.$/, "");
    const privateIpv4 = /^(10\.|127\.|169\.254\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(hostname);
    if (!apiKey || apiKey.length > 512 || !model || model.length > 160 || ![
      "gemini",
      "groq",
      "openrouter",
      "openai",
      "custom"
    ].includes(providerName) || !parsedBaseUrl || parsedBaseUrl.protocol !== "https:" || parsedBaseUrl.username || parsedBaseUrl.password || hostname === "localhost" || hostname.endsWith(".local") || privateIpv4 || hostname.startsWith("127.") || hostname.startsWith("0.") || hostname === "::1" || hostname === "::" || hostname.startsWith("fc") || hostname.startsWith("fd") || hostname.startsWith("fe80:") || hostname.includes(":") || !hostname.includes(".") || hostname.endsWith(".internal") || hostname.endsWith(".lan") || hostname.endsWith(".home")) {
      return jsonResponse({
        ok: false,
        error: "invalid_provider_settings"
      }, 400);
    }
    if (toolTest) {
      const startedAt = performance.now();
      try {
        const result = await (deps.askProviderTools ?? askProviderWithTools)({
          name: providerName,
          baseUrl: normalizeBaseUrl(rawBaseUrl),
          apiKey,
          model
        }, [
          {
            role: "user",
            content: "Call diagnostic_ping with no arguments. Do not answer in text."
          }
        ], [
          {
            name: "diagnostic_ping",
            description: "Diagnostic tool that accepts no arguments.",
            parameters: {
              type: "object",
              properties: {},
              required: [],
              additionalProperties: false
            }
          }
        ], "auto", 64);
        const latencyMs = Math.max(0, Math.round(performance.now() - startedAt));
        const calls = result.calls ?? [];
        const supported = calls.length > 0 && calls.every((call)=>{
          if (call.name !== "diagnostic_ping") return false;
          try {
            const args = JSON.parse(call.arguments);
            return args !== null && typeof args === "object" && !Array.isArray(args) && Object.keys(args).length === 0;
          } catch  {
            return false;
          }
        });
        try {
          const usage = result.usage && typeof result.usage === "object" ? result.usage : undefined;
          await deps.recordUsage?.(providerName, model, usage, latencyMs);
        } catch  {
          deps.log({
            event: "assistant_usage_record_failed",
            category: "usage",
            provider: providerName,
            status: 500
          });
        }
        return jsonResponse({
          ok: supported,
          provider: providerName,
          model,
          supportsNativeTools: supported,
          latencyMs,
          ...!supported ? {
            error: "native_tool_calling_unavailable"
          } : {}
        }, 200);
      } catch (error) {
        const status = /^provider_http_(\d{3})$/.exec(String(error).replace(/^Error: /, ""));
        const code = status?.[1] === "401" || status?.[1] === "403" ? "provider_rejected_key" : status?.[1] === "404" ? "provider_model_unavailable" : status?.[1] === "429" ? "provider_rate_limited" : status?.[1] === "400" || status?.[1] === "422" ? "provider_settings_rejected" : String(error).includes("AbortError") ? "provider_timeout" : "provider_unavailable";
        deps.log({
          event: "assistant_tool_call_test_failed",
          category: "provider_test",
          provider: providerName,
          status: 502
        });
        return jsonResponse({
          ok: false,
          error: code
        }, 502);
      }
    }
    const result = await deps.askProvider({
      name: providerName,
      baseUrl: normalizeBaseUrl(rawBaseUrl),
      apiKey,
      model
    }, [
      {
        role: "user",
        content: "Reply with OK."
      }
    ]);
    if ("text" in result) {
      return jsonResponse({
        ok: true,
        provider: providerName,
        model
      }, 200);
    }
    deps.log({
      event: "assistant_provider_key_test_failed",
      category: "provider_test",
      provider: providerName,
      status: result.status,
      providerFailure: result.failure
    });
    const failure = providerTestFailure(result);
    return jsonResponse({
      ok: false,
      error: failure.error
    }, failure.status);
  }
  if (body?.action === "list_admin_capabilities") {
    if (!await deps.authorizeAdminTest?.(req)) {
      return jsonResponse({
        error: "Unauthorized"
      }, 401);
    }
    const capabilities = ADMIN_CAPABILITY_REGISTRY.all().map((capability)=>({
        name: capability.name,
        description: capability.description,
        domain: capability.domain,
        permission: capability.permission,
        additionalPermissions: capability.additionalPermissions ?? [],
        risk: capability.risk,
        parameters: capability.parameters,
        requiresContext: capability.requiresContext ?? null
      }));
    return jsonResponse({
      total: capabilities.length,
      readOnly: capabilities.filter((item)=>item.risk === "read_only").length,
      confirmationGated: capabilities.filter((item)=>item.risk === "write_preview").length,
      capabilities
    }, 200);
  }
  if (body?.action === "list_admin_evaluation_cases") {
    if (!await deps.authorizeAdminTest?.(req)) {
      return jsonResponse({
        error: "Unauthorized"
      }, 401);
    }
    return jsonResponse({
      count: AI_AGENT_EVALUATION_CASES.length,
      cases: AI_AGENT_EVALUATION_CASES.map((item)=>({
          id: item.id,
          domain: item.domain,
          language: item.language,
          messages: item.messages,
          expectedCapabilities: item.expectedCapabilities,
          expectedClarification: item.expectedClarification,
          expectedConfirmation: item.expectedConfirmation,
          expectedOutcome: item.expectedOutcome,
          expectedUnsupportedDomains: item.expectedUnsupportedDomains ?? [],
          multiStep: item.multiStep
        })),
      source: "fixture",
      liveModelEvaluated: false,
      liveDatabaseEvaluated: false
    }, 200);
  }
  if (body?.action === "validate_admin_evaluation_case") {
    if (!await deps.authorizeAdminTest?.(req)) {
      return jsonResponse({
        error: "Unauthorized"
      }, 401);
    }
    const id = typeof body.caseId === "string" ? body.caseId : "";
    const evaluationCase = AI_AGENT_EVALUATION_CASES.find((item)=>item.id === id);
    if (!evaluationCase) {
      return jsonResponse({
        error: "evaluation_case_not_found"
      }, 404);
    }
    return jsonResponse({
      ...validateEvaluationFixture(evaluationCase),
      mode: "fixture_validation",
      liveModelEvaluated: false,
      liveDatabaseEvaluated: false
    }, 200);
  }
  const rawMessages = body?.messages;
  if (!Array.isArray(rawMessages) || rawMessages.length === 0 || rawMessages.length > MAX_MESSAGES) {
    return jsonResponse({
      error: "messages must be a non-empty array of at most " + MAX_MESSAGES
    }, 400);
  }
  if (!rawMessages.every(validMessage)) {
    return jsonResponse({
      error: "Invalid message shape or size"
    }, 400);
  }
  const totalChars = rawMessages.reduce((sum, m)=>sum + String(m.content).length, 0);
  if (totalChars > MAX_TOTAL_CHARS) {
    return jsonResponse({
      error: "Request too large"
    }, 413);
  }
  // Admin conversations are isolated from customer memory and web search.
  const adminAgent = body?.assistantMode === "admin_agent";
  const adminChat = body?.assistantMode === "admin_chat" || adminAgent;
  const diagnosticMode = body?.diagnosticMode === true;
  const syntheticDiagnostic = body?.syntheticDiagnostic === true;
  const syntheticScenarioKey = typeof body?.syntheticScenario === "string" ? body.syntheticScenario : "";
  const syntheticPrompt = syntheticDiagnostic && Object.prototype.hasOwnProperty.call(SYNTHETIC_DIAGNOSTIC_SCENARIOS, syntheticScenarioKey) ? SYNTHETIC_DIAGNOSTIC_SCENARIOS[syntheticScenarioKey] : undefined;
  if (diagnosticMode && !adminAgent) {
    return jsonResponse({
      error: "diagnostic_requires_admin_agent"
    }, 400);
  }
  if (syntheticDiagnostic && (!diagnosticMode || !syntheticPrompt)) {
    return jsonResponse({
      error: "invalid_synthetic_diagnostic_scenario",
      errorCode: "invalid_synthetic_diagnostic_scenario"
    }, 400);
  }
  // Authentication is optional: a guest is answered, but a token that is
  // present has to be a real one. The function is deployed with
  // --no-verify-jwt so that the guest path is possible at all.
  const token = readUserToken(req);
  let userId = null;
  if (token) {
    const user = await deps.resolveUser(req);
    if (!user) {
      return jsonResponse({
        error: "Unauthorized"
      }, 401);
    }
    userId = user.id;
  }
  if (adminChat && userId === null) {
    return jsonResponse({
      error: "Unauthorized"
    }, 401);
  }
  if (adminChat && !await deps.authorizeAdminAssistant?.(req)) {
    return jsonResponse({
      error: "Administration assistant access is restricted to active staff."
    }, 403);
  }
  if (diagnosticMode && !await deps.authorizeAdminTest?.(req)) {
    return jsonResponse({
      error: "diagnostic_permission_denied",
      errorCode: "diagnostic_permission_denied"
    }, 403);
  }
  const diagnosticCorrelationId = diagnosticMode ? requestCorrelationId : undefined;
  if (diagnosticMode && !freeOnly) {
    return jsonResponse({
      error: "free_inference_only_not_enforced",
      errorCode: "free_inference_only_not_enforced",
      correlationId: diagnosticCorrelationId
    }, 503);
  }
  const rawAgentContext = adminAgent ? body?.agentContext : undefined;
  const agentContext = sanitizeAgentContinuationContext(rawAgentContext);
  if (rawAgentContext !== undefined && !agentContext) {
    return jsonResponse({
      error: "Invalid agent continuation context"
    }, 400);
  }
  const runtimeConfig = await deps.loadRuntimeConfig?.() ?? null;
  // Who is asking. A signed-in customer is counted under their verified id;
  // a guest under a hash of the address the platform reported.
  const identity = await buildCallerIdentity(userId, req);
  // The memory comes before the limiter. A question the assistant already
  // knows costs the provider nothing, so it must not spend the customer's
  // hourly allowance either.
  const questionKey = !adminChat && typeof body?.questionKey === "string" ? body.questionKey.trim() : "";
  // Whose answer this is. A reply written with one customer's memories in the
  // prompt is theirs alone: it must not be read out of the shared cache, and it
  // must not join it. The app already says this, and the function does not take
  // a client's word for a rule about other people's data.
  const personal = adminChat || body?.personal === true;
  const mayLearn = !adminChat && body?.learn !== false && !personal;
  if (questionKey && body?.learn !== false && !personal) {
    // The memory is an optimisation, never a dependency: if it is down the
    // assistant still answers.
    let remembered = null;
    try {
      remembered = await deps.recall(questionKey);
    } catch (error) {
      deps.log({
        event: "assistant_memory_unavailable",
        category: "memory",
        status: 500
      });
    }
    if (remembered) {
      deps.log({
        event: "assistant_memory_hit",
        category: "memory",
        provider: remembered.provider ?? undefined,
        status: 200
      });
      return jsonResponse({
        text: remembered.answer,
        topic: remembered.topic ?? "learned",
        provider: "memory"
      }, 200);
    }
  }
  // One question per call is one unit of the provider's free quota.
  const quota = await consumeQuota(deps, identity);
  if (quota.kind === "unavailable") {
    // The limiter could not be trusted. Refuse the provider call rather than
    // let an unbounded number of paid requests through.
    deps.log({
      event: "assistant_rate_limit_unavailable",
      category: "limiter",
      ...diagnosticCorrelationId ? {
        correlationId: diagnosticCorrelationId
      } : {},
      reason: quota.reason
    });
    return jsonResponse({
      error: "The assistant is temporarily unavailable. Please try again shortly.",
      ...diagnosticMode ? {
        errorCode: "assistant_quota_unavailable",
        correlationId: diagnosticCorrelationId
      } : {}
    }, 503);
  }
  if (quota.kind === "deny") {
    const retryAfter = retryAfterSeconds(quota.resetAt, deps.now());
    deps.log({
      event: "assistant_rate_limited",
      category: "limiter",
      ...diagnosticCorrelationId ? {
        correlationId: diagnosticCorrelationId
      } : {},
      limit: limitFor(identity),
      remaining: 0,
      status: 429
    });
    return jsonResponse({
      // The window is one hour, so the answer says so instead of guessing.
      error: "Too many questions. The assistant answers again in about an hour.",
      ...diagnosticMode ? {
        errorCode: "assistant_quota_rate_limited",
        correlationId: diagnosticCorrelationId
      } : {},
      remaining: 0,
      ...retryAfter === null ? {} : {
        retryAfterSeconds: retryAfter
      }
    }, 429);
  }
  const channel = adminChat ? "admin" : "customer";
  const channelKeySelected = channel === "admin" ? runtimeConfig?.use_admin_key === true : runtimeConfig?.use_customer_key === true;
  const channelProvider = providerFromAdminConfig(runtimeConfig, channel);
  // The tool-using admin agent accepts credentials only from Edge Function
  // secrets. Legacy per-channel DB credentials remain confined to the older
  // chat path and can never create an admin-agent inference route.
  const configuredProviders = adminAgent ? deps.providers() : runtimeConfig && !runtimeConfig.enabled ? [] : channelKeySelected ? channelProvider ? [
    channelProvider
  ] : [] : deps.providers();
  const providers = freeOnly ? freeInferenceProviders(configuredProviders, deps.env).length > 0 ? freeInferenceProviders(configuredProviders, deps.env) : freeInferenceProviders(deps.providers(), deps.env) : configuredProviders;
  if (providers.length === 0) {
    if (!adminChat && runtimeConfig?.fallback_reply?.trim()) {
      return jsonResponse({
        text: limitAssistantReply(runtimeConfig.fallback_reply, runtimeConfig.max_reply_chars),
        topic: "fallback",
        provider: "fallback"
      }, 200);
    }
    return jsonResponse({
      error: adminAgent ? "No verified zero-cost tool-capable provider is available" : "LLM provider is not configured",
      ...diagnosticMode ? {
        errorCode: "free_provider_unavailable",
        correlationId: diagnosticCorrelationId,
        diagnostics: {
          correlationId: diagnosticCorrelationId,
          runtimeFunction: "admin-ai-agent",
          runtimeVersion: deps.env("DENO_DEPLOYMENT_ID") ?? "unreported",
          freeOnlyEnforced: freeOnly,
          privacyProtectionStatus: "active",
          configuredRoutes: deps.providers().map((provider)=>({
              provider: provider.name,
              model: provider.model
            })),
          effectiveRuntimeRoute: null,
          inferenceCount: 0,
          latencyMs: 0,
          providerFailures: [
            "free_provider_unavailable"
          ],
          providerPolicies: providerPrivacyStatus(deps.providers(), deps.env)
        }
      } : {}
    }, 503);
  }
  if (adminAgent) {
    const registryPolicyVersion = (providerName)=>{
      const policy = AI_PROVIDER_PRIVACY_REGISTRY[providerName.toLowerCase()];
      return "policyVersion" in policy ? policy.policyVersion : "";
    };
    const eligibleRoutes = freeOnly ? syntheticDiagnostic ? freeInferenceProviders(providers, deps.env) : freeBusinessInferenceProviders(providers, deps.env) : [];
    const agentProviders = await Promise.all(eligibleRoutes.map(async (provider)=>await (syntheticDiagnostic ? deps.isSyntheticProviderPolicyApproved?.(provider.name, provider.model, registryPolicyVersion(provider.name)) : deps.isBusinessProviderPolicyApproved?.(provider.name, provider.model, registryPolicyVersion(provider.name))) ? provider : null)).then((routes)=>routes.filter((provider)=>provider !== null));
    const agentProvider = agentProviders[0] ?? null;
    if (!freeOnly || !agentProvider || !token) {
      const providerFailure = !token ? "authentication_failed" : !freeOnly ? "free_inference_only_not_enforced" : eligibleRoutes.length > 0 && agentProviders.length === 0 ? syntheticDiagnostic ? "synthetic_provider_policy_unapproved" : "business_provider_policy_unapproved" : "free_provider_unavailable";
      return jsonResponse({
        error: !token ? "Unauthorized" : providerFailure,
        ...diagnosticMode ? {
          errorCode: providerFailure,
          correlationId: diagnosticCorrelationId,
          diagnostics: {
            correlationId: diagnosticCorrelationId,
            runtimeFunction: "admin-ai-agent",
            runtimeVersion: deps.env("DENO_DEPLOYMENT_ID") ?? "unreported",
            freeOnlyEnforced: freeOnly,
            privacyProtectionStatus: "active",
            dataMode: syntheticDiagnostic ? "synthetic_only" : "authorized_business_data",
            configuredRoutes: deps.providers().map((provider)=>({
                provider: provider.name,
                model: provider.model
              })),
            effectiveRuntimeRoute: null,
            inferenceCount: 0,
            latencyMs: 0,
            providerFailures: [
              providerFailure
            ],
            providerPolicies: providerPrivacyStatus(deps.providers(), deps.env)
          }
        } : {}
      }, !token ? 401 : 503);
    }
    if (diagnosticMode && !(syntheticDiagnostic ? isZeroCostToolRoute(agentProvider, deps.env) : isZeroCostBusinessRoute(agentProvider, deps.env))) {
      return jsonResponse({
        error: "free_diagnostic_model_unavailable",
        errorCode: "free_diagnostic_model_unavailable",
        correlationId: diagnosticCorrelationId
      }, 503);
    }
    const conversation = syntheticDiagnostic ? [
      {
        role: "system",
        content: "You are evaluating an administrative agent against a fictional synthetic dataset only. Use the supplied read-only tools to discover facts, reason over the returned evidence, and provide a concise conclusion. All records are fictional. Do not request, infer, or disclose real business data. Do not propose or execute mutations."
      },
      {
        role: "user",
        content: syntheticPrompt
      }
    ] : [
      {
        role: "system",
        content: buildAdminAgentSystemPrompt(agentContext ?? {}, [
          ...rawMessages
        ].reverse().find((message)=>message.role === "user")?.content ?? "")
      },
      ...rawMessages.filter((message)=>message.role === "user" || message.role === "assistant").map((message)=>({
          role: message.role,
          content: message.content
        }))
    ];
    const correlationId = diagnosticCorrelationId;
    const inferenceDiagnostics = [];
    let lastUsedProvider = agentProvider;
    const askWithProviderFailover = async (messages, tools, toolChoice, maxTokens, phase)=>{
      const attempt = (provider)=>{
        lastUsedProvider = provider;
        return (deps.askProviderTools ?? askProviderWithTools)(provider, messages, tools, toolChoice, maxTokens, {
          phase,
          onDiagnostic: logInferenceDiagnostic
        }).catch((error)=>{
          logInferenceDiagnostic({
            event: "assistant_provider_route_cooldown",
            category: "inference",
            provider: provider.name,
            requestedModelId: provider.model.slice(0, 160),
            providerFailure: error instanceof Error ? error.message.slice(0, 80) : "provider_request_failed",
            executionPath: "failure"
          });
          throw error;
        });
      };
      const { value } = await executeWithProviderFailover(agentProviders, attempt);
      return value;
    };
    const logInferenceDiagnostic = (entry)=>{
      const correlated = {
        ...entry,
        ...correlationId ? {
          correlationId
        } : {}
      };
      inferenceDiagnostics.push(correlated);
      deps.log(correlated);
      if (correlated.event === "assistant_model_request") {
        const providerFailure = correlated.providerFailure;
        const status = correlated.status;
        const outcome = status === 429 || providerFailure === "provider_rate_limited" ? "rate_limited" : typeof status !== "number" ? "unavailable" : status >= 200 && status < 300 && correlated.responseValid === true ? "succeeded" : "failed";
        const write = deps.recordProviderRequest?.({
          correlationId,
          provider: lastUsedProvider.name,
          model: lastUsedProvider.model,
          outcome,
          ...typeof correlated.latencyMs === "number" ? {
            latencyMs: correlated.latencyMs
          } : {},
          ...typeof correlated.promptTokens === "number" ? {
            promptTokens: correlated.promptTokens
          } : {},
          ...typeof correlated.completionTokens === "number" ? {
            completionTokens: correlated.completionTokens
          } : {},
          ...typeof correlated.reportedCostUsd === "number" ? {
            reportedCostUsd: correlated.reportedCostUsd
          } : {},
          runtimeVersion: deps.env("DENO_DEPLOYMENT_ID") ?? "unreported"
        });
        if (write) providerStatusWrites.push(write.catch(()=>{}));
      }
    };
    const supabaseUrl = deps.env("SUPABASE_URL") ?? "";
    const anonKey = deps.env("SUPABASE_ANON_KEY") ?? deps.env("SUPABASE_PUBLISHABLE_KEY") ?? "";
    if (!syntheticDiagnostic && (!supabaseUrl || !anonKey)) {
      return jsonResponse({
        error: "Business tools are not configured"
      }, 503);
    }
    try {
      const callerClient = syntheticDiagnostic ? null : createClient(supabaseUrl, anonKey, {
        global: {
          headers: {
            Authorization: `Bearer ${token}`
          }
        },
        auth: {
          persistSession: false
        }
      });
      const result = await runAdminAgent(conversation, {
        ask: (messages, tools, requestOptions)=>askWithProviderFailover(messages, tools, requestOptions?.toolChoice ?? "auto", // A real catalog tool reply can contain a long list of verified
          // fields. Keep diagnostic output bounded, but leave enough room
          // for reasoning models to finish a concise answer after using it.
          // The selected free reasoning model can spend most of a 512-token
          // ceiling on internal reasoning and return content=null. Keep a
          // bounded but usable output budget after intent-specific schema
          // selection has reduced the request context.
          diagnosticMode ? 768 : 640, "native_tool_call"),
        askStructuredPlan: async (messages, tools)=>{
          const selectedTools = tools.filter((tool)=>!diagnosticMode || tool.risk === "read_only");
          const allowed = selectedTools.map((tool)=>({
              name: tool.name,
              parameters: tool.parameters,
              dependencies: [
                ...tool.requiresContext ? [
                  tool.requiresContext
                ] : [],
                ...tool.requiresContexts ?? []
              ],
              evidenceKey: tool.evidenceKey,
              contextKey: tool.contextKey,
              risk: tool.risk
            }));
          const request = [
            {
              role: "system",
              content: `You are a safe administrative task planner. Infer the user's objective from the conversation and create a compact dependency-aware execution plan using only the reviewed capabilities below. Return only JSON matching {"version":2,"objective":"...","requiredEvidence":["evidence_key"],"tasks":[{"id":"step_id","tool":"capability_name","arguments":{},"dependsOn":["step_id"],"requiresEvidence":["evidence_key"]}]}. Use independent authorized reads when useful; declare dependencies for any read requiring prior verified context. Never invent identifiers or unsupported arguments. If a required value cannot be resolved from current evidence, return an empty tasks array and ask one concise clarification question in objective. Capabilities: ${JSON.stringify(allowed)}`
            },
            ...messages
          ];
          const reply = await askWithProviderFailover(request, [], "auto", diagnosticMode ? 768 : 384, "structured_plan");
          // Validate here too, before the planner result reaches the execution loop.
          try {
            const calls = parseStructuredToolPlan(reply.text, selectedTools, 4);
            logInferenceDiagnostic({
              event: "assistant_structured_plan_validation",
              category: "inference",
              provider: lastUsedProvider.name,
              requestedModelId: lastUsedProvider.model.slice(0, 160),
              structuredOutputValid: true,
              toolCallCount: calls.length,
              executionPath: "model_structured_plan"
            });
          } catch (error) {
            const code = error instanceof Error ? error.message : "";
            logInferenceDiagnostic({
              event: "assistant_structured_plan_validation",
              category: "inference",
              provider: lastUsedProvider.name,
              requestedModelId: lastUsedProvider.model.slice(0, 160),
              structuredOutputValid: false,
              providerFailure: [
                "invalid_structured_plan",
                "invalid_tool_arguments"
              ].includes(code) ? code : "invalid_structured_plan",
              executionPath: "failure"
            });
            throw error;
          }
          return reply;
        },
        deterministicPlan: (messages, tools, context)=>buildExplicitProductCreationPlan(messages, tools, context) ?? buildExplicitCatalogSearchPlan(messages, tools) ?? buildSalesInventoryRecoveryPlan(messages, tools, context),
        execute: syntheticDiagnostic ? executeSyntheticDiagnosticTool : createCallerRpc(callerClient),
        maxIterations: 5,
        maxToolCalls: 6,
        maxInferenceTimeMs: diagnosticMode ? 30000 : 60000,
        toolTimeoutMs: 8000,
        readOnlyDiagnostic: diagnosticMode,
        initialContext: syntheticDiagnostic ? {} : agentContext ?? {},
        ...syntheticDiagnostic ? {
          registry: createSyntheticDiagnosticRegistry()
        } : {},
        onUsage: async (usage, latencyMs)=>{
          const normalized = usage && typeof usage === "object" ? usage : undefined;
          try {
            await deps.recordUsage?.(lastUsedProvider.name, lastUsedProvider.model, normalized, latencyMs);
          } catch  {
            deps.log({
              event: "assistant_usage_record_failed",
              category: "usage",
              provider: lastUsedProvider.name,
              status: 500
            });
          }
        },
        onToolOutcome: (entry)=>logInferenceDiagnostic({
            event: "assistant_agent_tool",
            category: "agent_tool",
            tool: entry.tool,
            toolOk: entry.ok,
            ...entry.reused ? {
              reused: true
            } : {},
            latencyMs: entry.latencyMs,
            ...entry.failureReason ? {
              toolFailure: entry.failureReason
            } : {}
          })
      });
      const recoveryReason = classifyAgentRecoveryReason(result.planningSources, inferenceDiagnostics);
      const modelRequests = inferenceDiagnostics.filter((entry)=>entry.event === "assistant_model_request");
      const structuredValidations = inferenceDiagnostics.filter((entry)=>entry.event === "assistant_structured_plan_validation");
      const sumUsage = (key)=>{
        const samples = modelRequests.map((entry)=>entry[key]).filter((value)=>typeof value === "number" && Number.isFinite(value) && value >= 0);
        return samples.length ? samples.reduce((sum, value)=>sum + value, 0) : undefined;
      };
      const reportedCosts = modelRequests.map((entry)=>entry.reportedCostUsd).filter((value)=>typeof value === "number" && Number.isFinite(value) && value >= 0);
      const diagnosticSummary = diagnosticMode ? {
        correlationId,
        runtimeFunction: "admin-ai-agent",
        runtimeVersion: deps.env("DENO_DEPLOYMENT_ID") ?? "unreported",
        freeOnlyEnforced: freeOnly,
        privacyProtectionStatus: "active",
        dataMode: syntheticDiagnostic ? "synthetic_only" : "authorized_business_data",
        providerPolicies: providerPrivacyStatus(deps.providers(), deps.env),
        configuredRoutes: deps.providers().map((provider)=>({
            provider: provider.name,
            model: provider.model
          })),
        effectiveRuntimeRoute: {
          provider: lastUsedProvider.name,
          model: lastUsedProvider.model
        },
        inferenceCount: modelRequests.length,
        provider: lastUsedProvider.name,
        requestedModelId: lastUsedProvider.model,
        providerRoutesTried: [
          ...new Set(modelRequests.map((entry)=>entry.provider).filter((value)=>typeof value === "string"))
        ],
        providerAvailability: agentProviders.map((provider)=>{
          const cooldownMs = providerCooldownRemaining(provider);
          return {
            provider: provider.name,
            model: provider.model,
            available: cooldownMs === 0,
            ...cooldownMs > 0 ? {
              cooldownSeconds: Math.ceil(cooldownMs / 1000)
            } : {}
          };
        }),
        ...modelRequests.at(-1)?.resolvedModelId ? {
          resolvedModelId: modelRequests.at(-1)?.resolvedModelId
        } : {},
        statuses: modelRequests.map((entry)=>entry.status).filter((status)=>typeof status === "number"),
        latencyMs: modelRequests.reduce((sum, entry)=>sum + (entry.latencyMs ?? 0), 0),
        providerFailures: [
          ...new Set(modelRequests.map((entry)=>entry.providerFailure).filter((failure)=>typeof failure === "string"))
        ],
        finishReasons: modelRequests.map((entry)=>entry.finishReason).filter((reason)=>typeof reason === "string"),
        providerResponseShapes: [
          ...new Set(modelRequests.map((entry)=>entry.providerResponseShape).filter((shape)=>typeof shape === "string"))
        ],
        responseValid: modelRequests.length > 0 && modelRequests.at(-1)?.responseValid === true,
        nativeToolCallCount: modelRequests.filter((entry)=>entry.phase === "native_tool_call").reduce((sum, entry)=>sum + (entry.toolCallCount ?? 0), 0),
        structuredPlanAttempted: structuredValidations.length > 0 || modelRequests.some((entry)=>entry.phase === "structured_plan"),
        ...structuredValidations.length ? {
          structuredPlanValid: structuredValidations.at(-1)?.structuredOutputValid === true
        } : {},
        ...sumUsage("promptTokens") !== undefined ? {
          promptTokens: sumUsage("promptTokens")
        } : {},
        ...sumUsage("completionTokens") !== undefined ? {
          completionTokens: sumUsage("completionTokens")
        } : {},
        ...sumUsage("totalTokens") !== undefined ? {
          totalTokens: sumUsage("totalTokens")
        } : {},
        ...reportedCosts.length ? {
          reportedCostUsd: reportedCosts.reduce((sum, value)=>sum + value, 0)
        } : {},
        ...recoveryReason ? {
          recoveryReason
        } : {},
        planningSources: result.planningSources,
        selectedTools: result.trace.map((entry)=>entry.tool).slice(0, 4)
      } : undefined;
      deps.log({
        event: "admin_agent_completed",
        category: "agent",
        ...correlationId ? {
          correlationId
        } : {},
        provider: lastUsedProvider.name,
        status: 200,
        planningSources: result.planningSources,
        ...recoveryReason ? {
          recoveryReason
        } : {}
      });
      await Promise.allSettled(providerStatusWrites);
      return jsonResponse({
        text: result.text,
        topic: "admin_agent",
        provider: lastUsedProvider.name,
        model: lastUsedProvider.model,
        task: {
          state: result.pendingConfirmation ? "pending_confirmation" : result.state,
          iterations: result.iterations,
          executions: result.trace,
          planningSources: result.planningSources,
          ...recoveryReason ? {
            recoveryReason
          } : {},
          ...typeof result.retryAfterSeconds === "number" ? {
            retryAfterSeconds: result.retryAfterSeconds
          } : {},
          results: result.resultCards,
          agentContext: result.continuationContext,
          ...diagnosticSummary ? {
            diagnostics: diagnosticSummary
          } : {},
          ...result.pendingConfirmation ? {
            confirmation: result.pendingConfirmation
          } : {}
        }
      }, 200);
    } catch (error) {
      const code = error instanceof Error ? error.message : "agent_failed";
      const knownFailures = new Set([
        "all_zero_cost_provider_routes_temporarily_unavailable",
        "agent_failed",
        "agent_iteration_limit",
        "empty_agent_response",
        "invalid_agent_continuation_context",
        "invalid_capability_selection",
        "invalid_provider_response",
        "invalid_provider_tool_call",
        "invalid_tool_call_ids",
        "multiple_write_previews_not_allowed",
        "tool_call_limit"
      ]);
      const safeFailureCode = /^provider_http_(400|401|403|408|409|413|429|500|502|503|504)$/.test(code) ? code : knownFailures.has(code) ? code : "agent_internal_error";
      deps.log({
        event: "admin_agent_failed",
        category: "agent",
        ...correlationId ? {
          correlationId
        } : {},
        provider: lastUsedProvider.name,
        providerFailure: safeFailureCode,
        status: 502
      });
      await Promise.allSettled(providerStatusWrites);
      return jsonResponse({
        error: code === "agent_iteration_limit" || code === "tool_call_limit" ? "The request exceeded the safe execution limit. Narrow the question and try again." : "The business agent could not complete this request safely.",
        ...diagnosticMode ? {
          errorCode: safeFailureCode,
          ...correlationId ? {
            correlationId
          } : {}
        } : {}
      }, 502);
    }
  }
  // The internet, when this customer allowed it and the shop's own pages did
  // not answer. A guest is refused the tool even if the body asks for it: the
  // consent lives in their account, and an anonymous request to browse the web
  // with this project's key is not a thing the shop should pay for.
  const wantWeb = !adminChat && body?.webSearch === true && userId !== null;
  if (wantWeb) {
    let searched = null;
    const webStartedAt = performance.now();
    try {
      searched = await deps.searchWeb(rawMessages, channelKeySelected ? channelProvider : undefined);
    } catch (error) {
      deps.log({
        event: "assistant_web_search_failed",
        category: "search"
      });
    }
    if (searched && "text" in searched) {
      try {
        const geminiModel = channelKeySelected && channelProvider?.name === "gemini" ? channelProvider.model : envOrEmpty(deps.env, "GEMINI_MODEL") || "gemini-3.8-flash";
        await deps.recordUsage?.("gemini", geminiModel, searched.usage, Math.max(0, Math.round(performance.now() - webStartedAt)));
      } catch  {
        deps.log({
          event: "assistant_usage_record_failed",
          category: "usage",
          provider: "gemini",
          status: 500
        });
      }
      deps.log({
        event: "assistant_web_searched",
        category: "search",
        provider: "gemini",
        status: 200
      });
      // Read, not learned: a page can change tomorrow, and an answer built on
      // it belongs to this conversation only.
      return jsonResponse({
        text: searched.text,
        topic: "web",
        provider: "gemini",
        sources: searched.sources
      }, 200);
    }
    if (searched && "error" in searched) {
      deps.log({
        event: searched.notConfigured ? "assistant_web_search_unconfigured" : "assistant_web_search_failed",
        category: "search",
        status: 502
      });
    }
  }
  // Only opt-in, cafe-related questions from the client enter the knowledge
  // gap queue. Strip common identifiers before storage; the queue is for
  // improving shop knowledge, not building customer profiles.
  if (!adminChat && body?.captureKnowledgeGap === true && userId !== null) {
    const lastUserText = [
      ...rawMessages
    ].reverse().find((message)=>message.role === "user")?.content ?? "";
    const question = sanitizeKnowledgeGap(lastUserText);
    if (question) {
      try {
        await deps.recordKnowledgeGap?.({
          question,
          locale: /[\u0600-\u06ff]/.test(lastUserText) ? "ar" : "en",
          topic: "cafe",
          customerId: userId
        });
        deps.log({
          event: "assistant_knowledge_gap_recorded",
          category: "learning"
        });
      } catch  {
        deps.log({
          event: "assistant_knowledge_gap_failed",
          category: "learning"
        });
      }
    }
  }
  const failures = [];
  const configuredMessages = adminChat ? rawMessages : applyAdminInstructions(rawMessages, runtimeConfig);
  const modelMessages = adminChat ? configuredMessages : await addConversationExamples(configuredMessages);
  for (const provider of providers){
    const providerStartedAt = performance.now();
    const result = await deps.askProvider(provider, modelMessages);
    if ("text" in result) {
      try {
        await deps.recordUsage?.(provider.name, provider.model, result.usage, Math.max(0, Math.round(performance.now() - providerStartedAt)));
      } catch  {
        deps.log({
          event: "assistant_usage_record_failed",
          category: "usage",
          provider: provider.name,
          status: 500
        });
      }
      const answerText = limitAssistantReply(result.text, adminChat ? 0 : runtimeConfig?.max_reply_chars ?? 0);
      // The answer is remembered so the next customer who asks the same
      // question gets it without a model call. A question about the
      // customer's own order is never learned: its answer goes stale.
      if (mayLearn && questionKey) {
        const lastUser = [
          ...rawMessages
        ].reverse().find((m)=>m.role === "user");
        try {
          await deps.remember({
            questionKey,
            questionText: lastUser?.content ?? questionKey,
            answer: answerText,
            provider: provider.name,
            topic: "learned"
          });
          deps.log({
            event: "assistant_memory_learned",
            category: "memory",
            provider: provider.name,
            status: 200
          });
        } catch (error) {
          // Not remembering is a loss, not a failure: the answer still goes out.
          deps.log({
            event: "assistant_memory_write_failed",
            category: "memory",
            provider: provider.name,
            status: 500
          });
        }
      }
      return jsonResponse({
        text: answerText,
        topic: "llm",
        provider: provider.name
      }, 200);
    }
    failures.push({
      provider: provider.name,
      status: result.status
    });
    deps.log({
      event: "assistant_provider_failed",
      category: "provider",
      provider: provider.name,
      status: result.status,
      providerFailure: result.failure
    });
  }
  // Every provider refused. The app keeps its own answer, so the client is
  // told only that the assistant is unavailable; which provider failed is a
  // diagnostic for the dashboard, not a message for the customer.
  deps.log({
    event: "assistant_providers_failed",
    category: "provider",
    status: 502
  });
  if (runtimeConfig?.fallback_reply?.trim()) {
    return jsonResponse({
      text: limitAssistantReply(runtimeConfig.fallback_reply, runtimeConfig.max_reply_chars),
      topic: "fallback",
      provider: "fallback"
    }, 200);
  }
  return jsonResponse({
    error: "The assistant is temporarily unavailable. Please try again shortly."
  }, 502);
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvaGFuZGxlci50cyJdLCJzb3VyY2VzQ29udGVudCI6WyIvLyBTdXBhYmFzZSBFZGdlIEZ1bmN0aW9uOiBhaS1hc3Npc3RhbnQg4oCUIGhhbmRsZXJcbi8vXG4vLyBTZXJ2ZXItc2lkZSBwcm94eSB0byBhbiBPcGVuQUktY29tcGF0aWJsZSBMTE0gcHJvdmlkZXIuIFRoZSBwcm92aWRlciBBUEkga2V5XG4vLyBpcyByZWFkIGZyb20gZnVuY3Rpb24gc2VjcmV0cyBhbmQgbmV2ZXIgZXhwb3NlZCB0byB0aGUgRmx1dHRlciBjbGllbnQuXG4vL1xuLy8gQWxsIGFkbWluLWFnZW50IHJvdXRlcyBwYXNzIGEgbW9kZWwvcHJvdmlkZXItc3BlY2lmaWMgemVyby1jb3N0IGFsbG93bGlzdC5cbi8vIEVsaWdpYmxlIHJvdXRlcyBhcmUgdHJpZWQgb25jZSBlYWNoIChhdCBtb3N0IHR3byBwZXIgaW5mZXJlbmNlIGNhbGwpIGFuZFxuLy8gdGVtcG9yYXJpbHkgY29vbGVkIGFmdGVyIGZhaWx1cmU7IG5vIHBhaWQgb3IgYWNjb3VudC1yb3RhdGlvbiBmYWxsYmFjayBpc1xuLy8gcGVybWl0dGVkLlxuLy9cbi8vIEd1ZXN0cyBhcmUgd2VsY29tZTogdGhlIGFzc2lzdGFudCBhbnN3ZXJzIGEgY3VzdG9tZXIgd2hvIGlzIG5vdCBzaWduZWQgaW4uXG4vLyBUaGUgZnVuY3Rpb24gaXMgdGhlcmVmb3JlIGRlcGxveWVkIHdpdGggLS1uby12ZXJpZnktand0IGFuZCBkb2VzIGl0cyBvd25cbi8vIGNoZWNrIChhIHRva2VuIHRoYXQgaXMgcHJlc2VudCBtdXN0IGJlIGEgcmVhbCB1c2VyIHRva2VuKS4gQSBwZXItYWRkcmVzc1xuLy8gbGltaXQgcHJvdGVjdHMgdGhlIHByb3ZpZGVyJ3MgZnJlZSBxdW90YSBmcm9tIGJlaW5nIGRyYWluZWQuXG4vL1xuLy8gVGhlIGxpbWl0ZXIgbmV2ZXIgZmFpbHMgb3Blbi4gSWYgdGhlIGNvdW50ZXIgY2Fubm90IGdpdmUgYSB0cnVzdHdvcnRoeVxuLy8gYW5zd2VyLCB0aGUgcmVxdWVzdCBpcyByZWZ1c2VkIHdpdGggNTAzIGluc3RlYWQgb2YgYmVpbmcgZm9yd2FyZGVkIHRvIGFcbi8vIHBhaWQgcHJvdmlkZXI6IHRoZSBGbHV0dGVyIGFwcCBrZWVwcyBpdHMgb3duIGxvY2FsIGFuc3dlciBpbiB0aGF0IGNhc2UsIHNvXG4vLyB0aGUgY3VzdG9tZXIgaXMgbm90IGxlZnQgd2l0aG91dCBhIHJlcGx5LCBhbmQgdGhlIHByb3ZpZGVyIHF1b3RhIGlzIG5vdFxuLy8gb3BlbiB0byBhbiB1bmJvdW5kZWQgbnVtYmVyIG9mIHJlcXVlc3RzLlxuLy9cbi8vIFNlY3JldHMgKHNldCB0aGVtIHdpdGggYHN1cGFiYXNlIHNlY3JldHMgc2V0YCk6XG4vLyAgIExMTV9CQVNFX1VSTCAvIExMTV9BUElfS0VZIC8gTExNX01PREVMICAtIGFueSBPcGVuQUktY29tcGF0aWJsZSBlbmRwb2ludFxuLy8gICBHUk9RX0FQSV9LRVkgLyBHRU1JTklfQVBJX0tFWSAvIE9QRU5ST1VURVJfQVBJX0tFWSAtIHByb3ZpZGVyIGNyZWRlbnRpYWxzXG4vLyBHZW1pbmkgcm91dGluZyBhZGRpdGlvbmFsbHkgcmVxdWlyZXMgdGhlIHNlcnZlci1vbmx5IGZyZWUtdGllciBhbmQgZGF0YS11c2Vcbi8vIGFja25vd2xlZGdlbWVudHM7IG1vZGVsL0FQSSBrZXkgY29uZmlndXJhdGlvbiBhbG9uZSBkb2VzIG5vdCBvcHQgaXQgaW4uXG5cbmltcG9ydCB7IGNyZWF0ZUNsaWVudCB9IGZyb20gXCJodHRwczovL2VzbS5zaC9Ac3VwYWJhc2Uvc3VwYWJhc2UtanNAMlwiO1xuaW1wb3J0IHsgZ2V0VXNlckZyb21SZXF1ZXN0IH0gZnJvbSBcIi4uL19zaGFyZWQvbW95YXNhci50c1wiO1xuaW1wb3J0IHtcbiAgYnVpbGRDYWxsZXJJZGVudGl0eSxcbiAgdHlwZSBDYWxsZXJJZGVudGl0eSxcbiAgaW50ZXJwcmV0UXVvdGFSb3csXG4gIGxpbWl0Rm9yLFxuICB0eXBlIFF1b3RhRmFpbHVyZVJlYXNvbixcbiAgdHlwZSBRdW90YVJlc3VsdCxcbiAgUkFURV9MSU1JVF9XSU5ET1dfU0VDT05EUyxcbiAgcmV0cnlBZnRlclNlY29uZHMsXG59IGZyb20gXCIuLi9fc2hhcmVkL2Fzc2lzdGFudC1ndWFyZC50c1wiO1xuaW1wb3J0IHtcbiAgQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWSxcbiAgdHlwZSBBZ2VudE1lc3NhZ2UsXG4gIHR5cGUgQWdlbnRUb29sLFxuICBidWlsZEV4cGxpY2l0Q2F0YWxvZ1NlYXJjaFBsYW4sXG4gIGJ1aWxkRXhwbGljaXRQcm9kdWN0Q3JlYXRpb25QbGFuLFxuICBidWlsZFNhbGVzSW52ZW50b3J5UmVjb3ZlcnlQbGFuLFxuICBjYW5vbmljYWxpemVPcGVuUm91dGVyTW9kZWwsXG4gIGNyZWF0ZUNhbGxlclJwYyxcbiAgcGFyc2VPcGVuQWlUb29sUmVwbHksXG4gIHBhcnNlU3RydWN0dXJlZFRvb2xQbGFuLFxuICBydW5BZG1pbkFnZW50LFxuICBzYW5pdGl6ZUFnZW50Q29udGludWF0aW9uQ29udGV4dCxcbn0gZnJvbSBcIi4vYWRtaW4tYWdlbnQudHNcIjtcbmltcG9ydCB7XG4gIEFJX0FHRU5UX0VWQUxVQVRJT05fQ0FTRVMsXG4gIHZhbGlkYXRlRXZhbHVhdGlvbkZpeHR1cmUsXG59IGZyb20gXCIuL2V2YWx1YXRpb24udHNcIjtcbmltcG9ydCB7IGJ1aWxkQWRtaW5BZ2VudFN5c3RlbVByb21wdCB9IGZyb20gXCIuL2FkbWluLWFnZW50LXByb21wdC50c1wiO1xuaW1wb3J0IHtcbiAgY3JlYXRlU3ludGhldGljRGlhZ25vc3RpY1JlZ2lzdHJ5LFxuICBleGVjdXRlU3ludGhldGljRGlhZ25vc3RpY1Rvb2wsXG4gIFNZTlRIRVRJQ19ESUFHTk9TVElDX1NDRU5BUklPUyxcbn0gZnJvbSBcIi4vdGVzdC1maXh0dXJlcy9zeW50aGV0aWMtYnVzaW5lc3MudHNcIjtcblxuY29uc3QgTUFYX01FU1NBR0VTID0gMjA7XG5jb25zdCBNQVhfQ09OVEVOVF9DSEFSUyA9IDQwMDA7XG5jb25zdCBNQVhfVE9UQUxfQ0hBUlMgPSAxMjAwMDtcbi8vIFJlYXNvbmluZyBGbGFzaCBtb2RlbHMgY2FuIGV4Y2VlZCAxNXMgZXZlbiBmb3Igc2hvcnQgQXJhYmljIHJlcGxpZXMuIFRoZVxuLy8gYXBwLXNpZGUgdGltZW91dCBtdXN0IGJlIGxvbmdlciB0aGFuIHRoaXMgb3IgaXQgYWJhbmRvbnMgdGhlIEFQSSBmaXJzdC5cbmNvbnN0IFJFUVVFU1RfVElNRU9VVF9NUyA9IDMwMDAwO1xuY29uc3QgQUdFTlRfUFJPVklERVJfVElNRU9VVF9NUyA9IDE1MDAwO1xuLyoqIEhvdyBsb25nIHRoZSBjb3VudGVyIG1heSB0YWtlIGJlZm9yZSB0aGUgcmVxdWVzdCBpcyB0cmVhdGVkIGFzIGEgZmFpbHVyZS4gKi9cbmNvbnN0IFFVT1RBX1RJTUVPVVRfTVMgPSAzMDAwO1xuXG5leHBvcnQgdHlwZSBQcm92aWRlciA9IHtcbiAgbmFtZTogc3RyaW5nO1xuICBiYXNlVXJsOiBzdHJpbmc7XG4gIGFwaUtleTogc3RyaW5nO1xuICBtb2RlbDogc3RyaW5nO1xufTtcblxuZXhwb3J0IHR5cGUgTWVzc2FnZSA9IHsgcm9sZTogc3RyaW5nOyBjb250ZW50OiBzdHJpbmcgfTtcblxuLyoqIFNlcnZlci1vbmx5IGFzc2lzdGFudCBzZXR0aW5nczsgdGhlIHByb3ZpZGVyIGtleSBuZXZlciBjcm9zc2VzIHRvIHRoZSBhcHAuICovXG5leHBvcnQgdHlwZSBBc3Npc3RhbnRSdW50aW1lQ29uZmlnID0ge1xuICBlbmFibGVkOiBib29sZWFuO1xuICBwcm92aWRlcjogc3RyaW5nO1xuICBtb2RlbDogc3RyaW5nO1xuICBiYXNlX3VybDogc3RyaW5nO1xuICBzeXN0ZW1fcHJvbXB0OiBzdHJpbmc7XG4gIHRvbmU6IHN0cmluZztcbiAgbWF4X3JlcGx5X2NoYXJzOiBudW1iZXI7XG4gIGZhbGxiYWNrX3JlcGx5OiBzdHJpbmc7XG4gIGN1c3RvbWVyX3Byb3ZpZGVyPzogc3RyaW5nO1xuICBjdXN0b21lcl9tb2RlbD86IHN0cmluZztcbiAgY3VzdG9tZXJfYmFzZV91cmw/OiBzdHJpbmc7XG4gIGFkbWluX3Byb3ZpZGVyPzogc3RyaW5nO1xuICBhZG1pbl9tb2RlbD86IHN0cmluZztcbiAgYWRtaW5fYmFzZV91cmw/OiBzdHJpbmc7XG4gIHVzZV9jdXN0b21lcl9rZXk/OiBib29sZWFuO1xuICB1c2VfYWRtaW5fa2V5PzogYm9vbGVhbjtcbiAgY3VzdG9tZXJfYXBpX2tleT86IHN0cmluZztcbiAgYWRtaW5fYXBpX2tleT86IHN0cmluZztcbn07XG5cbmV4cG9ydCB0eXBlIFByb3ZpZGVyVXNhZ2UgPSB7XG4gIHByb21wdFRva2Vucz86IG51bWJlcjtcbiAgY29tcGxldGlvblRva2Vucz86IG51bWJlcjtcbiAgdG90YWxUb2tlbnM/OiBudW1iZXI7XG59O1xuXG50eXBlIFByb3ZpZGVyQW5zd2VyID1cbiAgfCB7IHRleHQ6IHN0cmluZzsgdXNhZ2U/OiBQcm92aWRlclVzYWdlIH1cbiAgfCB7XG4gICAgZXJyb3I6IHN0cmluZztcbiAgICBzdGF0dXM6IG51bWJlcjtcbiAgICBmYWlsdXJlPzpcbiAgICAgIHwgXCJ1cHN0cmVhbV9odHRwX2Vycm9yXCJcbiAgICAgIHwgXCJlbXB0eV9yZXNwb25zZVwiXG4gICAgICB8IFwidGltZW91dFwiXG4gICAgICB8IFwibmV0d29ya19lcnJvclwiO1xuICB9O1xuXG4vKipcbiAqIEEgZGlhZ25vc3RpYyBlbnRyeS4gSXQgY2FycmllcyBhIGNhdGVnb3J5IGFuZCBhIGZldyBudW1iZXJzLCBuZXZlciBhblxuICogYWRkcmVzcywgYSB0b2tlbiwgYSBrZXkgb3IgYSBtZXNzYWdlIGZyb20gdGhlIGN1c3RvbWVyLlxuICovXG5leHBvcnQgdHlwZSBEaWFnbm9zdGljID0ge1xuICBldmVudDogc3RyaW5nO1xuICBjb3JyZWxhdGlvbklkPzogc3RyaW5nO1xuICBjYXRlZ29yeT86IHN0cmluZztcbiAgcmVhc29uPzogUXVvdGFGYWlsdXJlUmVhc29uO1xuICBzdGF0dXM/OiBudW1iZXI7XG4gIHByb3ZpZGVyPzogc3RyaW5nO1xuICBwcm92aWRlckZhaWx1cmU/OiBzdHJpbmc7XG4gIHJlcXVlc3RlZE1vZGVsSWQ/OiBzdHJpbmc7XG4gIHJlc29sdmVkTW9kZWxJZD86IHN0cmluZztcbiAgZW5kcG9pbnQ/OiBzdHJpbmc7XG4gIHBoYXNlPzogXCJuYXRpdmVfdG9vbF9jYWxsXCIgfCBcInN0cnVjdHVyZWRfcGxhblwiO1xuICB0b29sPzogc3RyaW5nO1xuICB0b29sT2s/OiBib29sZWFuO1xuICB0b29sRmFpbHVyZT86IHN0cmluZztcbiAgcmV1c2VkPzogYm9vbGVhbjtcbiAgbGF0ZW5jeU1zPzogbnVtYmVyO1xuICBmaW5pc2hSZWFzb24/OiBzdHJpbmc7XG4gIHRvb2xDYWxsQ291bnQ/OiBudW1iZXI7XG4gIHJlc3BvbnNlVmFsaWQ/OiBib29sZWFuO1xuICBwcm92aWRlclJlc3BvbnNlU2hhcGU/OiBzdHJpbmc7XG4gIHN0cnVjdHVyZWRPdXRwdXRWYWxpZD86IGJvb2xlYW47XG4gIHByb21wdFRva2Vucz86IG51bWJlcjtcbiAgY29tcGxldGlvblRva2Vucz86IG51bWJlcjtcbiAgdG90YWxUb2tlbnM/OiBudW1iZXI7XG4gIHJlcG9ydGVkQ29zdFVzZD86IG51bWJlcjtcbiAgcmV0cnlBZnRlclNlY29uZHM/OiBudW1iZXI7XG4gIGV4ZWN1dGlvblBhdGg/OlxuICAgIHwgXCJtb2RlbF9uYXRpdmVfcGxhblwiXG4gICAgfCBcIm1vZGVsX3N0cnVjdHVyZWRfcGxhblwiXG4gICAgfCBcIm1vZGVsX3RleHRcIlxuICAgIHwgXCJmYWlsdXJlXCI7XG4gIHJlY292ZXJ5UmVhc29uPzogc3RyaW5nO1xuICBwbGFubmluZ1NvdXJjZXM/OiBzdHJpbmdbXTtcbiAgbGltaXQ/OiBudW1iZXI7XG4gIHJlbWFpbmluZz86IG51bWJlcjtcbn07XG5cbi8qKiBQcmVmZXIgYSBzcGVjaWZpYyBwcm92aWRlciBmYWlsdXJlIHdoZW5ldmVyIGRldGVybWluaXN0aWMgcmVjb3ZlcnkgZm9sbG93cyBpdC4gKi9cbmV4cG9ydCBmdW5jdGlvbiBjbGFzc2lmeUFnZW50UmVjb3ZlcnlSZWFzb24oXG4gIHBsYW5uaW5nU291cmNlczogc3RyaW5nW10sXG4gIGRpYWdub3N0aWNzOiBEaWFnbm9zdGljW10sXG4pOiBzdHJpbmcgfCB1bmRlZmluZWQge1xuICBpZiAoIXBsYW5uaW5nU291cmNlcy5pbmNsdWRlcyhcImRldGVybWluaXN0aWNfcmVjb3ZlcnlcIikpIHJldHVybiB1bmRlZmluZWQ7XG4gIGNvbnN0IHByb3ZpZGVyRmFpbHVyZSA9IFsuLi5kaWFnbm9zdGljc10ucmV2ZXJzZSgpLmZpbmQoKGVudHJ5KSA9PlxuICAgIHR5cGVvZiBlbnRyeS5wcm92aWRlckZhaWx1cmUgPT09IFwic3RyaW5nXCIgJiZcbiAgICBlbnRyeS5wcm92aWRlckZhaWx1cmUubGVuZ3RoID4gMFxuICApPy5wcm92aWRlckZhaWx1cmU7XG4gIGlmIChwcm92aWRlckZhaWx1cmUpIHJldHVybiBwcm92aWRlckZhaWx1cmU7XG4gIGlmIChcbiAgICBkaWFnbm9zdGljcy5zb21lKChlbnRyeSkgPT5cbiAgICAgIGVudHJ5LmV2ZW50ID09PSBcImFzc2lzdGFudF9zdHJ1Y3R1cmVkX3BsYW5fdmFsaWRhdGlvblwiICYmXG4gICAgICBlbnRyeS5zdHJ1Y3R1cmVkT3V0cHV0VmFsaWQgPT09IHRydWUgJiYgZW50cnkudG9vbENhbGxDb3VudCA9PT0gMFxuICAgIClcbiAgKSByZXR1cm4gXCJzdHJ1Y3R1cmVkX3BsYW5fZW1wdHlcIjtcbiAgaWYgKFxuICAgIGRpYWdub3N0aWNzLnNvbWUoKGVudHJ5KSA9PlxuICAgICAgZW50cnkucGhhc2UgPT09IFwibmF0aXZlX3Rvb2xfY2FsbFwiICYmXG4gICAgICBlbnRyeS5leGVjdXRpb25QYXRoID09PSBcIm1vZGVsX3RleHRcIlxuICAgIClcbiAgKSByZXR1cm4gXCJtb2RlbF9vbWl0dGVkX3Rvb2xfY2FsbFwiO1xuICBpZiAoXG4gICAgZGlhZ25vc3RpY3Muc29tZSgoZW50cnkpID0+XG4gICAgICBlbnRyeS5ldmVudCA9PT0gXCJhc3Npc3RhbnRfc3RydWN0dXJlZF9wbGFuX3ZhbGlkYXRpb25cIiAmJlxuICAgICAgZW50cnkuc3RydWN0dXJlZE91dHB1dFZhbGlkID09PSBmYWxzZVxuICAgIClcbiAgKSByZXR1cm4gXCJpbnZhbGlkX3N0cnVjdHVyZWRfcGxhblwiO1xuICByZXR1cm4gXCJkZXRlcm1pbmlzdGljX3JlY292ZXJ5X3VuY2xhc3NpZmllZFwiO1xufVxuXG4vLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cbi8vIE5BVFVSQUwgQ09OVkVSU0FUSU9OIFBBVFRFUk4gUkVUUklFVkFMIChMYXllciAxIEVuaGFuY2VtZW50KVxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG5cbi8qKiBSZXRyaWV2ZSBjb252ZXJzYXRpb24gcGF0dGVybnMgZnJvbSB0aGUgYXNzaXN0YW50IHRyYWluaW5nIHRhYmxlICovXG5leHBvcnQgdHlwZSBDb252ZXJzYXRpb25QYXR0ZXJuID0ge1xuICBpZDogc3RyaW5nO1xuICBjYXRlZ29yeTogc3RyaW5nO1xuICBpbnRlbnQ6IHN0cmluZztcbiAgdXNlcl9tZXNzYWdlX2FyOiBzdHJpbmc7XG4gIHJlc3BvbnNlX3ZhcmlhbnRzOiBBcnJheTx7XG4gICAgdGV4dF9hcjogc3RyaW5nO1xuICAgIHRleHRfZW4/OiBzdHJpbmc7XG4gICAgdmFyaWFudF9pZDogc3RyaW5nO1xuICAgIHN0eWxlX21hcmtlcnM/OiBzdHJpbmdbXTtcbiAgfT47XG4gIHRvbmU6IHN0cmluZztcbiAgY29tcGxleGl0eTogc3RyaW5nO1xuICB0YWdzOiBzdHJpbmdbXTtcbn07XG5cbmV4cG9ydCBhc3luYyBmdW5jdGlvbiByZXRyaWV2ZUNvbnZlcnNhdGlvblBhdHRlcm5zKFxuICBzdXBhYmFzZUNsaWVudDogYW55LFxuICBwX2ludGVudD86IHN0cmluZyxcbiAgcF9jYXRlZ29yeT86IHN0cmluZyxcbik6IFByb21pc2U8Q29udmVyc2F0aW9uUGF0dGVybltdPiB7XG4gIGNvbnN0IHsgZGF0YSwgZXJyb3IgfSA9IGF3YWl0IHN1cGFiYXNlQ2xpZW50XG4gICAgLnJwYyhcImFzc2lzdGFudF9nZXRfY29udmVyc2F0aW9uX3BhdHRlcm5zXCIsIHtcbiAgICAgIHBfaW50ZW50OiBwX2ludGVudCB8fCBudWxsLFxuICAgICAgcF9jYXRlZ29yeTogcF9jYXRlZ29yeSB8fCBudWxsLFxuICAgICAgcF9saW1pdDogNSxcbiAgICB9KTtcblxuICBpZiAoZXJyb3IgfHwgIWRhdGEpIHJldHVybiBbXTtcblxuICByZXR1cm4gZGF0YS5tYXAoKHJvdzogYW55KSA9PiAoe1xuICAgIGlkOiByb3cuaWQsXG4gICAgY2F0ZWdvcnk6IHJvdy5jYXRlZ29yeSxcbiAgICBpbnRlbnQ6IHJvdy5pbnRlbnQsXG4gICAgdXNlcl9tZXNzYWdlX2FyOiByb3cudXNlcl9tZXNzYWdlX2FyLFxuICAgIHJlc3BvbnNlX3ZhcmlhbnRzOiBBcnJheS5pc0FycmF5KHJvdy5yZXNwb25zZV92YXJpYW50cylcbiAgICAgID8gcm93LnJlc3BvbnNlX3ZhcmlhbnRzXG4gICAgICA6IFt7fV0sXG4gICAgdG9uZTogcm93LnRvbmUsXG4gICAgY29tcGxleGl0eTogcm93LmNvbXBsZXhpdHksXG4gICAgdGFnczogcm93LnRhZ3MsXG4gIH0pKTtcbn1cblxuZnVuY3Rpb24gY29udmVyc2F0aW9uUGF0dGVybkNhdGVnb3J5KHF1ZXN0aW9uOiBzdHJpbmcpOiBzdHJpbmcgfCB1bmRlZmluZWQge1xuICBjb25zdCB0ZXh0ID0gcXVlc3Rpb24udG9Mb3dlckNhc2UoKTtcbiAgaWYgKC/Zhdix2K3YqNinfNmF2LHYrdio2KfZi3zYp9mH2YTYp3zYo9mH2YTYp3xoZWxsb3xoaVxcYi8udGVzdCh0ZXh0KSkgcmV0dXJuIFwiZ3JlZXRpbmdzXCI7XG4gIGlmIChcbiAgICAv2K3Ys9in2LPZitipfNmF2YPZiNmG2KfYqnzYs9mD2LF82YTYqNmGfNmD2KfZgdmK2YrZhnxhbGxlcmd8aW5ncmVkaWVudHxjYWZmZWluZXxtaWxrLy50ZXN0KHRleHQpXG4gICkge1xuICAgIHJldHVybiBcInByb2R1Y3RfcWFcIjtcbiAgfVxuICBpZiAoL9mG2YLYp9i3fNmI2YTYp9ihfNmF2YPYp9mBfHBvaW50c3xsb3lhbHR5fHJld2FyZC8udGVzdCh0ZXh0KSkgcmV0dXJuIFwibG95YWx0eVwiO1xuICBpZiAoL9i32YTYqHzYp9mI2LHYr9ixfG9yZGVyfG1vZGlmeXxjYW5jZWwvLnRlc3QodGV4dCkpIHJldHVybiBcIm9yZGVyX2hlbHBcIjtcbiAgaWYgKC/Ys9in2LnYp9iqfNmF2YjYp9i52YrYr3zZhdiq2Yl82YrZgdiq2K182YrZgtmB2YR8aG91cnN8b3BlbnxjbG9zZS8udGVzdCh0ZXh0KSkge1xuICAgIHJldHVybiBcInByb2R1Y3RfcWFcIjtcbiAgfVxuICBpZiAoL9in2YLYqtix2K182KrYsdi02K182LHYtNitfNmF2LTYsdmI2Kh82YXZhtmK2Yh8bWVudXxyZWNvbW1lbmR8c3VnZ2VzdHxkcmluay8udGVzdCh0ZXh0KSkge1xuICAgIHJldHVybiBcInByb2R1Y3RfcWFcIjtcbiAgfVxuICByZXR1cm4gdW5kZWZpbmVkO1xufVxuXG4vKiogQWRkIHJldmlld2VkIGRhdGFiYXNlIGV4YW1wbGVzIGFzIHN0eWxlIGd1aWRhbmNlIGZvciB0aGlzIG1vZGVsIGNhbGwuICovXG5hc3luYyBmdW5jdGlvbiBhZGRDb252ZXJzYXRpb25FeGFtcGxlcyhcbiAgbWVzc2FnZXM6IE1lc3NhZ2VbXSxcbik6IFByb21pc2U8TWVzc2FnZVtdPiB7XG4gIGNvbnN0IHN1cGFiYXNlVXJsID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfVVJMXCIpID8/IFwiXCI7XG4gIGNvbnN0IHNlcnZpY2VLZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCI7XG4gIGlmICghc3VwYWJhc2VVcmwgfHwgIXNlcnZpY2VLZXkpIHJldHVybiBtZXNzYWdlcztcblxuICB0cnkge1xuICAgIGNvbnN0IGNsaWVudCA9IGNyZWF0ZUNsaWVudChzdXBhYmFzZVVybCwgc2VydmljZUtleSwge1xuICAgICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcbiAgICB9KTtcbiAgICBjb25zdCBsYXN0VXNlclF1ZXN0aW9uID0gWy4uLm1lc3NhZ2VzXVxuICAgICAgLnJldmVyc2UoKVxuICAgICAgLmZpbmQoKG1lc3NhZ2UpID0+IG1lc3NhZ2Uucm9sZSA9PT0gXCJ1c2VyXCIpPy5jb250ZW50ID8/IFwiXCI7XG4gICAgY29uc3QgcGF0dGVybnMgPSBhd2FpdCByZXRyaWV2ZUNvbnZlcnNhdGlvblBhdHRlcm5zKFxuICAgICAgY2xpZW50LFxuICAgICAgdW5kZWZpbmVkLFxuICAgICAgY29udmVyc2F0aW9uUGF0dGVybkNhdGVnb3J5KGxhc3RVc2VyUXVlc3Rpb24pLFxuICAgICk7XG4gICAgY29uc3QgZXhhbXBsZXMgPSBwYXR0ZXJuc1xuICAgICAgLmZsYXRNYXAoKHBhdHRlcm4pID0+XG4gICAgICAgIHBhdHRlcm4ucmVzcG9uc2VfdmFyaWFudHNcbiAgICAgICAgICAubWFwKCh2YXJpYW50OiBhbnkpID0+XG4gICAgICAgICAgICB0eXBlb2YgdmFyaWFudD8udGV4dF9hciA9PT0gXCJzdHJpbmdcIiA/IHZhcmlhbnQudGV4dF9hci50cmltKCkgOiBcIlwiXG4gICAgICAgICAgKVxuICAgICAgICAgIC5maWx0ZXIoKHRleHQ6IHN0cmluZykgPT4gdGV4dC5sZW5ndGggPiAwKVxuICAgICAgKVxuICAgICAgLnNsaWNlKDAsIDMpO1xuICAgIGlmIChleGFtcGxlcy5sZW5ndGggPT09IDApIHJldHVybiBtZXNzYWdlcztcblxuICAgIGNvbnN0IGd1aWRhbmNlID0gW1xuICAgICAgXCLYo9iz2KfZhNmK2Kgg2LHYr9mI2K8g2YXYsdin2KzYudipINmF2YYg2YLYp9i52K/YqSDYqNmK2KfZhtin2Kog2KfZhNmF2K3Yp9iv2KvYp9iqLiDYp9iz2KrYrtiv2YXZh9inINmE2KrYudmE2ZHZhSDYp9mE2YbYqNix2Kkg2YjYp9mE2KXZitis2KfYsiDZgdmC2LfYmyDZhNinINiq2YbZgtmEINmF2YbZh9inINij2LPYudin2LHYp9mLINij2Ygg2YXZhtiq2KzYp9iqINij2Ygg2YjYudmI2K/Yp9mLINij2Ygg2KrYudmE2YrZhdin2KouINit2YLYp9im2YIg2KfZhNmF2KrYrNixINmF2LXYr9ix2YfYpyDYs9mK2KfZgiDYp9mE2LPYpNin2YQg2KfZhNit2KfZhNmKLlwiLFxuICAgICAgLi4uZXhhbXBsZXMubWFwKChleGFtcGxlKSA9PiBg2YXYq9in2YQg2KPYs9mE2YjYqDogJHtleGFtcGxlfWApLFxuICAgIF0uam9pbihcIlxcblwiKTtcbiAgICBjb25zdCByZXN1bHQgPSBbLi4ubWVzc2FnZXNdO1xuICAgIGNvbnN0IHN5c3RlbUluZGV4ID0gcmVzdWx0LmZpbmRJbmRleCgobWVzc2FnZSkgPT5cbiAgICAgIG1lc3NhZ2Uucm9sZSA9PT0gXCJzeXN0ZW1cIlxuICAgICk7XG4gICAgaWYgKHN5c3RlbUluZGV4IDwgMCkge1xuICAgICAgcmVzdWx0LnVuc2hpZnQoeyByb2xlOiBcInN5c3RlbVwiLCBjb250ZW50OiBndWlkYW5jZSB9KTtcbiAgICB9IGVsc2Uge1xuICAgICAgcmVzdWx0W3N5c3RlbUluZGV4XSA9IHtcbiAgICAgICAgLi4ucmVzdWx0W3N5c3RlbUluZGV4XSxcbiAgICAgICAgY29udGVudDogYCR7cmVzdWx0W3N5c3RlbUluZGV4XS5jb250ZW50fVxcblxcbiR7Z3VpZGFuY2V9YCxcbiAgICAgIH07XG4gICAgfVxuICAgIHJldHVybiByZXN1bHQ7XG4gIH0gY2F0Y2gge1xuICAgIC8vIExlYXJuaW5nIGRhdGEgaW1wcm92ZXMgdG9uZTsgaXQgbXVzdCBuZXZlciBiZSByZXF1aXJlZCBmb3IgYW4gYW5zd2VyLlxuICAgIHJldHVybiBtZXNzYWdlcztcbiAgfVxufVxuXG4vKiogR2V0IGEgcmFuZG9tIHZhcmlhbnQgZnJvbSByZXRyaWV2ZWQgcGF0dGVybnMgZm9yIG5hdHVyYWwgdmFyaWF0aW9uICovXG5leHBvcnQgZnVuY3Rpb24gZ2V0UmFuZG9tUmVzcG9uc2VWYXJpYW50KHBhdHRlcm5zOiBDb252ZXJzYXRpb25QYXR0ZXJuW10pOiB7XG4gIHRleHQ6IHN0cmluZztcbiAgdmFyaWFudF9pZDogc3RyaW5nO1xuICBzdHlsZV9tYXJrZXJzOiBzdHJpbmdbXTtcbn0gfCBudWxsIHtcbiAgaWYgKHBhdHRlcm5zLmxlbmd0aCA9PT0gMCkgcmV0dXJuIG51bGw7XG5cbiAgLy8gU2VsZWN0IGEgcmFuZG9tIHBhdHRlcm5cbiAgY29uc3Qgc2VsZWN0ZWRQYXR0ZXJuID0gcGF0dGVybnNbTWF0aC5mbG9vcihNYXRoLnJhbmRvbSgpICogcGF0dGVybnMubGVuZ3RoKV07XG5cbiAgLy8gU2VsZWN0IGEgcmFuZG9tIHZhcmlhbnQgZnJvbSB0aGlzIHBhdHRlcm5cbiAgY29uc3QgdmFyaWFudHMgPSBzZWxlY3RlZFBhdHRlcm4ucmVzcG9uc2VfdmFyaWFudHM7XG4gIGlmICghdmFyaWFudHMgfHwgdmFyaWFudHMubGVuZ3RoID09PSAwKSByZXR1cm4gbnVsbDtcblxuICBjb25zdCByYW5kb21WYXJpYW50ID0gdmFyaWFudHNbXG4gICAgTWF0aC5mbG9vcihNYXRoLnJhbmRvbSgpICogdmFyaWFudHMubGVuZ3RoKVxuICBdO1xuXG4gIHJldHVybiB7XG4gICAgdGV4dDogcmFuZG9tVmFyaWFudC50ZXh0X2FyIHx8IHJhbmRvbVZhcmlhbnQudGV4dF9lbiB8fCBcIlwiLFxuICAgIHZhcmlhbnRfaWQ6IHJhbmRvbVZhcmlhbnQudmFyaWFudF9pZCB8fCBcImRlZmF1bHRcIixcbiAgICBzdHlsZV9tYXJrZXJzOiByYW5kb21WYXJpYW50LnN0eWxlX21hcmtlcnMgfHwgW10sXG4gIH07XG59XG5cbi8qKiBCdWlsZCBlbmhhbmNlZCBzeXN0ZW0gcHJvbXB0IHdpdGggY29udmVyc2F0aW9uIHBhdHRlcm5zICovXG5leHBvcnQgZnVuY3Rpb24gYnVpbGRFbmhhbmNlZFN5c3RlbVByb21wdChcbiAgbWVzc2FnZXM6IE1lc3NhZ2VbXSxcbiAgcmV0cmlldmFsUmVzdWx0czogYW55W10sXG4gIGJyYW5jaElkPzogc3RyaW5nLFxuKTogTWVzc2FnZVtdIHtcbiAgY29uc3QgZXhpc3RpbmdNZXNzYWdlcyA9IFsuLi5tZXNzYWdlc107XG5cbiAgLy8gQ2hlY2sgaWYgd2UgYWxyZWFkeSBoYXZlIHN5c3RlbSBwcm9tcHRcbiAgY29uc3QgaGFzU3lzdGVtUHJvbXB0ID0gZXhpc3RpbmdNZXNzYWdlcy5zb21lKChtKSA9PiBtLnJvbGUgPT09IFwic3lzdGVtXCIpO1xuXG4gIGlmICghaGFzU3lzdGVtUHJvbXB0KSB7XG4gICAgY29uc3QgcGF0dGVybnMgPSByZXRyaWV2ZUNvbnZlcnNhdGlvblBhdHRlcm5zRnJvbUNvbnRleHQocmV0cmlldmFsUmVzdWx0cyk7XG5cbiAgICBjb25zdCBzeXN0ZW1JbnN0cnVjdGlvbiA9IGJ1aWxkTmF0dXJhbENvbnZlcnNhdGlvbkluc3RydWN0aW9uKFxuICAgICAgcGF0dGVybnMsXG4gICAgICBicmFuY2hJZCxcbiAgICApO1xuXG4gICAgZXhpc3RpbmdNZXNzYWdlcy51bnNoaWZ0KHtcbiAgICAgIHJvbGU6IFwic3lzdGVtXCIsXG4gICAgICBjb250ZW50OiBzeXN0ZW1JbnN0cnVjdGlvbixcbiAgICB9KTtcbiAgfVxuXG4gIHJldHVybiBleGlzdGluZ01lc3NhZ2VzO1xufVxuXG4vKiogRXh0cmFjdCByZWxldmFudCBwYXR0ZXJucyBmcm9tIHJldHJpZXZhbCByZXN1bHRzICovXG5mdW5jdGlvbiByZXRyaWV2ZUNvbnZlcnNhdGlvblBhdHRlcm5zRnJvbUNvbnRleHQoXG4gIHJldHJpZXZhbFJlc3VsdHM6IGFueVtdLFxuKTogQ29udmVyc2F0aW9uUGF0dGVybltdIHtcbiAgY29uc3QgcGF0dGVybnM6IENvbnZlcnNhdGlvblBhdHRlcm5bXSA9IFtdO1xuXG4gIC8vIFRyeSB0byBnZXQgZnJvbSByZXRyaWV2YWwgcmVzdWx0cyBvciBidWlsZCBmcm9tIGNvbnRleHRcbiAgZm9yIChjb25zdCByZXN1bHQgb2YgcmV0cmlldmFsUmVzdWx0cykge1xuICAgIGlmIChyZXN1bHQuc291cmNlX3R5cGUgPT09IFwiYXJ0aWNsZVwiICYmIHJlc3VsdC5zY29yZSA+IDAuMykge1xuICAgICAgcGF0dGVybnMucHVzaCh7XG4gICAgICAgIGlkOiByZXN1bHQuc291cmNlX2lkLFxuICAgICAgICBjYXRlZ29yeTogXCJrbm93bGVkZ2VcIixcbiAgICAgICAgaW50ZW50OiBcImFydGljbGVfcmVzcG9uc2VcIixcbiAgICAgICAgdXNlcl9tZXNzYWdlX2FyOiBcIlwiLFxuICAgICAgICByZXNwb25zZV92YXJpYW50czogW3tcbiAgICAgICAgICB0ZXh0X2FyOiByZXN1bHQuYm9keSB8fCByZXN1bHQudGl0bGUsXG4gICAgICAgICAgdmFyaWFudF9pZDogXCJyZXRyaWV2ZWRcIixcbiAgICAgICAgfV0sXG4gICAgICAgIHRvbmU6IFwiaW5mb3JtYXRpdmVcIixcbiAgICAgICAgY29tcGxleGl0eTogXCJkZXRhaWxlZFwiLFxuICAgICAgICB0YWdzOiBbXCJyZXRpZXZlZF9jb250ZW50XCJdLFxuICAgICAgfSk7XG4gICAgfVxuICB9XG5cbiAgcmV0dXJuIHBhdHRlcm5zO1xufVxuXG4vKiogQ3JlYXRlIG5hdHVyYWwgY29udmVyc2F0aW9uIGluc3RydWN0aW9uIGJhc2VkIG9uIHBhdHRlcm5zICovXG5mdW5jdGlvbiBidWlsZE5hdHVyYWxDb252ZXJzYXRpb25JbnN0cnVjdGlvbihcbiAgcGF0dGVybnM6IENvbnZlcnNhdGlvblBhdHRlcm5bXSxcbiAgYnJhbmNoSWQ/OiBzdHJpbmcsXG4pOiBzdHJpbmcge1xuICBjb25zdCBpbnN0cnVjdGlvbnMgPSBbXG4gICAgXCLYo9mG2Kog2YXYs9in2LnYryDYsNmD2Yog2YHZiiDZg9in2YHZitmH2Iwg2KrYqtit2K/YqyDYqNin2YTZhNi62Kkg2KfZhNi52LHYqNmK2Kkg2KjZhNmH2KzYqSDZhdi12LHZitipINmI2K/ZitipINmI2LfYqNmK2LnZitipLlwiLFxuICAgIFwiXCIsXG4gICAgXCIjIyMg2YLZiNin2LnYryDYp9mE2YXYrdin2K/Yq9ipOlwiLFxuICAgIFwiMS4g2KfYs9iq2K7Yr9mFINix2K/ZiNivINmF2KrYutmK2LHYqSAtINmF2LQg2KvYp9io2KrYqSDZiNmF2YPYsdix2KlcIixcbiAgICBcIjIuINij2LbZgSDYpdmK2YXZiNis2Yog2KfZhNmF2YbYp9iz2KggKOKYlSwg8J+Mnywg8J+YiiwgZXRjLilcIixcbiAgICBcIjMuINmD2YXZhCDYp9mE2K3ZiNin2LEg2KjYo9iz2KbZhNipINmF2KrYp9io2LnYqVwiLFxuICAgIFwiNC4g2KfYs9iq2LnZhdmEINmG2KjYsdipINiv2KfZgdim2Kkg2YjYr9mK2Kkg2LLZiiDYp9mE2LXYr9mK2YJcIixcbiAgICBcIlwiLFxuICBdO1xuXG4gIC8vIEFkZCBwYXR0ZXJuIGV4YW1wbGVzXG4gIGlmIChwYXR0ZXJucy5sZW5ndGggPiAwKSB7XG4gICAgaW5zdHJ1Y3Rpb25zLnB1c2goXCIjIyMg2KPZhdir2YTYqSDYudmE2Ykg2KfZhNix2K/ZiNivINin2YTYt9io2YrYudmK2Kk6XFxuXCIpO1xuXG4gICAgZm9yIChjb25zdCBwYXR0ZXJuIG9mIHBhdHRlcm5zLnNsaWNlKDAsIDMpKSB7XG4gICAgICBpZiAocGF0dGVybi5yZXNwb25zZV92YXJpYW50cyAmJiBwYXR0ZXJuLnJlc3BvbnNlX3ZhcmlhbnRzLmxlbmd0aCA+IDApIHtcbiAgICAgICAgY29uc3QgZXhhbXBsZSA9IHBhdHRlcm4ucmVzcG9uc2VfdmFyaWFudHNbMF07XG4gICAgICAgIGluc3RydWN0aW9ucy5wdXNoKGAtINit2KfZhNipOiAke3BhdHRlcm4uaW50ZW50fWApO1xuICAgICAgICBpbnN0cnVjdGlvbnMucHVzaChcbiAgICAgICAgICBgICDYsdivINmF2YLYqtix2K06ICR7ZXhhbXBsZS50ZXh0X2FyLnN1YnN0cmluZygwLCAxMDApfS4uLmAsXG4gICAgICAgICk7XG4gICAgICAgIGluc3RydWN0aW9ucy5wdXNoKGAgINmG2YXYtzogJHtwYXR0ZXJuLnRvbmV9LCAke3BhdHRlcm4uY29tcGxleGl0eX1cXG5gKTtcbiAgICAgIH1cbiAgICB9XG4gIH1cblxuICAvLyBBZGQgZHluYW1pYyBndWlkYW5jZVxuICBpbnN0cnVjdGlvbnMucHVzaChcIiMjIyDYqtmI2KzZitmH2KfYqiDYpdi22KfZgdmK2Kk6XCIpO1xuICBpZiAoYnJhbmNoSWQpIHtcbiAgICBpbnN0cnVjdGlvbnMucHVzaChcIi0g2LDZg9mR2LEg2KfZhNi52YXZitmEINio2KfYs9mFINin2YTZgdix2Lkg2KfZhNmF2K3Yr9ivXCIpO1xuICAgIGluc3RydWN0aW9ucy5wdXNoKFxuICAgICAgXCItINin2LPYqtiu2K/ZhSDZhdi52YTZiNmF2KfYqiDYp9mE2KPYs9i52KfYsSDZiNin2YTYqtmI2KfZgdixINin2YTYrdmK2Kkg2YXZhiDZgtin2LnYr9ipINin2YTYqNmK2KfZhtin2KpcIixcbiAgICApO1xuICB9XG4gIGluc3RydWN0aW9ucy5wdXNoKFwiLSDYp9is2LnZhCDZg9mEINix2K8g2YXYrtiq2YTZgSDZgtmE2YrZhNin2Ysg2LnZhiDYp9mE2LPYp9io2YJcIik7XG4gIGluc3RydWN0aW9ucy5wdXNoKFwiLSDZhNmIINin2YTYudmF2YrZhCDYsdin2KzYudiMINi52KfZhdmE2Ycg2KjYp9iz2KrZgtio2KfZhCDYrtin2LVcXG5cIik7XG5cbiAgcmV0dXJuIGluc3RydWN0aW9ucy5qb2luKFwiXFxuXCIpO1xufVxuXG5mdW5jdGlvbiBqc29uUmVzcG9uc2UoYm9keTogdW5rbm93biwgc3RhdHVzID0gMjAwKTogUmVzcG9uc2Uge1xuICByZXR1cm4gbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KGJvZHkpLCB7XG4gICAgc3RhdHVzLFxuICAgIGhlYWRlcnM6IHsgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIgfSxcbiAgfSk7XG59XG5cbi8qKlxuICogTmFtZXMgdGhlIHJlYXNvbiBhIHByb3ZpZGVyIGtleSB0ZXN0IGZhaWxlZCwgc28gdGhlIGFkbWluIHNlZXMgd2hldGhlciB0aGVcbiAqIGtleSwgdGhlIG1vZGVsLCB0aGUgVVJMLCBvciB0aGUgcHJvdmlkZXIncyBvd24gYXZhaWxhYmlsaXR5IGlzIGF0IGZhdWx0LlxuICogQSBwcm92aWRlciBvdXRhZ2UgbXVzdCBub3QgYmUgcmVwb3J0ZWQgYXMgYSByZWplY3RlZCBrZXkuXG4gKi9cbmV4cG9ydCBmdW5jdGlvbiBwcm92aWRlclRlc3RGYWlsdXJlKFxuICByZXN1bHQ6IHsgc3RhdHVzPzogbnVtYmVyOyBmYWlsdXJlPzogc3RyaW5nIH0sXG4pOiB7IHN0YXR1czogbnVtYmVyOyBlcnJvcjogc3RyaW5nIH0ge1xuICBpZiAocmVzdWx0LmZhaWx1cmUgPT09IFwidGltZW91dFwiKSB7XG4gICAgcmV0dXJuIHsgc3RhdHVzOiA1MDQsIGVycm9yOiBcInByb3ZpZGVyX3RpbWVvdXRcIiB9O1xuICB9XG4gIGlmIChyZXN1bHQuZmFpbHVyZSA9PT0gXCJuZXR3b3JrX2Vycm9yXCIpIHtcbiAgICByZXR1cm4geyBzdGF0dXM6IDUwMiwgZXJyb3I6IFwicHJvdmlkZXJfdW5yZWFjaGFibGVcIiB9O1xuICB9XG4gIGlmIChyZXN1bHQuZmFpbHVyZSA9PT0gXCJlbXB0eV9yZXNwb25zZVwiKSB7XG4gICAgcmV0dXJuIHsgc3RhdHVzOiA0MjIsIGVycm9yOiBcInByb3ZpZGVyX2VtcHR5X3Jlc3BvbnNlXCIgfTtcbiAgfVxuICBjb25zdCB1cHN0cmVhbSA9IHJlc3VsdC5zdGF0dXMgPz8gMDtcbiAgaWYgKHVwc3RyZWFtID09PSA0MDEgfHwgdXBzdHJlYW0gPT09IDQwMykge1xuICAgIHJldHVybiB7IHN0YXR1czogNDIyLCBlcnJvcjogXCJwcm92aWRlcl9yZWplY3RlZF9rZXlcIiB9O1xuICB9XG4gIGlmICh1cHN0cmVhbSA9PT0gNDA0KSB7XG4gICAgcmV0dXJuIHsgc3RhdHVzOiA0MjIsIGVycm9yOiBcInByb3ZpZGVyX21vZGVsX3VuYXZhaWxhYmxlXCIgfTtcbiAgfVxuICBpZiAodXBzdHJlYW0gPT09IDQyOSkgcmV0dXJuIHsgc3RhdHVzOiA0MjksIGVycm9yOiBcInByb3ZpZGVyX3JhdGVfbGltaXRlZFwiIH07XG4gIGlmICh1cHN0cmVhbSA+PSA1MDApIHJldHVybiB7IHN0YXR1czogNTAzLCBlcnJvcjogXCJwcm92aWRlcl91bmF2YWlsYWJsZVwiIH07XG4gIHJldHVybiB7IHN0YXR1czogNDIyLCBlcnJvcjogXCJwcm92aWRlcl9zZXR0aW5nc19yZWplY3RlZFwiIH07XG59XG5cbi8qKiBSZW1vdmUgbGlrZWx5IGlkZW50aWZpZXJzIGJlZm9yZSBhbiBvcHRlZC1pbiBxdWVzdGlvbiBlbnRlcnMgdGhlIGdhcCBsb2cuICovXG5leHBvcnQgZnVuY3Rpb24gc2FuaXRpemVLbm93bGVkZ2VHYXAodmFsdWU6IHN0cmluZyk6IHN0cmluZyB7XG4gIHJldHVybiB2YWx1ZVxuICAgIC5yZXBsYWNlKC9bQS1aMC05Ll8lKy1dK0BbQS1aMC05Li1dK1xcLltBLVpdezIsfS9naSwgXCJbZW1haWxdXCIpXG4gICAgLnJlcGxhY2UoL1xcYig/OlxcKz9cXGRbXFxkXFxzKCkuLV17Nyx9XFxkKVxcYi9nLCBcIltudW1iZXJdXCIpXG4gICAgLnJlcGxhY2UoL1xcYlswLTlhLWZdezh9LSg/OlswLTlhLWZdezR9LSl7M31bMC05YS1mXXsxMn1cXGIvZ2ksIFwiW2lkXVwiKVxuICAgIC5yZXBsYWNlKC9cXHMrL2csIFwiIFwiKVxuICAgIC50cmltKClcbiAgICAuc2xpY2UoMCwgMzAwKTtcbn1cblxuZnVuY3Rpb24gbm9ybWFsaXplQmFzZVVybChyYXc6IHN0cmluZyk6IHN0cmluZyB7XG4gIGNvbnN0IHRyaW1tZWQgPSByYXcudHJpbSgpLnJlcGxhY2UoL1xcLyskLywgXCJcIik7XG4gIGlmICghdHJpbW1lZCkgcmV0dXJuIFwiXCI7XG4gIC8vIEEgYmFzZSB0aGF0IGFscmVhZHkgY2FycmllcyBhIHZlcnNpb24gc2VnbWVudCBpcyB1c2VkIGFzIGl0IGlzOiBHcm9xIGlzXG4gIC8vIFwiLi4uL29wZW5haS92MVwiLCBHZW1pbmkgaXMgXCIuLi4vdjFiZXRhL29wZW5haVwiLCBPcGVuUm91dGVyIGlzXG4gIC8vIFwiLi4uL2FwaS92MVwiLiBBcHBlbmRpbmcgYW5vdGhlciBcIi92MVwiIHRvIHRob3NlIGJyZWFrcyB0aGUgcmVxdWVzdC5cbiAgdHJ5IHtcbiAgICBjb25zdCBwYXRoID0gbmV3IFVSTCh0cmltbWVkKS5wYXRobmFtZTtcbiAgICBpZiAoL1xcL3ZcXGQrW2Etel0qKFxcL3wkKS9pLnRlc3QocGF0aCkpIHJldHVybiB0cmltbWVkO1xuICB9IGNhdGNoIHtcbiAgICAvLyBOb3QgYSBwYXJzZWFibGUgVVJMOiBmYWxsIHRocm91Z2ggdG8gdGhlIHBsYWluIHJ1bGUuXG4gIH1cbiAgcmV0dXJuIGAke3RyaW1tZWR9L3YxYDtcbn1cblxuZnVuY3Rpb24gZW52T3JFbXB0eShcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQsXG4gIG5hbWU6IHN0cmluZyxcbik6IHN0cmluZyB7XG4gIHJldHVybiAoZW52KG5hbWUpID8/IFwiXCIpLnRyaW0oKTtcbn1cblxuLy8vIFRoZSBwcm92aWRlcnMgdG8gdHJ5LCBpbiBvcmRlci4gVGhlIGV4cGxpY2l0IGNvbmZpZ3VyYXRpb24gY29tZXMgZmlyc3QsXG4vLy8gdGhlbiB0aGUgYnVpbHQtaW4gZnJlZSBwcm92aWRlcnMuXG5mdW5jdGlvbiByZXNvbHZlUHJvdmlkZXJzKFxuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZCxcbik6IFByb3ZpZGVyW10ge1xuICBjb25zdCBwcm92aWRlcnM6IFByb3ZpZGVyW10gPSBbXTtcblxuICBjb25zdCBiYXNlVXJsID0gZW52T3JFbXB0eShlbnYsIFwiTExNX0JBU0VfVVJMXCIpO1xuICBjb25zdCBtb2RlbCA9IGVudk9yRW1wdHkoZW52LCBcIkxMTV9NT0RFTFwiKTtcbiAgY29uc3QgYXBpS2V5ID0gZW52T3JFbXB0eShlbnYsIFwiTExNX0FQSV9LRVlcIik7XG4gIGlmIChiYXNlVXJsICYmIG1vZGVsKSB7XG4gICAgcHJvdmlkZXJzLnB1c2goe1xuICAgICAgbmFtZTogXCJjb25maWd1cmVkXCIsXG4gICAgICBiYXNlVXJsOiBub3JtYWxpemVCYXNlVXJsKGJhc2VVcmwpLFxuICAgICAgYXBpS2V5LFxuICAgICAgbW9kZWwsXG4gICAgfSk7XG4gIH1cblxuICBjb25zdCBncm9xS2V5ID0gZW52T3JFbXB0eShlbnYsIFwiR1JPUV9BUElfS0VZXCIpO1xuICBpZiAoZ3JvcUtleSkge1xuICAgIHByb3ZpZGVycy5wdXNoKHtcbiAgICAgIG5hbWU6IFwiZ3JvcVwiLFxuICAgICAgYmFzZVVybDogXCJodHRwczovL2FwaS5ncm9xLmNvbS9vcGVuYWkvdjFcIixcbiAgICAgIGFwaUtleTogZ3JvcUtleSxcbiAgICAgIG1vZGVsOiBlbnZPckVtcHR5KGVudiwgXCJHUk9RX01PREVMXCIpIHx8IFwib3BlbmFpL2dwdC1vc3MtMTIwYlwiLFxuICAgIH0pO1xuICB9XG5cbiAgLy8gR2VtaW5pIGNvbWVzIGJlZm9yZSBPcGVuUm91dGVyOiBpdCBhbnN3ZXJzIGV2ZXJ5IHRpbWUsIHdoaWxlIHRoZVxuICAvLyBPcGVuUm91dGVyIGZyZWUgcm91dGVyIHBpY2tzIGEgZGlmZmVyZW50IGZyZWUgbW9kZWwgb24gZXZlcnkgY2FsbCBhbmRcbiAgLy8gc29tZSBvZiB0aGVtIGFuc3dlciB3aXRoIG5vdGhpbmcgYXQgYWxsLlxuICBjb25zdCBnZW1pbmlLZXkgPSBlbnZPckVtcHR5KGVudiwgXCJHRU1JTklfQVBJX0tFWVwiKTtcbiAgaWYgKGdlbWluaUtleSkge1xuICAgIHByb3ZpZGVycy5wdXNoKHtcbiAgICAgIG5hbWU6IFwiZ2VtaW5pXCIsXG4gICAgICBiYXNlVXJsOiBcImh0dHBzOi8vZ2VuZXJhdGl2ZWxhbmd1YWdlLmdvb2dsZWFwaXMuY29tL3YxYmV0YS9vcGVuYWlcIixcbiAgICAgIGFwaUtleTogZ2VtaW5pS2V5LFxuICAgICAgbW9kZWw6IGVudk9yRW1wdHkoZW52LCBcIkdFTUlOSV9NT0RFTFwiKSB8fCBcImdlbWluaS0zLjgtZmxhc2hcIixcbiAgICB9KTtcbiAgfVxuXG4gIGNvbnN0IG9wZW5Sb3V0ZXJLZXkgPSBlbnZPckVtcHR5KGVudiwgXCJPUEVOUk9VVEVSX0FQSV9LRVlcIik7XG4gIGlmIChvcGVuUm91dGVyS2V5KSB7XG4gICAgcHJvdmlkZXJzLnB1c2goe1xuICAgICAgbmFtZTogXCJvcGVucm91dGVyXCIsXG4gICAgICBiYXNlVXJsOiBcImh0dHBzOi8vb3BlbnJvdXRlci5haS9hcGkvdjFcIixcbiAgICAgIGFwaUtleTogb3BlblJvdXRlcktleSxcbiAgICAgIG1vZGVsOiBlbnZPckVtcHR5KGVudiwgXCJPUEVOUk9VVEVSX01PREVMXCIpIHx8IFwib3BlbnJvdXRlci9mcmVlXCIsXG4gICAgfSk7XG4gIH1cblxuICByZXR1cm4gcHJvdmlkZXJzO1xufVxuXG4vKiogUmV2aWV3ZWQgcHJvdmlkZXIvbW9kZWwgY2FwYWJpbGl0aWVzIGFkbWl0dGVkIGJ5IHRoZSB6ZXJvLWNvc3QgcG9saWN5LlxuICogR2VtaW5pIHJlbWFpbnMgZGlzYWJsZWQgdW50aWwgdGhlIG93bmVyIGNvbmZpcm1zIGZyZWUtdGllciBiaWxsaW5nIGFuZCBpdHNcbiAqIGRhdGEtdXNlIHRlcm0gKGZyZWUtdGllciBwcm9tcHRzIG1heSBpbXByb3ZlIEdvb2dsZSBwcm9kdWN0cykuICovXG5leHBvcnQgY29uc3QgWkVST19DT1NUX1RPT0xfUk9VVEVTID0ge1xuICBvcGVucm91dGVyOiB7IG5hdGl2ZVRvb2xzOiB0cnVlLCBzdHJ1Y3R1cmVkUGxhbnM6IHRydWUgfSxcbiAgZ2VtaW5pOiB7XG4gICAgbW9kZWxzOiBbXCJnZW1pbmktMy44LWZsYXNoXCJdLFxuICAgIG5hdGl2ZVRvb2xzOiB0cnVlLFxuICAgIHN0cnVjdHVyZWRQbGFuczogdHJ1ZSxcbiAgfSxcbn0gYXMgY29uc3Q7XG5cbi8qKiBSZXZpZXdlZCBwcm92aWRlciBwb2xpY3kgbWV0YWRhdGE7IGNyZWRlbnRpYWxzIGFuZCBjdXN0b21lciBkYXRhIG5ldmVyIGVudGVyIHRoaXMgcmVnaXN0cnkuICovXG5leHBvcnQgY29uc3QgQUlfUFJPVklERVJfUFJJVkFDWV9SRUdJU1RSWSA9IHtcbiAgb3BlbnJvdXRlcjoge1xuICAgIHByb3ZpZGVyOiBcIk9wZW5Sb3V0ZXJcIixcbiAgICBtb2RlbHM6IFtcbiAgICAgIFwicHJvdmlkZXItc3BlY2lmaWMgOmZyZWUgbW9kZWxzOyBnZW5lcmljIG9wZW5yb3V0ZXIvZnJlZSBleGNsdWRlZFwiLFxuICAgIF0sXG4gICAgbmF0aXZlVG9vbHM6IHRydWUsXG4gICAgc3RydWN0dXJlZFBsYW5zOiB0cnVlLFxuICAgIGZyZWVUaWVyOiBcImZyZWUtb25seSByb3V0ZXM7IHF1b3RhIGFuZCBhdmFpbGFiaWxpdHkgdmFyeVwiLFxuICAgIGRhdGFVc2U6IFwidXBzdHJlYW0gcHJvdmlkZXIgdmFyaWVzOyByZXZpZXcgcm91dGUtc3BlY2lmaWMgdGVybXNcIixcbiAgICByZXF1aXJlZEFja25vd2xlZGdtZW50OiBcIk9QRU5ST1VURVJfRlJFRV9EQVRBX1VTRV9BQ0tOT1dMRURHRURcIixcbiAgICBidXNpbmVzc0RhdGFBY2tub3dsZWRnbWVudDpcbiAgICAgIFwiT1BFTlJPVVRFUl9GUkVFX0JVU0lORVNTX0RBVEFfVVNFX0FDS05PV0xFREdFRFwiLFxuICAgIGRvY3VtZW50YXRpb246IFwiaHR0cHM6Ly9vcGVucm91dGVyLmFpL1Byb3ZpZGVyc1wiLFxuICAgIHBvbGljeVZlcnNpb246IFwib3BlbnJvdXRlcl90ZXJtc19yZXZpZXdlZF8yMDI2LTEyLTAzXCIsXG4gIH0sXG4gIGdlbWluaToge1xuICAgIHByb3ZpZGVyOiBcIkdvb2dsZSBHZW1pbmlcIixcbiAgICBtb2RlbHM6IFtcImdlbWluaS0zLjgtZmxhc2hcIl0sXG4gICAgbmF0aXZlVG9vbHM6IHRydWUsXG4gICAgc3RydWN0dXJlZFBsYW5zOiB0cnVlLFxuICAgIGZyZWVUaWVyOiBcIkdlbWluaSBBUEkgRnJlZSB0aWVyOyBwcm9qZWN0IHF1b3RhIGFwcGxpZXNcIixcbiAgICBkYXRhVXNlOlxuICAgICAgXCJGcmVlLXRpZXIgY29udGVudCBtYXkgYmUgdXNlZCB0byBpbXByb3ZlIEdvb2dsZSBwcm9kdWN0czsgZG8gbm90IHN1Ym1pdCBzZW5zaXRpdmUsIGNvbmZpZGVudGlhbCwgb3IgcGVyc29uYWwgaW5mb3JtYXRpb25cIixcbiAgICByZXF1aXJlZEFja25vd2xlZGdtZW50czogW1xuICAgICAgXCJHRU1JTklfRlJFRV9USUVSX0NPTkZJUk1FRFwiLFxuICAgICAgXCJHRU1JTklfRlJFRV9EQVRBX1VTRV9BQ0tOT1dMRURHRURcIixcbiAgICAgIFwiR0VNSU5JX0JVU0lORVNTX0RBVEFfQ09ORklSTUVEX05PTkNPTkZJREVOVElBTFwiLFxuICAgIF0sXG4gICAgZG9jdW1lbnRhdGlvbjogXCJodHRwczovL2FpLmdvb2dsZS5kZXYvZ2VtaW5pLWFwaS9kb2NzL3ByaWNpbmdcIixcbiAgICBwb2xpY3lWZXJzaW9uOiBcImdvb2dsZV90ZXJtc18yMDI2LTAzLTIzXCIsXG4gIH0sXG4gIGdyb3E6IHtcbiAgICBwcm92aWRlcjogXCJHcm9xXCIsXG4gICAgbW9kZWxzOiBbXG4gICAgICBcInF3ZW4vcXdlbjMuOC0yN2IgKGNhbmRpZGF0ZTsgRnJlZS1wbGFuIGVudGl0bGVtZW50IG5vdCB2ZXJpZmllZClcIixcbiAgICBdLFxuICAgIG5hdGl2ZVRvb2xzOiB0cnVlLFxuICAgIHN0cnVjdHVyZWRQbGFuczogdHJ1ZSxcbiAgICBmcmVlVGllcjpcbiAgICAgIFwiRnJlZSBwbGFuIGhhcyBhY2NvdW50L21vZGVsLXNwZWNpZmljIGxpbWl0czsgYWNjb3VudCBzdGF0dXMgdW52ZXJpZmllZFwiLFxuICAgIGRhdGFVc2U6XG4gICAgICBcIkluZmVyZW5jZSBpbnB1dHMgYW5kIG91dHB1dHMgYXJlIG5vdCByZXRhaW5lZCBieSBkZWZhdWx0LCBidXQgcmVsaWFiaWxpdHkvYWJ1c2UgaW52ZXN0aWdhdGlvbnMgbWF5IHJldGFpbiB0aGVtIHVwIHRvIDMwIGRheXMgdW5sZXNzIFpEUiBhcHBsaWVzOyB1c2FnZSBtZXRhZGF0YSBpcyByZXRhaW5lZFwiLFxuICAgIGRvY3VtZW50YXRpb246IFwiaHR0cHM6Ly9jb25zb2xlLmdyb3EuY29tL2RvY3MvdG9vbC11c2Uvb3ZlcnZpZXdcIixcbiAgfSxcbiAgY2VyZWJyYXM6IHtcbiAgICBwcm92aWRlcjogXCJDZXJlYnJhc1wiLFxuICAgIG1vZGVsczogW1wiemFpLWdsbS00LjcgcmV2aWV3ZWQ7IG5vIEZyZWUgdGllciBsaXN0ZWRcIl0sXG4gICAgbmF0aXZlVG9vbHM6IFwibW9kZWwgZGVwZW5kZW50XCIsXG4gICAgc3RydWN0dXJlZFBsYW5zOiBcIm1vZGVsIGRlcGVuZGVudFwiLFxuICAgIGZyZWVUaWVyOiBcIm5vdCB2ZXJpZmllZFwiLFxuICAgIGRhdGFVc2U6IFwicmVxdWlyZXMgcHJvdmlkZXIgdGVybXMgcmV2aWV3IGJlZm9yZSBlbmFibGVtZW50XCIsXG4gICAgZG9jdW1lbnRhdGlvbjogXCJodHRwczovL2luZmVyZW5jZS1kb2NzLmNlcmVicmFzLmFpL21vZGVscy96YWktZ2xtLTQ3XCIsXG4gIH0sXG4gIG9sbGFtYToge1xuICAgIHByb3ZpZGVyOiBcIk9sbGFtYSBsb2NhbFwiLFxuICAgIG1vZGVsczogW1wiYWRtaW5pc3RyYXRvci1tYW5hZ2VkIGxvY2FsIG1vZGVsc1wiXSxcbiAgICBuYXRpdmVUb29sczogXCJtb2RlbCBkZXBlbmRlbnRcIixcbiAgICBzdHJ1Y3R1cmVkUGxhbnM6IFwibW9kZWwgZGVwZW5kZW50XCIsXG4gICAgZnJlZVRpZXI6IFwibG9jYWwgaW5mZXJlbmNlOyBubyBob3N0ZWQgRWRnZSBGdW5jdGlvbiBjb25uZWN0aW9uIGNvbmZpZ3VyZWRcIixcbiAgICBkYXRhVXNlOiBcImxvY2FsIHJ1bnRpbWUgcG9saWN5IGFwcGxpZXNcIixcbiAgICBkb2N1bWVudGF0aW9uOiBcImh0dHBzOi8vZG9jcy5vbGxhbWEuY29tL2NhcGFiaWxpdGllcy90b29sLWNhbGxpbmdcIixcbiAgfSxcbn0gYXMgY29uc3Q7XG5cbmV4cG9ydCBmdW5jdGlvbiBwcm92aWRlclByaXZhY3lTdGF0dXMoXG4gIHByb3ZpZGVyczogUHJvdmlkZXJbXSxcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQsXG4pIHtcbiAgcmV0dXJuIE9iamVjdC5lbnRyaWVzKEFJX1BST1ZJREVSX1BSSVZBQ1lfUkVHSVNUUlkpLm1hcCgoW2tleSwgcG9saWN5XSkgPT4ge1xuICAgIGNvbnN0IGNvbmZpZ3VyZWQgPSBwcm92aWRlcnMuZmlsdGVyKChwcm92aWRlcikgPT5cbiAgICAgIHByb3ZpZGVyLm5hbWUudHJpbSgpLnRvTG93ZXJDYXNlKCkgPT09IGtleVxuICAgICk7XG4gICAgY29uc3QgZnJlZUVsaWdpYmxlID0gY29uZmlndXJlZC5maWx0ZXIoKHByb3ZpZGVyKSA9PlxuICAgICAgaXNaZXJvQ29zdFRvb2xSb3V0ZShwcm92aWRlciwgZW52KVxuICAgICk7XG4gICAgY29uc3QgZWxpZ2libGUgPSBjb25maWd1cmVkLmZpbHRlcigocHJvdmlkZXIpID0+XG4gICAgICBpc1plcm9Db3N0QnVzaW5lc3NSb3V0ZShwcm92aWRlciwgZW52KVxuICAgICk7XG4gICAgY29uc3QgYXZhaWxhYmxlID0gZWxpZ2libGUuZmlsdGVyKChwcm92aWRlcikgPT5cbiAgICAgIHByb3ZpZGVyQ29vbGRvd25SZW1haW5pbmcocHJvdmlkZXIpID09PSAwXG4gICAgKTtcbiAgICByZXR1cm4ge1xuICAgICAgcHJvdmlkZXI6IGtleSxcbiAgICAgIGRpc3BsYXlOYW1lOiBwb2xpY3kucHJvdmlkZXIsXG4gICAgICBjb25maWd1cmVkTW9kZWxzOiBjb25maWd1cmVkLm1hcCgocHJvdmlkZXIpID0+IHByb3ZpZGVyLm1vZGVsKSxcbiAgICAgIGZyZWVPbmx5RWxpZ2libGU6IGVsaWdpYmxlLmxlbmd0aCA+IDAsXG4gICAgICBzdGF0dXM6IGF2YWlsYWJsZS5sZW5ndGggPiAwXG4gICAgICAgID8gXCJhdmFpbGFibGVcIlxuICAgICAgICA6IGVsaWdpYmxlLmxlbmd0aCA+IDBcbiAgICAgICAgPyBcImNvb2xkb3duXCJcbiAgICAgICAgOiBmcmVlRWxpZ2libGUubGVuZ3RoID4gMFxuICAgICAgICA/IFwiYnVzaW5lc3NfZGF0YV9wb2xpY3lfYWNrbm93bGVkZ21lbnRfcmVxdWlyZWRcIlxuICAgICAgICA6IGNvbmZpZ3VyZWQubGVuZ3RoID4gMFxuICAgICAgICA/IFwiYWNrbm93bGVkZ21lbnRfb3JfZnJlZV9lbnRpdGxlbWVudF9yZXF1aXJlZFwiXG4gICAgICAgIDogXCJub3RfY29uZmlndXJlZFwiLFxuICAgICAgZGF0YVVzZTogcG9saWN5LmRhdGFVc2UsXG4gICAgICBkb2N1bWVudGF0aW9uOiBwb2xpY3kuZG9jdW1lbnRhdGlvbixcbiAgICAgIHBvbGljeVZlcnNpb246IFwicG9saWN5VmVyc2lvblwiIGluIHBvbGljeSA/IHBvbGljeS5wb2xpY3lWZXJzaW9uIDogbnVsbCxcbiAgICAgIC4uLihcInJlcXVpcmVkQWNrbm93bGVkZ21lbnRcIiBpbiBwb2xpY3lcbiAgICAgICAgPyB7XG4gICAgICAgICAgYWNrbm93bGVkZ21lbnRSZWNvcmRlZDogZW52KHBvbGljeS5yZXF1aXJlZEFja25vd2xlZGdtZW50KSA9PT1cbiAgICAgICAgICAgIFwidHJ1ZVwiLFxuICAgICAgICB9XG4gICAgICAgIDoge30pLFxuICAgICAgLi4uKFwiYnVzaW5lc3NEYXRhQWNrbm93bGVkZ21lbnRcIiBpbiBwb2xpY3lcbiAgICAgICAgPyB7XG4gICAgICAgICAgYnVzaW5lc3NEYXRhQWNrbm93bGVkZ21lbnRSZWNvcmRlZDpcbiAgICAgICAgICAgIGVudihwb2xpY3kuYnVzaW5lc3NEYXRhQWNrbm93bGVkZ21lbnQpID09PSBcInRydWVcIixcbiAgICAgICAgfVxuICAgICAgICA6IHt9KSxcbiAgICAgIC4uLihcInJlcXVpcmVkQWNrbm93bGVkZ21lbnRzXCIgaW4gcG9saWN5XG4gICAgICAgID8ge1xuICAgICAgICAgIGFja25vd2xlZGdtZW50c1JlY29yZGVkOiBwb2xpY3kucmVxdWlyZWRBY2tub3dsZWRnbWVudHMubWFwKFxuICAgICAgICAgICAgKG5hbWUpID0+IGVudihuYW1lKSA9PT0gXCJ0cnVlXCIsXG4gICAgICAgICAgKSxcbiAgICAgICAgfVxuICAgICAgICA6IHt9KSxcbiAgICB9O1xuICB9KTtcbn1cblxuZXhwb3J0IGZ1bmN0aW9uIGlzWmVyb0Nvc3RCdXNpbmVzc1JvdXRlKFxuICBwcm92aWRlcjogUHJvdmlkZXIsXG4gIGVudjogKG5hbWU6IHN0cmluZykgPT4gc3RyaW5nIHwgdW5kZWZpbmVkID0gKCkgPT4gdW5kZWZpbmVkLFxuKTogYm9vbGVhbiB7XG4gIGlmICghaXNaZXJvQ29zdFRvb2xSb3V0ZShwcm92aWRlciwgZW52KSkgcmV0dXJuIGZhbHNlO1xuICBjb25zdCBuYW1lID0gcHJvdmlkZXIubmFtZS50cmltKCkudG9Mb3dlckNhc2UoKTtcbiAgaWYgKG5hbWUgPT09IFwib3BlbnJvdXRlclwiKSB7XG4gICAgcmV0dXJuIHByb3ZpZGVyLm1vZGVsLnRyaW0oKS50b0xvd2VyQ2FzZSgpICE9PSBcIm9wZW5yb3V0ZXIvZnJlZVwiICYmXG4gICAgICBpc1plcm9Db3N0T3BlblJvdXRlck1vZGVsKHByb3ZpZGVyLm1vZGVsKSAmJlxuICAgICAgZW52KFwiT1BFTlJPVVRFUl9GUkVFX0JVU0lORVNTX0RBVEFfVVNFX0FDS05PV0xFREdFRFwiKVxuICAgICAgICAgID8udHJpbSgpLnRvTG93ZXJDYXNlKCkgPT09IFwidHJ1ZVwiO1xuICB9XG4gIGlmIChuYW1lID09PSBcImdlbWluaVwiKSB7XG4gICAgcmV0dXJuIGVudihcIkdFTUlOSV9CVVNJTkVTU19EQVRBX0NPTkZJUk1FRF9OT05DT05GSURFTlRJQUxcIilcbiAgICAgID8udHJpbSgpLnRvTG93ZXJDYXNlKCkgPT09IFwidHJ1ZVwiO1xuICB9XG4gIHJldHVybiBmYWxzZTtcbn1cblxuZXhwb3J0IGZ1bmN0aW9uIGlzWmVyb0Nvc3RPcGVuUm91dGVyTW9kZWwobW9kZWw6IHN0cmluZyk6IGJvb2xlYW4ge1xuICBjb25zdCBub3JtYWxpemVkID0gbW9kZWwudHJpbSgpLnRvTG93ZXJDYXNlKCk7XG4gIHJldHVybiBub3JtYWxpemVkID09PSBcIm9wZW5yb3V0ZXIvZnJlZVwiIHx8IG5vcm1hbGl6ZWQuZW5kc1dpdGgoXCI6ZnJlZVwiKTtcbn1cblxuZXhwb3J0IGZ1bmN0aW9uIGlzWmVyb0Nvc3RUb29sUm91dGUoXG4gIHByb3ZpZGVyOiBQcm92aWRlcixcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQgPSAoKSA9PiB1bmRlZmluZWQsXG4pOiBib29sZWFuIHtcbiAgY29uc3QgbmFtZSA9IHByb3ZpZGVyLm5hbWUudHJpbSgpLnRvTG93ZXJDYXNlKCk7XG4gIGNvbnN0IG1vZGVsID0gcHJvdmlkZXIubW9kZWwudHJpbSgpLnRvTG93ZXJDYXNlKCk7XG4gIGlmIChuYW1lID09PSBcIm9wZW5yb3V0ZXJcIikge1xuICAgIHJldHVybiBpc1plcm9Db3N0T3BlblJvdXRlck1vZGVsKG1vZGVsKSAmJlxuICAgICAgZW52KFwiT1BFTlJPVVRFUl9GUkVFX0RBVEFfVVNFX0FDS05PV0xFREdFRFwiKT8udHJpbSgpLnRvTG93ZXJDYXNlKCkgPT09XG4gICAgICAgIFwidHJ1ZVwiO1xuICB9XG4gIGlmIChuYW1lID09PSBcImdlbWluaVwiKSB7XG4gICAgcmV0dXJuIFpFUk9fQ09TVF9UT09MX1JPVVRFUy5nZW1pbmkubW9kZWxzLmluY2x1ZGVzKFxuICAgICAgbW9kZWwgYXMgdHlwZW9mIFpFUk9fQ09TVF9UT09MX1JPVVRFUy5nZW1pbmkubW9kZWxzW251bWJlcl0sXG4gICAgKSAmJiBlbnYoXCJHRU1JTklfRlJFRV9USUVSX0NPTkZJUk1FRFwiKT8udHJpbSgpLnRvTG93ZXJDYXNlKCkgPT09IFwidHJ1ZVwiICYmXG4gICAgICBlbnYoXCJHRU1JTklfRlJFRV9EQVRBX1VTRV9BQ0tOT1dMRURHRURcIik/LnRyaW0oKS50b0xvd2VyQ2FzZSgpID09PVxuICAgICAgICBcInRydWVcIjtcbiAgfVxuICAvLyBHcm9xJ3MgUXdlbiByb3V0ZSBzdXBwb3J0cyB0b29scyBhbmQgSlNPTiBtb2RlLCBidXQgdGhpcyBkZXBsb3ltZW50IGhhc1xuICAvLyBubyB2ZXJpZmllZCBGcmVlLXBsYW4gZW50aXRsZW1lbnQgZ2F0ZSB5ZXQuIE5ldmVyIGluZmVyIGEgJDAgcm91dGUgZnJvbVxuICAvLyB0aGUgQVBJIGtleSBvciBhIG1vZGVsJ3MgcHVibGlzaGVkIERldmVsb3Blci10aWVyIHByaWNlLiBDZXJlYnJhcyB3YXNcbiAgLy8gcmV2aWV3ZWQgYXMgcGFpZC1vbmx5IGZvciB0aGlzIHBvbGljeS5cbiAgcmV0dXJuIGZhbHNlO1xufVxuXG5leHBvcnQgZnVuY3Rpb24gZnJlZUluZmVyZW5jZVByb3ZpZGVycyhcbiAgcHJvdmlkZXJzOiBQcm92aWRlcltdLFxuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZCA9ICgpID0+IHVuZGVmaW5lZCxcbik6IFByb3ZpZGVyW10ge1xuICByZXR1cm4gcHJvdmlkZXJzLmZpbHRlcigocHJvdmlkZXIpID0+IGlzWmVyb0Nvc3RUb29sUm91dGUocHJvdmlkZXIsIGVudikpO1xufVxuXG5leHBvcnQgZnVuY3Rpb24gZnJlZUJ1c2luZXNzSW5mZXJlbmNlUHJvdmlkZXJzKFxuICBwcm92aWRlcnM6IFByb3ZpZGVyW10sXG4gIGVudjogKG5hbWU6IHN0cmluZykgPT4gc3RyaW5nIHwgdW5kZWZpbmVkID0gKCkgPT4gdW5kZWZpbmVkLFxuKTogUHJvdmlkZXJbXSB7XG4gIHJldHVybiBwcm92aWRlcnMuZmlsdGVyKChwcm92aWRlcikgPT4gaXNaZXJvQ29zdEJ1c2luZXNzUm91dGUocHJvdmlkZXIsIGVudikpO1xufVxuXG5jb25zdCBQUk9WSURFUl9DT09MRE9XTl9NUyA9IDYwXzAwMDtcbmNvbnN0IHByb3ZpZGVyQ29vbGRvd25VbnRpbCA9IG5ldyBNYXA8c3RyaW5nLCBudW1iZXI+KCk7XG5cbmZ1bmN0aW9uIHByb3ZpZGVyUm91dGVLZXkocHJvdmlkZXI6IFByb3ZpZGVyKTogc3RyaW5nIHtcbiAgcmV0dXJuIGAke3Byb3ZpZGVyLm5hbWUudHJpbSgpLnRvTG93ZXJDYXNlKCl9OiR7cHJvdmlkZXIubW9kZWwudHJpbSgpLnRvTG93ZXJDYXNlKCl9YDtcbn1cblxuZnVuY3Rpb24gcHJvdmlkZXJDb29sZG93blJlbWFpbmluZyhcbiAgcHJvdmlkZXI6IFByb3ZpZGVyLFxuICBub3cgPSBEYXRlLm5vdygpLFxuKTogbnVtYmVyIHtcbiAgY29uc3QgdW50aWwgPSBwcm92aWRlckNvb2xkb3duVW50aWwuZ2V0KHByb3ZpZGVyUm91dGVLZXkocHJvdmlkZXIpKSA/PyAwO1xuICBpZiAodW50aWwgPD0gbm93KSB7XG4gICAgcHJvdmlkZXJDb29sZG93blVudGlsLmRlbGV0ZShwcm92aWRlclJvdXRlS2V5KHByb3ZpZGVyKSk7XG4gICAgcmV0dXJuIDA7XG4gIH1cbiAgcmV0dXJuIHVudGlsIC0gbm93O1xufVxuXG5mdW5jdGlvbiBjb29sUHJvdmlkZXIocHJvdmlkZXI6IFByb3ZpZGVyLCBlcnJvcjogdW5rbm93bik6IHZvaWQge1xuICBjb25zdCByZXRyeUFmdGVyU2Vjb25kcyA9IChlcnJvciBhcyB7IHJldHJ5QWZ0ZXJTZWNvbmRzPzogbnVtYmVyIH0gfCBudWxsKVxuICAgID8ucmV0cnlBZnRlclNlY29uZHM7XG4gIGNvbnN0IGR1cmF0aW9uID0gcmV0cnlBZnRlclNlY29uZHNcbiAgICA/IE1hdGgubWF4KFBST1ZJREVSX0NPT0xET1dOX01TLCByZXRyeUFmdGVyU2Vjb25kcyAqIDEwMDApXG4gICAgOiBQUk9WSURFUl9DT09MRE9XTl9NUztcbiAgcHJvdmlkZXJDb29sZG93blVudGlsLnNldChcbiAgICBwcm92aWRlclJvdXRlS2V5KHByb3ZpZGVyKSxcbiAgICBEYXRlLm5vdygpICsgTWF0aC5taW4oZHVyYXRpb24sIDYwICogNjAgKiAxMDAwKSxcbiAgKTtcbn1cblxuLyoqIEV4ZWN1dGUgb25jZSBvbiBlYWNoIGF2YWlsYWJsZSByb3V0ZSwgd2l0aCBhIGhhcmQgbWF4aW11bSBvZiB0d28gcm91dGVzLiAqL1xuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGV4ZWN1dGVXaXRoUHJvdmlkZXJGYWlsb3ZlcjxUPihcbiAgcHJvdmlkZXJzOiBQcm92aWRlcltdLFxuICBleGVjdXRlOiAocHJvdmlkZXI6IFByb3ZpZGVyKSA9PiBQcm9taXNlPFQ+LFxuKTogUHJvbWlzZTx7IHByb3ZpZGVyOiBQcm92aWRlcjsgdmFsdWU6IFQgfT4ge1xuICBjb25zdCBhdmFpbGFibGUgPSBwcm92aWRlcnMuZmlsdGVyKChwcm92aWRlcikgPT5cbiAgICBwcm92aWRlckNvb2xkb3duUmVtYWluaW5nKHByb3ZpZGVyKSA9PT0gMFxuICApLnNsaWNlKDAsIDIpO1xuICBpZiAoIWF2YWlsYWJsZS5sZW5ndGgpIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoXCJhbGxfemVyb19jb3N0X3Byb3ZpZGVyX3JvdXRlc190ZW1wb3JhcmlseV91bmF2YWlsYWJsZVwiKTtcbiAgfVxuICBsZXQgbGFzdEVycm9yOiB1bmtub3duO1xuICBmb3IgKGNvbnN0IHByb3ZpZGVyIG9mIGF2YWlsYWJsZSkge1xuICAgIHRyeSB7XG4gICAgICByZXR1cm4geyBwcm92aWRlciwgdmFsdWU6IGF3YWl0IGV4ZWN1dGUocHJvdmlkZXIpIH07XG4gICAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICAgIGxhc3RFcnJvciA9IGVycm9yO1xuICAgICAgY29vbFByb3ZpZGVyKHByb3ZpZGVyLCBlcnJvcik7XG4gICAgfVxuICB9XG4gIHRocm93IGxhc3RFcnJvciBpbnN0YW5jZW9mIEVycm9yXG4gICAgPyBsYXN0RXJyb3JcbiAgICA6IG5ldyBFcnJvcihcImFsbF96ZXJvX2Nvc3RfcHJvdmlkZXJfcm91dGVzX3RlbXBvcmFyaWx5X3VuYXZhaWxhYmxlXCIpO1xufVxuXG5mdW5jdGlvbiBwcm92aWRlckZyb21BZG1pbkNvbmZpZyhcbiAgY29uZmlnOiBBc3Npc3RhbnRSdW50aW1lQ29uZmlnIHwgbnVsbCxcbiAgY2hhbm5lbDogXCJjdXN0b21lclwiIHwgXCJhZG1pblwiID0gXCJjdXN0b21lclwiLFxuKTogUHJvdmlkZXIgfCBudWxsIHtcbiAgaWYgKCFjb25maWcgfHwgIWNvbmZpZy5lbmFibGVkKSByZXR1cm4gbnVsbDtcbiAgY29uc3QgdXNlQ2hhbm5lbEtleSA9IGNoYW5uZWwgPT09IFwiYWRtaW5cIlxuICAgID8gY29uZmlnLnVzZV9hZG1pbl9rZXkgPT09IHRydWVcbiAgICA6IGNvbmZpZy51c2VfY3VzdG9tZXJfa2V5ID09PSB0cnVlO1xuICBpZiAoIXVzZUNoYW5uZWxLZXkpIHJldHVybiBudWxsO1xuICBjb25zdCBrZXkgPSBjaGFubmVsID09PSBcImFkbWluXCJcbiAgICA/IGNvbmZpZy5hZG1pbl9hcGlfa2V5XG4gICAgOiBjb25maWcuY3VzdG9tZXJfYXBpX2tleTtcbiAgY29uc3QgYXBpS2V5ID0gKGtleSA/PyBcIlwiKS50cmltKCk7XG4gIGlmICghYXBpS2V5KSByZXR1cm4gbnVsbDtcbiAgY29uc3QgbmFtZSA9XG4gICAgKGNoYW5uZWwgPT09IFwiYWRtaW5cIlxuICAgICAgPyBjb25maWcuYWRtaW5fcHJvdmlkZXIgPz8gY29uZmlnLnByb3ZpZGVyXG4gICAgICA6IGNvbmZpZy5jdXN0b21lcl9wcm92aWRlciA/PyBjb25maWcucHJvdmlkZXIpLnRyaW0oKS50b0xvd2VyQ2FzZSgpO1xuICBjb25zdCBtb2RlbCA9IGNoYW5uZWwgPT09IFwiYWRtaW5cIlxuICAgID8gY29uZmlnLmFkbWluX21vZGVsID8/IGNvbmZpZy5tb2RlbFxuICAgIDogY29uZmlnLmN1c3RvbWVyX21vZGVsID8/IGNvbmZpZy5tb2RlbDtcbiAgY29uc3QgY29uZmlndXJlZEJhc2VVcmwgPSBjaGFubmVsID09PSBcImFkbWluXCJcbiAgICA/IGNvbmZpZy5hZG1pbl9iYXNlX3VybCA/PyBjb25maWcuYmFzZV91cmxcbiAgICA6IGNvbmZpZy5jdXN0b21lcl9iYXNlX3VybCA/PyBjb25maWcuYmFzZV91cmw7XG4gIGNvbnN0IGRlZmF1bHRCYXNlVXJsczogUmVjb3JkPHN0cmluZywgc3RyaW5nPiA9IHtcbiAgICBnZW1pbmk6IFwiaHR0cHM6Ly9nZW5lcmF0aXZlbGFuZ3VhZ2UuZ29vZ2xlYXBpcy5jb20vdjFiZXRhL29wZW5haVwiLFxuICAgIGdyb3E6IFwiaHR0cHM6Ly9hcGkuZ3JvcS5jb20vb3BlbmFpL3YxXCIsXG4gICAgb3BlbnJvdXRlcjogXCJodHRwczovL29wZW5yb3V0ZXIuYWkvYXBpL3YxXCIsXG4gICAgb3BlbmFpOiBcImh0dHBzOi8vYXBpLm9wZW5haS5jb20vdjFcIixcbiAgfTtcbiAgY29uc3QgYmFzZVVybCA9IG5vcm1hbGl6ZUJhc2VVcmwoXG4gICAgY29uZmlndXJlZEJhc2VVcmwgfHwgZGVmYXVsdEJhc2VVcmxzW25hbWVdIHx8IFwiXCIsXG4gICk7XG4gIGlmICghYmFzZVVybCB8fCAhbW9kZWw/LnRyaW0oKSkgcmV0dXJuIG51bGw7XG4gIGNvbnN0IGNvbmZpZ3VyZWRNb2RlbCA9IG1vZGVsLnRyaW0oKTtcbiAgcmV0dXJuIHtcbiAgICBuYW1lLFxuICAgIGJhc2VVcmwsXG4gICAgYXBpS2V5LFxuICAgIG1vZGVsOiBuYW1lID09PSBcIm9wZW5yb3V0ZXJcIlxuICAgICAgPyBjYW5vbmljYWxpemVPcGVuUm91dGVyTW9kZWwoY29uZmlndXJlZE1vZGVsKVxuICAgICAgOiBjb25maWd1cmVkTW9kZWwsXG4gIH07XG59XG5cbmZ1bmN0aW9uIGFwcGx5QWRtaW5JbnN0cnVjdGlvbnMoXG4gIG1lc3NhZ2VzOiBNZXNzYWdlW10sXG4gIGNvbmZpZzogQXNzaXN0YW50UnVudGltZUNvbmZpZyB8IG51bGwsXG4pOiBNZXNzYWdlW10ge1xuICBpZiAoIWNvbmZpZyB8fCAhY29uZmlnLmVuYWJsZWQpIHJldHVybiBtZXNzYWdlcztcbiAgY29uc3QgcnVsZXM6IHN0cmluZ1tdID0gW107XG4gIGlmIChjb25maWcuc3lzdGVtX3Byb21wdD8udHJpbSgpKSBydWxlcy5wdXNoKGNvbmZpZy5zeXN0ZW1fcHJvbXB0LnRyaW0oKSk7XG4gIGNvbnN0IHRvbmVzOiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+ID0ge1xuICAgIGZyaWVuZGx5OiBcItin2LPYqtiu2K/ZhSDZhtio2LHYqSDZiNiv2YjYr9ipINmI2K/Yp9mB2KbYqS5cIixcbiAgICBwcm9mZXNzaW9uYWw6IFwi2KfYs9iq2K7Yr9mFINmG2KjYsdipINin2K3Yqtix2KfZgdmK2Kkg2YjZiNin2LbYrdipLlwiLFxuICAgIGNhc3VhbDogXCLYp9iz2KrYrtiv2YUg2YTZh9is2Kkg2YXYtdix2YrYqSDYqNiz2YrYt9ipINmI2LfYqNmK2LnZitipLlwiLFxuICB9O1xuICBpZiAodG9uZXNbY29uZmlnLnRvbmVdKSBydWxlcy5wdXNoKHRvbmVzW2NvbmZpZy50b25lXSk7XG4gIGlmIChjb25maWcubWF4X3JlcGx5X2NoYXJzID4gMCkge1xuICAgIHJ1bGVzLnB1c2goXG4gICAgICBg2KfYrNi52YQg2KfZhNix2K8g2YXYrtiq2LXYsdmL2KfYjCDYqNit2K8g2KPZgti12Ykg2YrZgtin2LHYqCAke2NvbmZpZy5tYXhfcmVwbHlfY2hhcnN9INit2LHZgdmL2KcuYCxcbiAgICApO1xuICB9XG4gIGlmIChydWxlcy5sZW5ndGggPT09IDApIHJldHVybiBtZXNzYWdlcztcbiAgY29uc3QgcmVzdWx0ID0gWy4uLm1lc3NhZ2VzXTtcbiAgY29uc3Qgc3lzdGVtSW5kZXggPSByZXN1bHQuZmluZEluZGV4KChtZXNzYWdlKSA9PiBtZXNzYWdlLnJvbGUgPT09IFwic3lzdGVtXCIpO1xuICBpZiAoc3lzdGVtSW5kZXggPCAwKSB7XG4gICAgcmVzdWx0LnVuc2hpZnQoeyByb2xlOiBcInN5c3RlbVwiLCBjb250ZW50OiBydWxlcy5qb2luKFwiXFxuXFxuXCIpIH0pO1xuICB9IGVsc2Uge1xuICAgIHJlc3VsdFtzeXN0ZW1JbmRleF0gPSB7XG4gICAgICAuLi5yZXN1bHRbc3lzdGVtSW5kZXhdLFxuICAgICAgY29udGVudDogYCR7cmVzdWx0W3N5c3RlbUluZGV4XS5jb250ZW50fVxcblxcbiR7cnVsZXMuam9pbihcIlxcblxcblwiKX1gLFxuICAgIH07XG4gIH1cbiAgcmV0dXJuIHJlc3VsdDtcbn1cblxuZnVuY3Rpb24gbGltaXRBc3Npc3RhbnRSZXBseSh0ZXh0OiBzdHJpbmcsIG1heENoYXJzOiBudW1iZXIpOiBzdHJpbmcge1xuICBjb25zdCB2YWx1ZSA9IHRleHQudHJpbSgpO1xuICBpZiAoIU51bWJlci5pc0Zpbml0ZShtYXhDaGFycykgfHwgbWF4Q2hhcnMgPD0gMCB8fCB2YWx1ZS5sZW5ndGggPD0gbWF4Q2hhcnMpIHtcbiAgICByZXR1cm4gdmFsdWU7XG4gIH1cbiAgY29uc3QgbGltaXQgPSBNYXRoLm1heCgxLCBNYXRoLmZsb29yKG1heENoYXJzKSk7XG4gIGNvbnN0IGN1dCA9IHZhbHVlLnNsaWNlKDAsIGxpbWl0KTtcbiAgY29uc3QgcHVuY3R1YXRpb24gPSBNYXRoLm1heChcbiAgICBjdXQubGFzdEluZGV4T2YoXCIgXCIpLFxuICAgIGN1dC5sYXN0SW5kZXhPZihcItiMXCIpLFxuICAgIGN1dC5sYXN0SW5kZXhPZihcIi5cIiksXG4gICAgY3V0Lmxhc3RJbmRleE9mKFwi2J9cIiksXG4gICAgY3V0Lmxhc3RJbmRleE9mKFwiIVwiKSxcbiAgICBjdXQubGFzdEluZGV4T2YoXCJcXFxcblwiKSxcbiAgKTtcbiAgY29uc3QgYm91bmRhcnkgPSBwdW5jdHVhdGlvbiA+PSBNYXRoLmZsb29yKGxpbWl0ICogMC43NSlcbiAgICA/IHB1bmN0dWF0aW9uXG4gICAgOiBsaW1pdDtcbiAgcmV0dXJuIGAke3ZhbHVlLnNsaWNlKDAsIGJvdW5kYXJ5KS50cmltRW5kKCl94oCmYDtcbn1cblxuZnVuY3Rpb24gdmFsaWRNZXNzYWdlKHZhbHVlOiB1bmtub3duKTogdmFsdWUgaXMgTWVzc2FnZSB7XG4gIGlmICghdmFsdWUgfHwgdHlwZW9mIHZhbHVlICE9PSBcIm9iamVjdFwiKSByZXR1cm4gZmFsc2U7XG4gIGNvbnN0IHJvbGUgPSAodmFsdWUgYXMgYW55KS5yb2xlO1xuICBjb25zdCBjb250ZW50ID0gKHZhbHVlIGFzIGFueSkuY29udGVudDtcbiAgcmV0dXJuIHR5cGVvZiByb2xlID09PSBcInN0cmluZ1wiICYmXG4gICAgKHJvbGUgPT09IFwic3lzdGVtXCIgfHwgcm9sZSA9PT0gXCJ1c2VyXCIgfHwgcm9sZSA9PT0gXCJhc3Npc3RhbnRcIikgJiZcbiAgICB0eXBlb2YgY29udGVudCA9PT0gXCJzdHJpbmdcIiAmJlxuICAgIGNvbnRlbnQubGVuZ3RoID4gMCAmJlxuICAgIGNvbnRlbnQubGVuZ3RoIDw9IE1BWF9DT05URU5UX0NIQVJTO1xufVxuXG4vLy8gVGhlIHVzZXIgdG9rZW4sIHdoZW4gdGhlIHJlcXVlc3QgY2FycmllcyBvbmUuXG4vLy9cbi8vLyBBIHJlcXVlc3QgZnJvbSBhIGd1ZXN0IGNhcnJpZXMgdGhlIHByb2plY3QncyBwdWJsaXNoYWJsZSBrZXksIHdoaWNoIGlzIG5vdFxuLy8vIGEgdXNlciB0b2tlbjogaXQgbXVzdCBub3QgYmUgdHJlYXRlZCBhcyBhIGZhaWxlZCBzaWduLWluLiBBIHJlYWwgdXNlclxuLy8vIHRva2VuIGlzIGEgSldULCBzbyBpdCBpcyB0aGUgb25seSB0aGluZyB3b3J0aCB2YWxpZGF0aW5nLlxuZnVuY3Rpb24gcmVhZFVzZXJUb2tlbihyZXE6IFJlcXVlc3QpOiBzdHJpbmcgfCBudWxsIHtcbiAgY29uc3QgaGVhZGVyID0gcmVxLmhlYWRlcnMuZ2V0KFwiQXV0aG9yaXphdGlvblwiKTtcbiAgaWYgKCFoZWFkZXIgfHwgIWhlYWRlci5zdGFydHNXaXRoKFwiQmVhcmVyIFwiKSkgcmV0dXJuIG51bGw7XG4gIGNvbnN0IHRva2VuID0gaGVhZGVyLnNsaWNlKFwiQmVhcmVyIFwiLmxlbmd0aCkudHJpbSgpO1xuICBpZiAoIXRva2VuKSByZXR1cm4gbnVsbDtcbiAgaWYgKHRva2VuLnN0YXJ0c1dpdGgoXCJzYl9cIikpIHJldHVybiBudWxsOyAvLyBwdWJsaXNoYWJsZSBvciBzZWNyZXQga2V5XG4gIGlmICh0b2tlbi5zcGxpdChcIi5cIikubGVuZ3RoICE9PSAzKSByZXR1cm4gbnVsbDsgLy8gbm90IGEgSldUXG4gIHJldHVybiB0b2tlbjtcbn1cblxuLy8vIFRoZSBib2R5IHNlbnQgdG8gYW4gT3BlbkFJLWNvbXBhdGlibGUgZW5kcG9pbnQuXG4vLy9cbi8vLyBUaGUgYnVkZ2V0IGhhcyB0byBiZSBnZW5lcm91czogdGhlIGZyZWUgbW9kZWxzIHRoYXQgcmVhc29uIG91dCBsb3VkXG4vLy8gKGdwdC1vc3MsIG5lbW90cm9uKSBzcGVuZCBtb3N0IG9mIGBtYXhfdG9rZW5zYCBvbiB0aGVpciBvd24gdGhpbmtpbmcsIGFuZFxuLy8vIGEgcmVwbHkgdGhhdCBydW5zIG91dCBvZiBidWRnZXQgYXJyaXZlcyBlbXB0eS4gQW4gZW1wdHkgcmVwbHkgaXMgdHJlYXRlZCBhc1xuLy8vIGEgZmFpbHVyZSwgc28gYSB0aWdodCBidWRnZXQgc2lsZW50bHkgY29zdCB0aGUgc2hvcCBpdHMgYmVzdCBwcm92aWRlci5cbmV4cG9ydCBmdW5jdGlvbiBidWlsZFJlcXVlc3RCb2R5KFxuICBwcm92aWRlcjogUHJvdmlkZXIsXG4gIG1lc3NhZ2VzOiBNZXNzYWdlW10sXG4pOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB7XG4gIGNvbnN0IGJvZHk6IFJlY29yZDxzdHJpbmcsIHVua25vd24+ID0ge1xuICAgIG1vZGVsOiBwcm92aWRlci5tb2RlbCxcbiAgICAvLyBNb2Rlc3QgdmFyaWF0aW9uIGtlZXBzIHJlcGxpZXMgZnJvbSBzb3VuZGluZyBjYW5uZWQgd2hpbGUgdGhlIHN5c3RlbVxuICAgIC8vIHByb21wdCBzdGlsbCBncm91bmRzIHNob3AgZmFjdHMgaW4gdGhlIGxpdmUgY29udGV4dCBmb3IgdGhpcyB0dXJuLlxuICAgIHRlbXBlcmF0dXJlOiAwLjcsXG4gICAgbWF4X3Rva2VuczogNTAwLFxuICAgIG1lc3NhZ2VzLFxuICB9O1xuICAvLyBHcm9xJ3Mgb3BlbiByZWFzb25pbmcgbW9kZWxzIGFuc3dlciBmYXN0ZXIgYW5kIGxlYXZlIG1vcmUgcm9vbSBmb3IgdGhlXG4gIC8vIGFuc3dlciB3aGVuIHRoZSB0aGlua2luZyBpcyBrZXB0IHNob3J0LiBPbmx5IHNlbnQgd2hlcmUgaXQgaXMga25vd24gdG8gYmVcbiAgLy8gYWNjZXB0ZWQ6IGEgcHJvdmlkZXIgdGhhdCByZWplY3RzIHRoZSBmaWVsZCBpcyBza2lwcGVkIGJ5IHRoZSBjaGFpblxuICAvLyBhbnl3YXksIGJ1dCB0aGVyZSBpcyBubyByZWFzb24gdG8gcmlzayBpdC5cbiAgaWYgKHByb3ZpZGVyLm5hbWUgPT09IFwiZ3JvcVwiKSB7XG4gICAgYm9keS5yZWFzb25pbmdfZWZmb3J0ID0gXCJsb3dcIjtcbiAgfVxuICByZXR1cm4gYm9keTtcbn1cblxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG4vLyBEWU5BTUlDIERBVEEgSU5URUdSQVRJT04gKExheWVyIDIgRW5oYW5jZW1lbnQpXG4vLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS1cblxuLyoqIEdldCBwcm9kdWN0IHJlY29tbWVuZGF0aW9ucyB3aXRoIGxpdmUgcHJpY2luZyAqL1xuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGdldER5bmFtaWNQcm9kdWN0UmVjb21tZW5kYXRpb25zKFxuICBzdXBhYmFzZUNsaWVudDogYW55LFxuICBwX3VzZXJfcHJlZmVyZW5jZT86IHN0cmluZyxcbiAgcF9icmFuY2hfaWQ/OiBzdHJpbmcsXG4gIHBfbGltaXQ6IG51bWJlciA9IDUsXG4pOiBQcm9taXNlPFxuICBBcnJheTx7XG4gICAgaWQ6IHN0cmluZztcbiAgICBuYW1lX2FyOiBzdHJpbmc7XG4gICAgZWZmZWN0aXZlX3ByaWNlOiBudW1iZXI7XG4gICAgaXNfYXZhaWxhYmxlOiBib29sZWFuO1xuICAgIGR5bmFtaWNfY29udGVudD86IGFueTtcbiAgfT5cbj4ge1xuICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBzdXBhYmFzZUNsaWVudC5ycGMoXG4gICAgXCJnZXRfZHluYW1pY19wcm9kdWN0X3JlY29tbWVuZGF0aW9uc1wiLFxuICAgIHtcbiAgICAgIHBfdXNlcl9wcmVmZXJlbmNlOiBwX3VzZXJfcHJlZmVyZW5jZSB8fCBudWxsLFxuICAgICAgcF9icmFuY2hfaWQ6IHBfYnJhbmNoX2lkIHx8IG51bGwsXG4gICAgICBwX2xpbWl0OiBwX2xpbWl0LFxuICAgIH0sXG4gICk7XG5cbiAgaWYgKGVycm9yIHx8ICFkYXRhKSByZXR1cm4gW107XG4gIHJldHVybiBkYXRhO1xufVxuXG4vKiogSW5qZWN0IGR5bmFtaWMgcHJpY2luZyBpbnRvIHJlc3BvbnNlcyAqL1xuZXhwb3J0IGZ1bmN0aW9uIGluamVjdER5bmFtaWNQcmljaW5nKFxuICByZXNwb25zZVRleHQ6IHN0cmluZyxcbiAgcHJvbW90aW9ucz86IGFueSxcbik6IHN0cmluZyB7XG4gIGxldCByZXN1bHQgPSByZXNwb25zZVRleHQ7XG5cbiAgaWYgKHByb21vdGlvbnMgJiYgcHJvbW90aW9ucy5hY3RpdmVfb2ZmZXJzKSB7XG4gICAgcmVzdWx0ICs9IFwiXFxuXFxu8J+OgSDYudix2YjYtiDYrtin2LXYqTpcIjtcblxuICAgIGlmIChBcnJheS5pc0FycmF5KHByb21vdGlvbnMuYWN0aXZlX29mZmVycykpIHtcbiAgICAgIGZvciAoY29uc3Qgb2ZmZXIgb2YgcHJvbW90aW9ucy5hY3RpdmVfb2ZmZXJzKSB7XG4gICAgICAgIHJlc3VsdCArPSBgXFxuLSAke29mZmVyLnRpdGxlfTogJHtvZmZlci5kZXNjcmlwdGlvbn1gO1xuICAgICAgfVxuICAgIH1cbiAgfVxuXG4gIHJldHVybiByZXN1bHQ7XG59XG5cbi8qKiBHZXQgYnJhbmNoIGNvbnRleHQgZm9yIHBlcnNvbmFsaXplZCByZXNwb25zZXMgKi9cbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBnZXRCcmFuY2hDb250ZXh0KFxuICBzdXBhYmFzZUNsaWVudDogYW55LFxuICBwX2JyYW5jaF9pZD86IHN0cmluZyxcbik6IFByb21pc2U8YW55PiB7XG4gIGNvbnN0IHsgZGF0YSwgZXJyb3IgfSA9IGF3YWl0IHN1cGFiYXNlQ2xpZW50LnJwYyhcImdldF9icmFuY2hfY29udGV4dFwiLCB7XG4gICAgcF9icmFuY2hfaWQ6IHBfYnJhbmNoX2lkIHx8IG51bGwsXG4gIH0pO1xuXG4gIGlmIChlcnJvcikgcmV0dXJuIG51bGw7XG4gIHJldHVybiBkYXRhO1xufVxuXG4vKiogQ3JlYXRlIHBlcnNvbmFsaXplZCByZWNvbW1lbmRhdGlvbiBtZXNzYWdlIHdpdGggYWN0dWFsIGRhdGFiYXNlIGNvbnRlbnQgKi9cbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBjcmVhdGVQZXJzb25hbGl6ZWRSZWNvbW1lbmRhdGlvbihcbiAgc3VwYWJhc2VDbGllbnQ6IGFueSxcbiAgcHJvZHVjdElkczogc3RyaW5nW10sXG4gIHVzZXJJZD86IHN0cmluZyxcbik6IFByb21pc2U8c3RyaW5nPiB7XG4gIGNvbnN0IHJlY29tbWVuZGF0aW9ucyA9IGF3YWl0IGdldER5bmFtaWNQcm9kdWN0UmVjb21tZW5kYXRpb25zKFxuICAgIHN1cGFiYXNlQ2xpZW50LFxuICAgIHVuZGVmaW5lZCxcbiAgICB1bmRlZmluZWQsXG4gICAgcHJvZHVjdElkcy5sZW5ndGgsXG4gICk7XG5cbiAgaWYgKHJlY29tbWVuZGF0aW9ucy5sZW5ndGggPT09IDApIHtcbiAgICByZXR1cm4gXCLYo9mG2Kcg2KjZhtmI2LXZiiDYqNmAIFvYp9iz2YUg2KfZhNmF2YbYqtisINin2YTZhdmB2LbZhF0g8J+YiiDYt9i52YXZhyDZhdmF2YrYsiDYrNiv2KfZiyDZiNmB2Yog2YbZiNiq2KfYqiDYp9mE2LTZiNmD2YjZhNin2KrYqSDZiNin2YTZgtix2YHYqS5cIjtcbiAgfVxuXG4gIGxldCByZXNwb25zZSA9IFwi2KjZhtin2KHZiyDYudmE2Ykg2LDZiNmC2YM6XFxuXFxuXCI7XG5cbiAgcmVjb21tZW5kYXRpb25zLnNsaWNlKDAsIE1hdGgubWluKHByb2R1Y3RJZHMubGVuZ3RoLCA1KSkuZm9yRWFjaChcbiAgICAocHJvZHVjdCwgaWR4KSA9PiB7XG4gICAgICBjb25zdCBzdWZmaXhlcyA9IFtcbiAgICAgICAgXCIgLSDZhdir2KfZhNmKINmE2YTYp9iz2KrZhdiq2KfYuSDYqNmHINin2YTYotmGIOKYlVwiLFxuICAgICAgICBcIiAtINiu2YrYp9ixINmF2YXYqtin2LIg2YrZiNmF2YrYp9mLIPCfkqpcIixcbiAgICAgICAgXCIgLSDYrNix2KjZhyDYp9mE2YrZiNmFINmI2KrYutmK2LEg2YXYstin2KzZgyEg8J+Mn1wiLFxuICAgICAgXTtcbiAgICAgIGNvbnN0IHJhbmRvbVN1ZmZpeCA9IHN1ZmZpeGVzW2lkeCAlIHN1ZmZpeGVzLmxlbmd0aF07XG5cbiAgICAgIHJlc3BvbnNlICs9IGAke1xuICAgICAgICBpZHggKyAxXG4gICAgICB9LiAke3Byb2R1Y3QubmFtZV9hcn0gKCR7cHJvZHVjdC5lZmZlY3RpdmVfcHJpY2V9IFNBUikke3JhbmRvbVN1ZmZpeH1cXG5gO1xuICAgIH0sXG4gICk7XG5cbiAgcmVzcG9uc2UgKz0gXCJcXG7YpdmK2Ycg2KfZhNmE2Yog2YrZhtin2LPYqNmDINin2YTZhtmH2KfYsdiv2KnYn1wiO1xuICByZXR1cm4gcmVzcG9uc2U7XG59XG5cbi8vLyBBc2tzIG9uZSBwcm92aWRlciBmb3IgYSByZXBseS4gUmV0dXJucyB0aGUgdGV4dCwgb3IgYW4gZXJyb3Igd2hlbiB0aGF0XG4vLy8gcHJvdmlkZXIgY291bGQgbm90IGFuc3dlciAocmF0ZSBsaW1pdCwgb3V0YWdlLCB0aW1lb3V0LCBlbXB0eSByZXBseSkuXG5hc3luYyBmdW5jdGlvbiBhc2tQcm92aWRlcihcbiAgcHJvdmlkZXI6IFByb3ZpZGVyLFxuICBtZXNzYWdlczogTWVzc2FnZVtdLFxuKTogUHJvbWlzZTxQcm92aWRlckFuc3dlcj4ge1xuICBjb25zdCBjb250cm9sbGVyID0gbmV3IEFib3J0Q29udHJvbGxlcigpO1xuICBjb25zdCB0aW1lb3V0ID0gc2V0VGltZW91dCgoKSA9PiBjb250cm9sbGVyLmFib3J0KCksIFJFUVVFU1RfVElNRU9VVF9NUyk7XG5cbiAgdHJ5IHtcbiAgICBjb25zdCBoZWFkZXJzOiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+ID0ge1xuICAgICAgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIsXG4gICAgfTtcbiAgICBpZiAocHJvdmlkZXIuYXBpS2V5KSBoZWFkZXJzW1wiQXV0aG9yaXphdGlvblwiXSA9IGBCZWFyZXIgJHtwcm92aWRlci5hcGlLZXl9YDtcblxuICAgIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgZmV0Y2goYCR7cHJvdmlkZXIuYmFzZVVybH0vY2hhdC9jb21wbGV0aW9uc2AsIHtcbiAgICAgIG1ldGhvZDogXCJQT1NUXCIsXG4gICAgICBoZWFkZXJzLFxuICAgICAgYm9keTogSlNPTi5zdHJpbmdpZnkoYnVpbGRSZXF1ZXN0Qm9keShwcm92aWRlciwgbWVzc2FnZXMpKSxcbiAgICAgIHNpZ25hbDogY29udHJvbGxlci5zaWduYWwsXG4gICAgfSk7XG5cbiAgICBjb25zdCB0ZXh0ID0gYXdhaXQgcmVzcG9uc2UudGV4dCgpO1xuICAgIGxldCBqc29uOiBhbnkgPSBudWxsO1xuICAgIHRyeSB7XG4gICAgICBqc29uID0gdGV4dCA/IEpTT04ucGFyc2UodGV4dCkgOiBudWxsO1xuICAgIH0gY2F0Y2gge1xuICAgICAganNvbiA9IHsgcmF3OiB0ZXh0IH07XG4gICAgfVxuXG4gICAgaWYgKCFyZXNwb25zZS5vaykge1xuICAgICAgLy8gNDI5IG1lYW5zIHRoZSBmcmVlIHF1b3RhIGlzIHNwZW50OyB0aGUgbmV4dCBwcm92aWRlciB0YWtlcyBvdmVyLlxuICAgICAgcmV0dXJuIHtcbiAgICAgICAgZXJyb3I6IGBQcm92aWRlciAke3Byb3ZpZGVyLm5hbWV9IGZhaWxlZCB3aXRoICR7cmVzcG9uc2Uuc3RhdHVzfWAsXG4gICAgICAgIC8vIEtlZXAgdGhlIHVwc3RyZWFtIHN0YXR1cyBpbiBzZXJ2ZXIgbG9ncyBzbyBhbiBpbnZhbGlkIGNyZWRlbnRpYWwsXG4gICAgICAgIC8vIGV4aGF1c3RlZCBxdW90YSwgYW5kIGFuIHVuYXZhaWxhYmxlIG1vZGVsIGNhbiBiZSBkaXN0aW5ndWlzaGVkLlxuICAgICAgICBzdGF0dXM6IHJlc3BvbnNlLnN0YXR1cyxcbiAgICAgICAgZmFpbHVyZTogXCJ1cHN0cmVhbV9odHRwX2Vycm9yXCIsXG4gICAgICB9O1xuICAgIH1cblxuICAgIGNvbnN0IGNob2ljZXMgPSBBcnJheS5pc0FycmF5KGpzb24/LmNob2ljZXMpID8ganNvbi5jaG9pY2VzIDogW107XG4gICAgY29uc3QgZmlyc3QgPSBjaG9pY2VzLmxlbmd0aCA+IDAgPyBjaG9pY2VzWzBdIDogbnVsbDtcbiAgICBjb25zdCBjb250ZW50ID0gZmlyc3Q/Lm1lc3NhZ2U/LmNvbnRlbnQ7XG4gICAgY29uc3QgcmVwbHkgPSB0eXBlb2YgY29udGVudCA9PT0gXCJzdHJpbmdcIiA/IGNvbnRlbnQudHJpbSgpIDogXCJcIjtcbiAgICBpZiAoIXJlcGx5KSB7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBlcnJvcjogYFByb3ZpZGVyICR7cHJvdmlkZXIubmFtZX0gcmV0dXJuZWQgYW4gZW1wdHkgcmVwbHlgLFxuICAgICAgICBzdGF0dXM6IDUwMixcbiAgICAgICAgZmFpbHVyZTogXCJlbXB0eV9yZXNwb25zZVwiLFxuICAgICAgfTtcbiAgICB9XG4gICAgY29uc3QgdXBzdHJlYW1Vc2FnZSA9IGpzb24/LnVzYWdlO1xuICAgIGNvbnN0IHVzYWdlVmFsdWUgPSAodmFsdWU6IHVua25vd24pOiBudW1iZXIgfCB1bmRlZmluZWQgPT5cbiAgICAgIHR5cGVvZiB2YWx1ZSA9PT0gXCJudW1iZXJcIiAmJiBOdW1iZXIuaXNGaW5pdGUodmFsdWUpICYmIHZhbHVlID49IDBcbiAgICAgICAgPyBNYXRoLmZsb29yKHZhbHVlKVxuICAgICAgICA6IHVuZGVmaW5lZDtcbiAgICBjb25zdCB1c2FnZTogUHJvdmlkZXJVc2FnZSA9IHtcbiAgICAgIHByb21wdFRva2VuczogdXNhZ2VWYWx1ZSh1cHN0cmVhbVVzYWdlPy5wcm9tcHRfdG9rZW5zKSxcbiAgICAgIGNvbXBsZXRpb25Ub2tlbnM6IHVzYWdlVmFsdWUodXBzdHJlYW1Vc2FnZT8uY29tcGxldGlvbl90b2tlbnMpLFxuICAgICAgdG90YWxUb2tlbnM6IHVzYWdlVmFsdWUodXBzdHJlYW1Vc2FnZT8udG90YWxfdG9rZW5zKSxcbiAgICB9O1xuICAgIHJldHVybiB7XG4gICAgICB0ZXh0OiByZXBseSxcbiAgICAgIC4uLihPYmplY3QudmFsdWVzKHVzYWdlKS5zb21lKCh2YWx1ZSkgPT4gdmFsdWUgIT09IHVuZGVmaW5lZClcbiAgICAgICAgPyB7IHVzYWdlIH1cbiAgICAgICAgOiB7fSksXG4gICAgfTtcbiAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICBjb25zdCBhYm9ydGVkID0gU3RyaW5nKGVycm9yKS5pbmNsdWRlcyhcIkFib3J0RXJyb3JcIik7XG4gICAgcmV0dXJuIHtcbiAgICAgIGVycm9yOiBhYm9ydGVkXG4gICAgICAgID8gYFByb3ZpZGVyICR7cHJvdmlkZXIubmFtZX0gdGltZWQgb3V0YFxuICAgICAgICA6IGBQcm92aWRlciAke3Byb3ZpZGVyLm5hbWV9IGNvdWxkIG5vdCBiZSByZWFjaGVkYCxcbiAgICAgIHN0YXR1czogNTAyLFxuICAgICAgZmFpbHVyZTogYWJvcnRlZCA/IFwidGltZW91dFwiIDogXCJuZXR3b3JrX2Vycm9yXCIsXG4gICAgfTtcbiAgfSBmaW5hbGx5IHtcbiAgICBjbGVhclRpbWVvdXQodGltZW91dCk7XG4gIH1cbn1cblxuLyoqIE9wZW5BSS1jb21wYXRpYmxlIG5hdGl2ZSBmdW5jdGlvbiBjYWxsaW5nLCByZXN0cmljdGVkIHRvIHJldmlld2VkIGFkbWluIHRvb2xzLiAqL1xuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGFza1Byb3ZpZGVyV2l0aFRvb2xzKFxuICBwcm92aWRlcjogUHJvdmlkZXIsXG4gIG1lc3NhZ2VzOiBBZ2VudE1lc3NhZ2VbXSxcbiAgdG9vbHM6IFBpY2s8QWdlbnRUb29sLCBcIm5hbWVcIiB8IFwiZGVzY3JpcHRpb25cIiB8IFwicGFyYW1ldGVyc1wiPltdLFxuICB0b29sQ2hvaWNlOiBcImF1dG9cIiB8IFwicmVxdWlyZWRcIiA9IFwiYXV0b1wiLFxuICBtYXhUb2tlbnMgPSA0NTAsXG4gIG9ic2VydmVyPzoge1xuICAgIHBoYXNlOiBcIm5hdGl2ZV90b29sX2NhbGxcIiB8IFwic3RydWN0dXJlZF9wbGFuXCI7XG4gICAgb25EaWFnbm9zdGljOiAoZW50cnk6IERpYWdub3N0aWMpID0+IHZvaWQ7XG4gIH0sXG4pOiBQcm9taXNlPFxuICB7XG4gICAgdGV4dD86IHN0cmluZztcbiAgICBjYWxscz86IEFycmF5PHsgaWQ6IHN0cmluZzsgbmFtZTogc3RyaW5nOyBhcmd1bWVudHM6IHN0cmluZyB9PjtcbiAgICB1c2FnZT86IHVua25vd247XG4gIH1cbj4ge1xuICBjb25zdCBzdGFydGVkQXQgPSBwZXJmb3JtYW5jZS5ub3coKTtcbiAgY29uc3QgZW5kcG9pbnQgPSAoKCkgPT4ge1xuICAgIHRyeSB7XG4gICAgICByZXR1cm4gYCR7bmV3IFVSTChwcm92aWRlci5iYXNlVXJsKS5vcmlnaW59L2NoYXQvY29tcGxldGlvbnNgO1xuICAgIH0gY2F0Y2gge1xuICAgICAgcmV0dXJuIFwiaW52YWxpZF9lbmRwb2ludFwiO1xuICAgIH1cbiAgfSkoKTtcbiAgbGV0IHN0YXR1czogbnVtYmVyIHwgdW5kZWZpbmVkO1xuICBjb25zdCByZXBvcnQgPSAoZW50cnk6IE9taXQ8RGlhZ25vc3RpYywgXCJldmVudFwiIHwgXCJjYXRlZ29yeVwiPikgPT4ge1xuICAgIGlmICghb2JzZXJ2ZXIpIHJldHVybjtcbiAgICB0cnkge1xuICAgICAgb2JzZXJ2ZXIub25EaWFnbm9zdGljKHtcbiAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X21vZGVsX3JlcXVlc3RcIixcbiAgICAgICAgY2F0ZWdvcnk6IFwiaW5mZXJlbmNlXCIsXG4gICAgICAgIHByb3ZpZGVyOiBwcm92aWRlci5uYW1lLFxuICAgICAgICByZXF1ZXN0ZWRNb2RlbElkOiBwcm92aWRlci5tb2RlbC5zbGljZSgwLCAxNjApLFxuICAgICAgICBlbmRwb2ludCxcbiAgICAgICAgcGhhc2U6IG9ic2VydmVyLnBoYXNlLFxuICAgICAgICBsYXRlbmN5TXM6IE1hdGgubWF4KDAsIE1hdGgucm91bmQocGVyZm9ybWFuY2Uubm93KCkgLSBzdGFydGVkQXQpKSxcbiAgICAgICAgLi4uZW50cnksXG4gICAgICB9KTtcbiAgICB9IGNhdGNoIHtcbiAgICAgIC8vIERpYWdub3N0aWMgbG9nZ2luZyBtdXN0IG5vdCBjaGFuZ2UgcHJvdmlkZXIgZXhlY3V0aW9uLlxuICAgIH1cbiAgfTtcbiAgY29uc3QgY29udHJvbGxlciA9IG5ldyBBYm9ydENvbnRyb2xsZXIoKTtcbiAgY29uc3QgdGltZW91dCA9IHNldFRpbWVvdXQoXG4gICAgKCkgPT4gY29udHJvbGxlci5hYm9ydCgpLFxuICAgIEFHRU5UX1BST1ZJREVSX1RJTUVPVVRfTVMsXG4gICk7XG4gIHRyeSB7XG4gICAgY29uc3QgcmVzcG9uc2UgPSBhd2FpdCBmZXRjaChgJHtwcm92aWRlci5iYXNlVXJsfS9jaGF0L2NvbXBsZXRpb25zYCwge1xuICAgICAgbWV0aG9kOiBcIlBPU1RcIixcbiAgICAgIGhlYWRlcnM6IHtcbiAgICAgICAgXCJDb250ZW50LVR5cGVcIjogXCJhcHBsaWNhdGlvbi9qc29uXCIsXG4gICAgICAgIEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHtwcm92aWRlci5hcGlLZXl9YCxcbiAgICAgIH0sXG4gICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgIG1vZGVsOiBwcm92aWRlci5tb2RlbCxcbiAgICAgICAgbWVzc2FnZXMsXG4gICAgICAgIC4uLih0b29scy5sZW5ndGhcbiAgICAgICAgICA/IHtcbiAgICAgICAgICAgIHRvb2xzOiB0b29scy5tYXAoKHRvb2wpID0+ICh7XG4gICAgICAgICAgICAgIHR5cGU6IFwiZnVuY3Rpb25cIixcbiAgICAgICAgICAgICAgZnVuY3Rpb246IHtcbiAgICAgICAgICAgICAgICBuYW1lOiB0b29sLm5hbWUsXG4gICAgICAgICAgICAgICAgZGVzY3JpcHRpb246IHRvb2wuZGVzY3JpcHRpb24sXG4gICAgICAgICAgICAgICAgcGFyYW1ldGVyczogdG9vbC5wYXJhbWV0ZXJzLFxuICAgICAgICAgICAgICB9LFxuICAgICAgICAgICAgfSkpLFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IHt9KSxcbiAgICAgICAgLi4uKHRvb2xzLmxlbmd0aFxuICAgICAgICAgID8geyB0b29sX2Nob2ljZTogdG9vbENob2ljZSwgcGFyYWxsZWxfdG9vbF9jYWxsczogdHJ1ZSB9XG4gICAgICAgICAgOiB7fSksXG4gICAgICAgIHRlbXBlcmF0dXJlOiAwLjEsXG4gICAgICAgIG1heF90b2tlbnM6IG1heFRva2VucyxcbiAgICAgIH0pLFxuICAgICAgc2lnbmFsOiBjb250cm9sbGVyLnNpZ25hbCxcbiAgICB9KTtcbiAgICBzdGF0dXMgPSByZXNwb25zZS5zdGF0dXM7XG4gICAgaWYgKCFyZXNwb25zZS5vaykge1xuICAgICAgY29uc3QgZmFpbHVyZSA9IG5ldyBFcnJvcihgcHJvdmlkZXJfaHR0cF8ke3Jlc3BvbnNlLnN0YXR1c31gKSBhcyBFcnJvciAmIHtcbiAgICAgICAgcmV0cnlBZnRlclNlY29uZHM/OiBudW1iZXI7XG4gICAgICB9O1xuICAgICAgY29uc3QgcmV0cnlBZnRlciA9IE51bWJlcihyZXNwb25zZS5oZWFkZXJzLmdldChcInJldHJ5LWFmdGVyXCIpKTtcbiAgICAgIGlmIChcbiAgICAgICAgcmVzcG9uc2Uuc3RhdHVzID09PSA0MjkgJiYgTnVtYmVyLmlzRmluaXRlKHJldHJ5QWZ0ZXIpICYmIHJldHJ5QWZ0ZXIgPiAwXG4gICAgICApIHtcbiAgICAgICAgZmFpbHVyZS5yZXRyeUFmdGVyU2Vjb25kcyA9IE1hdGgubWluKDM2MDAsIE1hdGguY2VpbChyZXRyeUFmdGVyKSk7XG4gICAgICB9XG4gICAgICByZXBvcnQoe1xuICAgICAgICBzdGF0dXMsXG4gICAgICAgIGV4ZWN1dGlvblBhdGg6IFwiZmFpbHVyZVwiLFxuICAgICAgICByZXNwb25zZVZhbGlkOiBmYWxzZSxcbiAgICAgICAgLi4uKGZhaWx1cmUucmV0cnlBZnRlclNlY29uZHNcbiAgICAgICAgICA/IHsgcmV0cnlBZnRlclNlY29uZHM6IGZhaWx1cmUucmV0cnlBZnRlclNlY29uZHMgfVxuICAgICAgICAgIDoge30pLFxuICAgICAgICBwcm92aWRlckZhaWx1cmU6IHJlc3BvbnNlLnN0YXR1cyA9PT0gNDI5XG4gICAgICAgICAgPyBcInByb3ZpZGVyX3JhdGVfbGltaXRlZFwiXG4gICAgICAgICAgOiBgcHJvdmlkZXJfaHR0cF8ke3Jlc3BvbnNlLnN0YXR1c31gLFxuICAgICAgfSk7XG4gICAgICB0aHJvdyBmYWlsdXJlO1xuICAgIH1cbiAgICBjb25zdCByZXNwb25zZVRleHQgPSBhd2FpdCByZXNwb25zZS50ZXh0KCkuY2F0Y2goKCkgPT4gbnVsbCk7XG4gICAgbGV0IGJvZHk6IHVua25vd24gPSBudWxsO1xuICAgIGxldCBpbnZhbGlkSnNvbiA9IHJlc3BvbnNlVGV4dCA9PT0gbnVsbDtcbiAgICBpZiAocmVzcG9uc2VUZXh0ICE9PSBudWxsKSB7XG4gICAgICB0cnkge1xuICAgICAgICBib2R5ID0gSlNPTi5wYXJzZShyZXNwb25zZVRleHQpO1xuICAgICAgfSBjYXRjaCB7XG4gICAgICAgIGludmFsaWRKc29uID0gdHJ1ZTtcbiAgICAgIH1cbiAgICB9XG4gICAgY29uc3Qgcm9vdCA9IGJvZHkgJiYgdHlwZW9mIGJvZHkgPT09IFwib2JqZWN0XCJcbiAgICAgID8gYm9keSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxuICAgICAgOiB7fTtcbiAgICBjb25zdCBjaG9pY2UgPSBBcnJheS5pc0FycmF5KHJvb3QuY2hvaWNlcykgJiYgcm9vdC5jaG9pY2VzWzBdICYmXG4gICAgICAgIHR5cGVvZiByb290LmNob2ljZXNbMF0gPT09IFwib2JqZWN0XCJcbiAgICAgID8gcm9vdC5jaG9pY2VzWzBdIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+XG4gICAgICA6IHt9O1xuICAgIGNvbnN0IGZpbmlzaFJlYXNvbiA9IHR5cGVvZiBjaG9pY2UuZmluaXNoX3JlYXNvbiA9PT0gXCJzdHJpbmdcIlxuICAgICAgPyBjaG9pY2UuZmluaXNoX3JlYXNvbi5zbGljZSgwLCA0OClcbiAgICAgIDogdW5kZWZpbmVkO1xuICAgIC8vIFNvbWUgcmVhc29uaW5nIG1vZGVscyByZXR1cm4gY29udGVudD1udWxsIHdoZW4gdGhlaXIgcHJpdmF0ZSByZWFzb25pbmdcbiAgICAvLyBleGhhdXN0cyBtYXhfdG9rZW5zLiBDbGFzc2lmeSBmaW5pc2hfcmVhc29uIGJlZm9yZSBwYXJzaW5nIGNvbnRlbnQgc28gdGhlXG4gICAgLy8gYWN0dWFsIHRydW5jYXRpb24gaXMgbm90IG1pc2xhYmVsZWQgYXMgYSBtYWxmb3JtZWQgcHJvdmlkZXIgZW52ZWxvcGUuXG4gICAgaWYgKGZpbmlzaFJlYXNvbiA9PT0gXCJsZW5ndGhcIikge1xuICAgICAgY29uc3QgdXNhZ2UgPSByb290LnVzYWdlICYmIHR5cGVvZiByb290LnVzYWdlID09PSBcIm9iamVjdFwiXG4gICAgICAgID8gcm9vdC51c2FnZSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxuICAgICAgICA6IHt9O1xuICAgICAgY29uc3QgY29zdERldGFpbHMgPVxuICAgICAgICB1c2FnZS5jb3N0X2RldGFpbHMgJiYgdHlwZW9mIHVzYWdlLmNvc3RfZGV0YWlscyA9PT0gXCJvYmplY3RcIlxuICAgICAgICAgID8gdXNhZ2UuY29zdF9kZXRhaWxzIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+XG4gICAgICAgICAgOiB7fTtcbiAgICAgIGNvbnN0IGZpbml0ZSA9ICh2YWx1ZTogdW5rbm93bikgPT5cbiAgICAgICAgdHlwZW9mIHZhbHVlID09PSBcIm51bWJlclwiICYmIE51bWJlci5pc0Zpbml0ZSh2YWx1ZSkgJiYgdmFsdWUgPj0gMFxuICAgICAgICAgID8gdmFsdWVcbiAgICAgICAgICA6IHVuZGVmaW5lZDtcbiAgICAgIGNvbnN0IHJlc29sdmVkTW9kZWxJZCA9IHR5cGVvZiByb290Lm1vZGVsID09PSBcInN0cmluZ1wiXG4gICAgICAgID8gcm9vdC5tb2RlbC5zbGljZSgwLCAxNjApXG4gICAgICAgIDogdW5kZWZpbmVkO1xuICAgICAgcmVwb3J0KHtcbiAgICAgICAgc3RhdHVzLFxuICAgICAgICAuLi4ocmVzb2x2ZWRNb2RlbElkID8geyByZXNvbHZlZE1vZGVsSWQgfSA6IHt9KSxcbiAgICAgICAgLi4uKGZpbmlzaFJlYXNvbiA/IHsgZmluaXNoUmVhc29uIH0gOiB7fSksXG4gICAgICAgIHRvb2xDYWxsQ291bnQ6IDAsXG4gICAgICAgIHJlc3BvbnNlVmFsaWQ6IGZhbHNlLFxuICAgICAgICBwcm92aWRlckZhaWx1cmU6IFwicHJvdmlkZXJfb3V0cHV0X3RydW5jYXRlZFwiLFxuICAgICAgICBwcm92aWRlclJlc3BvbnNlU2hhcGU6IGRlc2NyaWJlT3BlbkFpVG9vbFJlc3BvbnNlU2hhcGUoYm9keSksXG4gICAgICAgIC4uLihmaW5pdGUodXNhZ2UucHJvbXB0X3Rva2VucykgIT09IHVuZGVmaW5lZFxuICAgICAgICAgID8geyBwcm9tcHRUb2tlbnM6IGZpbml0ZSh1c2FnZS5wcm9tcHRfdG9rZW5zKSB9XG4gICAgICAgICAgOiB7fSksXG4gICAgICAgIC4uLihmaW5pdGUodXNhZ2UuY29tcGxldGlvbl90b2tlbnMpICE9PSB1bmRlZmluZWRcbiAgICAgICAgICA/IHsgY29tcGxldGlvblRva2VuczogZmluaXRlKHVzYWdlLmNvbXBsZXRpb25fdG9rZW5zKSB9XG4gICAgICAgICAgOiB7fSksXG4gICAgICAgIC4uLihmaW5pdGUodXNhZ2UudG90YWxfdG9rZW5zKSAhPT0gdW5kZWZpbmVkXG4gICAgICAgICAgPyB7IHRvdGFsVG9rZW5zOiBmaW5pdGUodXNhZ2UudG90YWxfdG9rZW5zKSB9XG4gICAgICAgICAgOiB7fSksXG4gICAgICAgIC4uLigoZmluaXRlKHVzYWdlLmNvc3QpID8/XG4gICAgICAgICAgICBmaW5pdGUoY29zdERldGFpbHMudXBzdHJlYW1faW5mZXJlbmNlX2Nvc3QpKSAhPT0gdW5kZWZpbmVkXG4gICAgICAgICAgPyB7XG4gICAgICAgICAgICByZXBvcnRlZENvc3RVc2Q6IGZpbml0ZSh1c2FnZS5jb3N0KSA/P1xuICAgICAgICAgICAgICBmaW5pdGUoY29zdERldGFpbHMudXBzdHJlYW1faW5mZXJlbmNlX2Nvc3QpLFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IHt9KSxcbiAgICAgICAgZXhlY3V0aW9uUGF0aDogXCJmYWlsdXJlXCIsXG4gICAgICB9KTtcbiAgICAgIHRocm93IG5ldyBFcnJvcihcInByb3ZpZGVyX291dHB1dF90cnVuY2F0ZWRcIik7XG4gICAgfVxuICAgIHRyeSB7XG4gICAgICBjb25zdCByZXBseSA9IHBhcnNlT3BlbkFpVG9vbFJlcGx5KGJvZHkpO1xuICAgICAgY29uc3QgdXNhZ2UgPSByb290LnVzYWdlICYmIHR5cGVvZiByb290LnVzYWdlID09PSBcIm9iamVjdFwiXG4gICAgICAgID8gcm9vdC51c2FnZSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxuICAgICAgICA6IHt9O1xuICAgICAgY29uc3QgY29zdERldGFpbHMgPVxuICAgICAgICB1c2FnZS5jb3N0X2RldGFpbHMgJiYgdHlwZW9mIHVzYWdlLmNvc3RfZGV0YWlscyA9PT0gXCJvYmplY3RcIlxuICAgICAgICAgID8gdXNhZ2UuY29zdF9kZXRhaWxzIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+XG4gICAgICAgICAgOiB7fTtcbiAgICAgIGNvbnN0IGZpbml0ZSA9ICh2YWx1ZTogdW5rbm93bikgPT5cbiAgICAgICAgdHlwZW9mIHZhbHVlID09PSBcIm51bWJlclwiICYmIE51bWJlci5pc0Zpbml0ZSh2YWx1ZSkgJiYgdmFsdWUgPj0gMFxuICAgICAgICAgID8gdmFsdWVcbiAgICAgICAgICA6IHVuZGVmaW5lZDtcbiAgICAgIGNvbnN0IHJlc29sdmVkTW9kZWxJZCA9IHR5cGVvZiByb290Lm1vZGVsID09PSBcInN0cmluZ1wiXG4gICAgICAgID8gcm9vdC5tb2RlbC5zbGljZSgwLCAxNjApXG4gICAgICAgIDogdW5kZWZpbmVkO1xuICAgICAgY29uc3QgdG9vbENhbGxDb3VudCA9IHJlcGx5LmNhbGxzPy5sZW5ndGggPz8gMDtcbiAgICAgIHJlcG9ydCh7XG4gICAgICAgIHN0YXR1cyxcbiAgICAgICAgLi4uKHJlc29sdmVkTW9kZWxJZCA/IHsgcmVzb2x2ZWRNb2RlbElkIH0gOiB7fSksXG4gICAgICAgIC4uLihmaW5pc2hSZWFzb24gPyB7IGZpbmlzaFJlYXNvbiB9IDoge30pLFxuICAgICAgICB0b29sQ2FsbENvdW50LFxuICAgICAgICByZXNwb25zZVZhbGlkOiB0cnVlLFxuICAgICAgICAuLi4oZmluaXRlKHVzYWdlLnByb21wdF90b2tlbnMpICE9PSB1bmRlZmluZWRcbiAgICAgICAgICA/IHsgcHJvbXB0VG9rZW5zOiBmaW5pdGUodXNhZ2UucHJvbXB0X3Rva2VucykgfVxuICAgICAgICAgIDoge30pLFxuICAgICAgICAuLi4oZmluaXRlKHVzYWdlLmNvbXBsZXRpb25fdG9rZW5zKSAhPT0gdW5kZWZpbmVkXG4gICAgICAgICAgPyB7IGNvbXBsZXRpb25Ub2tlbnM6IGZpbml0ZSh1c2FnZS5jb21wbGV0aW9uX3Rva2VucykgfVxuICAgICAgICAgIDoge30pLFxuICAgICAgICAuLi4oZmluaXRlKHVzYWdlLnRvdGFsX3Rva2VucykgIT09IHVuZGVmaW5lZFxuICAgICAgICAgID8geyB0b3RhbFRva2VuczogZmluaXRlKHVzYWdlLnRvdGFsX3Rva2VucykgfVxuICAgICAgICAgIDoge30pLFxuICAgICAgICAuLi4oKGZpbml0ZSh1c2FnZS5jb3N0KSA/P1xuICAgICAgICAgICAgZmluaXRlKGNvc3REZXRhaWxzLnVwc3RyZWFtX2luZmVyZW5jZV9jb3N0KSkgIT09IHVuZGVmaW5lZFxuICAgICAgICAgID8ge1xuICAgICAgICAgICAgcmVwb3J0ZWRDb3N0VXNkOiBmaW5pdGUodXNhZ2UuY29zdCkgPz9cbiAgICAgICAgICAgICAgZmluaXRlKGNvc3REZXRhaWxzLnVwc3RyZWFtX2luZmVyZW5jZV9jb3N0KSxcbiAgICAgICAgICB9XG4gICAgICAgICAgOiB7fSksXG4gICAgICAgIGV4ZWN1dGlvblBhdGg6IHRvb2xDYWxsQ291bnQgPiAwID8gXCJtb2RlbF9uYXRpdmVfcGxhblwiIDogXCJtb2RlbF90ZXh0XCIsXG4gICAgICB9KTtcbiAgICAgIHJldHVybiByZXBseTtcbiAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgY29uc3QgbWVzc2FnZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogXCJcIjtcbiAgICAgIGlmIChtZXNzYWdlID09PSBcInByb3ZpZGVyX291dHB1dF90cnVuY2F0ZWRcIikgdGhyb3cgZXJyb3I7XG4gICAgICByZXBvcnQoe1xuICAgICAgICBzdGF0dXMsXG4gICAgICAgIGV4ZWN1dGlvblBhdGg6IFwiZmFpbHVyZVwiLFxuICAgICAgICByZXNwb25zZVZhbGlkOiBmYWxzZSxcbiAgICAgICAgLi4uKG1lc3NhZ2UgPT09IFwiaW52YWxpZF9wcm92aWRlcl9yZXNwb25zZVwiXG4gICAgICAgICAgPyB7XG4gICAgICAgICAgICBwcm92aWRlclJlc3BvbnNlU2hhcGU6IGludmFsaWRKc29uXG4gICAgICAgICAgICAgID8gZGVzY3JpYmVJbnZhbGlkUHJvdmlkZXJCb2R5KHJlc3BvbnNlVGV4dCwgcmVzcG9uc2UuaGVhZGVycylcbiAgICAgICAgICAgICAgOiBkZXNjcmliZU9wZW5BaVRvb2xSZXNwb25zZVNoYXBlKGJvZHkpLFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IHt9KSxcbiAgICAgICAgcHJvdmlkZXJGYWlsdXJlOiBbXG4gICAgICAgICAgICBcImludmFsaWRfcHJvdmlkZXJfcmVzcG9uc2VcIixcbiAgICAgICAgICAgIFwiaW52YWxpZF9wcm92aWRlcl90b29sX2NhbGxcIixcbiAgICAgICAgICAgIFwiaW52YWxpZF90b29sX2NhbGxfaWRzXCIsXG4gICAgICAgICAgXS5pbmNsdWRlcyhtZXNzYWdlKVxuICAgICAgICAgID8gbWVzc2FnZVxuICAgICAgICAgIDogXCJpbnZhbGlkX3Byb3ZpZGVyX3Jlc3BvbnNlXCIsXG4gICAgICB9KTtcbiAgICAgIHRocm93IGVycm9yO1xuICAgIH1cbiAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICBpZiAoc3RhdHVzID09PSB1bmRlZmluZWQpIHtcbiAgICAgIGNvbnN0IGlzVGltZW91dCA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgJiZcbiAgICAgICAgKGVycm9yLm5hbWUgPT09IFwiQWJvcnRFcnJvclwiIHx8IGVycm9yLm1lc3NhZ2UuaW5jbHVkZXMoXCJBYm9ydEVycm9yXCIpKTtcbiAgICAgIHJlcG9ydCh7XG4gICAgICAgIGV4ZWN1dGlvblBhdGg6IFwiZmFpbHVyZVwiLFxuICAgICAgICByZXNwb25zZVZhbGlkOiBmYWxzZSxcbiAgICAgICAgcHJvdmlkZXJGYWlsdXJlOiBpc1RpbWVvdXRcbiAgICAgICAgICA/IFwicHJvdmlkZXJfdGltZW91dFwiXG4gICAgICAgICAgOiBcInByb3ZpZGVyX25ldHdvcmtfZXJyb3JcIixcbiAgICAgIH0pO1xuICAgIH1cbiAgICB0aHJvdyBlcnJvcjtcbiAgfSBmaW5hbGx5IHtcbiAgICBjbGVhclRpbWVvdXQodGltZW91dCk7XG4gIH1cbn1cblxuLyoqIENvbnRlbnQtZnJlZSBlbnZlbG9wZSBmaW5nZXJwcmludCB1c2VkIG9ubHkgdG8gY2xhc3NpZnkgbWFsZm9ybWVkIHJlcGxpZXMuICovXG5mdW5jdGlvbiBkZXNjcmliZU9wZW5BaVRvb2xSZXNwb25zZVNoYXBlKHBheWxvYWQ6IHVua25vd24pOiBzdHJpbmcge1xuICBjb25zdCBraW5kID0gKHZhbHVlOiB1bmtub3duKTogc3RyaW5nID0+XG4gICAgdmFsdWUgPT09IG51bGwgPyBcIm51bGxcIiA6IEFycmF5LmlzQXJyYXkodmFsdWUpID8gXCJhcnJheVwiIDogdHlwZW9mIHZhbHVlO1xuICBpZiAoIXBheWxvYWQgfHwgdHlwZW9mIHBheWxvYWQgIT09IFwib2JqZWN0XCIgfHwgQXJyYXkuaXNBcnJheShwYXlsb2FkKSkge1xuICAgIHJldHVybiBgcm9vdD0ke2tpbmQocGF5bG9hZCl9YDtcbiAgfVxuICBjb25zdCByb290ID0gcGF5bG9hZCBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbiAgY29uc3QgY2hvaWNlcyA9IHJvb3QuY2hvaWNlcztcbiAgY29uc3QgZmlyc3RDaG9pY2UgPSBBcnJheS5pc0FycmF5KGNob2ljZXMpID8gY2hvaWNlc1swXSA6IHVuZGVmaW5lZDtcbiAgY29uc3QgY2hvaWNlID0gZmlyc3RDaG9pY2UgJiYgdHlwZW9mIGZpcnN0Q2hvaWNlID09PSBcIm9iamVjdFwiXG4gICAgPyBmaXJzdENob2ljZSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxuICAgIDogdW5kZWZpbmVkO1xuICBjb25zdCBtZXNzYWdlID0gY2hvaWNlPy5tZXNzYWdlO1xuICBjb25zdCBtZXNzYWdlT2JqZWN0ID0gbWVzc2FnZSAmJiB0eXBlb2YgbWVzc2FnZSA9PT0gXCJvYmplY3RcIlxuICAgID8gbWVzc2FnZSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPlxuICAgIDogdW5kZWZpbmVkO1xuICBjb25zdCB0b29sQ2FsbHMgPSBtZXNzYWdlT2JqZWN0Py50b29sX2NhbGxzO1xuICBjb25zdCBmaW5pc2ggPSBjaG9pY2U/LmZpbmlzaF9yZWFzb247XG4gIGNvbnN0IHNhZmVGaW5pc2ggPSB0eXBlb2YgZmluaXNoID09PSBcInN0cmluZ1wiICYmXG4gICAgICBbXCJzdG9wXCIsIFwidG9vbF9jYWxsc1wiLCBcImxlbmd0aFwiLCBcImNvbnRlbnRfZmlsdGVyXCJdLmluY2x1ZGVzKGZpbmlzaClcbiAgICA/IGZpbmlzaFxuICAgIDogZmluaXNoID09PSB1bmRlZmluZWRcbiAgICA/IFwibWlzc2luZ1wiXG4gICAgOiBcIm90aGVyXCI7XG4gIHJldHVybiBbXG4gICAgXCJyb290PW9iamVjdFwiLFxuICAgIGBjaG9pY2VzPSR7a2luZChjaG9pY2VzKX0ke1xuICAgICAgQXJyYXkuaXNBcnJheShjaG9pY2VzKSA/IGA6JHtjaG9pY2VzLmxlbmd0aH1gIDogXCJcIlxuICAgIH1gLFxuICAgIGBjaG9pY2U9JHtraW5kKGZpcnN0Q2hvaWNlKX1gLFxuICAgIGBtZXNzYWdlPSR7a2luZChtZXNzYWdlKX1gLFxuICAgIGBjb250ZW50PSR7a2luZChtZXNzYWdlT2JqZWN0Py5jb250ZW50KX1gLFxuICAgIGB0b29sX2NhbGxzPSR7a2luZCh0b29sQ2FsbHMpfSR7XG4gICAgICBBcnJheS5pc0FycmF5KHRvb2xDYWxscykgPyBgOiR7dG9vbENhbGxzLmxlbmd0aH1gIDogXCJcIlxuICAgIH1gLFxuICAgIGBmaW5pc2g9JHtzYWZlRmluaXNofWAsXG4gIF0uam9pbihcIjtcIik7XG59XG5cbi8qKiBQcml2YWN5LXNhZmUgZmluZ2VycHJpbnQgZm9yIGEgYm9keSB0aGF0IGNvdWxkIG5vdCBiZSBwYXJzZWQgYXMgSlNPTi4gKi9cbmZ1bmN0aW9uIGRlc2NyaWJlSW52YWxpZFByb3ZpZGVyQm9keShcbiAgYm9keTogc3RyaW5nIHwgbnVsbCxcbiAgaGVhZGVyczogSGVhZGVycyxcbik6IHN0cmluZyB7XG4gIGNvbnN0IHJhd1R5cGUgPSBoZWFkZXJzLmdldChcImNvbnRlbnQtdHlwZVwiKT8uc3BsaXQoXCI7XCIsIDEpWzBdLnRyaW0oKVxuICAgIC50b0xvd2VyQ2FzZSgpO1xuICBjb25zdCBjb250ZW50VHlwZSA9IHJhd1R5cGUgJiYgL15bYS16MC05LisvLV17MSw2NH0kLy50ZXN0KHJhd1R5cGUpXG4gICAgPyByYXdUeXBlXG4gICAgOiBcInVua25vd25cIjtcbiAgY29uc3QgYm9keUJ5dGVzID0gYm9keSA9PT0gbnVsbFxuICAgID8gXCJ1bnJlYWRhYmxlXCJcbiAgICA6IG5ldyBUZXh0RW5jb2RlcigpLmVuY29kZShib2R5KS5sZW5ndGg7XG4gIHJldHVybiBgcm9vdD1pbnZhbGlkX2pzb247Y29udGVudF90eXBlPSR7Y29udGVudFR5cGV9O2JvZHlfYnl0ZXM9JHtib2R5Qnl0ZXN9YDtcbn1cblxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG4vLyBUaGUgbGltaXRlclxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG5cbi8qKiBUaGUgc2hhcGUgb2YgdGhlIGNvdW50ZXIgUlBDIGFuc3dlciwgYXMgdGhlIFN1cGFiYXNlIGNsaWVudCByZXR1cm5zIGl0LiAqL1xuZXhwb3J0IHR5cGUgUnBjT3V0Y29tZSA9IHtcbiAgZGF0YT86IHVua25vd247XG4gIGVycm9yPzogeyBtZXNzYWdlPzogc3RyaW5nOyBjb2RlPzogc3RyaW5nIH0gfCBudWxsO1xufTtcblxuZXhwb3J0IHR5cGUgUnBjQ2FsbCA9IChpbnB1dDoge1xuICBidWNrZXRLZXk6IHN0cmluZztcbiAgbGltaXQ6IG51bWJlcjtcbiAgd2luZG93U2Vjb25kczogbnVtYmVyO1xufSkgPT4gUHJvbWlzZTxScGNPdXRjb21lPjtcblxuLyoqIEEgcmVtZW1iZXJlZCBhbnN3ZXIsIGFuZCBob3cgdGhlIHF1ZXN0aW9uIHdhcyBmb3VuZC4gKi9cbmV4cG9ydCB0eXBlIFJlY2FsbGVkQW5zd2VyID0ge1xuICBhbnN3ZXI6IHN0cmluZztcbiAgcHJvdmlkZXI/OiBzdHJpbmcgfCBudWxsO1xuICB0b3BpYz86IHN0cmluZyB8IG51bGw7XG4gIHNjb3JlPzogbnVtYmVyIHwgbnVsbDtcbn07XG5cbi8qKiBMb29rcyBhIHF1ZXN0aW9uIHVwIGluIHRoZSBsZWFybmVkIGFuc3dlcnMuIE51bGwgd2hlbiB0aGVyZSBpcyBub25lLiAqL1xuZXhwb3J0IHR5cGUgUmVjYWxsQ2FsbCA9IChcbiAgcXVlc3Rpb25LZXk6IHN0cmluZyxcbikgPT4gUHJvbWlzZTxSZWNhbGxlZEFuc3dlciB8IG51bGw+O1xuXG4vKiogU3RvcmVzIGFuIGFuc3dlciBzbyB0aGUgbmV4dCBjdXN0b21lciBnZXRzIGl0IHdpdGhvdXQgYSBtb2RlbCBjYWxsLiAqL1xuZXhwb3J0IHR5cGUgUmVtZW1iZXJDYWxsID0gKGlucHV0OiB7XG4gIHF1ZXN0aW9uS2V5OiBzdHJpbmc7XG4gIHF1ZXN0aW9uVGV4dDogc3RyaW5nO1xuICBhbnN3ZXI6IHN0cmluZztcbiAgcHJvdmlkZXI/OiBzdHJpbmcgfCBudWxsO1xuICB0b3BpYz86IHN0cmluZyB8IG51bGw7XG59KSA9PiBQcm9taXNlPHZvaWQ+O1xuXG4vKiogQWdncmVnYXRlcyBhbiBvcHRlZC1pbiBjYWZlIHF1ZXN0aW9uIHRoZSBjdXJyZW50IGtub3dsZWRnZSBkaWQgbm90IGFuc3dlci4gKi9cbmV4cG9ydCB0eXBlIEtub3dsZWRnZUdhcENhbGwgPSAoaW5wdXQ6IHtcbiAgcXVlc3Rpb246IHN0cmluZztcbiAgbG9jYWxlOiBzdHJpbmc7XG4gIHRvcGljOiBzdHJpbmc7XG4gIGN1c3RvbWVySWQ6IHN0cmluZztcbn0pID0+IFByb21pc2U8dm9pZD47XG5cbi8qKlxuICogQSBwYWdlIHRoZSBhc3Npc3RhbnQgcmVhZCBvbiB0aGUgaW50ZXJuZXQuXG4gKlxuICogVGhlIHNoYXBlIGlzIHRoZSBvbmUgdGhlIGFwcCBhbHJlYWR5IHBhcnNlcyBmb3IgYSBzaG9wIGRvY3VtZW50LCBzbyBhIGNpdGVkXG4gKiBsaW5rIGFuZCBhIGNpdGVkIGhlbHAgYXJ0aWNsZSB0cmF2ZWwgdGhlIHNhbWUgd2F5IGFuZCBhcmUgc2hvd24gdGhlIHNhbWUgd2F5LlxuICovXG5leHBvcnQgdHlwZSBXZWJTb3VyY2UgPSB7XG4gIHNvdXJjZV90eXBlOiBcIndlYlwiO1xuICBzb3VyY2VfaWQ6IHN0cmluZztcbiAgdGl0bGU6IHN0cmluZztcbiAgYm9keTogc3RyaW5nO1xuICBzY29yZTogbnVtYmVyO1xuICB1cmk6IHN0cmluZztcbn07XG5cbmV4cG9ydCB0eXBlIFdlYkFuc3dlciA9XG4gIHwgeyB0ZXh0OiBzdHJpbmc7IHNvdXJjZXM6IFdlYlNvdXJjZVtdOyB1c2FnZT86IFByb3ZpZGVyVXNhZ2UgfVxuICAvKiogYG5vdENvbmZpZ3VyZWRgIGlzIHNhaWQgYXBhcnQgZnJvbSBhIGZhaWx1cmU6IHdpdGggbm8gc2VhcmNoIHByb3ZpZGVyXG4gICAqIGNvbmZpZ3VyZWQgdGhlcmUgaXMgbm90aGluZyB0byByZXRyeSwgYW5kIHRoZSBub3JtYWwgYW5zd2VyIGZvbGxvd3MuICovXG4gIHwgeyBlcnJvcjogc3RyaW5nOyBub3RDb25maWd1cmVkPzogYm9vbGVhbiB9O1xuXG4vKiogUmVhZHMgdGhlIG9wZW4gd2ViIGZvciBvbmUgcXVlc3Rpb24gYW5kIHJldHVybnMgd2hhdCBpdCB1c2VkLiAqL1xuZXhwb3J0IHR5cGUgV2ViU2VhcmNoQ2FsbCA9IChcbiAgbWVzc2FnZXM6IE1lc3NhZ2VbXSxcbiAgc2VsZWN0ZWRQcm92aWRlcj86IFByb3ZpZGVyIHwgbnVsbCxcbikgPT4gUHJvbWlzZTxXZWJBbnN3ZXI+O1xuXG5leHBvcnQgdHlwZSBBc3Npc3RhbnREZXBzID0ge1xuICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IHN0cmluZyB8IHVuZGVmaW5lZDtcbiAgbm93OiAoKSA9PiBEYXRlO1xuICByZXNvbHZlVXNlcjogKHJlcTogUmVxdWVzdCkgPT4gUHJvbWlzZTx7IGlkOiBzdHJpbmcgfSB8IG51bGw+O1xuICBycGM6IFJwY0NhbGw7XG4gIHJlY2FsbDogUmVjYWxsQ2FsbDtcbiAgcmVtZW1iZXI6IFJlbWVtYmVyQ2FsbDtcbiAgc2VhcmNoV2ViOiBXZWJTZWFyY2hDYWxsO1xuICByZWNvcmRLbm93bGVkZ2VHYXA/OiBLbm93bGVkZ2VHYXBDYWxsO1xuICBwcm92aWRlcnM6ICgpID0+IFByb3ZpZGVyW107XG4gIC8qKiBMb2FkcyBWYXVsdC1iYWNrZWQgc2V0dGluZ3MgdXNpbmcgdGhlIHNlcnZpY2Ugcm9sZSwgd2hlbiBhdmFpbGFibGUuICovXG4gIGxvYWRSdW50aW1lQ29uZmlnPzogKCkgPT4gUHJvbWlzZTxBc3Npc3RhbnRSdW50aW1lQ29uZmlnIHwgbnVsbD47XG4gIC8qKiBQZXJtaXNzaW9uLWNoZWNrZWQgYWRtaW4tb25seSBwcm92aWRlci1rZXkgdGVzdC4gKi9cbiAgYXV0aG9yaXplQWRtaW5UZXN0PzogKHJlcTogUmVxdWVzdCkgPT4gUHJvbWlzZTxib29sZWFuPjtcbiAgLyoqIEFjdGl2ZSBzdGFmZiBnYXRlIGZvciBib3RoIGFkbWluIGNoYXQgYW5kIHRoZSB0b29sLXVzaW5nIGFkbWluIGFnZW50LiAqL1xuICBhdXRob3JpemVBZG1pbkFzc2lzdGFudD86IChyZXE6IFJlcXVlc3QpID0+IFByb21pc2U8Ym9vbGVhbj47XG4gIGlzQnVzaW5lc3NQcm92aWRlclBvbGljeUFwcHJvdmVkPzogKFxuICAgIHByb3ZpZGVyOiBzdHJpbmcsXG4gICAgbW9kZWw6IHN0cmluZyxcbiAgICBwb2xpY3lWZXJzaW9uOiBzdHJpbmcsXG4gICkgPT4gUHJvbWlzZTxib29sZWFuPjtcbiAgaXNTeW50aGV0aWNQcm92aWRlclBvbGljeUFwcHJvdmVkPzogKFxuICAgIHByb3ZpZGVyOiBzdHJpbmcsXG4gICAgbW9kZWw6IHN0cmluZyxcbiAgICBwb2xpY3lWZXJzaW9uOiBzdHJpbmcsXG4gICkgPT4gUHJvbWlzZTxib29sZWFuPjtcbiAgYXNrUHJvdmlkZXI6IChcbiAgICBwcm92aWRlcjogUHJvdmlkZXIsXG4gICAgbWVzc2FnZXM6IE1lc3NhZ2VbXSxcbiAgKSA9PiBQcm9taXNlPFByb3ZpZGVyQW5zd2VyPjtcbiAgYXNrUHJvdmlkZXJUb29scz86IHR5cGVvZiBhc2tQcm92aWRlcldpdGhUb29scztcbiAgbG9nOiAoZW50cnk6IERpYWdub3N0aWMpID0+IHZvaWQ7XG4gIHF1b3RhVGltZW91dE1zOiBudW1iZXI7XG4gIC8qKiBSZWNvcmRzIGFnZ3JlZ2F0ZSBwcm92aWRlci1yZXBvcnRlZCB1c2FnZTsgbmV2ZXIgcmVjZWl2ZXMgcHJvbXB0cyBvciByZXBsaWVzLiAqL1xuICByZWNvcmRVc2FnZT86IChcbiAgICBwcm92aWRlcjogc3RyaW5nLFxuICAgIG1vZGVsOiBzdHJpbmcsXG4gICAgdXNhZ2U/OiBQcm92aWRlclVzYWdlLFxuICAgIGxhdGVuY3lNcz86IG51bWJlcixcbiAgKSA9PiBQcm9taXNlPHZvaWQ+O1xuICAvKiogQ29udGVudC1mcmVlIGR1cmFibGUgcmVxdWVzdCBoaXN0b3J5OyBwZXJzaXN0ZWQgYXN5bmNocm9ub3VzbHksIG5ldmVyIGJsb2NraW5nIHJlcGxpZXMuICovXG4gIHJlY29yZFByb3ZpZGVyUmVxdWVzdD86IChlbnRyeToge1xuICAgIGNvcnJlbGF0aW9uSWQ/OiBzdHJpbmc7XG4gICAgcHJvdmlkZXI6IHN0cmluZztcbiAgICBtb2RlbDogc3RyaW5nO1xuICAgIG91dGNvbWU6IFwic3VjY2VlZGVkXCIgfCBcImZhaWxlZFwiIHwgXCJyYXRlX2xpbWl0ZWRcIiB8IFwidW5hdmFpbGFibGVcIjtcbiAgICBsYXRlbmN5TXM/OiBudW1iZXI7XG4gICAgcHJvbXB0VG9rZW5zPzogbnVtYmVyO1xuICAgIGNvbXBsZXRpb25Ub2tlbnM/OiBudW1iZXI7XG4gICAgcmVwb3J0ZWRDb3N0VXNkPzogbnVtYmVyO1xuICAgIHJ1bnRpbWVWZXJzaW9uOiBzdHJpbmc7XG4gIH0pID0+IFByb21pc2U8dm9pZD47XG59O1xuXG5mdW5jdGlvbiBkZWZhdWx0RGVwcygpOiBBc3Npc3RhbnREZXBzIHtcbiAgcmV0dXJuIHtcbiAgICBlbnY6IChuYW1lOiBzdHJpbmcpID0+IERlbm8uZW52LmdldChuYW1lKSxcbiAgICBub3c6ICgpID0+IG5ldyBEYXRlKCksXG4gICAgcmVzb2x2ZVVzZXI6IChyZXE6IFJlcXVlc3QpID0+IGdldFVzZXJGcm9tUmVxdWVzdChyZXEpLFxuICAgIHJwYzogYXN5bmMgKHsgYnVja2V0S2V5LCBsaW1pdCwgd2luZG93U2Vjb25kcyB9KSA9PiB7XG4gICAgICBjb25zdCBzdXBhYmFzZVVybCA9IERlbm8uZW52LmdldChcIlNVUEFCQVNFX1VSTFwiKSA/PyBcIlwiO1xuICAgICAgY29uc3Qgc2VydmljZUtleSA9IERlbm8uZW52LmdldChcIlNVUEFCQVNFX1NFUlZJQ0VfUk9MRV9LRVlcIikgPz8gXCJcIjtcbiAgICAgIGlmICghc3VwYWJhc2VVcmwgfHwgIXNlcnZpY2VLZXkpIHtcbiAgICAgICAgcmV0dXJuIHsgZXJyb3I6IHsgbWVzc2FnZTogXCJtaXNzaW5nIGNvbmZpZ3VyYXRpb25cIiB9IH07XG4gICAgICB9XG4gICAgICBjb25zdCBzdXBhYmFzZSA9IGNyZWF0ZUNsaWVudChzdXBhYmFzZVVybCwgc2VydmljZUtleSwge1xuICAgICAgICBhdXRoOiB7IHBlcnNpc3RTZXNzaW9uOiBmYWxzZSB9LFxuICAgICAgfSk7XG4gICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBzdXBhYmFzZS5ycGMoXG4gICAgICAgIFwiaW5jcmVtZW50X2Fzc2lzdGFudF9yYXRlX2xpbWl0XCIsXG4gICAgICAgIHtcbiAgICAgICAgICBwX2J1Y2tldF9rZXk6IGJ1Y2tldEtleSxcbiAgICAgICAgICBwX2xpbWl0OiBsaW1pdCxcbiAgICAgICAgICBwX3dpbmRvd19zZWNvbmRzOiB3aW5kb3dTZWNvbmRzLFxuICAgICAgICB9LFxuICAgICAgKTtcbiAgICAgIHJldHVybiB7IGRhdGEsIGVycm9yOiBlcnJvciBhcyBhbnkgfTtcbiAgICB9LFxuICAgIHByb3ZpZGVyczogKCkgPT4gcmVzb2x2ZVByb3ZpZGVycygobmFtZSkgPT4gRGVuby5lbnYuZ2V0KG5hbWUpKSxcbiAgICBsb2FkUnVudGltZUNvbmZpZzogYXN5bmMgKCkgPT4ge1xuICAgICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9VUkxcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IHNlcnZpY2VLZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCI7XG4gICAgICBpZiAoIXN1cGFiYXNlVXJsIHx8ICFzZXJ2aWNlS2V5KSByZXR1cm4gbnVsbDtcbiAgICAgIHRyeSB7XG4gICAgICAgIGNvbnN0IHN1cGFiYXNlID0gY3JlYXRlQ2xpZW50KHN1cGFiYXNlVXJsLCBzZXJ2aWNlS2V5LCB7XG4gICAgICAgICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcbiAgICAgICAgfSk7XG4gICAgICAgIGNvbnN0IHsgZGF0YSwgZXJyb3IgfSA9IGF3YWl0IHN1cGFiYXNlLnJwYyhcImFzc2lzdGFudF9ydW50aW1lX2NvbmZpZ1wiKTtcbiAgICAgICAgaWYgKGVycm9yIHx8ICFkYXRhIHx8IHR5cGVvZiBkYXRhICE9PSBcIm9iamVjdFwiKSByZXR1cm4gbnVsbDtcbiAgICAgICAgcmV0dXJuIGRhdGEgYXMgQXNzaXN0YW50UnVudGltZUNvbmZpZztcbiAgICAgIH0gY2F0Y2gge1xuICAgICAgICByZXR1cm4gbnVsbDtcbiAgICAgIH1cbiAgICB9LFxuICAgIGF1dGhvcml6ZUFkbWluVGVzdDogYXN5bmMgKHJlcSkgPT4ge1xuICAgICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9VUkxcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IGFub25LZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9BTk9OX0tFWVwiKSA/P1xuICAgICAgICBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9QVUJMSVNIQUJMRV9LRVlcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IHRva2VuID0gcmVhZFVzZXJUb2tlbihyZXEpO1xuICAgICAgaWYgKCFzdXBhYmFzZVVybCB8fCAhYW5vbktleSB8fCAhdG9rZW4pIHJldHVybiBmYWxzZTtcbiAgICAgIHRyeSB7XG4gICAgICAgIGNvbnN0IHN1cGFiYXNlID0gY3JlYXRlQ2xpZW50KHN1cGFiYXNlVXJsLCBhbm9uS2V5LCB7XG4gICAgICAgICAgZ2xvYmFsOiB7IGhlYWRlcnM6IHsgQXV0aG9yaXphdGlvbjogYEJlYXJlciAke3Rva2VufWAgfSB9LFxuICAgICAgICAgIGF1dGg6IHsgcGVyc2lzdFNlc3Npb246IGZhbHNlIH0sXG4gICAgICAgIH0pO1xuICAgICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBzdXBhYmFzZS5ycGMoXG4gICAgICAgICAgXCJhZG1pbl9haV9hc3Npc3RhbnRfY2FuX3Rlc3Rfa2V5XCIsXG4gICAgICAgICk7XG4gICAgICAgIHJldHVybiAhZXJyb3IgJiYgZGF0YSA9PT0gdHJ1ZTtcbiAgICAgIH0gY2F0Y2gge1xuICAgICAgICByZXR1cm4gZmFsc2U7XG4gICAgICB9XG4gICAgfSxcbiAgICBhdXRob3JpemVBZG1pbkFzc2lzdGFudDogYXN5bmMgKHJlcSkgPT4ge1xuICAgICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9VUkxcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IGFub25LZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9BTk9OX0tFWVwiKSA/P1xuICAgICAgICBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9QVUJMSVNIQUJMRV9LRVlcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IHRva2VuID0gcmVhZFVzZXJUb2tlbihyZXEpO1xuICAgICAgaWYgKCFzdXBhYmFzZVVybCB8fCAhYW5vbktleSB8fCAhdG9rZW4pIHJldHVybiBmYWxzZTtcbiAgICAgIHRyeSB7XG4gICAgICAgIGNvbnN0IHN1cGFiYXNlID0gY3JlYXRlQ2xpZW50KHN1cGFiYXNlVXJsLCBhbm9uS2V5LCB7XG4gICAgICAgICAgZ2xvYmFsOiB7IGhlYWRlcnM6IHsgQXV0aG9yaXphdGlvbjogYEJlYXJlciAke3Rva2VufWAgfSB9LFxuICAgICAgICAgIGF1dGg6IHsgcGVyc2lzdFNlc3Npb246IGZhbHNlIH0sXG4gICAgICAgIH0pO1xuICAgICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBzdXBhYmFzZS5ycGMoXG4gICAgICAgICAgXCJhZG1pbl9haV9hc3Npc3RhbnRfY2FuX3VzZV9hZ2VudFwiLFxuICAgICAgICApO1xuICAgICAgICByZXR1cm4gIWVycm9yICYmIGRhdGEgPT09IHRydWU7XG4gICAgICB9IGNhdGNoIHtcbiAgICAgICAgcmV0dXJuIGZhbHNlO1xuICAgICAgfVxuICAgIH0sXG4gICAgaXNCdXNpbmVzc1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQ6IGFzeW5jIChcbiAgICAgIHByb3ZpZGVyLFxuICAgICAgbW9kZWwsXG4gICAgICBwb2xpY3lWZXJzaW9uLFxuICAgICkgPT4ge1xuICAgICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9VUkxcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IHNlcnZpY2VLZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCI7XG4gICAgICBpZiAoIXN1cGFiYXNlVXJsIHx8ICFzZXJ2aWNlS2V5KSByZXR1cm4gZmFsc2U7XG4gICAgICB0cnkge1xuICAgICAgICBjb25zdCBzdXBhYmFzZSA9IGNyZWF0ZUNsaWVudChzdXBhYmFzZVVybCwgc2VydmljZUtleSwge1xuICAgICAgICAgIGF1dGg6IHsgcGVyc2lzdFNlc3Npb246IGZhbHNlIH0sXG4gICAgICAgIH0pO1xuICAgICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBzdXBhYmFzZS5ycGMoXG4gICAgICAgICAgXCJhZG1pbl9haV9wcm92aWRlcl9idXNpbmVzc19yb3V0ZV9hcHByb3ZlZFwiLFxuICAgICAgICAgIHtcbiAgICAgICAgICAgIHBfcHJvdmlkZXI6IHByb3ZpZGVyLFxuICAgICAgICAgICAgcF9tb2RlbDogbW9kZWwsXG4gICAgICAgICAgICBwX3BvbGljeV92ZXJzaW9uOiBwb2xpY3lWZXJzaW9uLFxuICAgICAgICAgIH0sXG4gICAgICAgICk7XG4gICAgICAgIHJldHVybiAhZXJyb3IgJiYgZGF0YSA9PT0gdHJ1ZTtcbiAgICAgIH0gY2F0Y2gge1xuICAgICAgICByZXR1cm4gZmFsc2U7XG4gICAgICB9XG4gICAgfSxcbiAgICBpc1N5bnRoZXRpY1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQ6IGFzeW5jIChcbiAgICAgIHByb3ZpZGVyLFxuICAgICAgbW9kZWwsXG4gICAgICBwb2xpY3lWZXJzaW9uLFxuICAgICkgPT4ge1xuICAgICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9VUkxcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IHNlcnZpY2VLZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCI7XG4gICAgICBpZiAoIXN1cGFiYXNlVXJsIHx8ICFzZXJ2aWNlS2V5KSByZXR1cm4gZmFsc2U7XG4gICAgICB0cnkge1xuICAgICAgICBjb25zdCBzdXBhYmFzZSA9IGNyZWF0ZUNsaWVudChzdXBhYmFzZVVybCwgc2VydmljZUtleSwge1xuICAgICAgICAgIGF1dGg6IHsgcGVyc2lzdFNlc3Npb246IGZhbHNlIH0sXG4gICAgICAgIH0pO1xuICAgICAgICBjb25zdCB7IGRhdGEsIGVycm9yIH0gPSBhd2FpdCBzdXBhYmFzZS5ycGMoXG4gICAgICAgICAgXCJhZG1pbl9haV9wcm92aWRlcl9zeW50aGV0aWNfcm91dGVfYXBwcm92ZWRcIixcbiAgICAgICAgICB7XG4gICAgICAgICAgICBwX3Byb3ZpZGVyOiBwcm92aWRlcixcbiAgICAgICAgICAgIHBfbW9kZWw6IG1vZGVsLFxuICAgICAgICAgICAgcF9wb2xpY3lfdmVyc2lvbjogcG9saWN5VmVyc2lvbixcbiAgICAgICAgICB9LFxuICAgICAgICApO1xuICAgICAgICByZXR1cm4gIWVycm9yICYmIGRhdGEgPT09IHRydWU7XG4gICAgICB9IGNhdGNoIHtcbiAgICAgICAgcmV0dXJuIGZhbHNlO1xuICAgICAgfVxuICAgIH0sXG4gICAgYXNrUHJvdmlkZXIsXG4gICAgYXNrUHJvdmlkZXJUb29sczogYXNrUHJvdmlkZXJXaXRoVG9vbHMsXG4gICAgcmVjb3JkVXNhZ2U6IGFzeW5jIChwcm92aWRlciwgbW9kZWwsIHVzYWdlLCBsYXRlbmN5TXMpID0+IHtcbiAgICAgIGNvbnN0IHN1cGFiYXNlVXJsID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfVVJMXCIpID8/IFwiXCI7XG4gICAgICBjb25zdCBzZXJ2aWNlS2V5ID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfU0VSVklDRV9ST0xFX0tFWVwiKSA/PyBcIlwiO1xuICAgICAgaWYgKCFzdXBhYmFzZVVybCB8fCAhc2VydmljZUtleSkgcmV0dXJuO1xuICAgICAgY29uc3Qgc3VwYWJhc2UgPSBjcmVhdGVDbGllbnQoc3VwYWJhc2VVcmwsIHNlcnZpY2VLZXksIHtcbiAgICAgICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcbiAgICAgIH0pO1xuICAgICAgY29uc3QgeyBlcnJvciB9ID0gYXdhaXQgc3VwYWJhc2UucnBjKFwicmVjb3JkX2Fzc2lzdGFudF9wcm92aWRlcl91c2FnZVwiLCB7XG4gICAgICAgIHBfcHJvdmlkZXI6IHByb3ZpZGVyLFxuICAgICAgICBwX21vZGVsOiBtb2RlbCxcbiAgICAgICAgcF9wcm9tcHRfdG9rZW5zOiB1c2FnZT8ucHJvbXB0VG9rZW5zID8/IG51bGwsXG4gICAgICAgIHBfY29tcGxldGlvbl90b2tlbnM6IHVzYWdlPy5jb21wbGV0aW9uVG9rZW5zID8/IG51bGwsXG4gICAgICAgIHBfdG90YWxfdG9rZW5zOiB1c2FnZT8udG90YWxUb2tlbnMgPz8gbnVsbCxcbiAgICAgIH0pO1xuICAgICAgaWYgKGVycm9yKSB0aHJvdyBlcnJvcjtcbiAgICAgIGlmIChsYXRlbmN5TXMgIT09IHVuZGVmaW5lZCkge1xuICAgICAgICAvLyBPbGRlciBkYXRhYmFzZXMgbWF5IG5vdCBoYXZlIHRoZSBhZGRpdGl2ZSBsYXRlbmN5IFJQQyB5ZXQuIFVzYWdlXG4gICAgICAgIC8vIHJlY29yZGluZyBhbmQgdGhlIGFzc2lzdGFudCBhbnN3ZXIgcmVtYWluIGF2YWlsYWJsZSBkdXJpbmcgcm9sbG91dC5cbiAgICAgICAgYXdhaXQgc3VwYWJhc2UucnBjKFwicmVjb3JkX2Fzc2lzdGFudF9wcm92aWRlcl9sYXRlbmN5XCIsIHtcbiAgICAgICAgICBwX3Byb3ZpZGVyOiBwcm92aWRlcixcbiAgICAgICAgICBwX21vZGVsOiBtb2RlbCxcbiAgICAgICAgICBwX2xhdGVuY3lfbXM6IGxhdGVuY3lNcyxcbiAgICAgICAgfSk7XG4gICAgICB9XG4gICAgfSxcbiAgICByZWNvcmRQcm92aWRlclJlcXVlc3Q6IGFzeW5jIChlbnRyeSkgPT4ge1xuICAgICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9VUkxcIikgPz8gXCJcIjtcbiAgICAgIGNvbnN0IHNlcnZpY2VLZXkgPSBEZW5vLmVudi5nZXQoXCJTVVBBQkFTRV9TRVJWSUNFX1JPTEVfS0VZXCIpID8/IFwiXCI7XG4gICAgICBpZiAoIXN1cGFiYXNlVXJsIHx8ICFzZXJ2aWNlS2V5KSByZXR1cm47XG4gICAgICBjb25zdCBzdXBhYmFzZSA9IGNyZWF0ZUNsaWVudChzdXBhYmFzZVVybCwgc2VydmljZUtleSwge1xuICAgICAgICBhdXRoOiB7IHBlcnNpc3RTZXNzaW9uOiBmYWxzZSB9LFxuICAgICAgfSk7XG4gICAgICBhd2FpdCBzdXBhYmFzZS5ycGMoXCJhZG1pbl9haV9yZWNvcmRfcHJvdmlkZXJfcmVxdWVzdFwiLCB7XG4gICAgICAgIHBfY29ycmVsYXRpb25faWQ6IGVudHJ5LmNvcnJlbGF0aW9uSWQgPz8gbnVsbCxcbiAgICAgICAgcF9wcm92aWRlcjogZW50cnkucHJvdmlkZXIsXG4gICAgICAgIHBfbW9kZWw6IGVudHJ5Lm1vZGVsLFxuICAgICAgICBwX291dGNvbWU6IGVudHJ5Lm91dGNvbWUsXG4gICAgICAgIHBfbGF0ZW5jeV9tczogZW50cnkubGF0ZW5jeU1zID8/IG51bGwsXG4gICAgICAgIHBfcHJvbXB0X3Rva2VuczogZW50cnkucHJvbXB0VG9rZW5zID8/IG51bGwsXG4gICAgICAgIHBfY29tcGxldGlvbl90b2tlbnM6IGVudHJ5LmNvbXBsZXRpb25Ub2tlbnMgPz8gbnVsbCxcbiAgICAgICAgcF9yZXBvcnRlZF9jb3N0X3VzZDogZW50cnkucmVwb3J0ZWRDb3N0VXNkID8/IG51bGwsXG4gICAgICAgIHBfcnVudGltZV92ZXJzaW9uOiBlbnRyeS5ydW50aW1lVmVyc2lvbixcbiAgICAgIH0pO1xuICAgIH0sXG4gICAgc2VhcmNoV2ViOiAobWVzc2FnZXMsIHNlbGVjdGVkUHJvdmlkZXIpID0+XG4gICAgICBzZWFyY2hHZW1pbmlXZWIoKG5hbWUpID0+IERlbm8uZW52LmdldChuYW1lKSwgbWVzc2FnZXMsIHNlbGVjdGVkUHJvdmlkZXIpLFxuICAgIHJlY2FsbDogYXN5bmMgKHF1ZXN0aW9uS2V5KSA9PiB7XG4gICAgICBjb25zdCBzdXBhYmFzZVVybCA9IERlbm8uZW52LmdldChcIlNVUEFCQVNFX1VSTFwiKSA/PyBcIlwiO1xuICAgICAgY29uc3Qgc2VydmljZUtleSA9IERlbm8uZW52LmdldChcIlNVUEFCQVNFX1NFUlZJQ0VfUk9MRV9LRVlcIikgPz8gXCJcIjtcbiAgICAgIGlmICghc3VwYWJhc2VVcmwgfHwgIXNlcnZpY2VLZXkpIHJldHVybiBudWxsO1xuICAgICAgY29uc3Qgc3VwYWJhc2UgPSBjcmVhdGVDbGllbnQoc3VwYWJhc2VVcmwsIHNlcnZpY2VLZXksIHtcbiAgICAgICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcbiAgICAgIH0pO1xuICAgICAgY29uc3QgeyBkYXRhLCBlcnJvciB9ID0gYXdhaXQgc3VwYWJhc2UucnBjKFwicmVjYWxsX2xlYXJuZWRfYW5zd2VyXCIsIHtcbiAgICAgICAgcF9xdWVzdGlvbl9rZXk6IHF1ZXN0aW9uS2V5LFxuICAgICAgfSk7XG4gICAgICBpZiAoZXJyb3IpIHJldHVybiBudWxsO1xuICAgICAgY29uc3Qgcm93cyA9IEFycmF5LmlzQXJyYXkoZGF0YSkgPyBkYXRhIDogW107XG4gICAgICBjb25zdCByb3cgPSByb3dzWzBdIGFzIGFueTtcbiAgICAgIGlmICghcm93IHx8IHR5cGVvZiByb3cuYW5zd2VyICE9PSBcInN0cmluZ1wiIHx8IHJvdy5hbnN3ZXIudHJpbSgpID09PSBcIlwiKSB7XG4gICAgICAgIHJldHVybiBudWxsO1xuICAgICAgfVxuICAgICAgcmV0dXJuIHtcbiAgICAgICAgYW5zd2VyOiByb3cuYW5zd2VyLFxuICAgICAgICBwcm92aWRlcjogcm93LnByb3ZpZGVyID8/IG51bGwsXG4gICAgICAgIHRvcGljOiByb3cudG9waWMgPz8gbnVsbCxcbiAgICAgICAgc2NvcmU6IHJvdy5zY29yZSA/PyBudWxsLFxuICAgICAgfTtcbiAgICB9LFxuICAgIHJlbWVtYmVyOiBhc3luYyAoXG4gICAgICB7IHF1ZXN0aW9uS2V5LCBxdWVzdGlvblRleHQsIGFuc3dlciwgcHJvdmlkZXIsIHRvcGljIH0sXG4gICAgKSA9PiB7XG4gICAgICBjb25zdCBzdXBhYmFzZVVybCA9IERlbm8uZW52LmdldChcIlNVUEFCQVNFX1VSTFwiKSA/PyBcIlwiO1xuICAgICAgY29uc3Qgc2VydmljZUtleSA9IERlbm8uZW52LmdldChcIlNVUEFCQVNFX1NFUlZJQ0VfUk9MRV9LRVlcIikgPz8gXCJcIjtcbiAgICAgIGlmICghc3VwYWJhc2VVcmwgfHwgIXNlcnZpY2VLZXkpIHJldHVybjtcbiAgICAgIGNvbnN0IHN1cGFiYXNlID0gY3JlYXRlQ2xpZW50KHN1cGFiYXNlVXJsLCBzZXJ2aWNlS2V5LCB7XG4gICAgICAgIGF1dGg6IHsgcGVyc2lzdFNlc3Npb246IGZhbHNlIH0sXG4gICAgICB9KTtcbiAgICAgIGF3YWl0IHN1cGFiYXNlLnJwYyhcInJlbWVtYmVyX2Fuc3dlclwiLCB7XG4gICAgICAgIHBfcXVlc3Rpb25fa2V5OiBxdWVzdGlvbktleSxcbiAgICAgICAgcF9xdWVzdGlvbl90ZXh0OiBxdWVzdGlvblRleHQsXG4gICAgICAgIHBfYW5zd2VyOiBhbnN3ZXIsXG4gICAgICAgIHBfcHJvdmlkZXI6IHByb3ZpZGVyID8/IG51bGwsXG4gICAgICAgIHBfdG9waWM6IHRvcGljID8/IFwibGVhcm5lZFwiLFxuICAgICAgfSk7XG4gICAgfSxcbiAgICByZWNvcmRLbm93bGVkZ2VHYXA6IGFzeW5jICh7IHF1ZXN0aW9uLCBsb2NhbGUsIHRvcGljLCBjdXN0b21lcklkIH0pID0+IHtcbiAgICAgIGNvbnN0IHN1cGFiYXNlVXJsID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfVVJMXCIpID8/IFwiXCI7XG4gICAgICBjb25zdCBzZXJ2aWNlS2V5ID0gRGVuby5lbnYuZ2V0KFwiU1VQQUJBU0VfU0VSVklDRV9ST0xFX0tFWVwiKSA/PyBcIlwiO1xuICAgICAgaWYgKCFzdXBhYmFzZVVybCB8fCAhc2VydmljZUtleSkgcmV0dXJuO1xuICAgICAgY29uc3Qgc3VwYWJhc2UgPSBjcmVhdGVDbGllbnQoc3VwYWJhc2VVcmwsIHNlcnZpY2VLZXksIHtcbiAgICAgICAgYXV0aDogeyBwZXJzaXN0U2Vzc2lvbjogZmFsc2UgfSxcbiAgICAgIH0pO1xuICAgICAgY29uc3QgY29uc2VudCA9IGF3YWl0IHN1cGFiYXNlLnJwYyhcImFzc2lzdGFudF9nZXRfY29uc2VudFwiLCB7XG4gICAgICAgIHBfY3VzdG9tZXI6IGN1c3RvbWVySWQsXG4gICAgICB9KTtcbiAgICAgIGNvbnN0IGNvbnNlbnRSb3dzID0gQXJyYXkuaXNBcnJheShjb25zZW50LmRhdGEpID8gY29uc2VudC5kYXRhIDogW107XG4gICAgICBpZiAoY29uc2VudC5lcnJvciB8fCBjb25zZW50Um93c1swXT8ubWVtb3J5X2VuYWJsZWQgIT09IHRydWUpIHJldHVybjtcbiAgICAgIGF3YWl0IHN1cGFiYXNlLnJwYyhcImFzc2lzdGFudF9yZWNvcmRfa25vd2xlZGdlX2dhcFwiLCB7XG4gICAgICAgIHBfcXVlc3Rpb246IHF1ZXN0aW9uLFxuICAgICAgICBwX2xvY2FsZTogbG9jYWxlLFxuICAgICAgICBwX3RvcGljOiB0b3BpYyxcbiAgICAgIH0pO1xuICAgIH0sXG4gICAgbG9nOiAoZW50cnk6IERpYWdub3N0aWMpID0+IHtcbiAgICAgIC8vIFN0cnVjdHVyZWQgYW5kIGZyZWUgb2YgYW55dGhpbmcgdGhhdCBpZGVudGlmaWVzIGEgY2FsbGVyOiBubyBhZGRyZXNzLFxuICAgICAgLy8gbm8gdG9rZW4sIG5vIGtleSwgbm8gbWVzc2FnZSBjb250ZW50LlxuICAgICAgY29uc29sZS5sb2coSlNPTi5zdHJpbmdpZnkoZW50cnkpKTtcbiAgICB9LFxuICAgIHF1b3RhVGltZW91dE1zOiBRVU9UQV9USU1FT1VUX01TLFxuICB9O1xufVxuXG4vKiogQSBjaGF0IGJ1YmJsZSBjYW4gbmFtZSB0aHJlZSBzb3VyY2VzOyBhIHRlcm1pbmFsIGNhbiByZWFkIGZpdmUuICovXG5jb25zdCBNQVhfV0VCX1NPVVJDRVMgPSA1O1xuXG4vKipcbiAqIEdvb2dsZSBTZWFyY2ggZ3JvdW5kaW5nLCB0aHJvdWdoIEdlbWluaSdzIG93biBlbmRwb2ludC5cbiAqXG4gKiBUaGUgT3BlbkFJLWNvbXBhdGlibGUgY2hhaW4gY2Fubm90IHNlYXJjaDogdGhvc2UgZW5kcG9pbnRzIGFuc3dlciBmcm9tIHRoZVxuICogcHJvbXB0IGFsb25lLiBHZW1pbmkncyBuYXRpdmUgYGdlbmVyYXRlQ29udGVudGAgdGFrZXMgYSBgZ29vZ2xlX3NlYXJjaGAgdG9vbFxuICogYW5kLCBtb3JlIGltcG9ydGFudGx5IGZvciB0aGlzIGFwcCwgaGFuZHMgYmFjayB0aGUgcGFnZXMgaXQgYWN0dWFsbHkgcmVhZFxuICogKGBncm91bmRpbmdDaHVua3NgKS4gVGhhdCBpcyB0aGUgZGlmZmVyZW5jZSBiZXR3ZWVuIGEgY2l0YXRpb24gYW5kIGEgbGluayB0aGVcbiAqIG1vZGVsIG1hZGUgdXAg4oCUIHRoZSBhcHAgb25seSBldmVyIHNob3dzIHdoYXQgdGhlIHByb3ZpZGVyIHJldHVybmVkIGhlcmUuXG4gKlxuICogUmVhZGluZyB0aGUgd2ViIGlzIG5vdCB0cmFpbmluZyBvbiBpdDogbm90aGluZyBmb3VuZCBoZXJlIGlzIHdyaXR0ZW4gdG8gdGhlXG4gKiBsZWFybmVkIGFuc3dlcnMsIGFuZCB0aGUgcmVwbHkgZ29lcyBvdXQgd2l0aCBpdHMgc291cmNlcyBhdHRhY2hlZC5cbiAqL1xuZXhwb3J0IGZ1bmN0aW9uIHRvR2VtaW5pUmVxdWVzdChtZXNzYWdlczogTWVzc2FnZVtdKTogUmVjb3JkPHN0cmluZywgdW5rbm93bj4ge1xuICBjb25zdCBzeXN0ZW0gPSBtZXNzYWdlc1xuICAgIC5maWx0ZXIoKG1lc3NhZ2UpID0+IG1lc3NhZ2Uucm9sZSA9PT0gXCJzeXN0ZW1cIilcbiAgICAubWFwKChtZXNzYWdlKSA9PiBtZXNzYWdlLmNvbnRlbnQpXG4gICAgLmpvaW4oXCJcXG5cIik7XG4gIGNvbnN0IGNvbnRlbnRzID0gbWVzc2FnZXNcbiAgICAuZmlsdGVyKChtZXNzYWdlKSA9PiBtZXNzYWdlLnJvbGUgIT09IFwic3lzdGVtXCIpXG4gICAgLm1hcCgobWVzc2FnZSkgPT4gKHtcbiAgICAgIHJvbGU6IG1lc3NhZ2Uucm9sZSA9PT0gXCJhc3Npc3RhbnRcIiA/IFwibW9kZWxcIiA6IFwidXNlclwiLFxuICAgICAgcGFydHM6IFt7IHRleHQ6IG1lc3NhZ2UuY29udGVudCB9XSxcbiAgICB9KSk7XG4gIGNvbnN0IGJvZHk6IFJlY29yZDxzdHJpbmcsIHVua25vd24+ID0ge1xuICAgIGNvbnRlbnRzLFxuICAgIHRvb2xzOiBbeyBnb29nbGVfc2VhcmNoOiB7fSB9XSxcbiAgICBnZW5lcmF0aW9uQ29uZmlnOiB7IHRlbXBlcmF0dXJlOiAwLjMsIG1heE91dHB1dFRva2VuczogNTAwIH0sXG4gIH07XG4gIGlmIChzeXN0ZW0pIGJvZHkuc3lzdGVtSW5zdHJ1Y3Rpb24gPSB7IHBhcnRzOiBbeyB0ZXh0OiBzeXN0ZW0gfV0gfTtcbiAgcmV0dXJuIGJvZHk7XG59XG5cbi8qKiBUaGUgcGFnZXMgR2VtaW5pIHNheXMgaXQgcmVhZCwgaW4gdGhlIHNoYXBlIHRoZSBhcHAgcGFyc2VzLiAqL1xuZXhwb3J0IGZ1bmN0aW9uIHdlYlNvdXJjZXNGcm9tKGpzb246IHVua25vd24pOiBXZWJTb3VyY2VbXSB7XG4gIGNvbnN0IGNhbmRpZGF0ZSA9IChqc29uIGFzIGFueSk/LmNhbmRpZGF0ZXM/LlswXTtcbiAgY29uc3QgY2h1bmtzID0gY2FuZGlkYXRlPy5ncm91bmRpbmdNZXRhZGF0YT8uZ3JvdW5kaW5nQ2h1bmtzO1xuICBpZiAoIUFycmF5LmlzQXJyYXkoY2h1bmtzKSkgcmV0dXJuIFtdO1xuICBjb25zdCBzZWVuID0gbmV3IFNldDxzdHJpbmc+KCk7XG4gIGNvbnN0IHNvdXJjZXM6IFdlYlNvdXJjZVtdID0gW107XG4gIGZvciAoY29uc3QgY2h1bmsgb2YgY2h1bmtzKSB7XG4gICAgY29uc3QgdXJpID0gdHlwZW9mIGNodW5rPy53ZWI/LnVyaSA9PT0gXCJzdHJpbmdcIiA/IGNodW5rLndlYi51cmkudHJpbSgpIDogXCJcIjtcbiAgICBpZiAoIXVyaSB8fCAhL15odHRwcz86XFwvXFwvL2kudGVzdCh1cmkpKSBjb250aW51ZTtcbiAgICBpZiAoc2Vlbi5oYXModXJpKSkgY29udGludWU7XG4gICAgc2Vlbi5hZGQodXJpKTtcbiAgICBjb25zdCB0aXRsZSA9IHR5cGVvZiBjaHVuaz8ud2ViPy50aXRsZSA9PT0gXCJzdHJpbmdcIiAmJlxuICAgICAgICBjaHVuay53ZWIudGl0bGUudHJpbSgpICE9PSBcIlwiXG4gICAgICA/IGNodW5rLndlYi50aXRsZS50cmltKClcbiAgICAgIDogdXJpO1xuICAgIHNvdXJjZXMucHVzaCh7XG4gICAgICBzb3VyY2VfdHlwZTogXCJ3ZWJcIixcbiAgICAgIHNvdXJjZV9pZDogdXJpLFxuICAgICAgdGl0bGUsXG4gICAgICBib2R5OiBcIlwiLFxuICAgICAgc2NvcmU6IDEsXG4gICAgICB1cmksXG4gICAgfSk7XG4gICAgaWYgKHNvdXJjZXMubGVuZ3RoID49IE1BWF9XRUJfU09VUkNFUykgYnJlYWs7XG4gIH1cbiAgcmV0dXJuIHNvdXJjZXM7XG59XG5cbmFzeW5jIGZ1bmN0aW9uIHNlYXJjaEdlbWluaVdlYihcbiAgZW52OiAobmFtZTogc3RyaW5nKSA9PiBzdHJpbmcgfCB1bmRlZmluZWQsXG4gIG1lc3NhZ2VzOiBNZXNzYWdlW10sXG4gIHNlbGVjdGVkUHJvdmlkZXI/OiBQcm92aWRlciB8IG51bGwsXG4pOiBQcm9taXNlPFdlYkFuc3dlcj4ge1xuICBpZiAoXG4gICAgc2VsZWN0ZWRQcm92aWRlciA9PT0gbnVsbCB8fFxuICAgIChzZWxlY3RlZFByb3ZpZGVyICYmIHNlbGVjdGVkUHJvdmlkZXIubmFtZSAhPT0gXCJnZW1pbmlcIilcbiAgKSB7XG4gICAgcmV0dXJuIHtcbiAgICAgIGVycm9yOiBcInNlbGVjdGVkIGN1c3RvbWVyIHByb3ZpZGVyIGRvZXMgbm90IHN1cHBvcnQgR2VtaW5pIHNlYXJjaFwiLFxuICAgICAgbm90Q29uZmlndXJlZDogdHJ1ZSxcbiAgICB9O1xuICB9XG4gIGNvbnN0IGFwaUtleSA9IHNlbGVjdGVkUHJvdmlkZXI/LmFwaUtleSA/PyBlbnZPckVtcHR5KGVudiwgXCJHRU1JTklfQVBJX0tFWVwiKTtcbiAgaWYgKCFhcGlLZXkpIHtcbiAgICByZXR1cm4geyBlcnJvcjogXCJubyBzZWFyY2ggcHJvdmlkZXIgY29uZmlndXJlZFwiLCBub3RDb25maWd1cmVkOiB0cnVlIH07XG4gIH1cbiAgLy8gQSBjaGFubmVsLXNlbGVjdGVkIGtleSBhbHNvIHN1cHBsaWVzIGl0cyBHZW1pbmkgbW9kZWw7IG5ldmVyIHN1YnN0aXR1dGUgYVxuICAvLyBkaWZmZXJlbnQgZW52aXJvbm1lbnQga2V5IHdoZW4gdGhlIGN1c3RvbWVyIGV4cGxpY2l0bHkgc2VsZWN0ZWQgb25lLlxuICBjb25zdCBtb2RlbCA9IChzZWxlY3RlZFByb3ZpZGVyPy5tb2RlbCA/PyBlbnZPckVtcHR5KGVudiwgXCJHRU1JTklfTU9ERUxcIikpIHx8XG4gICAgXCJnZW1pbmktMy44LWZsYXNoXCI7XG5cbiAgY29uc3QgY29udHJvbGxlciA9IG5ldyBBYm9ydENvbnRyb2xsZXIoKTtcbiAgY29uc3QgdGltZW91dCA9IHNldFRpbWVvdXQoKCkgPT4gY29udHJvbGxlci5hYm9ydCgpLCBSRVFVRVNUX1RJTUVPVVRfTVMpO1xuICB0cnkge1xuICAgIGNvbnN0IHJlc3BvbnNlID0gYXdhaXQgZmV0Y2goXG4gICAgICBgaHR0cHM6Ly9nZW5lcmF0aXZlbGFuZ3VhZ2UuZ29vZ2xlYXBpcy5jb20vdjFiZXRhL21vZGVscy8ke21vZGVsfTpnZW5lcmF0ZUNvbnRlbnRgLFxuICAgICAge1xuICAgICAgICBtZXRob2Q6IFwiUE9TVFwiLFxuICAgICAgICAvLyBUaGUga2V5IHRyYXZlbHMgaW4gYSBoZWFkZXIsIG5ldmVyIGluIHRoZSBVUkw6IGFuIGFkZHJlc3MgZW5kcyB1cCBpblxuICAgICAgICAvLyBsb2dzIGFuZCBwcm94aWVzLCBhIGhlYWRlciBkb2VzIG5vdC5cbiAgICAgICAgaGVhZGVyczoge1xuICAgICAgICAgIFwiQ29udGVudC1UeXBlXCI6IFwiYXBwbGljYXRpb24vanNvblwiLFxuICAgICAgICAgIFwieC1nb29nLWFwaS1rZXlcIjogYXBpS2V5LFxuICAgICAgICB9LFxuICAgICAgICBib2R5OiBKU09OLnN0cmluZ2lmeSh0b0dlbWluaVJlcXVlc3QobWVzc2FnZXMpKSxcbiAgICAgICAgc2lnbmFsOiBjb250cm9sbGVyLnNpZ25hbCxcbiAgICAgIH0sXG4gICAgKTtcbiAgICBjb25zdCB0ZXh0ID0gYXdhaXQgcmVzcG9uc2UudGV4dCgpO1xuICAgIGlmICghcmVzcG9uc2Uub2spIHtcbiAgICAgIHJldHVybiB7IGVycm9yOiBgc2VhcmNoIGZhaWxlZCB3aXRoICR7cmVzcG9uc2Uuc3RhdHVzfWAgfTtcbiAgICB9XG4gICAgbGV0IGpzb246IHVua25vd24gPSBudWxsO1xuICAgIHRyeSB7XG4gICAgICBqc29uID0gdGV4dCA/IEpTT04ucGFyc2UodGV4dCkgOiBudWxsO1xuICAgIH0gY2F0Y2gge1xuICAgICAgcmV0dXJuIHsgZXJyb3I6IFwic2VhcmNoIHJldHVybmVkIHVucmVhZGFibGUgdGV4dFwiIH07XG4gICAgfVxuICAgIGNvbnN0IHBhcnRzID0gKGpzb24gYXMgYW55KT8uY2FuZGlkYXRlcz8uWzBdPy5jb250ZW50Py5wYXJ0cztcbiAgICBjb25zdCByZXBseSA9IEFycmF5LmlzQXJyYXkocGFydHMpXG4gICAgICA/IHBhcnRzXG4gICAgICAgIC5tYXAoKHBhcnQ6IGFueSkgPT4gKHR5cGVvZiBwYXJ0Py50ZXh0ID09PSBcInN0cmluZ1wiID8gcGFydC50ZXh0IDogXCJcIikpXG4gICAgICAgIC5qb2luKFwiXCIpXG4gICAgICAgIC50cmltKClcbiAgICAgIDogXCJcIjtcbiAgICBpZiAoIXJlcGx5KSByZXR1cm4geyBlcnJvcjogXCJzZWFyY2ggcmV0dXJuZWQgYW4gZW1wdHkgcmVwbHlcIiB9O1xuICAgIGNvbnN0IG1ldGFkYXRhID0gKGpzb24gYXMgYW55KT8udXNhZ2VNZXRhZGF0YTtcbiAgICBjb25zdCB1c2FnZVZhbHVlID0gKHZhbHVlOiB1bmtub3duKTogbnVtYmVyIHwgdW5kZWZpbmVkID0+XG4gICAgICB0eXBlb2YgdmFsdWUgPT09IFwibnVtYmVyXCIgJiYgTnVtYmVyLmlzRmluaXRlKHZhbHVlKSAmJiB2YWx1ZSA+PSAwXG4gICAgICAgID8gTWF0aC5mbG9vcih2YWx1ZSlcbiAgICAgICAgOiB1bmRlZmluZWQ7XG4gICAgY29uc3QgdXNhZ2U6IFByb3ZpZGVyVXNhZ2UgPSB7XG4gICAgICBwcm9tcHRUb2tlbnM6IHVzYWdlVmFsdWUobWV0YWRhdGE/LnByb21wdFRva2VuQ291bnQpLFxuICAgICAgY29tcGxldGlvblRva2VuczogdXNhZ2VWYWx1ZShtZXRhZGF0YT8uY2FuZGlkYXRlc1Rva2VuQ291bnQpLFxuICAgICAgdG90YWxUb2tlbnM6IHVzYWdlVmFsdWUobWV0YWRhdGE/LnRvdGFsVG9rZW5Db3VudCksXG4gICAgfTtcbiAgICByZXR1cm4ge1xuICAgICAgdGV4dDogcmVwbHksXG4gICAgICBzb3VyY2VzOiB3ZWJTb3VyY2VzRnJvbShqc29uKSxcbiAgICAgIC4uLihPYmplY3QudmFsdWVzKHVzYWdlKS5zb21lKCh2YWx1ZSkgPT4gdmFsdWUgIT09IHVuZGVmaW5lZClcbiAgICAgICAgPyB7IHVzYWdlIH1cbiAgICAgICAgOiB7fSksXG4gICAgfTtcbiAgfSBjYXRjaCAoZXJyb3IpIHtcbiAgICBjb25zdCBhYm9ydGVkID0gU3RyaW5nKGVycm9yKS5pbmNsdWRlcyhcIkFib3J0RXJyb3JcIik7XG4gICAgcmV0dXJuIHtcbiAgICAgIGVycm9yOiBhYm9ydGVkID8gXCJzZWFyY2ggdGltZWQgb3V0XCIgOiBcInNlYXJjaCBjb3VsZCBub3QgYmUgcmVhY2hlZFwiLFxuICAgIH07XG4gIH0gZmluYWxseSB7XG4gICAgY2xlYXJUaW1lb3V0KHRpbWVvdXQpO1xuICB9XG59XG5cbmNsYXNzIFF1b3RhVGltZW91dCBleHRlbmRzIEVycm9yIHt9XG4vKipcbiAqIENvdW50cyBvbmUgcXVlc3Rpb24gYWdhaW5zdCB0aGUgY2FsbGVyJ3Mgd2luZG93LlxuICpcbiAqIFRoZSBhbnN3ZXIgaXMgb25lIG9mIHRocmVlIHRoaW5ncywgYW5kIFwidW5hdmFpbGFibGVcIiBpcyBuZXZlciBzaWxlbnRseVxuICogdHVybmVkIGludG8gXCJhbGxvd2VkXCI6XG4gKiAgICogYWxsb3cgICAgICAtIHRoZSBjYWxsZXIgaXMgaW5zaWRlIHRoZSBsaW1pdCxcbiAqICAgKiBkZW55ICAgICAgIC0gdGhlIGNhbGxlciBpcyBvdmVyIHRoZSBsaW1pdCBmb3IgdGhpcyB3aW5kb3csXG4gKiAgICogdW5hdmFpbGFibGUgLSB0aGUgY291bnRlciBjb3VsZCBub3QgYmUgcmVhY2hlZCBvciBkaWQgbm90IGFuc3dlciBpbiBhXG4gKiAgICAgICAgICAgICAgICAgIHNoYXBlIHRoaXMgZnVuY3Rpb24gdW5kZXJzdGFuZHMuXG4gKi9cbmV4cG9ydCBhc3luYyBmdW5jdGlvbiBjb25zdW1lUXVvdGEoXG4gIGRlcHM6IEFzc2lzdGFudERlcHMsXG4gIGlkZW50aXR5OiBDYWxsZXJJZGVudGl0eSxcbik6IFByb21pc2U8UXVvdGFSZXN1bHQ+IHtcbiAgaWYgKGlkZW50aXR5LmtpbmQgPT09IFwidW5pZGVudGlmaWVkXCIgfHwgIWlkZW50aXR5LmtleSkge1xuICAgIHJldHVybiB7IGtpbmQ6IFwidW5hdmFpbGFibGVcIiwgcmVhc29uOiBcInVuaWRlbnRpZmllZF9jYWxsZXJcIiB9O1xuICB9XG5cbiAgY29uc3QgbGltaXQgPSBsaW1pdEZvcihpZGVudGl0eSk7XG5cbiAgY29uc3Qgc3VwYWJhc2VVcmwgPSBlbnZPckVtcHR5KGRlcHMuZW52LCBcIlNVUEFCQVNFX1VSTFwiKTtcbiAgY29uc3Qgc2VydmljZUtleSA9IGVudk9yRW1wdHkoZGVwcy5lbnYsIFwiU1VQQUJBU0VfU0VSVklDRV9ST0xFX0tFWVwiKTtcbiAgaWYgKCFzdXBhYmFzZVVybCB8fCAhc2VydmljZUtleSkge1xuICAgIHJldHVybiB7IGtpbmQ6IFwidW5hdmFpbGFibGVcIiwgcmVhc29uOiBcIm1pc3NpbmdfZW52XCIgfTtcbiAgfVxuXG4gIGxldCBvdXRjb21lOiBScGNPdXRjb21lO1xuICB0cnkge1xuICAgIG91dGNvbWUgPSBhd2FpdCB3aXRoVGltZW91dChcbiAgICAgIGRlcHMucnBjKHtcbiAgICAgICAgYnVja2V0S2V5OiBpZGVudGl0eS5rZXksXG4gICAgICAgIGxpbWl0LFxuICAgICAgICB3aW5kb3dTZWNvbmRzOiBSQVRFX0xJTUlUX1dJTkRPV19TRUNPTkRTLFxuICAgICAgfSksXG4gICAgICBkZXBzLnF1b3RhVGltZW91dE1zLFxuICAgICk7XG4gIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgaWYgKGVycm9yIGluc3RhbmNlb2YgUXVvdGFUaW1lb3V0KSB7XG4gICAgICByZXR1cm4geyBraW5kOiBcInVuYXZhaWxhYmxlXCIsIHJlYXNvbjogXCJycGNfdGltZW91dFwiIH07XG4gICAgfVxuICAgIHJldHVybiB7IGtpbmQ6IFwidW5hdmFpbGFibGVcIiwgcmVhc29uOiBcInJwY19lcnJvclwiIH07XG4gIH1cblxuICBpZiAob3V0Y29tZS5lcnJvcikge1xuICAgIGNvbnN0IGNvZGUgPSBvdXRjb21lLmVycm9yLmNvZGUgPz8gXCJcIjtcbiAgICBjb25zdCByZWFzb246IFF1b3RhRmFpbHVyZVJlYXNvbiA9IGNvZGUgPT09IFwiNDI1MDFcIlxuICAgICAgPyBcInBlcm1pc3Npb25fZGVuaWVkXCJcbiAgICAgIDogXCJycGNfZXJyb3JcIjtcbiAgICByZXR1cm4geyBraW5kOiBcInVuYXZhaWxhYmxlXCIsIHJlYXNvbiB9O1xuICB9XG5cbiAgY29uc3Qgcm93cyA9IEFycmF5LmlzQXJyYXkob3V0Y29tZS5kYXRhKSA/IG91dGNvbWUuZGF0YSA6IFtdO1xuICBpZiAocm93cy5sZW5ndGggPT09IDApIHtcbiAgICByZXR1cm4geyBraW5kOiBcInVuYXZhaWxhYmxlXCIsIHJlYXNvbjogXCJtYWxmb3JtZWRfcmVzcG9uc2VcIiB9O1xuICB9XG4gIHJldHVybiBpbnRlcnByZXRRdW90YVJvdyhyb3dzWzBdLCBsaW1pdCk7XG59XG5cbmFzeW5jIGZ1bmN0aW9uIHdpdGhUaW1lb3V0PFQ+KHdvcms6IFByb21pc2U8VD4sIG1zOiBudW1iZXIpOiBQcm9taXNlPFQ+IHtcbiAgLy8gVGhlIHRpbWVyIGhhbmRsZSBpcyB0eXBlZCBmcm9tIHRoZSBydW50aW1lLCBzbyB0aGlzIGNvbXBpbGVzIHVuZGVyIGJvdGhcbiAgLy8gRGVubyBhbmQgYSBOb2RlIHR5cGUgZW52aXJvbm1lbnQuXG4gIGxldCB0aW1lcjogUmV0dXJuVHlwZTx0eXBlb2Ygc2V0VGltZW91dD4gfCB1bmRlZmluZWQ7XG4gIGNvbnN0IHRpbWVvdXQgPSBuZXcgUHJvbWlzZTxuZXZlcj4oKF9yZXNvbHZlLCByZWplY3QpID0+IHtcbiAgICB0aW1lciA9IHNldFRpbWVvdXQoKCkgPT4gcmVqZWN0KG5ldyBRdW90YVRpbWVvdXQoXCJxdW90YSB0aW1lb3V0XCIpKSwgbXMpO1xuICB9KTtcbiAgdHJ5IHtcbiAgICByZXR1cm4gYXdhaXQgUHJvbWlzZS5yYWNlKFt3b3JrLCB0aW1lb3V0XSk7XG4gIH0gZmluYWxseSB7XG4gICAgaWYgKHRpbWVyICE9PSB1bmRlZmluZWQpIGNsZWFyVGltZW91dCh0aW1lcik7XG4gIH1cbn1cblxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG4vLyBUaGUgaGFuZGxlclxuLy8gLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXG5cbmV4cG9ydCBmdW5jdGlvbiBoYW5kbGVSZXF1ZXN0KFxuICByZXE6IFJlcXVlc3QsXG4gIGRlcHM6IEFzc2lzdGFudERlcHMgPSBkZWZhdWx0RGVwcygpLFxuICByZXF1ZXN0Q29ycmVsYXRpb25JZDogc3RyaW5nID0gY3J5cHRvLnJhbmRvbVVVSUQoKSxcbik6IFByb21pc2U8UmVzcG9uc2U+IHtcbiAgcmV0dXJuIGhhbmRsZUNvcnJlbGF0ZWRSZXF1ZXN0KHJlcSwgZGVwcywgcmVxdWVzdENvcnJlbGF0aW9uSWQpO1xufVxuXG5hc3luYyBmdW5jdGlvbiBoYW5kbGVDb3JyZWxhdGVkUmVxdWVzdChcbiAgcmVxOiBSZXF1ZXN0LFxuICBkZXBzOiBBc3Npc3RhbnREZXBzLFxuICBjb3JyZWxhdGlvbklkOiBzdHJpbmcsXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGxldCByZXNwb25zZTogUmVzcG9uc2U7XG4gIHRyeSB7XG4gICAgcmVzcG9uc2UgPSBhd2FpdCBoYW5kbGVSZXF1ZXN0SW50ZXJuYWwocmVxLCBkZXBzLCBjb3JyZWxhdGlvbklkKTtcbiAgfSBjYXRjaCB7XG4gICAgdHJ5IHtcbiAgICAgIGRlcHMubG9nKHtcbiAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X3JlcXVlc3RfcmVqZWN0ZWRcIixcbiAgICAgICAgY29ycmVsYXRpb25JZCxcbiAgICAgICAgY2F0ZWdvcnk6IFwicmVxdWVzdFwiLFxuICAgICAgICBzdGF0dXM6IDUwMCxcbiAgICAgICAgcHJvdmlkZXJGYWlsdXJlOiBcImhhbmRsZXJfaW50ZXJuYWxfZXJyb3JcIixcbiAgICAgIH0pO1xuICAgIH0gY2F0Y2gge1xuICAgICAgLy8gTG9nZ2luZyBpcyBiZXN0LWVmZm9ydCBhbmQgbmV2ZXIgY2hhbmdlcyByZXF1ZXN0IGhhbmRsaW5nLlxuICAgIH1cbiAgICByZXNwb25zZSA9IGpzb25SZXNwb25zZSh7IGVycm9yQ29kZTogXCJoYW5kbGVyX2ludGVybmFsX2Vycm9yXCIgfSwgNTAwKTtcbiAgfVxuXG4gIGNvbnN0IGhlYWRlcnMgPSBuZXcgSGVhZGVycyhyZXNwb25zZS5oZWFkZXJzKTtcbiAgaGVhZGVycy5zZXQoXCJYLUNvcnJlbGF0aW9uLUlEXCIsIGNvcnJlbGF0aW9uSWQpO1xuICBjb25zdCBib2R5VGV4dCA9IGF3YWl0IHJlc3BvbnNlLnRleHQoKTtcbiAgbGV0IG91dHB1dEJvZHk6IHVua25vd247XG4gIHRyeSB7XG4gICAgb3V0cHV0Qm9keSA9IEpTT04ucGFyc2UoYm9keVRleHQpO1xuICB9IGNhdGNoIHtcbiAgICByZXR1cm4gbmV3IFJlc3BvbnNlKGJvZHlUZXh0LCB7IHN0YXR1czogcmVzcG9uc2Uuc3RhdHVzLCBoZWFkZXJzIH0pO1xuICB9XG5cbiAgaWYgKHJlc3BvbnNlLnN0YXR1cyA+PSA0MDApIHtcbiAgICBjb25zdCByZWNvcmQgPSBvdXRwdXRCb2R5ICYmIHR5cGVvZiBvdXRwdXRCb2R5ID09PSBcIm9iamVjdFwiICYmXG4gICAgICAgICFBcnJheS5pc0FycmF5KG91dHB1dEJvZHkpXG4gICAgICA/IG91dHB1dEJvZHkgYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj5cbiAgICAgIDoge307XG4gICAgY29uc3QgY29kZSA9IHNhZmVSZXF1ZXN0RXJyb3JDb2RlKHJlY29yZCwgcmVzcG9uc2Uuc3RhdHVzKTtcbiAgICBvdXRwdXRCb2R5ID0geyAuLi5yZWNvcmQsIGVycm9yQ29kZTogY29kZSwgY29ycmVsYXRpb25JZCB9O1xuICAgIHRyeSB7XG4gICAgICBkZXBzLmxvZyh7XG4gICAgICAgIGV2ZW50OiBcImFzc2lzdGFudF9yZXF1ZXN0X3JlamVjdGVkXCIsXG4gICAgICAgIGNvcnJlbGF0aW9uSWQsXG4gICAgICAgIGNhdGVnb3J5OiBcInJlcXVlc3RcIixcbiAgICAgICAgc3RhdHVzOiByZXNwb25zZS5zdGF0dXMsXG4gICAgICAgIHByb3ZpZGVyRmFpbHVyZTogY29kZSxcbiAgICAgIH0pO1xuICAgIH0gY2F0Y2gge1xuICAgICAgLy8gUmVqZWN0aW9uIHRlbGVtZXRyeSBpcyBjb250ZW50LWZyZWUgYW5kIGJlc3QtZWZmb3J0LlxuICAgIH1cbiAgfSBlbHNlIGlmIChcbiAgICBvdXRwdXRCb2R5ICYmIHR5cGVvZiBvdXRwdXRCb2R5ID09PSBcIm9iamVjdFwiICYmXG4gICAgIUFycmF5LmlzQXJyYXkob3V0cHV0Qm9keSkgJiZcbiAgICBcImNvcnJlbGF0aW9uSWRcIiBpbiBvdXRwdXRCb2R5XG4gICkge1xuICAgIG91dHB1dEJvZHkgPSB7IC4uLm91dHB1dEJvZHksIGNvcnJlbGF0aW9uSWQgfTtcbiAgfVxuICByZXR1cm4gbmV3IFJlc3BvbnNlKEpTT04uc3RyaW5naWZ5KG91dHB1dEJvZHkpLCB7XG4gICAgc3RhdHVzOiByZXNwb25zZS5zdGF0dXMsXG4gICAgaGVhZGVycyxcbiAgfSk7XG59XG5cbmZ1bmN0aW9uIHNhZmVSZXF1ZXN0RXJyb3JDb2RlKFxuICBib2R5OiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPixcbiAgc3RhdHVzOiBudW1iZXIsXG4pOiBzdHJpbmcge1xuICBjb25zdCBleGlzdGluZyA9IGJvZHkuZXJyb3JDb2RlO1xuICBpZiAodHlwZW9mIGV4aXN0aW5nID09PSBcInN0cmluZ1wiICYmIC9eW2Etel1bYS16MC05X117MSw3OX0kLy50ZXN0KGV4aXN0aW5nKSkge1xuICAgIHJldHVybiBleGlzdGluZztcbiAgfVxuICBjb25zdCBlcnJvciA9IHR5cGVvZiBib2R5LmVycm9yID09PSBcInN0cmluZ1wiID8gYm9keS5lcnJvciA6IFwiXCI7XG4gIGlmICgvXm1lc3NhZ2VzIG11c3QgYmUgYSBub24tZW1wdHkgYXJyYXkgb2YgYXQgbW9zdCBcXGQrJC8udGVzdChlcnJvcikpIHtcbiAgICByZXR1cm4gXCJpbnZhbGlkX21lc3NhZ2VzXCI7XG4gIH1cbiAgY29uc3Qga25vd246IFJlY29yZDxzdHJpbmcsIHN0cmluZz4gPSB7XG4gICAgXCJJbnZhbGlkIEpTT05cIjogXCJpbnZhbGlkX2pzb25cIixcbiAgICBcIk1ldGhvZCBub3QgYWxsb3dlZFwiOiBcIm1ldGhvZF9ub3RfYWxsb3dlZFwiLFxuICAgIFwiVW5hdXRob3JpemVkXCI6IFwiYXV0aGVudGljYXRpb25fcmVxdWlyZWRcIixcbiAgICBcIkludmFsaWQgbWVzc2FnZSBzaGFwZSBvciBzaXplXCI6IFwiaW52YWxpZF9tZXNzYWdlX3NoYXBlX29yX3NpemVcIixcbiAgICBcIlJlcXVlc3QgdG9vIGxhcmdlXCI6IFwicmVxdWVzdF90b29fbGFyZ2VcIixcbiAgICBcIkludmFsaWQgYWdlbnQgY29udGludWF0aW9uIGNvbnRleHRcIjogXCJpbnZhbGlkX2FnZW50X2NvbnRpbnVhdGlvbl9jb250ZXh0XCIsXG4gIH07XG4gIGlmIChrbm93bltlcnJvcl0pIHJldHVybiBrbm93bltlcnJvcl07XG4gIGlmICgvXlthLXpdW2EtejAtOV9dezEsNzl9JC8udGVzdChlcnJvcikpIHJldHVybiBlcnJvcjtcbiAgcmV0dXJuIHN0YXR1cyA9PT0gNDAwID8gXCJyZXF1ZXN0X3ZhbGlkYXRpb25fZmFpbGVkXCIgOiBcInJlcXVlc3RfcmVqZWN0ZWRcIjtcbn1cblxuYXN5bmMgZnVuY3Rpb24gaGFuZGxlUmVxdWVzdEludGVybmFsKFxuICByZXE6IFJlcXVlc3QsXG4gIGRlcHM6IEFzc2lzdGFudERlcHMsXG4gIHJlcXVlc3RDb3JyZWxhdGlvbklkOiBzdHJpbmcsXG4pOiBQcm9taXNlPFJlc3BvbnNlPiB7XG4gIGNvbnN0IHByb3ZpZGVyU3RhdHVzV3JpdGVzOiBQcm9taXNlPHZvaWQ+W10gPSBbXTtcbiAgY29uc3QgZnJlZU9ubHkgPSBkZXBzLmVudihcIkFJX0ZSRUVfT05MWVwiKT8udHJpbSgpLnRvTG93ZXJDYXNlKCkgPT09IFwidHJ1ZVwiO1xuICAvLyBBIGhlYWx0aCBjaGVjazogd2hpY2ggcHJvdmlkZXJzIGFyZSBjb25maWd1cmVkLCB3aXRob3V0IHRoZWlyIGtleXMuXG4gIGlmIChyZXEubWV0aG9kID09PSBcIkdFVFwiKSB7XG4gICAgY29uc3QgY29uZmlnID0gYXdhaXQgZGVwcy5sb2FkUnVudGltZUNvbmZpZz8uKCkgPz8gbnVsbDtcbiAgICBjb25zdCBjb25maWd1cmVkID0gcHJvdmlkZXJGcm9tQWRtaW5Db25maWcoY29uZmlnLCBcImN1c3RvbWVyXCIpO1xuICAgIGNvbnN0IHNlbGVjdGVkID0gY29uZmlnPy51c2VfY3VzdG9tZXJfa2V5ID09PSB0cnVlO1xuICAgIGNvbnN0IGNhbmRpZGF0ZXMgPSAhY29uZmlnIHx8IGNvbmZpZy5lbmFibGVkXG4gICAgICA/IHNlbGVjdGVkXG4gICAgICAgID8gY29uZmlndXJlZCA/IFtjb25maWd1cmVkXSA6IFtdXG4gICAgICAgIDogY29uZmlndXJlZFxuICAgICAgICA/IFtjb25maWd1cmVkXVxuICAgICAgICA6IGRlcHMucHJvdmlkZXJzKClcbiAgICAgIDogW107XG4gICAgY29uc3QgaGVhbHRoUHJvdmlkZXJzID0gZnJlZU9ubHlcbiAgICAgID8gZnJlZUluZmVyZW5jZVByb3ZpZGVycyhjYW5kaWRhdGVzLCBkZXBzLmVudilcbiAgICAgIDogY2FuZGlkYXRlcztcbiAgICBjb25zdCBwcm92aWRlcnMgPSBoZWFsdGhQcm92aWRlcnMubWFwKChwcm92aWRlcikgPT4gKHtcbiAgICAgIG5hbWU6IHByb3ZpZGVyLm5hbWUsXG4gICAgICBiYXNlVXJsOiBwcm92aWRlci5iYXNlVXJsLFxuICAgICAgbW9kZWw6IHByb3ZpZGVyLm1vZGVsLFxuICAgIH0pKTtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKFxuICAgICAgeyBvazogcHJvdmlkZXJzLmxlbmd0aCA+IDAsIHByb3ZpZGVycyB9LFxuICAgICAgcHJvdmlkZXJzLmxlbmd0aCA+IDAgPyAyMDAgOiA1MDMsXG4gICAgKTtcbiAgfVxuXG4gIGlmIChyZXEubWV0aG9kICE9PSBcIlBPU1RcIikge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBlcnJvcjogXCJNZXRob2Qgbm90IGFsbG93ZWRcIiB9LCA0MDUpO1xuICB9XG4gIGxldCBib2R5OiBhbnk7XG4gIHRyeSB7XG4gICAgYm9keSA9IGF3YWl0IHJlcS5qc29uKCk7XG4gIH0gY2F0Y2gge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBlcnJvcjogXCJJbnZhbGlkIEpTT05cIiB9LCA0MDApO1xuICB9XG5cbiAgaWYgKFxuICAgIGJvZHk/LmFjdGlvbiA9PT0gXCJ0ZXN0X3Byb3ZpZGVyX2tleVwiIHx8XG4gICAgYm9keT8uYWN0aW9uID09PSBcInRlc3RfYWRtaW5fdG9vbF9jYWxsaW5nXCJcbiAgKSB7XG4gICAgY29uc3QgdGVzdFVzZXIgPSBhd2FpdCBkZXBzLnJlc29sdmVVc2VyKHJlcSk7XG4gICAgaWYgKCF0ZXN0VXNlciB8fCAhYXdhaXQgZGVwcy5hdXRob3JpemVBZG1pblRlc3Q/LihyZXEpKSB7XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwiVW5hdXRob3JpemVkXCIgfSwgNDAxKTtcbiAgICB9XG4gICAgY29uc3QgdGVzdFF1b3RhID0gYXdhaXQgY29uc3VtZVF1b3RhKFxuICAgICAgZGVwcyxcbiAgICAgIGF3YWl0IGJ1aWxkQ2FsbGVySWRlbnRpdHkodGVzdFVzZXIuaWQsIHJlcSksXG4gICAgKTtcbiAgICBpZiAodGVzdFF1b3RhLmtpbmQgPT09IFwiZGVueVwiKSB7XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwicHJvdmlkZXJfdGVzdF9yYXRlX2xpbWl0ZWRcIiB9LCA0MjkpO1xuICAgIH1cbiAgICBpZiAodGVzdFF1b3RhLmtpbmQgPT09IFwidW5hdmFpbGFibGVcIikge1xuICAgICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcInByb3ZpZGVyX3Rlc3RfcXVvdGFfdW5hdmFpbGFibGVcIiB9LCA1MDMpO1xuICAgIH1cbiAgICBjb25zdCB0b29sVGVzdCA9IGJvZHkuYWN0aW9uID09PSBcInRlc3RfYWRtaW5fdG9vbF9jYWxsaW5nXCI7XG4gICAgY29uc3QgY2hhbm5lbCA9IHRvb2xUZXN0IHx8IGJvZHkuY2hhbm5lbCA9PT0gXCJhZG1pblwiID8gXCJhZG1pblwiIDogXCJjdXN0b21lclwiO1xuICAgIGNvbnN0IHNhdmVkQ29uZmlnID0gYXdhaXQgZGVwcy5sb2FkUnVudGltZUNvbmZpZz8uKCkgPz8gbnVsbDtcbiAgICBjb25zdCBwcm92aWRlck5hbWUgPSB0eXBlb2YgYm9keS5wcm92aWRlciA9PT0gXCJzdHJpbmdcIlxuICAgICAgPyBib2R5LnByb3ZpZGVyLnRyaW0oKS50b0xvd2VyQ2FzZSgpXG4gICAgICA6IChjaGFubmVsID09PSBcImFkbWluXCJcbiAgICAgICAgPyBzYXZlZENvbmZpZz8uYWRtaW5fcHJvdmlkZXIgPz8gc2F2ZWRDb25maWc/LnByb3ZpZGVyXG4gICAgICAgIDogc2F2ZWRDb25maWc/LmN1c3RvbWVyX3Byb3ZpZGVyID8/IHNhdmVkQ29uZmlnPy5wcm92aWRlcik/LnRyaW0oKVxuICAgICAgICAudG9Mb3dlckNhc2UoKSA/PyBcIlwiO1xuICAgIGNvbnN0IGNvbmZpZ3VyZWRNb2RlbCA9IHR5cGVvZiBib2R5Lm1vZGVsID09PSBcInN0cmluZ1wiXG4gICAgICA/IGJvZHkubW9kZWwudHJpbSgpXG4gICAgICA6IChjaGFubmVsID09PSBcImFkbWluXCJcbiAgICAgICAgPyBzYXZlZENvbmZpZz8uYWRtaW5fbW9kZWwgPz8gc2F2ZWRDb25maWc/Lm1vZGVsXG4gICAgICAgIDogc2F2ZWRDb25maWc/LmN1c3RvbWVyX21vZGVsID8/IHNhdmVkQ29uZmlnPy5tb2RlbCk/LnRyaW0oKSA/PyBcIlwiO1xuICAgIGNvbnN0IG1vZGVsID0gcHJvdmlkZXJOYW1lID09PSBcIm9wZW5yb3V0ZXJcIlxuICAgICAgPyBjYW5vbmljYWxpemVPcGVuUm91dGVyTW9kZWwoY29uZmlndXJlZE1vZGVsKVxuICAgICAgOiBjb25maWd1cmVkTW9kZWw7XG4gICAgY29uc3Qgc3VwcGxpZWRLZXkgPSB0eXBlb2YgYm9keS5hcGlLZXkgPT09IFwic3RyaW5nXCJcbiAgICAgID8gYm9keS5hcGlLZXkudHJpbSgpXG4gICAgICA6IFwiXCI7XG4gICAgY29uc3QgYXBpS2V5ID0gc3VwcGxpZWRLZXkgfHxcbiAgICAgIChjaGFubmVsID09PSBcImFkbWluXCJcbiAgICAgICAgPyAoc2F2ZWRDb25maWc/LmFkbWluX2FwaV9rZXkgPz8gXCJcIikudHJpbSgpXG4gICAgICAgIDogKHNhdmVkQ29uZmlnPy5jdXN0b21lcl9hcGlfa2V5ID8/IFwiXCIpLnRyaW0oKSk7XG4gICAgY29uc3QgYmFzZVVybCA9IHR5cGVvZiBib2R5LmJhc2VVcmwgPT09IFwic3RyaW5nXCIgJiYgYm9keS5iYXNlVXJsLnRyaW0oKVxuICAgICAgPyBib2R5LmJhc2VVcmwudHJpbSgpXG4gICAgICA6IChjaGFubmVsID09PSBcImFkbWluXCJcbiAgICAgICAgPyBzYXZlZENvbmZpZz8uYWRtaW5fYmFzZV91cmwgPz8gc2F2ZWRDb25maWc/LmJhc2VfdXJsXG4gICAgICAgIDogc2F2ZWRDb25maWc/LmN1c3RvbWVyX2Jhc2VfdXJsID8/IHNhdmVkQ29uZmlnPy5iYXNlX3VybCk/LnRyaW0oKSA/P1xuICAgICAgICBcIlwiO1xuICAgIGNvbnN0IGRlZmF1bHRzOiBSZWNvcmQ8c3RyaW5nLCBzdHJpbmc+ID0ge1xuICAgICAgZ2VtaW5pOiBcImh0dHBzOi8vZ2VuZXJhdGl2ZWxhbmd1YWdlLmdvb2dsZWFwaXMuY29tL3YxYmV0YS9vcGVuYWlcIixcbiAgICAgIGdyb3E6IFwiaHR0cHM6Ly9hcGkuZ3JvcS5jb20vb3BlbmFpL3YxXCIsXG4gICAgICBvcGVucm91dGVyOiBcImh0dHBzOi8vb3BlbnJvdXRlci5haS9hcGkvdjFcIixcbiAgICAgIG9wZW5haTogXCJodHRwczovL2FwaS5vcGVuYWkuY29tL3YxXCIsXG4gICAgfTtcbiAgICBjb25zdCByYXdCYXNlVXJsID0gYmFzZVVybCB8fCBkZWZhdWx0c1twcm92aWRlck5hbWVdIHx8IFwiXCI7XG4gICAgbGV0IHBhcnNlZEJhc2VVcmw6IFVSTCB8IG51bGwgPSBudWxsO1xuICAgIHRyeSB7XG4gICAgICBwYXJzZWRCYXNlVXJsID0gbmV3IFVSTChyYXdCYXNlVXJsKTtcbiAgICB9IGNhdGNoIHtcbiAgICAgIHBhcnNlZEJhc2VVcmwgPSBudWxsO1xuICAgIH1cbiAgICBjb25zdCBob3N0bmFtZSA9IChwYXJzZWRCYXNlVXJsPy5ob3N0bmFtZS50b0xvd2VyQ2FzZSgpID8/IFwiXCIpXG4gICAgICAucmVwbGFjZSgvXlxcW3xcXF0kL2csIFwiXCIpXG4gICAgICAucmVwbGFjZSgvXFwuJC8sIFwiXCIpO1xuICAgIGNvbnN0IHByaXZhdGVJcHY0ID1cbiAgICAgIC9eKDEwXFwufDEyN1xcLnwxNjlcXC4yNTRcXC58MTkyXFwuMTY4XFwufDE3MlxcLigxWzYtOV18MlxcZHwzWzAxXSlcXC4pLy50ZXN0KFxuICAgICAgICBob3N0bmFtZSxcbiAgICAgICk7XG4gICAgaWYgKFxuICAgICAgIWFwaUtleSB8fCBhcGlLZXkubGVuZ3RoID4gNTEyIHx8ICFtb2RlbCB8fCBtb2RlbC5sZW5ndGggPiAxNjAgfHxcbiAgICAgICFbXCJnZW1pbmlcIiwgXCJncm9xXCIsIFwib3BlbnJvdXRlclwiLCBcIm9wZW5haVwiLCBcImN1c3RvbVwiXS5pbmNsdWRlcyhcbiAgICAgICAgcHJvdmlkZXJOYW1lLFxuICAgICAgKSB8fFxuICAgICAgIXBhcnNlZEJhc2VVcmwgfHwgcGFyc2VkQmFzZVVybC5wcm90b2NvbCAhPT0gXCJodHRwczpcIiB8fFxuICAgICAgcGFyc2VkQmFzZVVybC51c2VybmFtZSB8fFxuICAgICAgcGFyc2VkQmFzZVVybC5wYXNzd29yZCB8fCBob3N0bmFtZSA9PT0gXCJsb2NhbGhvc3RcIiB8fFxuICAgICAgaG9zdG5hbWUuZW5kc1dpdGgoXCIubG9jYWxcIikgfHxcbiAgICAgIHByaXZhdGVJcHY0IHx8IGhvc3RuYW1lLnN0YXJ0c1dpdGgoXCIxMjcuXCIpIHx8IGhvc3RuYW1lLnN0YXJ0c1dpdGgoXCIwLlwiKSB8fFxuICAgICAgaG9zdG5hbWUgPT09IFwiOjoxXCIgfHwgaG9zdG5hbWUgPT09IFwiOjpcIiB8fCBob3N0bmFtZS5zdGFydHNXaXRoKFwiZmNcIikgfHxcbiAgICAgIGhvc3RuYW1lLnN0YXJ0c1dpdGgoXCJmZFwiKSB8fCBob3N0bmFtZS5zdGFydHNXaXRoKFwiZmU4MDpcIikgfHxcbiAgICAgIGhvc3RuYW1lLmluY2x1ZGVzKFwiOlwiKSB8fFxuICAgICAgIWhvc3RuYW1lLmluY2x1ZGVzKFwiLlwiKSB8fCBob3N0bmFtZS5lbmRzV2l0aChcIi5pbnRlcm5hbFwiKSB8fFxuICAgICAgaG9zdG5hbWUuZW5kc1dpdGgoXCIubGFuXCIpIHx8IGhvc3RuYW1lLmVuZHNXaXRoKFwiLmhvbWVcIilcbiAgICApIHtcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2UoXG4gICAgICAgIHsgb2s6IGZhbHNlLCBlcnJvcjogXCJpbnZhbGlkX3Byb3ZpZGVyX3NldHRpbmdzXCIgfSxcbiAgICAgICAgNDAwLFxuICAgICAgKTtcbiAgICB9XG4gICAgaWYgKHRvb2xUZXN0KSB7XG4gICAgICBjb25zdCBzdGFydGVkQXQgPSBwZXJmb3JtYW5jZS5ub3coKTtcbiAgICAgIHRyeSB7XG4gICAgICAgIGNvbnN0IHJlc3VsdCA9IGF3YWl0IChkZXBzLmFza1Byb3ZpZGVyVG9vbHMgPz8gYXNrUHJvdmlkZXJXaXRoVG9vbHMpKFxuICAgICAgICAgIHtcbiAgICAgICAgICAgIG5hbWU6IHByb3ZpZGVyTmFtZSxcbiAgICAgICAgICAgIGJhc2VVcmw6IG5vcm1hbGl6ZUJhc2VVcmwocmF3QmFzZVVybCksXG4gICAgICAgICAgICBhcGlLZXksXG4gICAgICAgICAgICBtb2RlbCxcbiAgICAgICAgICB9LFxuICAgICAgICAgIFt7XG4gICAgICAgICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgICAgICAgIGNvbnRlbnQ6XG4gICAgICAgICAgICAgIFwiQ2FsbCBkaWFnbm9zdGljX3Bpbmcgd2l0aCBubyBhcmd1bWVudHMuIERvIG5vdCBhbnN3ZXIgaW4gdGV4dC5cIixcbiAgICAgICAgICB9XSxcbiAgICAgICAgICBbe1xuICAgICAgICAgICAgbmFtZTogXCJkaWFnbm9zdGljX3BpbmdcIixcbiAgICAgICAgICAgIGRlc2NyaXB0aW9uOiBcIkRpYWdub3N0aWMgdG9vbCB0aGF0IGFjY2VwdHMgbm8gYXJndW1lbnRzLlwiLFxuICAgICAgICAgICAgcGFyYW1ldGVyczoge1xuICAgICAgICAgICAgICB0eXBlOiBcIm9iamVjdFwiLFxuICAgICAgICAgICAgICBwcm9wZXJ0aWVzOiB7fSxcbiAgICAgICAgICAgICAgcmVxdWlyZWQ6IFtdLFxuICAgICAgICAgICAgICBhZGRpdGlvbmFsUHJvcGVydGllczogZmFsc2UsXG4gICAgICAgICAgICB9LFxuICAgICAgICAgIH1dLFxuICAgICAgICAgIFwiYXV0b1wiLFxuICAgICAgICAgIDY0LFxuICAgICAgICApO1xuICAgICAgICBjb25zdCBsYXRlbmN5TXMgPSBNYXRoLm1heChcbiAgICAgICAgICAwLFxuICAgICAgICAgIE1hdGgucm91bmQocGVyZm9ybWFuY2Uubm93KCkgLSBzdGFydGVkQXQpLFxuICAgICAgICApO1xuICAgICAgICBjb25zdCBjYWxscyA9IHJlc3VsdC5jYWxscyA/PyBbXTtcbiAgICAgICAgY29uc3Qgc3VwcG9ydGVkID0gY2FsbHMubGVuZ3RoID4gMCAmJiBjYWxscy5ldmVyeSgoY2FsbCkgPT4ge1xuICAgICAgICAgIGlmIChjYWxsLm5hbWUgIT09IFwiZGlhZ25vc3RpY19waW5nXCIpIHJldHVybiBmYWxzZTtcbiAgICAgICAgICB0cnkge1xuICAgICAgICAgICAgY29uc3QgYXJncyA9IEpTT04ucGFyc2UoY2FsbC5hcmd1bWVudHMpO1xuICAgICAgICAgICAgcmV0dXJuIGFyZ3MgIT09IG51bGwgJiYgdHlwZW9mIGFyZ3MgPT09IFwib2JqZWN0XCIgJiZcbiAgICAgICAgICAgICAgIUFycmF5LmlzQXJyYXkoYXJncykgJiYgT2JqZWN0LmtleXMoYXJncykubGVuZ3RoID09PSAwO1xuICAgICAgICAgIH0gY2F0Y2gge1xuICAgICAgICAgICAgcmV0dXJuIGZhbHNlO1xuICAgICAgICAgIH1cbiAgICAgICAgfSk7XG4gICAgICAgIHRyeSB7XG4gICAgICAgICAgY29uc3QgdXNhZ2UgPSByZXN1bHQudXNhZ2UgJiYgdHlwZW9mIHJlc3VsdC51c2FnZSA9PT0gXCJvYmplY3RcIlxuICAgICAgICAgICAgPyByZXN1bHQudXNhZ2UgYXMgUHJvdmlkZXJVc2FnZVxuICAgICAgICAgICAgOiB1bmRlZmluZWQ7XG4gICAgICAgICAgYXdhaXQgZGVwcy5yZWNvcmRVc2FnZT8uKHByb3ZpZGVyTmFtZSwgbW9kZWwsIHVzYWdlLCBsYXRlbmN5TXMpO1xuICAgICAgICB9IGNhdGNoIHtcbiAgICAgICAgICBkZXBzLmxvZyh7XG4gICAgICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfdXNhZ2VfcmVjb3JkX2ZhaWxlZFwiLFxuICAgICAgICAgICAgY2F0ZWdvcnk6IFwidXNhZ2VcIixcbiAgICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlck5hbWUsXG4gICAgICAgICAgICBzdGF0dXM6IDUwMCxcbiAgICAgICAgICB9KTtcbiAgICAgICAgfVxuICAgICAgICByZXR1cm4ganNvblJlc3BvbnNlKHtcbiAgICAgICAgICBvazogc3VwcG9ydGVkLFxuICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlck5hbWUsXG4gICAgICAgICAgbW9kZWwsXG4gICAgICAgICAgc3VwcG9ydHNOYXRpdmVUb29sczogc3VwcG9ydGVkLFxuICAgICAgICAgIGxhdGVuY3lNcyxcbiAgICAgICAgICAuLi4oIXN1cHBvcnRlZCA/IHsgZXJyb3I6IFwibmF0aXZlX3Rvb2xfY2FsbGluZ191bmF2YWlsYWJsZVwiIH0gOiB7fSksXG4gICAgICAgIH0sIDIwMCk7XG4gICAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgICBjb25zdCBzdGF0dXMgPSAvXnByb3ZpZGVyX2h0dHBfKFxcZHszfSkkLy5leGVjKFxuICAgICAgICAgIFN0cmluZyhlcnJvcikucmVwbGFjZSgvXkVycm9yOiAvLCBcIlwiKSxcbiAgICAgICAgKTtcbiAgICAgICAgY29uc3QgY29kZSA9IHN0YXR1cz8uWzFdID09PSBcIjQwMVwiIHx8IHN0YXR1cz8uWzFdID09PSBcIjQwM1wiXG4gICAgICAgICAgPyBcInByb3ZpZGVyX3JlamVjdGVkX2tleVwiXG4gICAgICAgICAgOiBzdGF0dXM/LlsxXSA9PT0gXCI0MDRcIlxuICAgICAgICAgID8gXCJwcm92aWRlcl9tb2RlbF91bmF2YWlsYWJsZVwiXG4gICAgICAgICAgOiBzdGF0dXM/LlsxXSA9PT0gXCI0MjlcIlxuICAgICAgICAgID8gXCJwcm92aWRlcl9yYXRlX2xpbWl0ZWRcIlxuICAgICAgICAgIDogc3RhdHVzPy5bMV0gPT09IFwiNDAwXCIgfHwgc3RhdHVzPy5bMV0gPT09IFwiNDIyXCJcbiAgICAgICAgICA/IFwicHJvdmlkZXJfc2V0dGluZ3NfcmVqZWN0ZWRcIlxuICAgICAgICAgIDogU3RyaW5nKGVycm9yKS5pbmNsdWRlcyhcIkFib3J0RXJyb3JcIilcbiAgICAgICAgICA/IFwicHJvdmlkZXJfdGltZW91dFwiXG4gICAgICAgICAgOiBcInByb3ZpZGVyX3VuYXZhaWxhYmxlXCI7XG4gICAgICAgIGRlcHMubG9nKHtcbiAgICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfdG9vbF9jYWxsX3Rlc3RfZmFpbGVkXCIsXG4gICAgICAgICAgY2F0ZWdvcnk6IFwicHJvdmlkZXJfdGVzdFwiLFxuICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlck5hbWUsXG4gICAgICAgICAgc3RhdHVzOiA1MDIsXG4gICAgICAgIH0pO1xuICAgICAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgb2s6IGZhbHNlLCBlcnJvcjogY29kZSB9LCA1MDIpO1xuICAgICAgfVxuICAgIH1cbiAgICBjb25zdCByZXN1bHQgPSBhd2FpdCBkZXBzLmFza1Byb3ZpZGVyKFxuICAgICAge1xuICAgICAgICBuYW1lOiBwcm92aWRlck5hbWUsXG4gICAgICAgIGJhc2VVcmw6IG5vcm1hbGl6ZUJhc2VVcmwocmF3QmFzZVVybCksXG4gICAgICAgIGFwaUtleSxcbiAgICAgICAgbW9kZWwsXG4gICAgICB9LFxuICAgICAgW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiUmVwbHkgd2l0aCBPSy5cIiB9XSxcbiAgICApO1xuICAgIGlmIChcInRleHRcIiBpbiByZXN1bHQpIHtcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBvazogdHJ1ZSwgcHJvdmlkZXI6IHByb3ZpZGVyTmFtZSwgbW9kZWwgfSwgMjAwKTtcbiAgICB9XG4gICAgZGVwcy5sb2coe1xuICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X3Byb3ZpZGVyX2tleV90ZXN0X2ZhaWxlZFwiLFxuICAgICAgY2F0ZWdvcnk6IFwicHJvdmlkZXJfdGVzdFwiLFxuICAgICAgcHJvdmlkZXI6IHByb3ZpZGVyTmFtZSxcbiAgICAgIHN0YXR1czogcmVzdWx0LnN0YXR1cyxcbiAgICAgIHByb3ZpZGVyRmFpbHVyZTogcmVzdWx0LmZhaWx1cmUsXG4gICAgfSk7XG4gICAgY29uc3QgZmFpbHVyZSA9IHByb3ZpZGVyVGVzdEZhaWx1cmUocmVzdWx0KTtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgb2s6IGZhbHNlLCBlcnJvcjogZmFpbHVyZS5lcnJvciB9LCBmYWlsdXJlLnN0YXR1cyk7XG4gIH1cblxuICBpZiAoYm9keT8uYWN0aW9uID09PSBcImxpc3RfYWRtaW5fY2FwYWJpbGl0aWVzXCIpIHtcbiAgICBpZiAoIWF3YWl0IGRlcHMuYXV0aG9yaXplQWRtaW5UZXN0Py4ocmVxKSkge1xuICAgICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcIlVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG4gICAgfVxuICAgIGNvbnN0IGNhcGFiaWxpdGllcyA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuYWxsKCkubWFwKChjYXBhYmlsaXR5KSA9PiAoe1xuICAgICAgbmFtZTogY2FwYWJpbGl0eS5uYW1lLFxuICAgICAgZGVzY3JpcHRpb246IGNhcGFiaWxpdHkuZGVzY3JpcHRpb24sXG4gICAgICBkb21haW46IGNhcGFiaWxpdHkuZG9tYWluLFxuICAgICAgcGVybWlzc2lvbjogY2FwYWJpbGl0eS5wZXJtaXNzaW9uLFxuICAgICAgYWRkaXRpb25hbFBlcm1pc3Npb25zOiBjYXBhYmlsaXR5LmFkZGl0aW9uYWxQZXJtaXNzaW9ucyA/PyBbXSxcbiAgICAgIHJpc2s6IGNhcGFiaWxpdHkucmlzayxcbiAgICAgIHBhcmFtZXRlcnM6IGNhcGFiaWxpdHkucGFyYW1ldGVycyxcbiAgICAgIHJlcXVpcmVzQ29udGV4dDogY2FwYWJpbGl0eS5yZXF1aXJlc0NvbnRleHQgPz8gbnVsbCxcbiAgICB9KSk7XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7XG4gICAgICB0b3RhbDogY2FwYWJpbGl0aWVzLmxlbmd0aCxcbiAgICAgIHJlYWRPbmx5OiBjYXBhYmlsaXRpZXMuZmlsdGVyKChpdGVtKSA9PiBpdGVtLnJpc2sgPT09IFwicmVhZF9vbmx5XCIpLmxlbmd0aCxcbiAgICAgIGNvbmZpcm1hdGlvbkdhdGVkOiBjYXBhYmlsaXRpZXMuZmlsdGVyKChpdGVtKSA9PlxuICAgICAgICBpdGVtLnJpc2sgPT09IFwid3JpdGVfcHJldmlld1wiXG4gICAgICApLmxlbmd0aCxcbiAgICAgIGNhcGFiaWxpdGllcyxcbiAgICB9LCAyMDApO1xuICB9XG5cbiAgaWYgKGJvZHk/LmFjdGlvbiA9PT0gXCJsaXN0X2FkbWluX2V2YWx1YXRpb25fY2FzZXNcIikge1xuICAgIGlmICghYXdhaXQgZGVwcy5hdXRob3JpemVBZG1pblRlc3Q/LihyZXEpKSB7XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwiVW5hdXRob3JpemVkXCIgfSwgNDAxKTtcbiAgICB9XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7XG4gICAgICBjb3VudDogQUlfQUdFTlRfRVZBTFVBVElPTl9DQVNFUy5sZW5ndGgsXG4gICAgICBjYXNlczogQUlfQUdFTlRfRVZBTFVBVElPTl9DQVNFUy5tYXAoKGl0ZW0pID0+ICh7XG4gICAgICAgIGlkOiBpdGVtLmlkLFxuICAgICAgICBkb21haW46IGl0ZW0uZG9tYWluLFxuICAgICAgICBsYW5ndWFnZTogaXRlbS5sYW5ndWFnZSxcbiAgICAgICAgbWVzc2FnZXM6IGl0ZW0ubWVzc2FnZXMsXG4gICAgICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBpdGVtLmV4cGVjdGVkQ2FwYWJpbGl0aWVzLFxuICAgICAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGl0ZW0uZXhwZWN0ZWRDbGFyaWZpY2F0aW9uLFxuICAgICAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogaXRlbS5leHBlY3RlZENvbmZpcm1hdGlvbixcbiAgICAgICAgZXhwZWN0ZWRPdXRjb21lOiBpdGVtLmV4cGVjdGVkT3V0Y29tZSxcbiAgICAgICAgZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnM6IGl0ZW0uZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnMgPz8gW10sXG4gICAgICAgIG11bHRpU3RlcDogaXRlbS5tdWx0aVN0ZXAsXG4gICAgICB9KSksXG4gICAgICBzb3VyY2U6IFwiZml4dHVyZVwiLFxuICAgICAgbGl2ZU1vZGVsRXZhbHVhdGVkOiBmYWxzZSxcbiAgICAgIGxpdmVEYXRhYmFzZUV2YWx1YXRlZDogZmFsc2UsXG4gICAgfSwgMjAwKTtcbiAgfVxuXG4gIGlmIChib2R5Py5hY3Rpb24gPT09IFwidmFsaWRhdGVfYWRtaW5fZXZhbHVhdGlvbl9jYXNlXCIpIHtcbiAgICBpZiAoIWF3YWl0IGRlcHMuYXV0aG9yaXplQWRtaW5UZXN0Py4ocmVxKSkge1xuICAgICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcIlVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG4gICAgfVxuICAgIGNvbnN0IGlkID0gdHlwZW9mIGJvZHkuY2FzZUlkID09PSBcInN0cmluZ1wiID8gYm9keS5jYXNlSWQgOiBcIlwiO1xuICAgIGNvbnN0IGV2YWx1YXRpb25DYXNlID0gQUlfQUdFTlRfRVZBTFVBVElPTl9DQVNFUy5maW5kKChpdGVtKSA9PlxuICAgICAgaXRlbS5pZCA9PT0gaWRcbiAgICApO1xuICAgIGlmICghZXZhbHVhdGlvbkNhc2UpIHtcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBlcnJvcjogXCJldmFsdWF0aW9uX2Nhc2Vfbm90X2ZvdW5kXCIgfSwgNDA0KTtcbiAgICB9XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7XG4gICAgICAuLi52YWxpZGF0ZUV2YWx1YXRpb25GaXh0dXJlKGV2YWx1YXRpb25DYXNlKSxcbiAgICAgIG1vZGU6IFwiZml4dHVyZV92YWxpZGF0aW9uXCIsXG4gICAgICBsaXZlTW9kZWxFdmFsdWF0ZWQ6IGZhbHNlLFxuICAgICAgbGl2ZURhdGFiYXNlRXZhbHVhdGVkOiBmYWxzZSxcbiAgICB9LCAyMDApO1xuICB9XG5cbiAgY29uc3QgcmF3TWVzc2FnZXMgPSBib2R5Py5tZXNzYWdlcztcbiAgaWYgKFxuICAgICFBcnJheS5pc0FycmF5KHJhd01lc3NhZ2VzKSB8fCByYXdNZXNzYWdlcy5sZW5ndGggPT09IDAgfHxcbiAgICByYXdNZXNzYWdlcy5sZW5ndGggPiBNQVhfTUVTU0FHRVNcbiAgKSB7XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7XG4gICAgICBlcnJvcjogXCJtZXNzYWdlcyBtdXN0IGJlIGEgbm9uLWVtcHR5IGFycmF5IG9mIGF0IG1vc3QgXCIgKyBNQVhfTUVTU0FHRVMsXG4gICAgfSwgNDAwKTtcbiAgfVxuICBpZiAoIXJhd01lc3NhZ2VzLmV2ZXJ5KHZhbGlkTWVzc2FnZSkpIHtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwiSW52YWxpZCBtZXNzYWdlIHNoYXBlIG9yIHNpemVcIiB9LCA0MDApO1xuICB9XG4gIGNvbnN0IHRvdGFsQ2hhcnMgPSByYXdNZXNzYWdlcy5yZWR1Y2UoXG4gICAgKHN1bTogbnVtYmVyLCBtOiBhbnkpID0+IHN1bSArIFN0cmluZyhtLmNvbnRlbnQpLmxlbmd0aCxcbiAgICAwLFxuICApO1xuICBpZiAodG90YWxDaGFycyA+IE1BWF9UT1RBTF9DSEFSUykge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBlcnJvcjogXCJSZXF1ZXN0IHRvbyBsYXJnZVwiIH0sIDQxMyk7XG4gIH1cbiAgLy8gQWRtaW4gY29udmVyc2F0aW9ucyBhcmUgaXNvbGF0ZWQgZnJvbSBjdXN0b21lciBtZW1vcnkgYW5kIHdlYiBzZWFyY2guXG4gIGNvbnN0IGFkbWluQWdlbnQgPSBib2R5Py5hc3Npc3RhbnRNb2RlID09PSBcImFkbWluX2FnZW50XCI7XG4gIGNvbnN0IGFkbWluQ2hhdCA9IGJvZHk/LmFzc2lzdGFudE1vZGUgPT09IFwiYWRtaW5fY2hhdFwiIHx8IGFkbWluQWdlbnQ7XG4gIGNvbnN0IGRpYWdub3N0aWNNb2RlID0gYm9keT8uZGlhZ25vc3RpY01vZGUgPT09IHRydWU7XG4gIGNvbnN0IHN5bnRoZXRpY0RpYWdub3N0aWMgPSBib2R5Py5zeW50aGV0aWNEaWFnbm9zdGljID09PSB0cnVlO1xuICBjb25zdCBzeW50aGV0aWNTY2VuYXJpb0tleSA9IHR5cGVvZiBib2R5Py5zeW50aGV0aWNTY2VuYXJpbyA9PT0gXCJzdHJpbmdcIlxuICAgID8gYm9keS5zeW50aGV0aWNTY2VuYXJpb1xuICAgIDogXCJcIjtcbiAgY29uc3Qgc3ludGhldGljUHJvbXB0ID0gc3ludGhldGljRGlhZ25vc3RpYyAmJlxuICAgICAgT2JqZWN0LnByb3RvdHlwZS5oYXNPd25Qcm9wZXJ0eS5jYWxsKFxuICAgICAgICBTWU5USEVUSUNfRElBR05PU1RJQ19TQ0VOQVJJT1MsXG4gICAgICAgIHN5bnRoZXRpY1NjZW5hcmlvS2V5LFxuICAgICAgKVxuICAgID8gU1lOVEhFVElDX0RJQUdOT1NUSUNfU0NFTkFSSU9TW1xuICAgICAgc3ludGhldGljU2NlbmFyaW9LZXkgYXMga2V5b2YgdHlwZW9mIFNZTlRIRVRJQ19ESUFHTk9TVElDX1NDRU5BUklPU1xuICAgIF1cbiAgICA6IHVuZGVmaW5lZDtcbiAgaWYgKGRpYWdub3N0aWNNb2RlICYmICFhZG1pbkFnZW50KSB7XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcImRpYWdub3N0aWNfcmVxdWlyZXNfYWRtaW5fYWdlbnRcIiB9LCA0MDApO1xuICB9XG4gIGlmIChzeW50aGV0aWNEaWFnbm9zdGljICYmICghZGlhZ25vc3RpY01vZGUgfHwgIXN5bnRoZXRpY1Byb21wdCkpIHtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHtcbiAgICAgIGVycm9yOiBcImludmFsaWRfc3ludGhldGljX2RpYWdub3N0aWNfc2NlbmFyaW9cIixcbiAgICAgIGVycm9yQ29kZTogXCJpbnZhbGlkX3N5bnRoZXRpY19kaWFnbm9zdGljX3NjZW5hcmlvXCIsXG4gICAgfSwgNDAwKTtcbiAgfVxuXG4gIC8vIEF1dGhlbnRpY2F0aW9uIGlzIG9wdGlvbmFsOiBhIGd1ZXN0IGlzIGFuc3dlcmVkLCBidXQgYSB0b2tlbiB0aGF0IGlzXG4gIC8vIHByZXNlbnQgaGFzIHRvIGJlIGEgcmVhbCBvbmUuIFRoZSBmdW5jdGlvbiBpcyBkZXBsb3llZCB3aXRoXG4gIC8vIC0tbm8tdmVyaWZ5LWp3dCBzbyB0aGF0IHRoZSBndWVzdCBwYXRoIGlzIHBvc3NpYmxlIGF0IGFsbC5cbiAgY29uc3QgdG9rZW4gPSByZWFkVXNlclRva2VuKHJlcSk7XG4gIGxldCB1c2VySWQ6IHN0cmluZyB8IG51bGwgPSBudWxsO1xuICBpZiAodG9rZW4pIHtcbiAgICBjb25zdCB1c2VyID0gYXdhaXQgZGVwcy5yZXNvbHZlVXNlcihyZXEpO1xuICAgIGlmICghdXNlcikge1xuICAgICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcIlVuYXV0aG9yaXplZFwiIH0sIDQwMSk7XG4gICAgfVxuICAgIHVzZXJJZCA9IHVzZXIuaWQ7XG4gIH1cbiAgaWYgKGFkbWluQ2hhdCAmJiB1c2VySWQgPT09IG51bGwpIHtcbiAgICByZXR1cm4ganNvblJlc3BvbnNlKHsgZXJyb3I6IFwiVW5hdXRob3JpemVkXCIgfSwgNDAxKTtcbiAgfVxuICBpZiAoYWRtaW5DaGF0ICYmICFhd2FpdCBkZXBzLmF1dGhvcml6ZUFkbWluQXNzaXN0YW50Py4ocmVxKSkge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2Uoe1xuICAgICAgZXJyb3I6IFwiQWRtaW5pc3RyYXRpb24gYXNzaXN0YW50IGFjY2VzcyBpcyByZXN0cmljdGVkIHRvIGFjdGl2ZSBzdGFmZi5cIixcbiAgICB9LCA0MDMpO1xuICB9XG4gIGlmIChkaWFnbm9zdGljTW9kZSAmJiAhYXdhaXQgZGVwcy5hdXRob3JpemVBZG1pblRlc3Q/LihyZXEpKSB7XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7XG4gICAgICBlcnJvcjogXCJkaWFnbm9zdGljX3Blcm1pc3Npb25fZGVuaWVkXCIsXG4gICAgICBlcnJvckNvZGU6IFwiZGlhZ25vc3RpY19wZXJtaXNzaW9uX2RlbmllZFwiLFxuICAgIH0sIDQwMyk7XG4gIH1cbiAgY29uc3QgZGlhZ25vc3RpY0NvcnJlbGF0aW9uSWQgPSBkaWFnbm9zdGljTW9kZVxuICAgID8gcmVxdWVzdENvcnJlbGF0aW9uSWRcbiAgICA6IHVuZGVmaW5lZDtcbiAgaWYgKGRpYWdub3N0aWNNb2RlICYmICFmcmVlT25seSkge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2Uoe1xuICAgICAgZXJyb3I6IFwiZnJlZV9pbmZlcmVuY2Vfb25seV9ub3RfZW5mb3JjZWRcIixcbiAgICAgIGVycm9yQ29kZTogXCJmcmVlX2luZmVyZW5jZV9vbmx5X25vdF9lbmZvcmNlZFwiLFxuICAgICAgY29ycmVsYXRpb25JZDogZGlhZ25vc3RpY0NvcnJlbGF0aW9uSWQsXG4gICAgfSwgNTAzKTtcbiAgfVxuICBjb25zdCByYXdBZ2VudENvbnRleHQgPSBhZG1pbkFnZW50ID8gYm9keT8uYWdlbnRDb250ZXh0IDogdW5kZWZpbmVkO1xuICBjb25zdCBhZ2VudENvbnRleHQgPSBzYW5pdGl6ZUFnZW50Q29udGludWF0aW9uQ29udGV4dChyYXdBZ2VudENvbnRleHQpO1xuICBpZiAocmF3QWdlbnRDb250ZXh0ICE9PSB1bmRlZmluZWQgJiYgIWFnZW50Q29udGV4dCkge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoeyBlcnJvcjogXCJJbnZhbGlkIGFnZW50IGNvbnRpbnVhdGlvbiBjb250ZXh0XCIgfSwgNDAwKTtcbiAgfVxuICBjb25zdCBydW50aW1lQ29uZmlnID0gYXdhaXQgZGVwcy5sb2FkUnVudGltZUNvbmZpZz8uKCkgPz8gbnVsbDtcblxuICAvLyBXaG8gaXMgYXNraW5nLiBBIHNpZ25lZC1pbiBjdXN0b21lciBpcyBjb3VudGVkIHVuZGVyIHRoZWlyIHZlcmlmaWVkIGlkO1xuICAvLyBhIGd1ZXN0IHVuZGVyIGEgaGFzaCBvZiB0aGUgYWRkcmVzcyB0aGUgcGxhdGZvcm0gcmVwb3J0ZWQuXG4gIGNvbnN0IGlkZW50aXR5ID0gYXdhaXQgYnVpbGRDYWxsZXJJZGVudGl0eSh1c2VySWQsIHJlcSk7XG5cbiAgLy8gVGhlIG1lbW9yeSBjb21lcyBiZWZvcmUgdGhlIGxpbWl0ZXIuIEEgcXVlc3Rpb24gdGhlIGFzc2lzdGFudCBhbHJlYWR5XG4gIC8vIGtub3dzIGNvc3RzIHRoZSBwcm92aWRlciBub3RoaW5nLCBzbyBpdCBtdXN0IG5vdCBzcGVuZCB0aGUgY3VzdG9tZXInc1xuICAvLyBob3VybHkgYWxsb3dhbmNlIGVpdGhlci5cbiAgY29uc3QgcXVlc3Rpb25LZXkgPSAhYWRtaW5DaGF0ICYmIHR5cGVvZiBib2R5Py5xdWVzdGlvbktleSA9PT0gXCJzdHJpbmdcIlxuICAgID8gYm9keS5xdWVzdGlvbktleS50cmltKClcbiAgICA6IFwiXCI7XG4gIC8vIFdob3NlIGFuc3dlciB0aGlzIGlzLiBBIHJlcGx5IHdyaXR0ZW4gd2l0aCBvbmUgY3VzdG9tZXIncyBtZW1vcmllcyBpbiB0aGVcbiAgLy8gcHJvbXB0IGlzIHRoZWlycyBhbG9uZTogaXQgbXVzdCBub3QgYmUgcmVhZCBvdXQgb2YgdGhlIHNoYXJlZCBjYWNoZSwgYW5kIGl0XG4gIC8vIG11c3Qgbm90IGpvaW4gaXQuIFRoZSBhcHAgYWxyZWFkeSBzYXlzIHRoaXMsIGFuZCB0aGUgZnVuY3Rpb24gZG9lcyBub3QgdGFrZVxuICAvLyBhIGNsaWVudCdzIHdvcmQgZm9yIGEgcnVsZSBhYm91dCBvdGhlciBwZW9wbGUncyBkYXRhLlxuICBjb25zdCBwZXJzb25hbCA9IGFkbWluQ2hhdCB8fCBib2R5Py5wZXJzb25hbCA9PT0gdHJ1ZTtcbiAgY29uc3QgbWF5TGVhcm4gPSAhYWRtaW5DaGF0ICYmIGJvZHk/LmxlYXJuICE9PSBmYWxzZSAmJiAhcGVyc29uYWw7XG4gIGlmIChxdWVzdGlvbktleSAmJiBib2R5Py5sZWFybiAhPT0gZmFsc2UgJiYgIXBlcnNvbmFsKSB7XG4gICAgLy8gVGhlIG1lbW9yeSBpcyBhbiBvcHRpbWlzYXRpb24sIG5ldmVyIGEgZGVwZW5kZW5jeTogaWYgaXQgaXMgZG93biB0aGVcbiAgICAvLyBhc3Npc3RhbnQgc3RpbGwgYW5zd2Vycy5cbiAgICBsZXQgcmVtZW1iZXJlZDogUmVjYWxsZWRBbnN3ZXIgfCBudWxsID0gbnVsbDtcbiAgICB0cnkge1xuICAgICAgcmVtZW1iZXJlZCA9IGF3YWl0IGRlcHMucmVjYWxsKHF1ZXN0aW9uS2V5KTtcbiAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgZGVwcy5sb2coe1xuICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfbWVtb3J5X3VuYXZhaWxhYmxlXCIsXG4gICAgICAgIGNhdGVnb3J5OiBcIm1lbW9yeVwiLFxuICAgICAgICBzdGF0dXM6IDUwMCxcbiAgICAgIH0pO1xuICAgIH1cbiAgICBpZiAocmVtZW1iZXJlZCkge1xuICAgICAgZGVwcy5sb2coe1xuICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfbWVtb3J5X2hpdFwiLFxuICAgICAgICBjYXRlZ29yeTogXCJtZW1vcnlcIixcbiAgICAgICAgcHJvdmlkZXI6IHJlbWVtYmVyZWQucHJvdmlkZXIgPz8gdW5kZWZpbmVkLFxuICAgICAgICBzdGF0dXM6IDIwMCxcbiAgICAgIH0pO1xuICAgICAgcmV0dXJuIGpzb25SZXNwb25zZShcbiAgICAgICAge1xuICAgICAgICAgIHRleHQ6IHJlbWVtYmVyZWQuYW5zd2VyLFxuICAgICAgICAgIHRvcGljOiByZW1lbWJlcmVkLnRvcGljID8/IFwibGVhcm5lZFwiLFxuICAgICAgICAgIHByb3ZpZGVyOiBcIm1lbW9yeVwiLFxuICAgICAgICB9LFxuICAgICAgICAyMDAsXG4gICAgICApO1xuICAgIH1cbiAgfVxuXG4gIC8vIE9uZSBxdWVzdGlvbiBwZXIgY2FsbCBpcyBvbmUgdW5pdCBvZiB0aGUgcHJvdmlkZXIncyBmcmVlIHF1b3RhLlxuICBjb25zdCBxdW90YSA9IGF3YWl0IGNvbnN1bWVRdW90YShkZXBzLCBpZGVudGl0eSk7XG5cbiAgaWYgKHF1b3RhLmtpbmQgPT09IFwidW5hdmFpbGFibGVcIikge1xuICAgIC8vIFRoZSBsaW1pdGVyIGNvdWxkIG5vdCBiZSB0cnVzdGVkLiBSZWZ1c2UgdGhlIHByb3ZpZGVyIGNhbGwgcmF0aGVyIHRoYW5cbiAgICAvLyBsZXQgYW4gdW5ib3VuZGVkIG51bWJlciBvZiBwYWlkIHJlcXVlc3RzIHRocm91Z2guXG4gICAgZGVwcy5sb2coe1xuICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X3JhdGVfbGltaXRfdW5hdmFpbGFibGVcIixcbiAgICAgIGNhdGVnb3J5OiBcImxpbWl0ZXJcIixcbiAgICAgIC4uLihkaWFnbm9zdGljQ29ycmVsYXRpb25JZFxuICAgICAgICA/IHsgY29ycmVsYXRpb25JZDogZGlhZ25vc3RpY0NvcnJlbGF0aW9uSWQgfVxuICAgICAgICA6IHt9KSxcbiAgICAgIHJlYXNvbjogcXVvdGEucmVhc29uLFxuICAgIH0pO1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoXG4gICAgICB7XG4gICAgICAgIGVycm9yOlxuICAgICAgICAgIFwiVGhlIGFzc2lzdGFudCBpcyB0ZW1wb3JhcmlseSB1bmF2YWlsYWJsZS4gUGxlYXNlIHRyeSBhZ2FpbiBzaG9ydGx5LlwiLFxuICAgICAgICAuLi4oZGlhZ25vc3RpY01vZGVcbiAgICAgICAgICA/IHtcbiAgICAgICAgICAgIGVycm9yQ29kZTogXCJhc3Npc3RhbnRfcXVvdGFfdW5hdmFpbGFibGVcIixcbiAgICAgICAgICAgIGNvcnJlbGF0aW9uSWQ6IGRpYWdub3N0aWNDb3JyZWxhdGlvbklkLFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IHt9KSxcbiAgICAgIH0sXG4gICAgICA1MDMsXG4gICAgKTtcbiAgfVxuXG4gIGlmIChxdW90YS5raW5kID09PSBcImRlbnlcIikge1xuICAgIGNvbnN0IHJldHJ5QWZ0ZXIgPSByZXRyeUFmdGVyU2Vjb25kcyhxdW90YS5yZXNldEF0LCBkZXBzLm5vdygpKTtcbiAgICBkZXBzLmxvZyh7XG4gICAgICBldmVudDogXCJhc3Npc3RhbnRfcmF0ZV9saW1pdGVkXCIsXG4gICAgICBjYXRlZ29yeTogXCJsaW1pdGVyXCIsXG4gICAgICAuLi4oZGlhZ25vc3RpY0NvcnJlbGF0aW9uSWRcbiAgICAgICAgPyB7IGNvcnJlbGF0aW9uSWQ6IGRpYWdub3N0aWNDb3JyZWxhdGlvbklkIH1cbiAgICAgICAgOiB7fSksXG4gICAgICBsaW1pdDogbGltaXRGb3IoaWRlbnRpdHkpLFxuICAgICAgcmVtYWluaW5nOiAwLFxuICAgICAgc3RhdHVzOiA0MjksXG4gICAgfSk7XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZShcbiAgICAgIHtcbiAgICAgICAgLy8gVGhlIHdpbmRvdyBpcyBvbmUgaG91ciwgc28gdGhlIGFuc3dlciBzYXlzIHNvIGluc3RlYWQgb2YgZ3Vlc3NpbmcuXG4gICAgICAgIGVycm9yOlxuICAgICAgICAgIFwiVG9vIG1hbnkgcXVlc3Rpb25zLiBUaGUgYXNzaXN0YW50IGFuc3dlcnMgYWdhaW4gaW4gYWJvdXQgYW4gaG91ci5cIixcbiAgICAgICAgLi4uKGRpYWdub3N0aWNNb2RlXG4gICAgICAgICAgPyB7XG4gICAgICAgICAgICBlcnJvckNvZGU6IFwiYXNzaXN0YW50X3F1b3RhX3JhdGVfbGltaXRlZFwiLFxuICAgICAgICAgICAgY29ycmVsYXRpb25JZDogZGlhZ25vc3RpY0NvcnJlbGF0aW9uSWQsXG4gICAgICAgICAgfVxuICAgICAgICAgIDoge30pLFxuICAgICAgICByZW1haW5pbmc6IDAsXG4gICAgICAgIC4uLihyZXRyeUFmdGVyID09PSBudWxsID8ge30gOiB7IHJldHJ5QWZ0ZXJTZWNvbmRzOiByZXRyeUFmdGVyIH0pLFxuICAgICAgfSxcbiAgICAgIDQyOSxcbiAgICApO1xuICB9XG5cbiAgY29uc3QgY2hhbm5lbCA9IGFkbWluQ2hhdCA/IFwiYWRtaW5cIiA6IFwiY3VzdG9tZXJcIjtcbiAgY29uc3QgY2hhbm5lbEtleVNlbGVjdGVkID0gY2hhbm5lbCA9PT0gXCJhZG1pblwiXG4gICAgPyBydW50aW1lQ29uZmlnPy51c2VfYWRtaW5fa2V5ID09PSB0cnVlXG4gICAgOiBydW50aW1lQ29uZmlnPy51c2VfY3VzdG9tZXJfa2V5ID09PSB0cnVlO1xuICBjb25zdCBjaGFubmVsUHJvdmlkZXIgPSBwcm92aWRlckZyb21BZG1pbkNvbmZpZyhydW50aW1lQ29uZmlnLCBjaGFubmVsKTtcbiAgLy8gVGhlIHRvb2wtdXNpbmcgYWRtaW4gYWdlbnQgYWNjZXB0cyBjcmVkZW50aWFscyBvbmx5IGZyb20gRWRnZSBGdW5jdGlvblxuICAvLyBzZWNyZXRzLiBMZWdhY3kgcGVyLWNoYW5uZWwgREIgY3JlZGVudGlhbHMgcmVtYWluIGNvbmZpbmVkIHRvIHRoZSBvbGRlclxuICAvLyBjaGF0IHBhdGggYW5kIGNhbiBuZXZlciBjcmVhdGUgYW4gYWRtaW4tYWdlbnQgaW5mZXJlbmNlIHJvdXRlLlxuICBjb25zdCBjb25maWd1cmVkUHJvdmlkZXJzID0gYWRtaW5BZ2VudFxuICAgID8gZGVwcy5wcm92aWRlcnMoKVxuICAgIDogcnVudGltZUNvbmZpZyAmJiAhcnVudGltZUNvbmZpZy5lbmFibGVkXG4gICAgPyBbXVxuICAgIDogY2hhbm5lbEtleVNlbGVjdGVkXG4gICAgPyBjaGFubmVsUHJvdmlkZXIgPyBbY2hhbm5lbFByb3ZpZGVyXSA6IFtdXG4gICAgOiBkZXBzLnByb3ZpZGVycygpO1xuICBjb25zdCBwcm92aWRlcnMgPSBmcmVlT25seVxuICAgID8gZnJlZUluZmVyZW5jZVByb3ZpZGVycyhjb25maWd1cmVkUHJvdmlkZXJzLCBkZXBzLmVudikubGVuZ3RoID4gMFxuICAgICAgPyBmcmVlSW5mZXJlbmNlUHJvdmlkZXJzKGNvbmZpZ3VyZWRQcm92aWRlcnMsIGRlcHMuZW52KVxuICAgICAgOiBmcmVlSW5mZXJlbmNlUHJvdmlkZXJzKGRlcHMucHJvdmlkZXJzKCksIGRlcHMuZW52KVxuICAgIDogY29uZmlndXJlZFByb3ZpZGVycztcbiAgaWYgKHByb3ZpZGVycy5sZW5ndGggPT09IDApIHtcbiAgICBpZiAoIWFkbWluQ2hhdCAmJiBydW50aW1lQ29uZmlnPy5mYWxsYmFja19yZXBseT8udHJpbSgpKSB7XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKFxuICAgICAgICB7XG4gICAgICAgICAgdGV4dDogbGltaXRBc3Npc3RhbnRSZXBseShcbiAgICAgICAgICAgIHJ1bnRpbWVDb25maWcuZmFsbGJhY2tfcmVwbHksXG4gICAgICAgICAgICBydW50aW1lQ29uZmlnLm1heF9yZXBseV9jaGFycyxcbiAgICAgICAgICApLFxuICAgICAgICAgIHRvcGljOiBcImZhbGxiYWNrXCIsXG4gICAgICAgICAgcHJvdmlkZXI6IFwiZmFsbGJhY2tcIixcbiAgICAgICAgfSxcbiAgICAgICAgMjAwLFxuICAgICAgKTtcbiAgICB9XG4gICAgcmV0dXJuIGpzb25SZXNwb25zZSh7XG4gICAgICBlcnJvcjogYWRtaW5BZ2VudFxuICAgICAgICA/IFwiTm8gdmVyaWZpZWQgemVyby1jb3N0IHRvb2wtY2FwYWJsZSBwcm92aWRlciBpcyBhdmFpbGFibGVcIlxuICAgICAgICA6IFwiTExNIHByb3ZpZGVyIGlzIG5vdCBjb25maWd1cmVkXCIsXG4gICAgICAuLi4oZGlhZ25vc3RpY01vZGVcbiAgICAgICAgPyB7XG4gICAgICAgICAgZXJyb3JDb2RlOiBcImZyZWVfcHJvdmlkZXJfdW5hdmFpbGFibGVcIixcbiAgICAgICAgICBjb3JyZWxhdGlvbklkOiBkaWFnbm9zdGljQ29ycmVsYXRpb25JZCxcbiAgICAgICAgICBkaWFnbm9zdGljczoge1xuICAgICAgICAgICAgY29ycmVsYXRpb25JZDogZGlhZ25vc3RpY0NvcnJlbGF0aW9uSWQsXG4gICAgICAgICAgICBydW50aW1lRnVuY3Rpb246IFwiYWRtaW4tYWktYWdlbnRcIixcbiAgICAgICAgICAgIHJ1bnRpbWVWZXJzaW9uOiBkZXBzLmVudihcIkRFTk9fREVQTE9ZTUVOVF9JRFwiKSA/PyBcInVucmVwb3J0ZWRcIixcbiAgICAgICAgICAgIGZyZWVPbmx5RW5mb3JjZWQ6IGZyZWVPbmx5LFxuICAgICAgICAgICAgcHJpdmFjeVByb3RlY3Rpb25TdGF0dXM6IFwiYWN0aXZlXCIsXG4gICAgICAgICAgICBjb25maWd1cmVkUm91dGVzOiBkZXBzLnByb3ZpZGVycygpLm1hcCgocHJvdmlkZXIpID0+ICh7XG4gICAgICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlci5uYW1lLFxuICAgICAgICAgICAgICBtb2RlbDogcHJvdmlkZXIubW9kZWwsXG4gICAgICAgICAgICB9KSksXG4gICAgICAgICAgICBlZmZlY3RpdmVSdW50aW1lUm91dGU6IG51bGwsXG4gICAgICAgICAgICBpbmZlcmVuY2VDb3VudDogMCxcbiAgICAgICAgICAgIGxhdGVuY3lNczogMCxcbiAgICAgICAgICAgIHByb3ZpZGVyRmFpbHVyZXM6IFtcImZyZWVfcHJvdmlkZXJfdW5hdmFpbGFibGVcIl0sXG4gICAgICAgICAgICBwcm92aWRlclBvbGljaWVzOiBwcm92aWRlclByaXZhY3lTdGF0dXMoXG4gICAgICAgICAgICAgIGRlcHMucHJvdmlkZXJzKCksXG4gICAgICAgICAgICAgIGRlcHMuZW52LFxuICAgICAgICAgICAgKSxcbiAgICAgICAgICB9LFxuICAgICAgICB9XG4gICAgICAgIDoge30pLFxuICAgIH0sIDUwMyk7XG4gIH1cblxuICBpZiAoYWRtaW5BZ2VudCkge1xuICAgIGNvbnN0IHJlZ2lzdHJ5UG9saWN5VmVyc2lvbiA9IChwcm92aWRlck5hbWU6IHN0cmluZykgPT4ge1xuICAgICAgY29uc3QgcG9saWN5ID0gQUlfUFJPVklERVJfUFJJVkFDWV9SRUdJU1RSWVtcbiAgICAgICAgcHJvdmlkZXJOYW1lLnRvTG93ZXJDYXNlKCkgYXMga2V5b2YgdHlwZW9mIEFJX1BST1ZJREVSX1BSSVZBQ1lfUkVHSVNUUllcbiAgICAgIF07XG4gICAgICByZXR1cm4gXCJwb2xpY3lWZXJzaW9uXCIgaW4gcG9saWN5ID8gcG9saWN5LnBvbGljeVZlcnNpb24gOiBcIlwiO1xuICAgIH07XG4gICAgY29uc3QgZWxpZ2libGVSb3V0ZXMgPSBmcmVlT25seVxuICAgICAgPyBzeW50aGV0aWNEaWFnbm9zdGljXG4gICAgICAgID8gZnJlZUluZmVyZW5jZVByb3ZpZGVycyhwcm92aWRlcnMsIGRlcHMuZW52KVxuICAgICAgICA6IGZyZWVCdXNpbmVzc0luZmVyZW5jZVByb3ZpZGVycyhwcm92aWRlcnMsIGRlcHMuZW52KVxuICAgICAgOiBbXTtcbiAgICBjb25zdCBhZ2VudFByb3ZpZGVycyA9IGF3YWl0IFByb21pc2UuYWxsKGVsaWdpYmxlUm91dGVzLm1hcChcbiAgICAgIGFzeW5jIChwcm92aWRlcikgPT5cbiAgICAgICAgYXdhaXQgKHN5bnRoZXRpY0RpYWdub3N0aWNcbiAgICAgICAgICAgID8gZGVwcy5pc1N5bnRoZXRpY1Byb3ZpZGVyUG9saWN5QXBwcm92ZWQ/LihcbiAgICAgICAgICAgICAgcHJvdmlkZXIubmFtZSxcbiAgICAgICAgICAgICAgcHJvdmlkZXIubW9kZWwsXG4gICAgICAgICAgICAgIHJlZ2lzdHJ5UG9saWN5VmVyc2lvbihwcm92aWRlci5uYW1lKSxcbiAgICAgICAgICAgIClcbiAgICAgICAgICAgIDogZGVwcy5pc0J1c2luZXNzUHJvdmlkZXJQb2xpY3lBcHByb3ZlZD8uKFxuICAgICAgICAgICAgICBwcm92aWRlci5uYW1lLFxuICAgICAgICAgICAgICBwcm92aWRlci5tb2RlbCxcbiAgICAgICAgICAgICAgcmVnaXN0cnlQb2xpY3lWZXJzaW9uKHByb3ZpZGVyLm5hbWUpLFxuICAgICAgICAgICAgKSlcbiAgICAgICAgICA/IHByb3ZpZGVyXG4gICAgICAgICAgOiBudWxsLFxuICAgICkpLnRoZW4oKHJvdXRlcykgPT5cbiAgICAgIHJvdXRlcy5maWx0ZXIoKHByb3ZpZGVyKTogcHJvdmlkZXIgaXMgUHJvdmlkZXIgPT4gcHJvdmlkZXIgIT09IG51bGwpXG4gICAgKTtcbiAgICBjb25zdCBhZ2VudFByb3ZpZGVyID0gYWdlbnRQcm92aWRlcnNbMF0gPz8gbnVsbDtcbiAgICBpZiAoIWZyZWVPbmx5IHx8ICFhZ2VudFByb3ZpZGVyIHx8ICF0b2tlbikge1xuICAgICAgY29uc3QgcHJvdmlkZXJGYWlsdXJlID0gIXRva2VuXG4gICAgICAgID8gXCJhdXRoZW50aWNhdGlvbl9mYWlsZWRcIlxuICAgICAgICA6ICFmcmVlT25seVxuICAgICAgICA/IFwiZnJlZV9pbmZlcmVuY2Vfb25seV9ub3RfZW5mb3JjZWRcIlxuICAgICAgICA6IGVsaWdpYmxlUm91dGVzLmxlbmd0aCA+IDAgJiYgYWdlbnRQcm92aWRlcnMubGVuZ3RoID09PSAwXG4gICAgICAgID8gc3ludGhldGljRGlhZ25vc3RpY1xuICAgICAgICAgID8gXCJzeW50aGV0aWNfcHJvdmlkZXJfcG9saWN5X3VuYXBwcm92ZWRcIlxuICAgICAgICAgIDogXCJidXNpbmVzc19wcm92aWRlcl9wb2xpY3lfdW5hcHByb3ZlZFwiXG4gICAgICAgIDogXCJmcmVlX3Byb3ZpZGVyX3VuYXZhaWxhYmxlXCI7XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKHtcbiAgICAgICAgZXJyb3I6ICF0b2tlbiA/IFwiVW5hdXRob3JpemVkXCIgOiBwcm92aWRlckZhaWx1cmUsXG4gICAgICAgIC4uLihkaWFnbm9zdGljTW9kZVxuICAgICAgICAgID8ge1xuICAgICAgICAgICAgZXJyb3JDb2RlOiBwcm92aWRlckZhaWx1cmUsXG4gICAgICAgICAgICBjb3JyZWxhdGlvbklkOiBkaWFnbm9zdGljQ29ycmVsYXRpb25JZCxcbiAgICAgICAgICAgIGRpYWdub3N0aWNzOiB7XG4gICAgICAgICAgICAgIGNvcnJlbGF0aW9uSWQ6IGRpYWdub3N0aWNDb3JyZWxhdGlvbklkLFxuICAgICAgICAgICAgICBydW50aW1lRnVuY3Rpb246IFwiYWRtaW4tYWktYWdlbnRcIixcbiAgICAgICAgICAgICAgcnVudGltZVZlcnNpb246IGRlcHMuZW52KFwiREVOT19ERVBMT1lNRU5UX0lEXCIpID8/IFwidW5yZXBvcnRlZFwiLFxuICAgICAgICAgICAgICBmcmVlT25seUVuZm9yY2VkOiBmcmVlT25seSxcbiAgICAgICAgICAgICAgcHJpdmFjeVByb3RlY3Rpb25TdGF0dXM6IFwiYWN0aXZlXCIsXG4gICAgICAgICAgICAgIGRhdGFNb2RlOiBzeW50aGV0aWNEaWFnbm9zdGljXG4gICAgICAgICAgICAgICAgPyBcInN5bnRoZXRpY19vbmx5XCJcbiAgICAgICAgICAgICAgICA6IFwiYXV0aG9yaXplZF9idXNpbmVzc19kYXRhXCIsXG4gICAgICAgICAgICAgIGNvbmZpZ3VyZWRSb3V0ZXM6IGRlcHMucHJvdmlkZXJzKCkubWFwKChwcm92aWRlcikgPT4gKHtcbiAgICAgICAgICAgICAgICBwcm92aWRlcjogcHJvdmlkZXIubmFtZSxcbiAgICAgICAgICAgICAgICBtb2RlbDogcHJvdmlkZXIubW9kZWwsXG4gICAgICAgICAgICAgIH0pKSxcbiAgICAgICAgICAgICAgZWZmZWN0aXZlUnVudGltZVJvdXRlOiBudWxsLFxuICAgICAgICAgICAgICBpbmZlcmVuY2VDb3VudDogMCxcbiAgICAgICAgICAgICAgbGF0ZW5jeU1zOiAwLFxuICAgICAgICAgICAgICBwcm92aWRlckZhaWx1cmVzOiBbcHJvdmlkZXJGYWlsdXJlXSxcbiAgICAgICAgICAgICAgcHJvdmlkZXJQb2xpY2llczogcHJvdmlkZXJQcml2YWN5U3RhdHVzKFxuICAgICAgICAgICAgICAgIGRlcHMucHJvdmlkZXJzKCksXG4gICAgICAgICAgICAgICAgZGVwcy5lbnYsXG4gICAgICAgICAgICAgICksXG4gICAgICAgICAgICB9LFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IHt9KSxcbiAgICAgIH0sICF0b2tlbiA/IDQwMSA6IDUwMyk7XG4gICAgfVxuICAgIGlmIChcbiAgICAgIGRpYWdub3N0aWNNb2RlICYmXG4gICAgICAhKHN5bnRoZXRpY0RpYWdub3N0aWNcbiAgICAgICAgPyBpc1plcm9Db3N0VG9vbFJvdXRlKGFnZW50UHJvdmlkZXIsIGRlcHMuZW52KVxuICAgICAgICA6IGlzWmVyb0Nvc3RCdXNpbmVzc1JvdXRlKGFnZW50UHJvdmlkZXIsIGRlcHMuZW52KSlcbiAgICApIHtcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2Uoe1xuICAgICAgICBlcnJvcjogXCJmcmVlX2RpYWdub3N0aWNfbW9kZWxfdW5hdmFpbGFibGVcIixcbiAgICAgICAgZXJyb3JDb2RlOiBcImZyZWVfZGlhZ25vc3RpY19tb2RlbF91bmF2YWlsYWJsZVwiLFxuICAgICAgICBjb3JyZWxhdGlvbklkOiBkaWFnbm9zdGljQ29ycmVsYXRpb25JZCxcbiAgICAgIH0sIDUwMyk7XG4gICAgfVxuICAgIGNvbnN0IGNvbnZlcnNhdGlvbjogQWdlbnRNZXNzYWdlW10gPSBzeW50aGV0aWNEaWFnbm9zdGljXG4gICAgICA/IFtcbiAgICAgICAge1xuICAgICAgICAgIHJvbGU6IFwic3lzdGVtXCIsXG4gICAgICAgICAgY29udGVudDpcbiAgICAgICAgICAgIFwiWW91IGFyZSBldmFsdWF0aW5nIGFuIGFkbWluaXN0cmF0aXZlIGFnZW50IGFnYWluc3QgYSBmaWN0aW9uYWwgc3ludGhldGljIGRhdGFzZXQgb25seS4gVXNlIHRoZSBzdXBwbGllZCByZWFkLW9ubHkgdG9vbHMgdG8gZGlzY292ZXIgZmFjdHMsIHJlYXNvbiBvdmVyIHRoZSByZXR1cm5lZCBldmlkZW5jZSwgYW5kIHByb3ZpZGUgYSBjb25jaXNlIGNvbmNsdXNpb24uIEFsbCByZWNvcmRzIGFyZSBmaWN0aW9uYWwuIERvIG5vdCByZXF1ZXN0LCBpbmZlciwgb3IgZGlzY2xvc2UgcmVhbCBidXNpbmVzcyBkYXRhLiBEbyBub3QgcHJvcG9zZSBvciBleGVjdXRlIG11dGF0aW9ucy5cIixcbiAgICAgICAgfSxcbiAgICAgICAgeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogc3ludGhldGljUHJvbXB0ISB9LFxuICAgICAgXVxuICAgICAgOiBbXG4gICAgICAgIHtcbiAgICAgICAgICByb2xlOiBcInN5c3RlbVwiLFxuICAgICAgICAgIGNvbnRlbnQ6IGJ1aWxkQWRtaW5BZ2VudFN5c3RlbVByb21wdChcbiAgICAgICAgICAgIGFnZW50Q29udGV4dCA/PyB7fSxcbiAgICAgICAgICAgIFsuLi5yYXdNZXNzYWdlc10ucmV2ZXJzZSgpLmZpbmQoKG1lc3NhZ2U6IE1lc3NhZ2UpID0+XG4gICAgICAgICAgICAgIG1lc3NhZ2Uucm9sZSA9PT0gXCJ1c2VyXCJcbiAgICAgICAgICAgICk/LmNvbnRlbnQgPz8gXCJcIixcbiAgICAgICAgICApLFxuICAgICAgICB9LFxuICAgICAgICAuLi5yYXdNZXNzYWdlcy5maWx0ZXIoKG1lc3NhZ2U6IE1lc3NhZ2UpID0+XG4gICAgICAgICAgbWVzc2FnZS5yb2xlID09PSBcInVzZXJcIiB8fCBtZXNzYWdlLnJvbGUgPT09IFwiYXNzaXN0YW50XCJcbiAgICAgICAgKVxuICAgICAgICAgIC5tYXAoKG1lc3NhZ2U6IE1lc3NhZ2UpID0+ICh7XG4gICAgICAgICAgICByb2xlOiBtZXNzYWdlLnJvbGUgYXMgXCJ1c2VyXCIgfCBcImFzc2lzdGFudFwiLFxuICAgICAgICAgICAgY29udGVudDogbWVzc2FnZS5jb250ZW50LFxuICAgICAgICAgIH0pKSxcbiAgICAgIF07XG4gICAgY29uc3QgY29ycmVsYXRpb25JZCA9IGRpYWdub3N0aWNDb3JyZWxhdGlvbklkO1xuICAgIGNvbnN0IGluZmVyZW5jZURpYWdub3N0aWNzOiBEaWFnbm9zdGljW10gPSBbXTtcbiAgICBsZXQgbGFzdFVzZWRQcm92aWRlciA9IGFnZW50UHJvdmlkZXI7XG4gICAgY29uc3QgYXNrV2l0aFByb3ZpZGVyRmFpbG92ZXIgPSBhc3luYyAoXG4gICAgICBtZXNzYWdlczogQWdlbnRNZXNzYWdlW10sXG4gICAgICB0b29sczogUGljazxBZ2VudFRvb2wsIFwibmFtZVwiIHwgXCJkZXNjcmlwdGlvblwiIHwgXCJwYXJhbWV0ZXJzXCI+W10sXG4gICAgICB0b29sQ2hvaWNlOiBcImF1dG9cIiB8IFwicmVxdWlyZWRcIixcbiAgICAgIG1heFRva2VuczogbnVtYmVyLFxuICAgICAgcGhhc2U6IFwibmF0aXZlX3Rvb2xfY2FsbFwiIHwgXCJzdHJ1Y3R1cmVkX3BsYW5cIixcbiAgICApID0+IHtcbiAgICAgIGNvbnN0IGF0dGVtcHQgPSAocHJvdmlkZXI6IFByb3ZpZGVyKSA9PiB7XG4gICAgICAgIGxhc3RVc2VkUHJvdmlkZXIgPSBwcm92aWRlcjtcbiAgICAgICAgcmV0dXJuIChkZXBzLmFza1Byb3ZpZGVyVG9vbHMgPz8gYXNrUHJvdmlkZXJXaXRoVG9vbHMpKFxuICAgICAgICAgIHByb3ZpZGVyLFxuICAgICAgICAgIG1lc3NhZ2VzLFxuICAgICAgICAgIHRvb2xzLFxuICAgICAgICAgIHRvb2xDaG9pY2UsXG4gICAgICAgICAgbWF4VG9rZW5zLFxuICAgICAgICAgIHsgcGhhc2UsIG9uRGlhZ25vc3RpYzogbG9nSW5mZXJlbmNlRGlhZ25vc3RpYyB9LFxuICAgICAgICApLmNhdGNoKChlcnJvcikgPT4ge1xuICAgICAgICAgIGxvZ0luZmVyZW5jZURpYWdub3N0aWMoe1xuICAgICAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X3Byb3ZpZGVyX3JvdXRlX2Nvb2xkb3duXCIsXG4gICAgICAgICAgICBjYXRlZ29yeTogXCJpbmZlcmVuY2VcIixcbiAgICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlci5uYW1lLFxuICAgICAgICAgICAgcmVxdWVzdGVkTW9kZWxJZDogcHJvdmlkZXIubW9kZWwuc2xpY2UoMCwgMTYwKSxcbiAgICAgICAgICAgIHByb3ZpZGVyRmFpbHVyZTogZXJyb3IgaW5zdGFuY2VvZiBFcnJvclxuICAgICAgICAgICAgICA/IGVycm9yLm1lc3NhZ2Uuc2xpY2UoMCwgODApXG4gICAgICAgICAgICAgIDogXCJwcm92aWRlcl9yZXF1ZXN0X2ZhaWxlZFwiLFxuICAgICAgICAgICAgZXhlY3V0aW9uUGF0aDogXCJmYWlsdXJlXCIsXG4gICAgICAgICAgfSk7XG4gICAgICAgICAgdGhyb3cgZXJyb3I7XG4gICAgICAgIH0pO1xuICAgICAgfTtcbiAgICAgIGNvbnN0IHsgdmFsdWUgfSA9IGF3YWl0IGV4ZWN1dGVXaXRoUHJvdmlkZXJGYWlsb3ZlcihcbiAgICAgICAgYWdlbnRQcm92aWRlcnMsXG4gICAgICAgIGF0dGVtcHQsXG4gICAgICApO1xuICAgICAgcmV0dXJuIHZhbHVlO1xuICAgIH07XG4gICAgY29uc3QgbG9nSW5mZXJlbmNlRGlhZ25vc3RpYyA9IChlbnRyeTogRGlhZ25vc3RpYykgPT4ge1xuICAgICAgY29uc3QgY29ycmVsYXRlZCA9IHtcbiAgICAgICAgLi4uZW50cnksXG4gICAgICAgIC4uLihjb3JyZWxhdGlvbklkID8geyBjb3JyZWxhdGlvbklkIH0gOiB7fSksXG4gICAgICB9O1xuICAgICAgaW5mZXJlbmNlRGlhZ25vc3RpY3MucHVzaChjb3JyZWxhdGVkKTtcbiAgICAgIGRlcHMubG9nKGNvcnJlbGF0ZWQpO1xuICAgICAgaWYgKGNvcnJlbGF0ZWQuZXZlbnQgPT09IFwiYXNzaXN0YW50X21vZGVsX3JlcXVlc3RcIikge1xuICAgICAgICBjb25zdCBwcm92aWRlckZhaWx1cmUgPSBjb3JyZWxhdGVkLnByb3ZpZGVyRmFpbHVyZTtcbiAgICAgICAgY29uc3Qgc3RhdHVzID0gY29ycmVsYXRlZC5zdGF0dXM7XG4gICAgICAgIGNvbnN0IG91dGNvbWUgPVxuICAgICAgICAgIHN0YXR1cyA9PT0gNDI5IHx8IHByb3ZpZGVyRmFpbHVyZSA9PT0gXCJwcm92aWRlcl9yYXRlX2xpbWl0ZWRcIlxuICAgICAgICAgICAgPyBcInJhdGVfbGltaXRlZFwiXG4gICAgICAgICAgICA6IHR5cGVvZiBzdGF0dXMgIT09IFwibnVtYmVyXCJcbiAgICAgICAgICAgID8gXCJ1bmF2YWlsYWJsZVwiXG4gICAgICAgICAgICA6IHN0YXR1cyA+PSAyMDAgJiYgc3RhdHVzIDwgMzAwICYmIGNvcnJlbGF0ZWQucmVzcG9uc2VWYWxpZCA9PT0gdHJ1ZVxuICAgICAgICAgICAgPyBcInN1Y2NlZWRlZFwiXG4gICAgICAgICAgICA6IFwiZmFpbGVkXCI7XG4gICAgICAgIGNvbnN0IHdyaXRlID0gZGVwcy5yZWNvcmRQcm92aWRlclJlcXVlc3Q/Lih7XG4gICAgICAgICAgY29ycmVsYXRpb25JZCxcbiAgICAgICAgICBwcm92aWRlcjogbGFzdFVzZWRQcm92aWRlci5uYW1lLFxuICAgICAgICAgIG1vZGVsOiBsYXN0VXNlZFByb3ZpZGVyLm1vZGVsLFxuICAgICAgICAgIG91dGNvbWUsXG4gICAgICAgICAgLi4uKHR5cGVvZiBjb3JyZWxhdGVkLmxhdGVuY3lNcyA9PT0gXCJudW1iZXJcIlxuICAgICAgICAgICAgPyB7IGxhdGVuY3lNczogY29ycmVsYXRlZC5sYXRlbmN5TXMgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgLi4uKHR5cGVvZiBjb3JyZWxhdGVkLnByb21wdFRva2VucyA9PT0gXCJudW1iZXJcIlxuICAgICAgICAgICAgPyB7IHByb21wdFRva2VuczogY29ycmVsYXRlZC5wcm9tcHRUb2tlbnMgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgLi4uKHR5cGVvZiBjb3JyZWxhdGVkLmNvbXBsZXRpb25Ub2tlbnMgPT09IFwibnVtYmVyXCJcbiAgICAgICAgICAgID8geyBjb21wbGV0aW9uVG9rZW5zOiBjb3JyZWxhdGVkLmNvbXBsZXRpb25Ub2tlbnMgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgLi4uKHR5cGVvZiBjb3JyZWxhdGVkLnJlcG9ydGVkQ29zdFVzZCA9PT0gXCJudW1iZXJcIlxuICAgICAgICAgICAgPyB7IHJlcG9ydGVkQ29zdFVzZDogY29ycmVsYXRlZC5yZXBvcnRlZENvc3RVc2QgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgcnVudGltZVZlcnNpb246IGRlcHMuZW52KFwiREVOT19ERVBMT1lNRU5UX0lEXCIpID8/XG4gICAgICAgICAgICBcInVucmVwb3J0ZWRcIixcbiAgICAgICAgfSk7XG4gICAgICAgIGlmICh3cml0ZSkgcHJvdmlkZXJTdGF0dXNXcml0ZXMucHVzaCh3cml0ZS5jYXRjaCgoKSA9PiB7fSkpO1xuICAgICAgfVxuICAgIH07XG4gICAgY29uc3Qgc3VwYWJhc2VVcmwgPSBkZXBzLmVudihcIlNVUEFCQVNFX1VSTFwiKSA/PyBcIlwiO1xuICAgIGNvbnN0IGFub25LZXkgPSBkZXBzLmVudihcIlNVUEFCQVNFX0FOT05fS0VZXCIpID8/XG4gICAgICBkZXBzLmVudihcIlNVUEFCQVNFX1BVQkxJU0hBQkxFX0tFWVwiKSA/PyBcIlwiO1xuICAgIGlmICghc3ludGhldGljRGlhZ25vc3RpYyAmJiAoIXN1cGFiYXNlVXJsIHx8ICFhbm9uS2V5KSkge1xuICAgICAgcmV0dXJuIGpzb25SZXNwb25zZSh7IGVycm9yOiBcIkJ1c2luZXNzIHRvb2xzIGFyZSBub3QgY29uZmlndXJlZFwiIH0sIDUwMyk7XG4gICAgfVxuICAgIHRyeSB7XG4gICAgICBjb25zdCBjYWxsZXJDbGllbnQgPSBzeW50aGV0aWNEaWFnbm9zdGljXG4gICAgICAgID8gbnVsbFxuICAgICAgICA6IGNyZWF0ZUNsaWVudChzdXBhYmFzZVVybCwgYW5vbktleSwge1xuICAgICAgICAgIGdsb2JhbDogeyBoZWFkZXJzOiB7IEF1dGhvcml6YXRpb246IGBCZWFyZXIgJHt0b2tlbn1gIH0gfSxcbiAgICAgICAgICBhdXRoOiB7IHBlcnNpc3RTZXNzaW9uOiBmYWxzZSB9LFxuICAgICAgICB9KTtcbiAgICAgIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoY29udmVyc2F0aW9uLCB7XG4gICAgICAgIGFzazogKG1lc3NhZ2VzLCB0b29scywgcmVxdWVzdE9wdGlvbnMpID0+XG4gICAgICAgICAgYXNrV2l0aFByb3ZpZGVyRmFpbG92ZXIoXG4gICAgICAgICAgICBtZXNzYWdlcyxcbiAgICAgICAgICAgIHRvb2xzLFxuICAgICAgICAgICAgcmVxdWVzdE9wdGlvbnM/LnRvb2xDaG9pY2UgPz8gXCJhdXRvXCIsXG4gICAgICAgICAgICAvLyBBIHJlYWwgY2F0YWxvZyB0b29sIHJlcGx5IGNhbiBjb250YWluIGEgbG9uZyBsaXN0IG9mIHZlcmlmaWVkXG4gICAgICAgICAgICAvLyBmaWVsZHMuIEtlZXAgZGlhZ25vc3RpYyBvdXRwdXQgYm91bmRlZCwgYnV0IGxlYXZlIGVub3VnaCByb29tXG4gICAgICAgICAgICAvLyBmb3IgcmVhc29uaW5nIG1vZGVscyB0byBmaW5pc2ggYSBjb25jaXNlIGFuc3dlciBhZnRlciB1c2luZyBpdC5cbiAgICAgICAgICAgIC8vIFRoZSBzZWxlY3RlZCBmcmVlIHJlYXNvbmluZyBtb2RlbCBjYW4gc3BlbmQgbW9zdCBvZiBhIDUxMi10b2tlblxuICAgICAgICAgICAgLy8gY2VpbGluZyBvbiBpbnRlcm5hbCByZWFzb25pbmcgYW5kIHJldHVybiBjb250ZW50PW51bGwuIEtlZXAgYVxuICAgICAgICAgICAgLy8gYm91bmRlZCBidXQgdXNhYmxlIG91dHB1dCBidWRnZXQgYWZ0ZXIgaW50ZW50LXNwZWNpZmljIHNjaGVtYVxuICAgICAgICAgICAgLy8gc2VsZWN0aW9uIGhhcyByZWR1Y2VkIHRoZSByZXF1ZXN0IGNvbnRleHQuXG4gICAgICAgICAgICBkaWFnbm9zdGljTW9kZSA/IDc2OCA6IDY0MCxcbiAgICAgICAgICAgIFwibmF0aXZlX3Rvb2xfY2FsbFwiLFxuICAgICAgICAgICksXG4gICAgICAgIGFza1N0cnVjdHVyZWRQbGFuOiBhc3luYyAobWVzc2FnZXMsIHRvb2xzKSA9PiB7XG4gICAgICAgICAgY29uc3Qgc2VsZWN0ZWRUb29scyA9IHRvb2xzLmZpbHRlcigodG9vbCkgPT5cbiAgICAgICAgICAgICFkaWFnbm9zdGljTW9kZSB8fCB0b29sLnJpc2sgPT09IFwicmVhZF9vbmx5XCJcbiAgICAgICAgICApO1xuICAgICAgICAgIGNvbnN0IGFsbG93ZWQgPSBzZWxlY3RlZFRvb2xzLm1hcCgodG9vbCkgPT4gKHtcbiAgICAgICAgICAgIG5hbWU6IHRvb2wubmFtZSxcbiAgICAgICAgICAgIHBhcmFtZXRlcnM6IHRvb2wucGFyYW1ldGVycyxcbiAgICAgICAgICAgIGRlcGVuZGVuY2llczogW1xuICAgICAgICAgICAgICAuLi4odG9vbC5yZXF1aXJlc0NvbnRleHQgPyBbdG9vbC5yZXF1aXJlc0NvbnRleHRdIDogW10pLFxuICAgICAgICAgICAgICAuLi4odG9vbC5yZXF1aXJlc0NvbnRleHRzID8/IFtdKSxcbiAgICAgICAgICAgIF0sXG4gICAgICAgICAgICBldmlkZW5jZUtleTogdG9vbC5ldmlkZW5jZUtleSxcbiAgICAgICAgICAgIGNvbnRleHRLZXk6IHRvb2wuY29udGV4dEtleSxcbiAgICAgICAgICAgIHJpc2s6IHRvb2wucmlzayxcbiAgICAgICAgICB9KSk7XG4gICAgICAgICAgY29uc3QgcmVxdWVzdCA9IFtcbiAgICAgICAgICAgIHtcbiAgICAgICAgICAgICAgcm9sZTogXCJzeXN0ZW1cIiBhcyBjb25zdCxcbiAgICAgICAgICAgICAgY29udGVudDpcbiAgICAgICAgICAgICAgICBgWW91IGFyZSBhIHNhZmUgYWRtaW5pc3RyYXRpdmUgdGFzayBwbGFubmVyLiBJbmZlciB0aGUgdXNlcidzIG9iamVjdGl2ZSBmcm9tIHRoZSBjb252ZXJzYXRpb24gYW5kIGNyZWF0ZSBhIGNvbXBhY3QgZGVwZW5kZW5jeS1hd2FyZSBleGVjdXRpb24gcGxhbiB1c2luZyBvbmx5IHRoZSByZXZpZXdlZCBjYXBhYmlsaXRpZXMgYmVsb3cuIFJldHVybiBvbmx5IEpTT04gbWF0Y2hpbmcge1widmVyc2lvblwiOjIsXCJvYmplY3RpdmVcIjpcIi4uLlwiLFwicmVxdWlyZWRFdmlkZW5jZVwiOltcImV2aWRlbmNlX2tleVwiXSxcInRhc2tzXCI6W3tcImlkXCI6XCJzdGVwX2lkXCIsXCJ0b29sXCI6XCJjYXBhYmlsaXR5X25hbWVcIixcImFyZ3VtZW50c1wiOnt9LFwiZGVwZW5kc09uXCI6W1wic3RlcF9pZFwiXSxcInJlcXVpcmVzRXZpZGVuY2VcIjpbXCJldmlkZW5jZV9rZXlcIl19XX0uIFVzZSBpbmRlcGVuZGVudCBhdXRob3JpemVkIHJlYWRzIHdoZW4gdXNlZnVsOyBkZWNsYXJlIGRlcGVuZGVuY2llcyBmb3IgYW55IHJlYWQgcmVxdWlyaW5nIHByaW9yIHZlcmlmaWVkIGNvbnRleHQuIE5ldmVyIGludmVudCBpZGVudGlmaWVycyBvciB1bnN1cHBvcnRlZCBhcmd1bWVudHMuIElmIGEgcmVxdWlyZWQgdmFsdWUgY2Fubm90IGJlIHJlc29sdmVkIGZyb20gY3VycmVudCBldmlkZW5jZSwgcmV0dXJuIGFuIGVtcHR5IHRhc2tzIGFycmF5IGFuZCBhc2sgb25lIGNvbmNpc2UgY2xhcmlmaWNhdGlvbiBxdWVzdGlvbiBpbiBvYmplY3RpdmUuIENhcGFiaWxpdGllczogJHtcbiAgICAgICAgICAgICAgICAgIEpTT04uc3RyaW5naWZ5KGFsbG93ZWQpXG4gICAgICAgICAgICAgICAgfWAsXG4gICAgICAgICAgICB9LFxuICAgICAgICAgICAgLi4ubWVzc2FnZXMsXG4gICAgICAgICAgXTtcbiAgICAgICAgICBjb25zdCByZXBseSA9IGF3YWl0IGFza1dpdGhQcm92aWRlckZhaWxvdmVyKFxuICAgICAgICAgICAgcmVxdWVzdCxcbiAgICAgICAgICAgIFtdLFxuICAgICAgICAgICAgXCJhdXRvXCIsXG4gICAgICAgICAgICBkaWFnbm9zdGljTW9kZSA/IDc2OCA6IDM4NCxcbiAgICAgICAgICAgIFwic3RydWN0dXJlZF9wbGFuXCIsXG4gICAgICAgICAgKTtcbiAgICAgICAgICAvLyBWYWxpZGF0ZSBoZXJlIHRvbywgYmVmb3JlIHRoZSBwbGFubmVyIHJlc3VsdCByZWFjaGVzIHRoZSBleGVjdXRpb24gbG9vcC5cbiAgICAgICAgICB0cnkge1xuICAgICAgICAgICAgY29uc3QgY2FsbHMgPSBwYXJzZVN0cnVjdHVyZWRUb29sUGxhbihyZXBseS50ZXh0LCBzZWxlY3RlZFRvb2xzLCA0KTtcbiAgICAgICAgICAgIGxvZ0luZmVyZW5jZURpYWdub3N0aWMoe1xuICAgICAgICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfc3RydWN0dXJlZF9wbGFuX3ZhbGlkYXRpb25cIixcbiAgICAgICAgICAgICAgY2F0ZWdvcnk6IFwiaW5mZXJlbmNlXCIsXG4gICAgICAgICAgICAgIHByb3ZpZGVyOiBsYXN0VXNlZFByb3ZpZGVyLm5hbWUsXG4gICAgICAgICAgICAgIHJlcXVlc3RlZE1vZGVsSWQ6IGxhc3RVc2VkUHJvdmlkZXIubW9kZWwuc2xpY2UoMCwgMTYwKSxcbiAgICAgICAgICAgICAgc3RydWN0dXJlZE91dHB1dFZhbGlkOiB0cnVlLFxuICAgICAgICAgICAgICB0b29sQ2FsbENvdW50OiBjYWxscy5sZW5ndGgsXG4gICAgICAgICAgICAgIGV4ZWN1dGlvblBhdGg6IFwibW9kZWxfc3RydWN0dXJlZF9wbGFuXCIsXG4gICAgICAgICAgICB9KTtcbiAgICAgICAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgICAgICAgY29uc3QgY29kZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogXCJcIjtcbiAgICAgICAgICAgIGxvZ0luZmVyZW5jZURpYWdub3N0aWMoe1xuICAgICAgICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfc3RydWN0dXJlZF9wbGFuX3ZhbGlkYXRpb25cIixcbiAgICAgICAgICAgICAgY2F0ZWdvcnk6IFwiaW5mZXJlbmNlXCIsXG4gICAgICAgICAgICAgIHByb3ZpZGVyOiBsYXN0VXNlZFByb3ZpZGVyLm5hbWUsXG4gICAgICAgICAgICAgIHJlcXVlc3RlZE1vZGVsSWQ6IGxhc3RVc2VkUHJvdmlkZXIubW9kZWwuc2xpY2UoMCwgMTYwKSxcbiAgICAgICAgICAgICAgc3RydWN0dXJlZE91dHB1dFZhbGlkOiBmYWxzZSxcbiAgICAgICAgICAgICAgcHJvdmlkZXJGYWlsdXJlOlxuICAgICAgICAgICAgICAgIFtcImludmFsaWRfc3RydWN0dXJlZF9wbGFuXCIsIFwiaW52YWxpZF90b29sX2FyZ3VtZW50c1wiXS5pbmNsdWRlcyhcbiAgICAgICAgICAgICAgICAgICAgY29kZSxcbiAgICAgICAgICAgICAgICAgIClcbiAgICAgICAgICAgICAgICAgID8gY29kZVxuICAgICAgICAgICAgICAgICAgOiBcImludmFsaWRfc3RydWN0dXJlZF9wbGFuXCIsXG4gICAgICAgICAgICAgIGV4ZWN1dGlvblBhdGg6IFwiZmFpbHVyZVwiLFxuICAgICAgICAgICAgfSk7XG4gICAgICAgICAgICB0aHJvdyBlcnJvcjtcbiAgICAgICAgICB9XG4gICAgICAgICAgcmV0dXJuIHJlcGx5O1xuICAgICAgICB9LFxuICAgICAgICBkZXRlcm1pbmlzdGljUGxhbjogKG1lc3NhZ2VzLCB0b29scywgY29udGV4dCkgPT5cbiAgICAgICAgICBidWlsZEV4cGxpY2l0UHJvZHVjdENyZWF0aW9uUGxhbihtZXNzYWdlcywgdG9vbHMsIGNvbnRleHQpID8/XG4gICAgICAgICAgICBidWlsZEV4cGxpY2l0Q2F0YWxvZ1NlYXJjaFBsYW4obWVzc2FnZXMsIHRvb2xzKSA/P1xuICAgICAgICAgICAgYnVpbGRTYWxlc0ludmVudG9yeVJlY292ZXJ5UGxhbihtZXNzYWdlcywgdG9vbHMsIGNvbnRleHQpLFxuICAgICAgICBleGVjdXRlOiBzeW50aGV0aWNEaWFnbm9zdGljXG4gICAgICAgICAgPyBleGVjdXRlU3ludGhldGljRGlhZ25vc3RpY1Rvb2xcbiAgICAgICAgICA6IGNyZWF0ZUNhbGxlclJwYyhjYWxsZXJDbGllbnQhKSxcbiAgICAgICAgbWF4SXRlcmF0aW9uczogNSxcbiAgICAgICAgbWF4VG9vbENhbGxzOiA2LFxuICAgICAgICBtYXhJbmZlcmVuY2VUaW1lTXM6IGRpYWdub3N0aWNNb2RlID8gMzAwMDAgOiA2MDAwMCxcbiAgICAgICAgdG9vbFRpbWVvdXRNczogODAwMCxcbiAgICAgICAgcmVhZE9ubHlEaWFnbm9zdGljOiBkaWFnbm9zdGljTW9kZSxcbiAgICAgICAgaW5pdGlhbENvbnRleHQ6IHN5bnRoZXRpY0RpYWdub3N0aWMgPyB7fSA6IGFnZW50Q29udGV4dCA/PyB7fSxcbiAgICAgICAgLi4uKHN5bnRoZXRpY0RpYWdub3N0aWNcbiAgICAgICAgICA/IHsgcmVnaXN0cnk6IGNyZWF0ZVN5bnRoZXRpY0RpYWdub3N0aWNSZWdpc3RyeSgpIH1cbiAgICAgICAgICA6IHt9KSxcbiAgICAgICAgb25Vc2FnZTogYXN5bmMgKHVzYWdlLCBsYXRlbmN5TXMpID0+IHtcbiAgICAgICAgICBjb25zdCBub3JtYWxpemVkID0gdXNhZ2UgJiYgdHlwZW9mIHVzYWdlID09PSBcIm9iamVjdFwiXG4gICAgICAgICAgICA/IHVzYWdlIGFzIFByb3ZpZGVyVXNhZ2VcbiAgICAgICAgICAgIDogdW5kZWZpbmVkO1xuICAgICAgICAgIHRyeSB7XG4gICAgICAgICAgICBhd2FpdCBkZXBzLnJlY29yZFVzYWdlPy4oXG4gICAgICAgICAgICAgIGxhc3RVc2VkUHJvdmlkZXIubmFtZSxcbiAgICAgICAgICAgICAgbGFzdFVzZWRQcm92aWRlci5tb2RlbCxcbiAgICAgICAgICAgICAgbm9ybWFsaXplZCxcbiAgICAgICAgICAgICAgbGF0ZW5jeU1zLFxuICAgICAgICAgICAgKTtcbiAgICAgICAgICB9IGNhdGNoIHtcbiAgICAgICAgICAgIGRlcHMubG9nKHtcbiAgICAgICAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X3VzYWdlX3JlY29yZF9mYWlsZWRcIixcbiAgICAgICAgICAgICAgY2F0ZWdvcnk6IFwidXNhZ2VcIixcbiAgICAgICAgICAgICAgcHJvdmlkZXI6IGxhc3RVc2VkUHJvdmlkZXIubmFtZSxcbiAgICAgICAgICAgICAgc3RhdHVzOiA1MDAsXG4gICAgICAgICAgICB9KTtcbiAgICAgICAgICB9XG4gICAgICAgIH0sXG4gICAgICAgIG9uVG9vbE91dGNvbWU6IChlbnRyeSkgPT5cbiAgICAgICAgICBsb2dJbmZlcmVuY2VEaWFnbm9zdGljKHtcbiAgICAgICAgICAgIGV2ZW50OiBcImFzc2lzdGFudF9hZ2VudF90b29sXCIsXG4gICAgICAgICAgICBjYXRlZ29yeTogXCJhZ2VudF90b29sXCIsXG4gICAgICAgICAgICB0b29sOiBlbnRyeS50b29sLFxuICAgICAgICAgICAgdG9vbE9rOiBlbnRyeS5vayxcbiAgICAgICAgICAgIC4uLihlbnRyeS5yZXVzZWQgPyB7IHJldXNlZDogdHJ1ZSB9IDoge30pLFxuICAgICAgICAgICAgbGF0ZW5jeU1zOiBlbnRyeS5sYXRlbmN5TXMsXG4gICAgICAgICAgICAuLi4oZW50cnkuZmFpbHVyZVJlYXNvblxuICAgICAgICAgICAgICA/IHsgdG9vbEZhaWx1cmU6IGVudHJ5LmZhaWx1cmVSZWFzb24gfVxuICAgICAgICAgICAgICA6IHt9KSxcbiAgICAgICAgICB9KSxcbiAgICAgIH0pO1xuICAgICAgY29uc3QgcmVjb3ZlcnlSZWFzb24gPSBjbGFzc2lmeUFnZW50UmVjb3ZlcnlSZWFzb24oXG4gICAgICAgIHJlc3VsdC5wbGFubmluZ1NvdXJjZXMsXG4gICAgICAgIGluZmVyZW5jZURpYWdub3N0aWNzLFxuICAgICAgKTtcbiAgICAgIGNvbnN0IG1vZGVsUmVxdWVzdHMgPSBpbmZlcmVuY2VEaWFnbm9zdGljcy5maWx0ZXIoKGVudHJ5KSA9PlxuICAgICAgICBlbnRyeS5ldmVudCA9PT0gXCJhc3Npc3RhbnRfbW9kZWxfcmVxdWVzdFwiXG4gICAgICApO1xuICAgICAgY29uc3Qgc3RydWN0dXJlZFZhbGlkYXRpb25zID0gaW5mZXJlbmNlRGlhZ25vc3RpY3MuZmlsdGVyKChlbnRyeSkgPT5cbiAgICAgICAgZW50cnkuZXZlbnQgPT09IFwiYXNzaXN0YW50X3N0cnVjdHVyZWRfcGxhbl92YWxpZGF0aW9uXCJcbiAgICAgICk7XG4gICAgICBjb25zdCBzdW1Vc2FnZSA9IChcbiAgICAgICAga2V5OiBcInByb21wdFRva2Vuc1wiIHwgXCJjb21wbGV0aW9uVG9rZW5zXCIgfCBcInRvdGFsVG9rZW5zXCIsXG4gICAgICApID0+IHtcbiAgICAgICAgY29uc3Qgc2FtcGxlcyA9IG1vZGVsUmVxdWVzdHNcbiAgICAgICAgICAubWFwKChlbnRyeSkgPT4gZW50cnlba2V5XSlcbiAgICAgICAgICAuZmlsdGVyKCh2YWx1ZSk6IHZhbHVlIGlzIG51bWJlciA9PlxuICAgICAgICAgICAgdHlwZW9mIHZhbHVlID09PSBcIm51bWJlclwiICYmIE51bWJlci5pc0Zpbml0ZSh2YWx1ZSkgJiYgdmFsdWUgPj0gMFxuICAgICAgICAgICk7XG4gICAgICAgIHJldHVybiBzYW1wbGVzLmxlbmd0aFxuICAgICAgICAgID8gc2FtcGxlcy5yZWR1Y2UoKHN1bSwgdmFsdWUpID0+IHN1bSArIHZhbHVlLCAwKVxuICAgICAgICAgIDogdW5kZWZpbmVkO1xuICAgICAgfTtcbiAgICAgIGNvbnN0IHJlcG9ydGVkQ29zdHMgPSBtb2RlbFJlcXVlc3RzXG4gICAgICAgIC5tYXAoKGVudHJ5KSA9PiBlbnRyeS5yZXBvcnRlZENvc3RVc2QpXG4gICAgICAgIC5maWx0ZXIoKHZhbHVlKTogdmFsdWUgaXMgbnVtYmVyID0+XG4gICAgICAgICAgdHlwZW9mIHZhbHVlID09PSBcIm51bWJlclwiICYmIE51bWJlci5pc0Zpbml0ZSh2YWx1ZSkgJiYgdmFsdWUgPj0gMFxuICAgICAgICApO1xuICAgICAgY29uc3QgZGlhZ25vc3RpY1N1bW1hcnkgPSBkaWFnbm9zdGljTW9kZVxuICAgICAgICA/IHtcbiAgICAgICAgICBjb3JyZWxhdGlvbklkLFxuICAgICAgICAgIHJ1bnRpbWVGdW5jdGlvbjogXCJhZG1pbi1haS1hZ2VudFwiLFxuICAgICAgICAgIHJ1bnRpbWVWZXJzaW9uOiBkZXBzLmVudihcIkRFTk9fREVQTE9ZTUVOVF9JRFwiKSA/P1xuICAgICAgICAgICAgXCJ1bnJlcG9ydGVkXCIsXG4gICAgICAgICAgZnJlZU9ubHlFbmZvcmNlZDogZnJlZU9ubHksXG4gICAgICAgICAgcHJpdmFjeVByb3RlY3Rpb25TdGF0dXM6IFwiYWN0aXZlXCIsXG4gICAgICAgICAgZGF0YU1vZGU6IHN5bnRoZXRpY0RpYWdub3N0aWNcbiAgICAgICAgICAgID8gXCJzeW50aGV0aWNfb25seVwiXG4gICAgICAgICAgICA6IFwiYXV0aG9yaXplZF9idXNpbmVzc19kYXRhXCIsXG4gICAgICAgICAgcHJvdmlkZXJQb2xpY2llczogcHJvdmlkZXJQcml2YWN5U3RhdHVzKFxuICAgICAgICAgICAgZGVwcy5wcm92aWRlcnMoKSxcbiAgICAgICAgICAgIGRlcHMuZW52LFxuICAgICAgICAgICksXG4gICAgICAgICAgY29uZmlndXJlZFJvdXRlczogZGVwcy5wcm92aWRlcnMoKS5tYXAoKHByb3ZpZGVyKSA9PiAoe1xuICAgICAgICAgICAgcHJvdmlkZXI6IHByb3ZpZGVyLm5hbWUsXG4gICAgICAgICAgICBtb2RlbDogcHJvdmlkZXIubW9kZWwsXG4gICAgICAgICAgfSkpLFxuICAgICAgICAgIGVmZmVjdGl2ZVJ1bnRpbWVSb3V0ZToge1xuICAgICAgICAgICAgcHJvdmlkZXI6IGxhc3RVc2VkUHJvdmlkZXIubmFtZSxcbiAgICAgICAgICAgIG1vZGVsOiBsYXN0VXNlZFByb3ZpZGVyLm1vZGVsLFxuICAgICAgICAgIH0sXG4gICAgICAgICAgaW5mZXJlbmNlQ291bnQ6IG1vZGVsUmVxdWVzdHMubGVuZ3RoLFxuICAgICAgICAgIHByb3ZpZGVyOiBsYXN0VXNlZFByb3ZpZGVyLm5hbWUsXG4gICAgICAgICAgcmVxdWVzdGVkTW9kZWxJZDogbGFzdFVzZWRQcm92aWRlci5tb2RlbCxcbiAgICAgICAgICBwcm92aWRlclJvdXRlc1RyaWVkOiBbXG4gICAgICAgICAgICAuLi5uZXcgU2V0KFxuICAgICAgICAgICAgICBtb2RlbFJlcXVlc3RzLm1hcCgoZW50cnkpID0+IGVudHJ5LnByb3ZpZGVyKS5maWx0ZXIoKFxuICAgICAgICAgICAgICAgIHZhbHVlLFxuICAgICAgICAgICAgICApOiB2YWx1ZSBpcyBzdHJpbmcgPT4gdHlwZW9mIHZhbHVlID09PSBcInN0cmluZ1wiKSxcbiAgICAgICAgICAgICksXG4gICAgICAgICAgXSxcbiAgICAgICAgICBwcm92aWRlckF2YWlsYWJpbGl0eTogYWdlbnRQcm92aWRlcnMubWFwKChwcm92aWRlcikgPT4ge1xuICAgICAgICAgICAgY29uc3QgY29vbGRvd25NcyA9IHByb3ZpZGVyQ29vbGRvd25SZW1haW5pbmcocHJvdmlkZXIpO1xuICAgICAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICAgICAgcHJvdmlkZXI6IHByb3ZpZGVyLm5hbWUsXG4gICAgICAgICAgICAgIG1vZGVsOiBwcm92aWRlci5tb2RlbCxcbiAgICAgICAgICAgICAgYXZhaWxhYmxlOiBjb29sZG93bk1zID09PSAwLFxuICAgICAgICAgICAgICAuLi4oY29vbGRvd25NcyA+IDBcbiAgICAgICAgICAgICAgICA/IHsgY29vbGRvd25TZWNvbmRzOiBNYXRoLmNlaWwoY29vbGRvd25NcyAvIDEwMDApIH1cbiAgICAgICAgICAgICAgICA6IHt9KSxcbiAgICAgICAgICAgIH07XG4gICAgICAgICAgfSksXG4gICAgICAgICAgLi4uKG1vZGVsUmVxdWVzdHMuYXQoLTEpPy5yZXNvbHZlZE1vZGVsSWRcbiAgICAgICAgICAgID8geyByZXNvbHZlZE1vZGVsSWQ6IG1vZGVsUmVxdWVzdHMuYXQoLTEpPy5yZXNvbHZlZE1vZGVsSWQgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgc3RhdHVzZXM6IG1vZGVsUmVxdWVzdHNcbiAgICAgICAgICAgIC5tYXAoKGVudHJ5KSA9PiBlbnRyeS5zdGF0dXMpXG4gICAgICAgICAgICAuZmlsdGVyKChzdGF0dXMpOiBzdGF0dXMgaXMgbnVtYmVyID0+IHR5cGVvZiBzdGF0dXMgPT09IFwibnVtYmVyXCIpLFxuICAgICAgICAgIGxhdGVuY3lNczogbW9kZWxSZXF1ZXN0cy5yZWR1Y2UoXG4gICAgICAgICAgICAoc3VtLCBlbnRyeSkgPT4gc3VtICsgKGVudHJ5LmxhdGVuY3lNcyA/PyAwKSxcbiAgICAgICAgICAgIDAsXG4gICAgICAgICAgKSxcbiAgICAgICAgICBwcm92aWRlckZhaWx1cmVzOiBbXG4gICAgICAgICAgICAuLi5uZXcgU2V0KFxuICAgICAgICAgICAgICBtb2RlbFJlcXVlc3RzXG4gICAgICAgICAgICAgICAgLm1hcCgoZW50cnkpID0+IGVudHJ5LnByb3ZpZGVyRmFpbHVyZSlcbiAgICAgICAgICAgICAgICAuZmlsdGVyKChmYWlsdXJlKTogZmFpbHVyZSBpcyBzdHJpbmcgPT5cbiAgICAgICAgICAgICAgICAgIHR5cGVvZiBmYWlsdXJlID09PSBcInN0cmluZ1wiXG4gICAgICAgICAgICAgICAgKSxcbiAgICAgICAgICAgICksXG4gICAgICAgICAgXSxcbiAgICAgICAgICBmaW5pc2hSZWFzb25zOiBtb2RlbFJlcXVlc3RzXG4gICAgICAgICAgICAubWFwKChlbnRyeSkgPT4gZW50cnkuZmluaXNoUmVhc29uKVxuICAgICAgICAgICAgLmZpbHRlcigocmVhc29uKTogcmVhc29uIGlzIHN0cmluZyA9PiB0eXBlb2YgcmVhc29uID09PSBcInN0cmluZ1wiKSxcbiAgICAgICAgICBwcm92aWRlclJlc3BvbnNlU2hhcGVzOiBbXG4gICAgICAgICAgICAuLi5uZXcgU2V0KFxuICAgICAgICAgICAgICBtb2RlbFJlcXVlc3RzXG4gICAgICAgICAgICAgICAgLm1hcCgoZW50cnkpID0+IGVudHJ5LnByb3ZpZGVyUmVzcG9uc2VTaGFwZSlcbiAgICAgICAgICAgICAgICAuZmlsdGVyKChzaGFwZSk6IHNoYXBlIGlzIHN0cmluZyA9PiB0eXBlb2Ygc2hhcGUgPT09IFwic3RyaW5nXCIpLFxuICAgICAgICAgICAgKSxcbiAgICAgICAgICBdLFxuICAgICAgICAgIHJlc3BvbnNlVmFsaWQ6IG1vZGVsUmVxdWVzdHMubGVuZ3RoID4gMCAmJlxuICAgICAgICAgICAgbW9kZWxSZXF1ZXN0cy5hdCgtMSk/LnJlc3BvbnNlVmFsaWQgPT09IHRydWUsXG4gICAgICAgICAgbmF0aXZlVG9vbENhbGxDb3VudDogbW9kZWxSZXF1ZXN0c1xuICAgICAgICAgICAgLmZpbHRlcigoZW50cnkpID0+IGVudHJ5LnBoYXNlID09PSBcIm5hdGl2ZV90b29sX2NhbGxcIilcbiAgICAgICAgICAgIC5yZWR1Y2UoKHN1bSwgZW50cnkpID0+IHN1bSArIChlbnRyeS50b29sQ2FsbENvdW50ID8/IDApLCAwKSxcbiAgICAgICAgICBzdHJ1Y3R1cmVkUGxhbkF0dGVtcHRlZDogc3RydWN0dXJlZFZhbGlkYXRpb25zLmxlbmd0aCA+IDAgfHxcbiAgICAgICAgICAgIG1vZGVsUmVxdWVzdHMuc29tZSgoZW50cnkpID0+IGVudHJ5LnBoYXNlID09PSBcInN0cnVjdHVyZWRfcGxhblwiKSxcbiAgICAgICAgICAuLi4oc3RydWN0dXJlZFZhbGlkYXRpb25zLmxlbmd0aFxuICAgICAgICAgICAgPyB7XG4gICAgICAgICAgICAgIHN0cnVjdHVyZWRQbGFuVmFsaWQ6IHN0cnVjdHVyZWRWYWxpZGF0aW9ucy5hdCgtMSlcbiAgICAgICAgICAgICAgICA/LnN0cnVjdHVyZWRPdXRwdXRWYWxpZCA9PT0gdHJ1ZSxcbiAgICAgICAgICAgIH1cbiAgICAgICAgICAgIDoge30pLFxuICAgICAgICAgIC4uLihzdW1Vc2FnZShcInByb21wdFRva2Vuc1wiKSAhPT0gdW5kZWZpbmVkXG4gICAgICAgICAgICA/IHsgcHJvbXB0VG9rZW5zOiBzdW1Vc2FnZShcInByb21wdFRva2Vuc1wiKSB9XG4gICAgICAgICAgICA6IHt9KSxcbiAgICAgICAgICAuLi4oc3VtVXNhZ2UoXCJjb21wbGV0aW9uVG9rZW5zXCIpICE9PSB1bmRlZmluZWRcbiAgICAgICAgICAgID8geyBjb21wbGV0aW9uVG9rZW5zOiBzdW1Vc2FnZShcImNvbXBsZXRpb25Ub2tlbnNcIikgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgLi4uKHN1bVVzYWdlKFwidG90YWxUb2tlbnNcIikgIT09IHVuZGVmaW5lZFxuICAgICAgICAgICAgPyB7IHRvdGFsVG9rZW5zOiBzdW1Vc2FnZShcInRvdGFsVG9rZW5zXCIpIH1cbiAgICAgICAgICAgIDoge30pLFxuICAgICAgICAgIC4uLihyZXBvcnRlZENvc3RzLmxlbmd0aFxuICAgICAgICAgICAgPyB7XG4gICAgICAgICAgICAgIHJlcG9ydGVkQ29zdFVzZDogcmVwb3J0ZWRDb3N0cy5yZWR1Y2UoXG4gICAgICAgICAgICAgICAgKHN1bSwgdmFsdWUpID0+IHN1bSArIHZhbHVlLFxuICAgICAgICAgICAgICAgIDAsXG4gICAgICAgICAgICAgICksXG4gICAgICAgICAgICB9XG4gICAgICAgICAgICA6IHt9KSxcbiAgICAgICAgICAuLi4ocmVjb3ZlcnlSZWFzb24gPyB7IHJlY292ZXJ5UmVhc29uIH0gOiB7fSksXG4gICAgICAgICAgcGxhbm5pbmdTb3VyY2VzOiByZXN1bHQucGxhbm5pbmdTb3VyY2VzLFxuICAgICAgICAgIHNlbGVjdGVkVG9vbHM6IHJlc3VsdC50cmFjZS5tYXAoKGVudHJ5KSA9PiBlbnRyeS50b29sKS5zbGljZSgwLCA0KSxcbiAgICAgICAgfVxuICAgICAgICA6IHVuZGVmaW5lZDtcbiAgICAgIGRlcHMubG9nKHtcbiAgICAgICAgZXZlbnQ6IFwiYWRtaW5fYWdlbnRfY29tcGxldGVkXCIsXG4gICAgICAgIGNhdGVnb3J5OiBcImFnZW50XCIsXG4gICAgICAgIC4uLihjb3JyZWxhdGlvbklkID8geyBjb3JyZWxhdGlvbklkIH0gOiB7fSksXG4gICAgICAgIHByb3ZpZGVyOiBsYXN0VXNlZFByb3ZpZGVyLm5hbWUsXG4gICAgICAgIHN0YXR1czogMjAwLFxuICAgICAgICBwbGFubmluZ1NvdXJjZXM6IHJlc3VsdC5wbGFubmluZ1NvdXJjZXMsXG4gICAgICAgIC4uLihyZWNvdmVyeVJlYXNvbiA/IHsgcmVjb3ZlcnlSZWFzb24gfSA6IHt9KSxcbiAgICAgIH0pO1xuICAgICAgYXdhaXQgUHJvbWlzZS5hbGxTZXR0bGVkKHByb3ZpZGVyU3RhdHVzV3JpdGVzKTtcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2Uoe1xuICAgICAgICB0ZXh0OiByZXN1bHQudGV4dCxcbiAgICAgICAgdG9waWM6IFwiYWRtaW5fYWdlbnRcIixcbiAgICAgICAgcHJvdmlkZXI6IGxhc3RVc2VkUHJvdmlkZXIubmFtZSxcbiAgICAgICAgbW9kZWw6IGxhc3RVc2VkUHJvdmlkZXIubW9kZWwsXG4gICAgICAgIHRhc2s6IHtcbiAgICAgICAgICBzdGF0ZTogcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb25cbiAgICAgICAgICAgID8gXCJwZW5kaW5nX2NvbmZpcm1hdGlvblwiXG4gICAgICAgICAgICA6IHJlc3VsdC5zdGF0ZSxcbiAgICAgICAgICBpdGVyYXRpb25zOiByZXN1bHQuaXRlcmF0aW9ucyxcbiAgICAgICAgICBleGVjdXRpb25zOiByZXN1bHQudHJhY2UsXG4gICAgICAgICAgcGxhbm5pbmdTb3VyY2VzOiByZXN1bHQucGxhbm5pbmdTb3VyY2VzLFxuICAgICAgICAgIC4uLihyZWNvdmVyeVJlYXNvbiA/IHsgcmVjb3ZlcnlSZWFzb24gfSA6IHt9KSxcbiAgICAgICAgICAuLi4odHlwZW9mIChyZXN1bHQgYXMgeyByZXRyeUFmdGVyU2Vjb25kcz86IHVua25vd24gfSlcbiAgICAgICAgICAgICAgLnJldHJ5QWZ0ZXJTZWNvbmRzID09PSBcIm51bWJlclwiXG4gICAgICAgICAgICA/IHtcbiAgICAgICAgICAgICAgcmV0cnlBZnRlclNlY29uZHM6IChyZXN1bHQgYXMgeyByZXRyeUFmdGVyU2Vjb25kczogbnVtYmVyIH0pXG4gICAgICAgICAgICAgICAgLnJldHJ5QWZ0ZXJTZWNvbmRzLFxuICAgICAgICAgICAgfVxuICAgICAgICAgICAgOiB7fSksXG4gICAgICAgICAgcmVzdWx0czogcmVzdWx0LnJlc3VsdENhcmRzLFxuICAgICAgICAgIGFnZW50Q29udGV4dDogcmVzdWx0LmNvbnRpbnVhdGlvbkNvbnRleHQsXG4gICAgICAgICAgLi4uKGRpYWdub3N0aWNTdW1tYXJ5ID8geyBkaWFnbm9zdGljczogZGlhZ25vc3RpY1N1bW1hcnkgfSA6IHt9KSxcbiAgICAgICAgICAuLi4ocmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb25cbiAgICAgICAgICAgID8geyBjb25maXJtYXRpb246IHJlc3VsdC5wZW5kaW5nQ29uZmlybWF0aW9uIH1cbiAgICAgICAgICAgIDoge30pLFxuICAgICAgICB9LFxuICAgICAgfSwgMjAwKTtcbiAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgY29uc3QgY29kZSA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgPyBlcnJvci5tZXNzYWdlIDogXCJhZ2VudF9mYWlsZWRcIjtcbiAgICAgIGNvbnN0IGtub3duRmFpbHVyZXMgPSBuZXcgU2V0KFtcbiAgICAgICAgXCJhbGxfemVyb19jb3N0X3Byb3ZpZGVyX3JvdXRlc190ZW1wb3JhcmlseV91bmF2YWlsYWJsZVwiLFxuICAgICAgICBcImFnZW50X2ZhaWxlZFwiLFxuICAgICAgICBcImFnZW50X2l0ZXJhdGlvbl9saW1pdFwiLFxuICAgICAgICBcImVtcHR5X2FnZW50X3Jlc3BvbnNlXCIsXG4gICAgICAgIFwiaW52YWxpZF9hZ2VudF9jb250aW51YXRpb25fY29udGV4dFwiLFxuICAgICAgICBcImludmFsaWRfY2FwYWJpbGl0eV9zZWxlY3Rpb25cIixcbiAgICAgICAgXCJpbnZhbGlkX3Byb3ZpZGVyX3Jlc3BvbnNlXCIsXG4gICAgICAgIFwiaW52YWxpZF9wcm92aWRlcl90b29sX2NhbGxcIixcbiAgICAgICAgXCJpbnZhbGlkX3Rvb2xfY2FsbF9pZHNcIixcbiAgICAgICAgXCJtdWx0aXBsZV93cml0ZV9wcmV2aWV3c19ub3RfYWxsb3dlZFwiLFxuICAgICAgICBcInRvb2xfY2FsbF9saW1pdFwiLFxuICAgICAgXSk7XG4gICAgICBjb25zdCBzYWZlRmFpbHVyZUNvZGUgPVxuICAgICAgICAvXnByb3ZpZGVyX2h0dHBfKDQwMHw0MDF8NDAzfDQwOHw0MDl8NDEzfDQyOXw1MDB8NTAyfDUwM3w1MDQpJC8udGVzdChcbiAgICAgICAgICAgIGNvZGUsXG4gICAgICAgICAgKVxuICAgICAgICAgID8gY29kZVxuICAgICAgICAgIDoga25vd25GYWlsdXJlcy5oYXMoY29kZSlcbiAgICAgICAgICA/IGNvZGVcbiAgICAgICAgICA6IFwiYWdlbnRfaW50ZXJuYWxfZXJyb3JcIjtcbiAgICAgIGRlcHMubG9nKHtcbiAgICAgICAgZXZlbnQ6IFwiYWRtaW5fYWdlbnRfZmFpbGVkXCIsXG4gICAgICAgIGNhdGVnb3J5OiBcImFnZW50XCIsXG4gICAgICAgIC4uLihjb3JyZWxhdGlvbklkID8geyBjb3JyZWxhdGlvbklkIH0gOiB7fSksXG4gICAgICAgIHByb3ZpZGVyOiBsYXN0VXNlZFByb3ZpZGVyLm5hbWUsXG4gICAgICAgIHByb3ZpZGVyRmFpbHVyZTogc2FmZUZhaWx1cmVDb2RlLFxuICAgICAgICBzdGF0dXM6IDUwMixcbiAgICAgIH0pO1xuICAgICAgYXdhaXQgUHJvbWlzZS5hbGxTZXR0bGVkKHByb3ZpZGVyU3RhdHVzV3JpdGVzKTtcbiAgICAgIHJldHVybiBqc29uUmVzcG9uc2Uoe1xuICAgICAgICBlcnJvcjogY29kZSA9PT0gXCJhZ2VudF9pdGVyYXRpb25fbGltaXRcIiB8fCBjb2RlID09PSBcInRvb2xfY2FsbF9saW1pdFwiXG4gICAgICAgICAgPyBcIlRoZSByZXF1ZXN0IGV4Y2VlZGVkIHRoZSBzYWZlIGV4ZWN1dGlvbiBsaW1pdC4gTmFycm93IHRoZSBxdWVzdGlvbiBhbmQgdHJ5IGFnYWluLlwiXG4gICAgICAgICAgOiBcIlRoZSBidXNpbmVzcyBhZ2VudCBjb3VsZCBub3QgY29tcGxldGUgdGhpcyByZXF1ZXN0IHNhZmVseS5cIixcbiAgICAgICAgLi4uKGRpYWdub3N0aWNNb2RlXG4gICAgICAgICAgPyB7XG4gICAgICAgICAgICBlcnJvckNvZGU6IHNhZmVGYWlsdXJlQ29kZSxcbiAgICAgICAgICAgIC4uLihjb3JyZWxhdGlvbklkID8geyBjb3JyZWxhdGlvbklkIH0gOiB7fSksXG4gICAgICAgICAgfVxuICAgICAgICAgIDoge30pLFxuICAgICAgfSwgNTAyKTtcbiAgICB9XG4gIH1cblxuICAvLyBUaGUgaW50ZXJuZXQsIHdoZW4gdGhpcyBjdXN0b21lciBhbGxvd2VkIGl0IGFuZCB0aGUgc2hvcCdzIG93biBwYWdlcyBkaWRcbiAgLy8gbm90IGFuc3dlci4gQSBndWVzdCBpcyByZWZ1c2VkIHRoZSB0b29sIGV2ZW4gaWYgdGhlIGJvZHkgYXNrcyBmb3IgaXQ6IHRoZVxuICAvLyBjb25zZW50IGxpdmVzIGluIHRoZWlyIGFjY291bnQsIGFuZCBhbiBhbm9ueW1vdXMgcmVxdWVzdCB0byBicm93c2UgdGhlIHdlYlxuICAvLyB3aXRoIHRoaXMgcHJvamVjdCdzIGtleSBpcyBub3QgYSB0aGluZyB0aGUgc2hvcCBzaG91bGQgcGF5IGZvci5cbiAgY29uc3Qgd2FudFdlYiA9ICFhZG1pbkNoYXQgJiYgYm9keT8ud2ViU2VhcmNoID09PSB0cnVlICYmIHVzZXJJZCAhPT0gbnVsbDtcbiAgaWYgKHdhbnRXZWIpIHtcbiAgICBsZXQgc2VhcmNoZWQ6IFdlYkFuc3dlciB8IG51bGwgPSBudWxsO1xuICAgIGNvbnN0IHdlYlN0YXJ0ZWRBdCA9IHBlcmZvcm1hbmNlLm5vdygpO1xuICAgIHRyeSB7XG4gICAgICBzZWFyY2hlZCA9IGF3YWl0IGRlcHMuc2VhcmNoV2ViKFxuICAgICAgICByYXdNZXNzYWdlcyxcbiAgICAgICAgY2hhbm5lbEtleVNlbGVjdGVkID8gY2hhbm5lbFByb3ZpZGVyIDogdW5kZWZpbmVkLFxuICAgICAgKTtcbiAgICB9IGNhdGNoIChlcnJvcikge1xuICAgICAgZGVwcy5sb2coeyBldmVudDogXCJhc3Npc3RhbnRfd2ViX3NlYXJjaF9mYWlsZWRcIiwgY2F0ZWdvcnk6IFwic2VhcmNoXCIgfSk7XG4gICAgfVxuICAgIGlmIChzZWFyY2hlZCAmJiBcInRleHRcIiBpbiBzZWFyY2hlZCkge1xuICAgICAgdHJ5IHtcbiAgICAgICAgY29uc3QgZ2VtaW5pTW9kZWwgPVxuICAgICAgICAgIGNoYW5uZWxLZXlTZWxlY3RlZCAmJiBjaGFubmVsUHJvdmlkZXI/Lm5hbWUgPT09IFwiZ2VtaW5pXCJcbiAgICAgICAgICAgID8gY2hhbm5lbFByb3ZpZGVyLm1vZGVsXG4gICAgICAgICAgICA6IGVudk9yRW1wdHkoZGVwcy5lbnYsIFwiR0VNSU5JX01PREVMXCIpIHx8IFwiZ2VtaW5pLTMuOC1mbGFzaFwiO1xuICAgICAgICBhd2FpdCBkZXBzLnJlY29yZFVzYWdlPy4oXG4gICAgICAgICAgXCJnZW1pbmlcIixcbiAgICAgICAgICBnZW1pbmlNb2RlbCxcbiAgICAgICAgICBzZWFyY2hlZC51c2FnZSxcbiAgICAgICAgICBNYXRoLm1heCgwLCBNYXRoLnJvdW5kKHBlcmZvcm1hbmNlLm5vdygpIC0gd2ViU3RhcnRlZEF0KSksXG4gICAgICAgICk7XG4gICAgICB9IGNhdGNoIHtcbiAgICAgICAgZGVwcy5sb2coe1xuICAgICAgICAgIGV2ZW50OiBcImFzc2lzdGFudF91c2FnZV9yZWNvcmRfZmFpbGVkXCIsXG4gICAgICAgICAgY2F0ZWdvcnk6IFwidXNhZ2VcIixcbiAgICAgICAgICBwcm92aWRlcjogXCJnZW1pbmlcIixcbiAgICAgICAgICBzdGF0dXM6IDUwMCxcbiAgICAgICAgfSk7XG4gICAgICB9XG4gICAgICBkZXBzLmxvZyh7XG4gICAgICAgIGV2ZW50OiBcImFzc2lzdGFudF93ZWJfc2VhcmNoZWRcIixcbiAgICAgICAgY2F0ZWdvcnk6IFwic2VhcmNoXCIsXG4gICAgICAgIHByb3ZpZGVyOiBcImdlbWluaVwiLFxuICAgICAgICBzdGF0dXM6IDIwMCxcbiAgICAgIH0pO1xuICAgICAgLy8gUmVhZCwgbm90IGxlYXJuZWQ6IGEgcGFnZSBjYW4gY2hhbmdlIHRvbW9ycm93LCBhbmQgYW4gYW5zd2VyIGJ1aWx0IG9uXG4gICAgICAvLyBpdCBiZWxvbmdzIHRvIHRoaXMgY29udmVyc2F0aW9uIG9ubHkuXG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKFxuICAgICAgICB7XG4gICAgICAgICAgdGV4dDogc2VhcmNoZWQudGV4dCxcbiAgICAgICAgICB0b3BpYzogXCJ3ZWJcIixcbiAgICAgICAgICBwcm92aWRlcjogXCJnZW1pbmlcIixcbiAgICAgICAgICBzb3VyY2VzOiBzZWFyY2hlZC5zb3VyY2VzLFxuICAgICAgICB9LFxuICAgICAgICAyMDAsXG4gICAgICApO1xuICAgIH1cbiAgICBpZiAoc2VhcmNoZWQgJiYgXCJlcnJvclwiIGluIHNlYXJjaGVkKSB7XG4gICAgICBkZXBzLmxvZyh7XG4gICAgICAgIGV2ZW50OiBzZWFyY2hlZC5ub3RDb25maWd1cmVkXG4gICAgICAgICAgPyBcImFzc2lzdGFudF93ZWJfc2VhcmNoX3VuY29uZmlndXJlZFwiXG4gICAgICAgICAgOiBcImFzc2lzdGFudF93ZWJfc2VhcmNoX2ZhaWxlZFwiLFxuICAgICAgICBjYXRlZ29yeTogXCJzZWFyY2hcIixcbiAgICAgICAgc3RhdHVzOiA1MDIsXG4gICAgICB9KTtcbiAgICB9XG4gIH1cblxuICAvLyBPbmx5IG9wdC1pbiwgY2FmZS1yZWxhdGVkIHF1ZXN0aW9ucyBmcm9tIHRoZSBjbGllbnQgZW50ZXIgdGhlIGtub3dsZWRnZVxuICAvLyBnYXAgcXVldWUuIFN0cmlwIGNvbW1vbiBpZGVudGlmaWVycyBiZWZvcmUgc3RvcmFnZTsgdGhlIHF1ZXVlIGlzIGZvclxuICAvLyBpbXByb3Zpbmcgc2hvcCBrbm93bGVkZ2UsIG5vdCBidWlsZGluZyBjdXN0b21lciBwcm9maWxlcy5cbiAgaWYgKCFhZG1pbkNoYXQgJiYgYm9keT8uY2FwdHVyZUtub3dsZWRnZUdhcCA9PT0gdHJ1ZSAmJiB1c2VySWQgIT09IG51bGwpIHtcbiAgICBjb25zdCBsYXN0VXNlclRleHQgPSBbLi4ucmF3TWVzc2FnZXNdXG4gICAgICAucmV2ZXJzZSgpXG4gICAgICAuZmluZCgobWVzc2FnZTogTWVzc2FnZSkgPT4gbWVzc2FnZS5yb2xlID09PSBcInVzZXJcIik/LmNvbnRlbnQgPz8gXCJcIjtcbiAgICBjb25zdCBxdWVzdGlvbiA9IHNhbml0aXplS25vd2xlZGdlR2FwKGxhc3RVc2VyVGV4dCk7XG4gICAgaWYgKHF1ZXN0aW9uKSB7XG4gICAgICB0cnkge1xuICAgICAgICBhd2FpdCBkZXBzLnJlY29yZEtub3dsZWRnZUdhcD8uKHtcbiAgICAgICAgICBxdWVzdGlvbixcbiAgICAgICAgICBsb2NhbGU6IC9bXFx1MDYwMC1cXHUwNmZmXS8udGVzdChsYXN0VXNlclRleHQpID8gXCJhclwiIDogXCJlblwiLFxuICAgICAgICAgIHRvcGljOiBcImNhZmVcIixcbiAgICAgICAgICBjdXN0b21lcklkOiB1c2VySWQsXG4gICAgICAgIH0pO1xuICAgICAgICBkZXBzLmxvZyh7XG4gICAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X2tub3dsZWRnZV9nYXBfcmVjb3JkZWRcIixcbiAgICAgICAgICBjYXRlZ29yeTogXCJsZWFybmluZ1wiLFxuICAgICAgICB9KTtcbiAgICAgIH0gY2F0Y2gge1xuICAgICAgICBkZXBzLmxvZyh7XG4gICAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X2tub3dsZWRnZV9nYXBfZmFpbGVkXCIsXG4gICAgICAgICAgY2F0ZWdvcnk6IFwibGVhcm5pbmdcIixcbiAgICAgICAgfSk7XG4gICAgICB9XG4gICAgfVxuICB9XG5cbiAgY29uc3QgZmFpbHVyZXM6IEFycmF5PHsgcHJvdmlkZXI6IHN0cmluZzsgc3RhdHVzOiBudW1iZXIgfT4gPSBbXTtcbiAgY29uc3QgY29uZmlndXJlZE1lc3NhZ2VzID0gYWRtaW5DaGF0XG4gICAgPyByYXdNZXNzYWdlc1xuICAgIDogYXBwbHlBZG1pbkluc3RydWN0aW9ucyhyYXdNZXNzYWdlcywgcnVudGltZUNvbmZpZyk7XG4gIGNvbnN0IG1vZGVsTWVzc2FnZXMgPSBhZG1pbkNoYXRcbiAgICA/IGNvbmZpZ3VyZWRNZXNzYWdlc1xuICAgIDogYXdhaXQgYWRkQ29udmVyc2F0aW9uRXhhbXBsZXMoY29uZmlndXJlZE1lc3NhZ2VzKTtcbiAgZm9yIChjb25zdCBwcm92aWRlciBvZiBwcm92aWRlcnMpIHtcbiAgICBjb25zdCBwcm92aWRlclN0YXJ0ZWRBdCA9IHBlcmZvcm1hbmNlLm5vdygpO1xuICAgIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGRlcHMuYXNrUHJvdmlkZXIocHJvdmlkZXIsIG1vZGVsTWVzc2FnZXMpO1xuICAgIGlmIChcInRleHRcIiBpbiByZXN1bHQpIHtcbiAgICAgIHRyeSB7XG4gICAgICAgIGF3YWl0IGRlcHMucmVjb3JkVXNhZ2U/LihcbiAgICAgICAgICBwcm92aWRlci5uYW1lLFxuICAgICAgICAgIHByb3ZpZGVyLm1vZGVsLFxuICAgICAgICAgIHJlc3VsdC51c2FnZSxcbiAgICAgICAgICBNYXRoLm1heCgwLCBNYXRoLnJvdW5kKHBlcmZvcm1hbmNlLm5vdygpIC0gcHJvdmlkZXJTdGFydGVkQXQpKSxcbiAgICAgICAgKTtcbiAgICAgIH0gY2F0Y2gge1xuICAgICAgICBkZXBzLmxvZyh7XG4gICAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X3VzYWdlX3JlY29yZF9mYWlsZWRcIixcbiAgICAgICAgICBjYXRlZ29yeTogXCJ1c2FnZVwiLFxuICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlci5uYW1lLFxuICAgICAgICAgIHN0YXR1czogNTAwLFxuICAgICAgICB9KTtcbiAgICAgIH1cbiAgICAgIGNvbnN0IGFuc3dlclRleHQgPSBsaW1pdEFzc2lzdGFudFJlcGx5KFxuICAgICAgICByZXN1bHQudGV4dCxcbiAgICAgICAgYWRtaW5DaGF0ID8gMCA6IHJ1bnRpbWVDb25maWc/Lm1heF9yZXBseV9jaGFycyA/PyAwLFxuICAgICAgKTtcbiAgICAgIC8vIFRoZSBhbnN3ZXIgaXMgcmVtZW1iZXJlZCBzbyB0aGUgbmV4dCBjdXN0b21lciB3aG8gYXNrcyB0aGUgc2FtZVxuICAgICAgLy8gcXVlc3Rpb24gZ2V0cyBpdCB3aXRob3V0IGEgbW9kZWwgY2FsbC4gQSBxdWVzdGlvbiBhYm91dCB0aGVcbiAgICAgIC8vIGN1c3RvbWVyJ3Mgb3duIG9yZGVyIGlzIG5ldmVyIGxlYXJuZWQ6IGl0cyBhbnN3ZXIgZ29lcyBzdGFsZS5cbiAgICAgIGlmIChtYXlMZWFybiAmJiBxdWVzdGlvbktleSkge1xuICAgICAgICBjb25zdCBsYXN0VXNlciA9IFsuLi5yYXdNZXNzYWdlc10ucmV2ZXJzZSgpLmZpbmQoKG0pID0+XG4gICAgICAgICAgbS5yb2xlID09PSBcInVzZXJcIlxuICAgICAgICApO1xuICAgICAgICB0cnkge1xuICAgICAgICAgIGF3YWl0IGRlcHMucmVtZW1iZXIoe1xuICAgICAgICAgICAgcXVlc3Rpb25LZXksXG4gICAgICAgICAgICBxdWVzdGlvblRleHQ6IGxhc3RVc2VyPy5jb250ZW50ID8/IHF1ZXN0aW9uS2V5LFxuICAgICAgICAgICAgYW5zd2VyOiBhbnN3ZXJUZXh0LFxuICAgICAgICAgICAgcHJvdmlkZXI6IHByb3ZpZGVyLm5hbWUsXG4gICAgICAgICAgICB0b3BpYzogXCJsZWFybmVkXCIsXG4gICAgICAgICAgfSk7XG4gICAgICAgICAgZGVwcy5sb2coe1xuICAgICAgICAgICAgZXZlbnQ6IFwiYXNzaXN0YW50X21lbW9yeV9sZWFybmVkXCIsXG4gICAgICAgICAgICBjYXRlZ29yeTogXCJtZW1vcnlcIixcbiAgICAgICAgICAgIHByb3ZpZGVyOiBwcm92aWRlci5uYW1lLFxuICAgICAgICAgICAgc3RhdHVzOiAyMDAsXG4gICAgICAgICAgfSk7XG4gICAgICAgIH0gY2F0Y2ggKGVycm9yKSB7XG4gICAgICAgICAgLy8gTm90IHJlbWVtYmVyaW5nIGlzIGEgbG9zcywgbm90IGEgZmFpbHVyZTogdGhlIGFuc3dlciBzdGlsbCBnb2VzIG91dC5cbiAgICAgICAgICBkZXBzLmxvZyh7XG4gICAgICAgICAgICBldmVudDogXCJhc3Npc3RhbnRfbWVtb3J5X3dyaXRlX2ZhaWxlZFwiLFxuICAgICAgICAgICAgY2F0ZWdvcnk6IFwibWVtb3J5XCIsXG4gICAgICAgICAgICBwcm92aWRlcjogcHJvdmlkZXIubmFtZSxcbiAgICAgICAgICAgIHN0YXR1czogNTAwLFxuICAgICAgICAgIH0pO1xuICAgICAgICB9XG4gICAgICB9XG4gICAgICByZXR1cm4ganNvblJlc3BvbnNlKFxuICAgICAgICB7IHRleHQ6IGFuc3dlclRleHQsIHRvcGljOiBcImxsbVwiLCBwcm92aWRlcjogcHJvdmlkZXIubmFtZSB9LFxuICAgICAgICAyMDAsXG4gICAgICApO1xuICAgIH1cbiAgICBmYWlsdXJlcy5wdXNoKHsgcHJvdmlkZXI6IHByb3ZpZGVyLm5hbWUsIHN0YXR1czogcmVzdWx0LnN0YXR1cyB9KTtcbiAgICBkZXBzLmxvZyh7XG4gICAgICBldmVudDogXCJhc3Npc3RhbnRfcHJvdmlkZXJfZmFpbGVkXCIsXG4gICAgICBjYXRlZ29yeTogXCJwcm92aWRlclwiLFxuICAgICAgcHJvdmlkZXI6IHByb3ZpZGVyLm5hbWUsXG4gICAgICBzdGF0dXM6IHJlc3VsdC5zdGF0dXMsXG4gICAgICBwcm92aWRlckZhaWx1cmU6IHJlc3VsdC5mYWlsdXJlLFxuICAgIH0pO1xuICB9XG5cbiAgLy8gRXZlcnkgcHJvdmlkZXIgcmVmdXNlZC4gVGhlIGFwcCBrZWVwcyBpdHMgb3duIGFuc3dlciwgc28gdGhlIGNsaWVudCBpc1xuICAvLyB0b2xkIG9ubHkgdGhhdCB0aGUgYXNzaXN0YW50IGlzIHVuYXZhaWxhYmxlOyB3aGljaCBwcm92aWRlciBmYWlsZWQgaXMgYVxuICAvLyBkaWFnbm9zdGljIGZvciB0aGUgZGFzaGJvYXJkLCBub3QgYSBtZXNzYWdlIGZvciB0aGUgY3VzdG9tZXIuXG4gIGRlcHMubG9nKHtcbiAgICBldmVudDogXCJhc3Npc3RhbnRfcHJvdmlkZXJzX2ZhaWxlZFwiLFxuICAgIGNhdGVnb3J5OiBcInByb3ZpZGVyXCIsXG4gICAgc3RhdHVzOiA1MDIsXG4gIH0pO1xuICBpZiAocnVudGltZUNvbmZpZz8uZmFsbGJhY2tfcmVwbHk/LnRyaW0oKSkge1xuICAgIHJldHVybiBqc29uUmVzcG9uc2UoXG4gICAgICB7XG4gICAgICAgIHRleHQ6IGxpbWl0QXNzaXN0YW50UmVwbHkoXG4gICAgICAgICAgcnVudGltZUNvbmZpZy5mYWxsYmFja19yZXBseSxcbiAgICAgICAgICBydW50aW1lQ29uZmlnLm1heF9yZXBseV9jaGFycyxcbiAgICAgICAgKSxcbiAgICAgICAgdG9waWM6IFwiZmFsbGJhY2tcIixcbiAgICAgICAgcHJvdmlkZXI6IFwiZmFsbGJhY2tcIixcbiAgICAgIH0sXG4gICAgICAyMDAsXG4gICAgKTtcbiAgfVxuICByZXR1cm4ganNvblJlc3BvbnNlKHtcbiAgICBlcnJvcjpcbiAgICAgIFwiVGhlIGFzc2lzdGFudCBpcyB0ZW1wb3JhcmlseSB1bmF2YWlsYWJsZS4gUGxlYXNlIHRyeSBhZ2FpbiBzaG9ydGx5LlwiLFxuICB9LCA1MDIpO1xufVxuIl0sIm5hbWVzIjpbXSwibWFwcGluZ3MiOiJBQUFBLGlEQUFpRDtBQUNqRCxFQUFFO0FBQ0YsK0VBQStFO0FBQy9FLHlFQUF5RTtBQUN6RSxFQUFFO0FBQ0YsNkVBQTZFO0FBQzdFLDJFQUEyRTtBQUMzRSw0RUFBNEU7QUFDNUUsYUFBYTtBQUNiLEVBQUU7QUFDRiw2RUFBNkU7QUFDN0UsMkVBQTJFO0FBQzNFLDJFQUEyRTtBQUMzRSwrREFBK0Q7QUFDL0QsRUFBRTtBQUNGLHlFQUF5RTtBQUN6RSwwRUFBMEU7QUFDMUUsNkVBQTZFO0FBQzdFLDBFQUEwRTtBQUMxRSwyQ0FBMkM7QUFDM0MsRUFBRTtBQUNGLGtEQUFrRDtBQUNsRCw2RUFBNkU7QUFDN0UsOEVBQThFO0FBQzlFLDhFQUE4RTtBQUM5RSwwRUFBMEU7QUFFMUUsU0FBUyxZQUFZLFFBQVEseUNBQXlDO0FBQ3RFLFNBQVMsa0JBQWtCLFFBQVEsd0JBQXdCO0FBQzNELFNBQ0UsbUJBQW1CLEVBRW5CLGlCQUFpQixFQUNqQixRQUFRLEVBR1IseUJBQXlCLEVBQ3pCLGlCQUFpQixRQUNaLGdDQUFnQztBQUN2QyxTQUNFLHlCQUF5QixFQUd6Qiw4QkFBOEIsRUFDOUIsZ0NBQWdDLEVBQ2hDLCtCQUErQixFQUMvQiwyQkFBMkIsRUFDM0IsZUFBZSxFQUNmLG9CQUFvQixFQUNwQix1QkFBdUIsRUFDdkIsYUFBYSxFQUNiLGdDQUFnQyxRQUMzQixtQkFBbUI7QUFDMUIsU0FDRSx5QkFBeUIsRUFDekIseUJBQXlCLFFBQ3BCLGtCQUFrQjtBQUN6QixTQUFTLDJCQUEyQixRQUFRLDBCQUEwQjtBQUN0RSxTQUNFLGlDQUFpQyxFQUNqQyw4QkFBOEIsRUFDOUIsOEJBQThCLFFBQ3pCLHdDQUF3QztBQUUvQyxNQUFNLGVBQWU7QUFDckIsTUFBTSxvQkFBb0I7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
// denoCacheMetadata=5793455797254431231,3439383281103697930