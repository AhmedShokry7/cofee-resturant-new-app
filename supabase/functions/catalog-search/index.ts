// deno-lint-ignore no-import-prefix -- Supabase Edge Functions resolve npm specifiers natively.
import { createClient } from "npm:@supabase/supabase-js@2.119.2";
import {
  buildCallerIdentity,
  type CallerIdentity,
} from "../_shared/assistant-guard.ts";
import {
  getUserFromRequest,
  serviceRoleKey,
  supabaseUrl,
} from "../_shared/moyasar.ts";

const WINDOW_SECONDS = 3600;
const USER_LIMIT = 120;
const GUEST_LIMIT = 60;
const MAX_PAGE = 500;
const MAX_PAGE_SIZE = 100;
const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type RpcResult = { data: unknown; error: unknown };
type RpcStore = {
  rpc: (name: string, args: Record<string, unknown>) => PromiseLike<RpcResult>;
};

type Dependencies = {
  identify: (request: Request) => Promise<CallerIdentity>;
  store: RpcStore;
  now?: () => Date;
  telemetry?: (metrics: Record<string, string | number | null>) => void;
};

type SearchParams = {
  query: string | null;
  branchId: string | null;
  categoryId: string | null;
  minPrice: number | null;
  maxPrice: number | null;
  sort: string;
  page: number;
  pageSize: number;
};

const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const SORTS = new Set(["relevance", "priceLowHigh", "priceHighLow", "nameAsc"]);

