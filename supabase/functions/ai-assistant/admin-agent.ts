export type AgentTool = {
  name: string;
  description: string;
  parameters: Record<string, unknown>;
  permission: string;
  risk: "read_only" | "write_preview";
  rpc: string;
  args: (input: Record<string, unknown>) => Record<string, unknown>;
};

// Only reviewed assistant RPCs are registered. Each RPC derives the actor
// from the forwarded user JWT and enforces permissions and branch scope.
export const ADMIN_AGENT_TOOLS: AgentTool[] = [
  {
    name: "get_order_metrics",
    description:
      "Read authorized aggregate order, revenue, status and branch metrics for a time window.",
    parameters: {
      type: "object",
      additionalProperties: false,
      properties: {
        from: {
          type: "string",
          description:
            "ISO-8601 inclusive start; omit for the default 30 day window.",
        },
        until: {
          type: "string",
          description: "ISO-8601 exclusive end; omit for now.",
        },
        branch_id: {
          type: "string",
          description: "Optional branch UUID. Server verifies staff scope.",
        },
      },
    },
    permission: "orders.read",
    risk: "read_only",
    rpc: "admin_assistant_order_metrics",
    args: (input) => ({
      p_from: input.from ?? null,
      p_until: input.until ?? null,
      p_branch_id: input.branch_id ?? null,
    }),
  },
  {
    name: "search_catalog",
    description:
      "Search the authorized admin product catalog and retrieve category records. Use this before creating or modifying a product to check for duplicates and resolve categories.",
    parameters: {
      type: "object",
      additionalProperties: false,
      properties: {
        query: {
          type: "string",
          minLength: 2,
          maxLength: 120,
          description: "Product name or SKU to search.",
        },
        branch_id: {
          type: "string",
          description: "Optional branch UUID; server checks scope.",
        },
      },
      required: ["query"],
    },
    permission: "catalog.product.write",
    risk: "read_only",
    rpc: "admin_catalog_snapshot",
    args: (input) => ({
      p_branch_id: input.branch_id ?? null,
      p_limit: 12,
      p_offset: 0,
      p_search: input.query,
    }),
  },
  {
    name: "list_authorized_branches",
    description:
      "List branches visible to the authenticated administrator, including their IDs and active status.",
    parameters: { type: "object", additionalProperties: false, properties: {} },
    permission: "settings.write",
    risk: "read_only",
    rpc: "admin_branches",
    args: () => ({}),
  },
  {
    name: "prepare_product_creation",
    description:
      "Prepare a server-bound product creation preview for explicit user confirmation. This does not create the product. First search the catalog for duplicates and resolve the intended category. Omit optional fields that the user did not provide; never invent them.",
    parameters: {
      type: "object",
      additionalProperties: false,
      properties: {
        name_ar: { type: "string", minLength: 1, maxLength: 160 },
        name_en: { type: "string", maxLength: 160 },
        base_price: { type: "number", minimum: 0 },
        category_id: {
          type: "string",
          description: "Category UUID from search_catalog results.",
        },
        description_ar: { type: "string", maxLength: 2000 },
        description_en: { type: "string", maxLength: 2000 },
      },
      required: ["name_ar", "base_price"],
    },
    permission: "catalog.product.write",
    risk: "write_preview",
    rpc: "admin_assistant_prepare_product",
    args: (input) => ({
      p_product_id: null,
      p_branch_id: null,
      p_payload: {
        name_ar: input.name_ar,
        name_en: input.name_en ?? null,
        description_ar: input.description_ar ?? null,
        description_en: input.description_en ?? null,
        sku: null,
        slug: null,
        base_price: input.base_price,
        compare_at_price: null,
        category_id: input.category_id ?? null,
        image_url: null,
        is_featured: false,
        is_active: true,
        prep_minutes: null,
        discount_percentage: null,
        discount_starts_at: null,
        discount_ends_at: null,
        calories: null,
        allergens: [],
      },
    }),
  },
  {
    name: "get_payment_metrics",
    description: "Read authorized aggregate payment metrics for a time window.",
    parameters: {
      type: "object",
      additionalProperties: false,
      properties: {
        from: { type: "string" },
        until: { type: "string" },
        branch_id: {
          type: "string",
          description: "Optional branch UUID; server checks scope.",
        },
      },
    },
    permission: "payments.read",
    risk: "read_only",
    rpc: "admin_assistant_payment_metrics",
    args: (input) => ({
      p_from: input.from ?? null,
      p_until: input.until ?? null,
      p_branch_id: input.branch_id ?? null,
    }),
  },
  {
    name: "get_dining_summary",
    description:
      "Read the authorized dining and reservation summary, optionally for one branch.",
    parameters: {
      type: "object",
      additionalProperties: false,
      properties: {
        branch_id: {
          type: "string",
          description: "Optional branch UUID; server checks scope.",
        },
      },
    },
    permission: "tables.read",
    risk: "read_only",
    rpc: "admin_assistant_dining_summary",
    args: (input) => ({ p_branch_id: input.branch_id ?? null }),
  },
  {
    name: "get_inventory_movement_metrics",
    description:
      "Read authorized inventory movement aggregates for a supported period and branch.",
    parameters: {
      type: "object",
      additionalProperties: false,
      properties: {
        branch_id: {
          type: "string",
          description: "Optional branch UUID; server checks scope.",
        },
        period: { type: "string", enum: ["today", "week", "month"] },
      },
    },
    permission: "inventory.read",
    risk: "read_only",
    rpc: "admin_stock_movement_metrics",
    args: (input) => ({
      p_branch_id: input.branch_id ?? null,
      p_period: input.period ?? null,
    }),
  },
];

