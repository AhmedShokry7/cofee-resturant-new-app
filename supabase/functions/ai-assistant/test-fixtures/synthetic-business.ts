/**
 * Isolated fictional fixture for model-driven diagnostics after provider
 * policy approval. Never import into production tools or a database seed.
 */
import type { AgentTool } from "../admin-agent.ts";
import { createCapabilityRegistry } from "../capability-registry.ts";

export const SYNTHETIC_ADMIN_DIAGNOSTIC_DATA = Object.freeze({
  dataset: "SYNTHETIC_ONLY_DO_NOT_PERSIST",
  branches: [
    {
      id: "123e4567-e89b-42d3-a456-426614174002",
      name: "Synthetic Riyadh Branch",
    },
    {
      id: "123e4567-e89b-42d3-a456-426614174003",
      name: "Synthetic Jeddah Branch",
    },
  ],
  categories: [{
    id: "123e4567-e89b-42d3-a456-426614174004",
    name: "Synthetic Beverages",
  }],
  products: [{
    id: "123e4567-e89b-42d3-a456-426614174001",
    name: "Synthetic Saffron Latte",
    categoryId: "123e4567-e89b-42d3-a456-426614174004",
    priceSar: 24,
    active: true,
  }],
  inventory: [
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174002",
      onHand: 8,
    },
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174003",
      onHand: 41,
    },
  ],
  sales: [
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174002",
      units: 52,
      period: "2026-11",
    },
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174003",
      units: 19,
      period: "2026-11",
    },
  ],
  customers: [{
    id: "123e4567-e89b-42d3-a456-426614174005",
    displayName: "Synthetic Customer A",
  }],
  orders: [{
    id: "123e4567-e89b-42d3-a456-426614174006",
    customerId: "123e4567-e89b-42d3-a456-426614174005",
    status: "completed",
    totalSar: 48,
  }],
  coupons: [{
    id: "123e4567-e89b-42d3-a456-426614174008",
    code: "SYNTHETIC10",
    discountPercent: 10,
    active: false,
  }],
  subscriptions: [{
    id: "123e4567-e89b-42d3-a456-426614174007",
    customerId: "123e4567-e89b-42d3-a456-426614174005",
    status: "active",
    recurringSar: 99,
  }],
});

/** Client may select only these fixed, non-sensitive synthetic prompts. */
export const SYNTHETIC_DIAGNOSTIC_SCENARIOS = Object.freeze({
  ar:
    "ابحث عن المنتج الخيالي Synthetic Saffron Latte، ثم حلّل مبيعاته ومخزونه الوهميين لشهر 2026-11 وقدّم استنتاجاً موجزاً. استخدم الأدوات للحقائق، ولا تنفذ أي تغيير.",
  en:
    "Find the fictional Synthetic Saffron Latte product, then analyze its fictional November 2026 sales and inventory and give a brief evidence-based conclusion. Use tools for facts; make no changes.",
  cross_domain:
    "Compare fictional November 2026 sales and current fictional inventory of Synthetic Saffron Latte across its branches. State the measured facts separately from any recommendation. Make no changes.",
});

/** Read-only capabilities for exercising the production agent orchestrator. */
export function createSyntheticDiagnosticRegistry() {
  const tools: AgentTool[] = [
    {
      name: "synthetic_search_products",
      description: "Search the isolated fictional product catalog by name.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: { query: { type: "string", minLength: 2, maxLength: 80 } },
        required: ["query"],
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: (input) => ({ query: input.query }),
      contextKey: "synthetic_product_search",
      evidenceKey: "synthetic_product_catalog",
      intentKeywords: ["product", "catalog", "منتج", "المنتجات", "الكتالوج"],
    },
    {
      name: "synthetic_get_sales",
      description: "Read fictional product sales for a period and branch.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {
          product_id: { type: "string" },
          period: { type: "string", enum: ["2026-11"] },
          branch_id: {
            type: "string",
          },
        },
        required: ["product_id", "period"],
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: (input) => ({ ...input }),
      requiresContext: "synthetic_product_search",
      entityReferences: {
        product_id: {
          entity: "product",
          contextKey: "synthetic_product_search",
          rowsPath: "products",
          idField: "id",
          labelFields: ["name"],
        },
      },
      evidenceKey: "synthetic_sales",
      intentKeywords: ["sales", "sold", "revenue", "مبيعات", "المبيعات"],
    },
    {
      name: "synthetic_get_inventory",
      description: "Read fictional on-hand inventory by product and branch.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {
          product_id: { type: "string" },
          branch_id: {
            type: "string",
          },
        },
        required: ["product_id"],
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: (input) => ({ ...input }),
      requiresContext: "synthetic_product_search",
      entityReferences: {
        product_id: {
          entity: "product",
          contextKey: "synthetic_product_search",
          rowsPath: "products",
          idField: "id",
          labelFields: ["name"],
        },
      },
      evidenceKey: "synthetic_inventory",
      intentKeywords: ["inventory", "stock", "مخزون", "المخزون"],
    },
    {
      name: "synthetic_compare_branches",
      description: "Read fictional branch names for comparison.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {},
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: () => ({}),
      contextKey: "synthetic_branches",
      evidenceKey: "synthetic_branches",
      intentKeywords: ["branch", "branches", "فرع", "الفروع"],
    },
  ];
  return createCapabilityRegistry(tools);
}

/** Execute only against the in-memory fixture; this function has no DB client. */
export async function executeSyntheticDiagnosticTool(
  tool: AgentTool,
  input: Record<string, unknown>,
): Promise<unknown> {
  const data = SYNTHETIC_ADMIN_DIAGNOSTIC_DATA;
  switch (tool.name) {
    case "synthetic_search_products": {
      const query = String(input.query ?? "").toLocaleLowerCase();
      return {
        dataset: data.dataset,
        products: data.products.filter((product) =>
          product.name.toLocaleLowerCase().includes(query)
        ),
      };
    }
    case "synthetic_get_sales":
      return {
        dataset: data.dataset,
        sales: data.sales.filter((row) =>
          row.productId === input.product_id && row.period === input.period &&
          (input.branch_id === undefined || row.branchId === input.branch_id)
        ),
      };
    case "synthetic_get_inventory":
      return {
        dataset: data.dataset,
        inventory: data.inventory.filter((row) =>
          row.productId === input.product_id &&
          (input.branch_id === undefined || row.branchId === input.branch_id)
        ),
      };
    case "synthetic_compare_branches":
      return { dataset: data.dataset, branches: data.branches };
    default:
      throw new Error("synthetic_tool_not_found");
  }
}