export async function handleRequest(
  request: Request,
  deps: Dependencies,
): Promise<Response> {
  const handlerStartedAt = performance.now();
  if (request.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  if (request.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  const declaredLength = Number(request.headers.get("content-length"));
  if (Number.isFinite(declaredLength) && declaredLength > 8192) {
    return json({ error: "Request is too large" }, 413);
  }
  let requestBody: string;
  const bodyStartedAt = performance.now();
  try {
    requestBody = await request.text();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  if (requestBody.length > 8192) {
    return json({ error: "Request is too large" }, 413);
  }
  const bodyReadMs = performance.now() - bodyStartedAt;
  const validationStartedAt = performance.now();
  let raw: unknown;
  try {
    raw = JSON.parse(requestBody);
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  const params = parseSearchParams(raw);
  if (!params) return json({ error: "Invalid search parameters" }, 400);
  const validationMs = performance.now() - validationStartedAt;

  let identity: CallerIdentity;
  const identityStartedAt = performance.now();
  try {
    identity = await deps.identify(request);
  } catch {
    return unavailable();
  }
  if (identity.kind === "unidentified") return unavailable();
  const identityMs = performance.now() - identityStartedAt;

  const limit = identity.kind === "user" ? USER_LIMIT : GUEST_LIMIT;
  let quota: RpcResult;
  const quotaStartedAt = performance.now();
  try {
    quota = await deps.store.rpc("increment_catalog_search_rate_limit", {
      p_bucket_key: `catalog-search:${identity.key}`,
      p_limit: limit,
      p_window_seconds: WINDOW_SECONDS,
    });
  } catch {
    return unavailable();
  }
  if (quota.error) return unavailable();
  const quotaRpcMs = performance.now() - quotaStartedAt;

  const quotaRow = Array.isArray(quota.data) ? quota.data[0] : quota.data;
  if (!quotaRow || typeof quotaRow !== "object") return unavailable();
  const decision = quotaRow as Record<string, unknown>;
  if (typeof decision.allowed !== "boolean") return unavailable();
  if (!decision.allowed) {
    const resetAt = typeof decision.reset_at === "string"
      ? decision.reset_at
      : null;
    const retryAfter = secondsUntil(resetAt, deps.now?.() ?? new Date());
    return json(
      { error: "Too many searches" },
      429,
      retryAfter === null ? {} : { "Retry-After": String(retryAfter) },
    );
  }

  let search: RpcResult;
  const searchStartedAt = performance.now();
  try {
    search = await deps.store.rpc("search_products", {
      p_query: params.query,
      p_branch_id: params.branchId,
      p_category_id: params.categoryId,
      p_min_price: params.minPrice,
      p_max_price: params.maxPrice,
      p_sort: params.sort,
      p_page: params.page,
      p_page_size: params.pageSize,
    });
  } catch {
    return unavailable();
  }
  if (search.error || !Array.isArray(search.data)) return unavailable();
  const searchRpcMs = performance.now() - searchStartedAt;
  const serializationStartedAt = performance.now();
  const responseBody = JSON.stringify(search.data);
  const responseBytes = new TextEncoder().encode(responseBody).byteLength;
  try {
    deps.telemetry?.({
      request_id: safeRequestId(request),
      result_count: search.data.length,
      response_bytes: responseBytes,
      body_read_ms: roundedMs(bodyReadMs),
      validation_ms: roundedMs(validationMs),
      identity_ms: roundedMs(identityMs),
      quota_rpc_ms: roundedMs(quotaRpcMs),
      search_rpc_ms: roundedMs(searchRpcMs),
      serialization_ms: roundedMs(performance.now() - serializationStartedAt),
      total_handler_ms: roundedMs(performance.now() - handlerStartedAt),
    });
  } catch {
    // Observability must not change the search result or rate-limit outcome.
  }
  return new Response(responseBody, {
    status: 200,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

function roundedMs(value: number): number {
  return Math.round(value * 10) / 10;
}

function safeRequestId(request: Request): string | null {
  const value = request.headers.get("x-request-id") ??
    request.headers.get("sb-request-id");
  if (!value) return null;
  return value.replace(/[^A-Za-z0-9._-]/g, "").slice(0, 128) || null;
}

/**
 * Resolve a search caller without making an Auth round trip for the public
 * API key used as the bearer token by anonymous Supabase clients. That token
 * cannot identify a user; guest identity is derived from the trusted ingress
 * IP below. Real access tokens still go through Auth verification.
 */
export async function identifyCatalogCaller(
  request: Request,
  publicApiKeys: readonly string[],
  resolveUser: (
    request: Request,
  ) => Promise<{ id: string; email?: string } | null>,
): Promise<CallerIdentity> {
  const bearer = request.headers.get("Authorization")
    ?.match(/^Bearer\s+(.+)$/i)?.[1];
  const isPublicBearer = bearer !== undefined &&
    publicApiKeys.some((key) => key.length > 0 && bearer === key);
  const user = isPublicBearer ? null : await resolveUser(request);
  return await buildCallerIdentity(user?.id ?? null, request);
}

function parseSearchParams(value: unknown): SearchParams | null {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const body = value as Record<string, unknown>;
  const query = body.query === null || body.query === undefined
    ? null
    : typeof body.query === "string" && body.query.trim().length <= 120
    ? body.query.trim() || null
    : undefined;
  const branchId = optionalUuid(body.branchId);
  const categoryId = optionalUuid(body.categoryId);
  const minPrice = optionalPrice(body.minPrice);
  const maxPrice = optionalPrice(body.maxPrice);
  const sort = body.sort === undefined ? "relevance" : body.sort;
  const page = body.page === undefined ? 1 : body.page;
  const pageSize = body.pageSize === undefined ? MAX_PAGE_SIZE : body.pageSize;

  if (
    query === undefined || branchId === undefined || categoryId === undefined ||
    minPrice === undefined || maxPrice === undefined ||
    (minPrice !== null && maxPrice !== null && minPrice > maxPrice) ||
    typeof sort !== "string" || !SORTS.has(sort) ||
    !Number.isInteger(page) || (page as number) < 1 ||
    (page as number) > MAX_PAGE ||
    !Number.isInteger(pageSize) || (pageSize as number) < 1 ||
    (pageSize as number) > MAX_PAGE_SIZE
  ) return null;

  return {
    query,
    branchId,
    categoryId,
    minPrice,
    maxPrice,
    sort,
    page: page as number,
    pageSize: pageSize as number,
  };
}

function optionalUuid(value: unknown): string | null | undefined {
  if (value === undefined || value === null || value === "") return null;
  return typeof value === "string" && UUID_PATTERN.test(value)
    ? value
    : undefined;
}

function optionalPrice(value: unknown): number | null | undefined {
  if (value === undefined || value === null) return null;
  return typeof value === "number" && Number.isFinite(value) &&
      value >= 0 && value <= 1_000_000
    ? value
    : undefined;
}

function secondsUntil(value: string | null, now: Date): number | null {
  if (value === null) return null;
  const resetAt = Date.parse(value);
  if (!Number.isFinite(resetAt)) return null;
  return Math.max(0, Math.ceil((resetAt - now.getTime()) / 1000));
}

function unavailable(): Response {
  console.warn("catalog search unavailable");
  return json(
    { error: "Search is temporarily unavailable" },
    503,
    { "Retry-After": "5" },
  );
}

function json(
  body: unknown,
  status = 200,
  headers: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
      ...headers,
    },
  });
}

if (import.meta.main) {
  const client = createClient(supabaseUrl(), serviceRoleKey(), {
    auth: { persistSession: false },
  });
  const isolateStartedAt = performance.now();
  let invocationNumber = 0;
  Deno.serve((request) =>
    handleRequest(request, {
      identify: (req) => identifyCatalogCaller(
        req,
        [
          Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "",
          Deno.env.get("SUPABASE_ANON_KEY") ?? "",
        ],
        getUserFromRequest,
      ),
      store: client,
      telemetry: (metrics) => console.log(JSON.stringify({
        event: "catalog_search_timing",
        isolate_request_number: ++invocationNumber,
        isolate_age_ms: roundedMs(performance.now() - isolateStartedAt),
        ...metrics,
      })),
    })
  );
}