export type ToolCall = { id: string; name: string; arguments: string };
export type ToolModelReply = {
  text?: string;
  calls?: ToolCall[];
  usage?: unknown;
};
export type AgentMessage = {
  role: "system" | "user" | "assistant" | "tool";
  content: string;
  tool_call_id?: string;
  tool_calls?: unknown[];
};
export type AgentDeps = {
  ask: (
    messages: AgentMessage[],
    tools: AgentTool[],
  ) => Promise<ToolModelReply>;
  execute: (
    tool: AgentTool,
    input: Record<string, unknown>,
  ) => Promise<unknown>;
  maxIterations?: number;
  maxToolCalls?: number;
  toolTimeoutMs?: number;
  onUsage?: (usage: unknown) => Promise<void>;
};

export function selectOpenRouterProvider<T extends { name: string }>(
  providers: T[],
  configuredProvider: string | null | undefined,
): T | null {
  if ((configuredProvider ?? "").trim().toLowerCase() !== "openrouter") {
    return null;
  }
  return providers.find((provider) =>
    provider.name.trim().toLowerCase() === "openrouter"
  ) ?? null;
}

/** Canonicalize the legacy short Gemini slug stored in assistant config. */
export function canonicalizeOpenRouterModel(model: string): string {
  const value = model.trim();
  if (/^gemini-[a-z0-9.-]+$/i.test(value)) return `google/${value}`;
  return value;
}

export function parseOpenAiToolReply(payload: unknown): ToolModelReply {
  if (!payload || typeof payload !== "object") {
    throw new Error("invalid_provider_response");
  }
  const root = payload as Record<string, any>;
  const message = root?.choices?.[0]?.message;
  if (
    !message ||
    (typeof message.content !== "string" && !Array.isArray(message.tool_calls))
  ) throw new Error("invalid_provider_response");
  const calls: ToolCall[] = Array.isArray(message.tool_calls)
    ? message.tool_calls.map((call: any) => ({
      id: String(call?.id ?? ""),
      name: String(call?.function?.name ?? ""),
      arguments: String(call?.function?.arguments ?? ""),
    }))
    : [];
  if (calls.some((call) => !call.id || !call.name || !call.arguments)) {
    throw new Error("invalid_provider_tool_call");
  }
  const usage = root.usage && typeof root.usage === "object"
    ? {
      promptTokens: Number(root.usage.prompt_tokens) || undefined,
      completionTokens: Number(root.usage.completion_tokens) || undefined,
      totalTokens: Number(root.usage.total_tokens) || undefined,
    }
    : undefined;
  return {
    text: typeof message.content === "string" ? message.content : undefined,
    calls,
    usage,
  };
}

