import { createCapabilityRegistry } from "./capability-registry.ts";
import type { AgentTool } from "./admin-agent.ts";

const UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/** Evidence policy only; the model still chooses which authorized reads to run. */
export function requiredCustomerEvidence(text: string): string[] {
  const keys = ["current_shop_knowledge"];
  const comparisonRequested =
    /(?:\b(?:compare|comparison|versus|vs\.?|which is cheaper|which one)\b|قارن|مقارنة|الأرخص|الارخص)/i
      .test(text);
  if (
    /(?:\b(?:product|products|menu|drink|coffee|recommend|compare|available|availability|price|prices|budget|under|below)\b|منتج|منتجات|المنيو|مشروب|قهوة|رشح|ترشيح|قارن|مقارنة|متاح|متوفر|سعر|أسعار|اسعار|ميزانية|تحت|أقل من|اقل من)/i
      .test(text)
  ) keys.push("current_products");
  if (comparisonRequested) keys.push("product_comparison");
  if (/(?:\b(?:cart|basket)\b|سلة|السلة)/i.test(text)) {
    keys.push("current_cart");
  }
  return keys;
}

/** Customer-only tools. The branch comes from the verified request envelope. */
export function createCustomerAgentRegistry(branchId: string) {
  if (!UUID.test(branchId)) throw new Error("invalid_customer_branch");
  const tools: AgentTool[] = [{
    name: "search_current_shop_knowledge",
    description:
      "Read current branch products, prices, availability, and published shop articles. Use this before claims about menu items or shop policies.",
    parameters: {
      type: "object",
      properties: {
        query: { type: "string", minLength: 2, maxLength: 160 },
        locale: { type: "string", enum: ["ar", "en"] },
      },
      required: ["query", "locale"],
      additionalProperties: false,
    },
    permission: "customer.authenticated",
    risk: "read_only",
    rpc: "assistant_search_knowledge",
    domain: "customer_knowledge",
    contextKey: "current_shop_knowledge",
    evidenceKey: "current_shop_knowledge",
    args: (input) => ({
      p_query: input.query,
      p_locale: input.locale,
      p_branch_id: branchId,
      p_limit: 6,
    }),
    normalizeResult: (raw) => {
      if (!Array.isArray(raw)) {
        throw new Error("invalid_customer_knowledge_result");
      }
      const sources = raw.slice(0, 12).filter((row) =>
        row && typeof row === "object" &&
        ["product", "article"].includes(
          (row as Record<string, unknown>).source_type as string,
        )
      ).map((row) => {
        const source = row as Record<string, unknown>;
        return {
          source_type: source.source_type === "product" ? "product" : "article",
          source_id: String(source.source_id ?? "").slice(0, 100),
          title: String(source.title ?? "").slice(0, 160),
          body: String(source.body ?? "").slice(0, 600),
          score: typeof source.score === "number" ? source.score : 0,
        };
      });
      if (sources.length === 0) throw new Error("customer_knowledge_missing");
      return sources;
    },
  }, {
    name: "search_branch_products",
    description:
      "Search current products in the selected branch with an optional maximum SAR price. Returns current effective prices and availability for grounded budget recommendations.",
    parameters: {
      type: "object",
      properties: {
        query: { type: "string", maxLength: 120 },
        max_price: { type: "number", minimum: 1, maximum: 1000 },
      },
      additionalProperties: false,
    },
    permission: "customer.authenticated",
    risk: "read_only",
    rpc: "catalog-search",
    domain: "customer_catalog",
    contextKey: "current_products",
    evidenceKey: "current_products",
    args: (input) => ({
      query: typeof input.query === "string" && input.query.trim()
        ? input.query.trim().slice(0, 120)
        : null,
      branchId,
      maxPrice: typeof input.max_price === "number" &&
          Number.isFinite(input.max_price) && input.max_price >= 1 &&
          input.max_price <= 1000
        ? input.max_price
        : null,
      sort: "relevance",
      page: 1,
      pageSize: 6,
    }),
    normalizeResult: (raw) => {
      if (!Array.isArray(raw)) {
        throw new Error("invalid_customer_products_result");
      }
      const products = raw.slice(0, 6).filter((row) =>
        row && typeof row === "object" &&
        UUID.test(String((row as Record<string, unknown>).id ?? ""))
      ).map((row) => {
        const product = row as Record<string, unknown>;
        const price = product.effective_price === null ||
            product.effective_price === undefined ||
            product.effective_price === ""
          ? NaN
          : Number(product.effective_price);
        return {
          source_type: "product",
          source_id: product.id,
          title: String(product.name_en ?? product.name_ar ?? "").slice(0, 160),
          body: `${Number.isFinite(price) ? price : "price unknown"} SAR | ${
            product.is_available === true ? "available" : "not available"
          }`,
          score: 0.5,
          effective_price: Number.isFinite(price) ? price : null,
          is_available: product.is_available === true,
        };
      });
      if (products.length === 0) throw new Error("customer_products_missing");
      return products;
    },
  }, {
    name: "read_my_cart",
    description:
      "Read the signed-in customer's current cart in the selected branch. Use before claiming cart contents or verifying an added item.",
    parameters: { type: "object", properties: {}, additionalProperties: false },
    permission: "customer.authenticated",
    risk: "read_only",
    rpc: "get_my_cart_snapshot",
    domain: "customer_cart",
    contextKey: "current_cart",
    evidenceKey: "current_cart",
    args: () => ({ p_branch_id: branchId }),
    normalizeResult: (raw) => {
      if (!Array.isArray(raw) || !raw[0] || typeof raw[0] !== "object") {
        throw new Error("invalid_customer_cart_result");
      }
      const row = raw[0] as Record<string, unknown>;
      if (!Array.isArray(row.lines)) {
        throw new Error("invalid_customer_cart_lines");
      }
      const lines = row.lines.slice(0, 50).filter((line) =>
        line && typeof line === "object" &&
        UUID.test(String((line as Record<string, unknown>).product_id ?? "")) &&
        Number.isInteger((line as Record<string, unknown>).quantity) &&
        Number((line as Record<string, unknown>).quantity) >= 1 &&
        Number((line as Record<string, unknown>).quantity) <= 99
      ).map((line) => ({
        product_id: (line as Record<string, unknown>).product_id,
        quantity: (line as Record<string, unknown>).quantity,
      }));
      return {
        lines,
        line_count: lines.length,
        item_count: lines.reduce((sum, line) => sum + Number(line.quantity), 0),
        revision: typeof row.revision === "number" ? row.revision : 0,
      };
    },
  }, {
    name: "compare_branch_products",
    description:
      "Find and compare multiple products from the current selected branch. Use for explicit comparisons or when the customer asks which of several choices is cheaper or available. Every returned row includes current effective price and availability; do not compare unless at least two verified rows are returned.",
    parameters: {
      type: "object",
      properties: {
        query: { type: "string", minLength: 2, maxLength: 120 },
        max_price: { type: "number", minimum: 1, maximum: 1000 },
      },
      required: ["query"],
      additionalProperties: false,
    },
    permission: "customer.authenticated",
    risk: "read_only",
    rpc: "catalog-search",
    domain: "customer_catalog",
    contextKey: "product_comparison",
    evidenceKey: "product_comparison",
    args: (input) => ({
      query: String(input.query).trim().slice(0, 120),
      branchId,
      maxPrice: typeof input.max_price === "number" &&
          Number.isFinite(input.max_price) && input.max_price >= 1 &&
          input.max_price <= 1000
        ? input.max_price
        : null,
      sort: "relevance",
      page: 1,
      pageSize: 6,
    }),
    normalizeResult: (raw) => {
      if (!Array.isArray(raw)) {
        throw new Error("invalid_customer_comparison_result");
      }
      const products = raw.slice(0, 6).filter((row) =>
        row && typeof row === "object" &&
        UUID.test(String((row as Record<string, unknown>).id ?? ""))
      ).map((row) => {
        const product = row as Record<string, unknown>;
        const price = product.effective_price === null ||
            product.effective_price === undefined ||
            product.effective_price === ""
          ? NaN
          : Number(product.effective_price);
        return {
          source_type: "product",
          source_id: product.id,
          title: String(product.name_en ?? product.name_ar ?? "").slice(0, 160),
          body: `${Number.isFinite(price) ? price : "price unknown"} SAR | ${
            product.is_available === true ? "available" : "not available"
          }`,
          effective_price: Number.isFinite(price) ? price : null,
          is_available: product.is_available === true,
        };
      }).filter((product) =>
        product.title.length > 0 &&
        typeof product.effective_price === "number" &&
        typeof product.is_available === "boolean"
      );
      if (products.length < 2) {
        throw new Error("customer_comparison_requires_multiple_products");
      }
      return products;
    },
  }];
  return createCapabilityRegistry(tools);
}
