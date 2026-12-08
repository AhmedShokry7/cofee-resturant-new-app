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

type RpcResult = { data: unknown; error: unknown };
type RpcStore = {
  rpc: (name: string, args: Record<string, unknown>) => PromiseLike<RpcResult>;
};

type Dependencies = {
  identify: (request: Request) => Promise<CallerIdentity>;
  store: RpcStore;
  now?: () => Date;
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
  if (request.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  const declaredLength = Number(request.headers.get("content-length"));
  if (Number.isFinite(declaredLength) && declaredLength > 8192) {
    return json({ error: "Request is too large" }, 413);
  }
  let requestBody: string;
  try {
    requestBody = await request.text();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  if (requestBody.length > 8192) {
    return json({ error: "Request is too large" }, 413);
  }
  let raw: unknown;
  try {
    raw = JSON.parse(requestBody);
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  const params = parseSearchParams(raw);
  if (!params) return json({ error: "Invalid search parameters" }, 400);

  let identity: CallerIdentity;
  try {
    identity = await deps.identify(request);
  } catch {
    return unavailable();
  }
  if (identity.kind === "unidentified") return unavailable();

  const limit = identity.kind === "user" ? USER_LIMIT : GUEST_LIMIT;
  let quota: RpcResult;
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
  return json(search.data, 200);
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
  Deno.serve((request) =>
    handleRequest(request, {
      identify: async (req) => {
        const user = await getUserFromRequest(req);
        return await buildCallerIdentity(user?.id ?? null, req);
      },
      store: client,
    })
  );
}