export function parseToolArguments(
  raw: string,
  toolName?: string,
): Record<string, unknown> {
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    throw new Error("invalid_tool_arguments");
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
    throw new Error("invalid_tool_arguments");
  }
  const input = parsed as Record<string, unknown>;
  const fieldsByTool: Record<string, string[]> = {
    get_order_metrics: ["from", "until", "branch_id"],
    get_payment_metrics: ["from", "until", "branch_id"],
    get_dining_summary: ["branch_id"],
    get_inventory_movement_metrics: ["branch_id", "period"],
    search_catalog: ["query", "branch_id"],
    list_authorized_branches: [],
    prepare_product_creation: [
      "name_ar",
      "name_en",
      "base_price",
      "category_id",
      "description_ar",
      "description_en",
    ],
  };
  const allowed = new Set(
    toolName ? fieldsByTool[toolName] ?? [] : [
      "from",
      "until",
      "branch_id",
      "period",
      "query",
      "name_ar",
      "name_en",
      "base_price",
      "category_id",
      "description_ar",
      "description_en",
    ],
  );
  if (toolName && !fieldsByTool[toolName]) throw new Error("unknown_tool");
  if (Object.keys(input).some((key) => !allowed.has(key))) {
    throw new Error("unknown_tool_argument");
  }
  const requiredByTool: Record<string, string[]> = {
    search_catalog: ["query"],
    prepare_product_creation: ["name_ar", "base_price"],
  };
  if (
    (requiredByTool[toolName ?? ""] ?? []).some((key) =>
      input[key] === undefined
    )
  ) {
    throw new Error("missing_tool_argument");
  }
  for (const key of ["from", "until"]) {
    if (
      input[key] !== undefined &&
      (typeof input[key] !== "string" ||
        !Number.isFinite(Date.parse(input[key] as string)))
    ) throw new Error("invalid_time_window");
  }
  if (
    input.from && input.until &&
    (Date.parse(input.from as string) >= Date.parse(input.until as string) ||
      Date.parse(input.until as string) - Date.parse(input.from as string) >
        366 * 86400000)
  ) throw new Error("invalid_time_window");
  if (
    input.branch_id !== undefined &&
    (typeof input.branch_id !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
        .test(input.branch_id))
  ) throw new Error("invalid_branch_id");
  if (
    input.period !== undefined &&
    !["today", "week", "month"].includes(String(input.period))
  ) throw new Error("invalid_period");
  if (
    input.query !== undefined &&
    (typeof input.query !== "string" || input.query.trim().length < 2 ||
      input.query.length > 120)
  ) throw new Error("invalid_query");
  for (
    const key of [
      "name_ar",
      "name_en",
      "description_ar",
      "description_en",
    ] as const
  ) {
    const max = key.startsWith("description") ? 2000 : 160;
    if (
      input[key] !== undefined &&
      (typeof input[key] !== "string" || input[key].length > max ||
        (key === "name_ar" && !input[key].trim()))
    ) throw new Error("invalid_product_field");
  }
  if (
    input.base_price !== undefined &&
    (typeof input.base_price !== "number" ||
      !Number.isFinite(input.base_price) || input.base_price < 0 ||
      input.base_price > 1000000)
  ) throw new Error("invalid_product_price");
  if (
    input.category_id !== undefined &&
    (typeof input.category_id !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i
        .test(input.category_id))
  ) throw new Error("invalid_category_id");
  return input;
}

function normalizeProductName(value: unknown): string {
  return typeof value === "string"
    ? value.toLocaleLowerCase().normalize("NFKC")
      .replace(/[\u064B-\u065F\u0670\u0640]/g, "")
      .replace(/\s+/g, " ").trim()
    : "";
}

/** Bounded sequential tool loop. Every output is returned to the model as untrusted data. */
export async function runAdminAgent(messages: AgentMessage[], deps: AgentDeps) {
  const maxIterations = Math.max(1, Math.min(deps.maxIterations ?? 4, 6));
  const maxToolCalls = Math.max(1, Math.min(deps.maxToolCalls ?? 6, 8));
  const toolTimeoutMs = Math.max(
    1000,
    Math.min(deps.toolTimeoutMs ?? 8000, 15000),
  );
  const trace: Array<{ tool: string; ok: boolean }> = [];
  let catalogSearchResults: Record<string, unknown> | null = null;
  let callCount = 0;
  for (let iteration = 0; iteration < maxIterations; iteration++) {
    const reply = await deps.ask(messages, ADMIN_AGENT_TOOLS);
    await deps.onUsage?.(reply.usage);
    if (!reply.calls?.length) {
      const text = reply.text?.trim();
      if (!text) throw new Error("empty_agent_response");
      return { text, trace, iterations: iteration + 1 };
    }
    const assistantCalls = reply.calls.map((call) => ({
      id: call.id,
      type: "function",
      function: { name: call.name, arguments: call.arguments },
    }));
    const writePreviewCalls = reply.calls.filter((call) =>
      ADMIN_AGENT_TOOLS.some((tool) =>
        tool.name === call.name && tool.risk === "write_preview"
      )
    );
    if (writePreviewCalls.length > 1) {
      throw new Error("multiple_write_previews_not_allowed");
    }
    messages.push({
      role: "assistant",
      content: "",
      tool_calls: assistantCalls,
    });
    const callIds = reply.calls.map((call) => call.id);
    if (new Set(callIds).size !== callIds.length || callIds.some((id) => !id)) {
      throw new Error("invalid_tool_call_ids");
    }
    callCount += reply.calls.length;
    if (callCount > maxToolCalls) throw new Error("tool_call_limit");
    const outcomes = await Promise.all(reply.calls.map(async (call) => {
      const tool = ADMIN_AGENT_TOOLS.find((candidate) =>
        candidate.name === call.name
      );
      if (!tool) {
        return {
          id: call.id,
          name: call.name,
          ok: false,
          content: { error: "tool_not_available" },
        };
      }
      try {
        if (
          tool.risk === "write_preview" &&
          !trace.some((entry) => entry.tool === "search_catalog" && entry.ok)
        ) {
          return {
            id: call.id,
            name: call.name,
            ok: false,
            content: { error: "search_catalog_before_preview_required" },
          };
        }
        const input = parseToolArguments(call.arguments, tool.name);
        if (tool.name === "prepare_product_creation") {
          const products = Array.isArray(catalogSearchResults?.products)
            ? catalogSearchResults.products
            : [];
          const names = [input.name_ar, input.name_en]
            .map(normalizeProductName).filter(Boolean);
          const duplicate = products.some((row) => {
            if (!row || typeof row !== "object") return false;
            const product = row as Record<string, unknown>;
            return names.includes(normalizeProductName(product.name_ar)) ||
              names.includes(normalizeProductName(product.name_en));
          });
          if (duplicate) {
            return {
              id: call.id,
              name: tool.name,
              ok: false,
              content: { error: "possible_duplicate_product_found" },
            };
          }
        }
        let timeoutHandle: ReturnType<typeof setTimeout> | undefined;
        const result = await Promise.race([
          deps.execute(tool, input),
          new Promise<never>((_, reject) => {
            timeoutHandle = setTimeout(
              () => reject(new Error("tool_timeout")),
              toolTimeoutMs,
            );
          }),
        ]).finally(() => {
          if (timeoutHandle !== undefined) clearTimeout(timeoutHandle);
        });
        if (tool.risk === "write_preview") {
          const categories = Array.isArray(catalogSearchResults?.categories)
            ? catalogSearchResults.categories
            : [];
          const selectedCategory = categories.find((row) =>
            !!row && typeof row === "object" &&
            (row as Record<string, unknown>).id === input.category_id
          ) as Record<string, unknown> | undefined;
          return {
            id: call.id,
            name: tool.name,
            ok: true,
            content: { pending_confirmation: true },
            pending: {
              ...(result && typeof result === "object"
                ? result as Record<string, unknown>
                : {}),
              proposal: input,
              resolved_category_name: selectedCategory?.name_ar ??
                selectedCategory?.name_en ?? null,
            },
          };
        }
        return {
          id: call.id,
          name: tool.name,
          ok: true,
          content: { verified_rpc_result: result },
          result,
        };
      } catch (error) {
        const code = error instanceof Error ? error.message : "tool_failed";
        return {
          id: call.id,
          name: tool.name,
          ok: false,
          content: { error: code },
        };
      }
    }));
    const pending = outcomes.find((outcome) => outcome.pending !== undefined);
    for (const outcome of outcomes) {
      trace.push({ tool: outcome.name, ok: outcome.ok });
      if (
        outcome.name === "search_catalog" && outcome.ok && outcome.result &&
        typeof outcome.result === "object"
      ) {
        catalogSearchResults = outcome.result as Record<string, unknown>;
      }
      messages.push({
        role: "tool",
        tool_call_id: outcome.id,
        content: JSON.stringify(outcome.content),
      });
    }
    if (pending) {
      return {
        text: "A product preview is ready and requires explicit confirmation.",
        trace,
        iterations: iteration + 1,
        pendingConfirmation: pending.pending,
      };
    }
  }
  throw new Error("agent_iteration_limit");
}

export function createCallerRpc(
  client: {
    rpc: (
      name: string,
      args: Record<string, unknown>,
    ) => PromiseLike<{ data: unknown; error: { code?: string } | null }>;
  },
) {
  return async (tool: AgentTool, input: Record<string, unknown>) => {
    const { data, error } = await client.rpc(tool.rpc, tool.args(input));
    if (error) {
      throw new Error(
        error.code === "42501" ? "permission_denied" : "business_tool_failed",
      );
    }
    let safeData: unknown = data;
    if (tool.name === "search_catalog" && data && typeof data === "object") {
      const source = data as Record<string, unknown>;
      const projectRows = (value: unknown, fields: string[]) =>
        Array.isArray(value)
          ? value.slice(0, 100).map((row) => {
            if (!row || typeof row !== "object") return {};
            const record = row as Record<string, unknown>;
            return Object.fromEntries(
              fields.filter((field) => field in record)
                .map((field) => [field, record[field]]),
            );
          })
          : [];
      safeData = {
        branch_id: source.branch_id ?? null,
        total: source.total ?? null,
        products: projectRows(source.products, [
          "id",
          "name_ar",
          "name_en",
          "sku",
          "base_price",
          "is_active",
          "category_id",
          "category_name_ar",
          "category_name_en",
        ]).slice(0, 12),
        categories: projectRows(source.categories, [
          "id",
          "name_ar",
          "name_en",
        ]),
      };
    } else if (tool.name === "list_authorized_branches") {
      const branches = Array.isArray(data) ? data : [];
      safeData = branches.slice(0, 100).map((row) => {
        if (!row || typeof row !== "object") return {};
        const record = row as Record<string, unknown>;
        return Object.fromEntries(
          ["id", "name_ar", "name_en", "is_active"]
            .filter((field) => field in record)
            .map((field) => [field, record[field]]),
        );
      });
    }
    if (JSON.stringify(safeData).length > 24000) {
      throw new Error("tool_result_too_large");
    }
    return safeData;
  };
}
