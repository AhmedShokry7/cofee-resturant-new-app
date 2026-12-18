/**
 * Isolated fictional fixture for model-driven diagnostics after provider
 * policy approval. Never import into production tools or a database seed.
 */ import { createCapabilityRegistry } from "../capability-registry.ts";
export const SYNTHETIC_ADMIN_DIAGNOSTIC_DATA = Object.freeze({
  dataset: "SYNTHETIC_ONLY_DO_NOT_PERSIST",
  branches: [
    {
      id: "123e4567-e89b-42d3-a456-426614174002",
      name: "Synthetic Riyadh Branch"
    },
    {
      id: "123e4567-e89b-42d3-a456-426614174003",
      name: "Synthetic Jeddah Branch"
    }
  ],
  categories: [
    {
      id: "123e4567-e89b-42d3-a456-426614174004",
      name: "Synthetic Beverages"
    }
  ],
  products: [
    {
      id: "123e4567-e89b-42d3-a456-426614174001",
      name: "Synthetic Saffron Latte",
      categoryId: "123e4567-e89b-42d3-a456-426614174004",
      priceSar: 24,
      active: true
    }
  ],
  inventory: [
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174002",
      onHand: 8
    },
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174003",
      onHand: 41
    }
  ],
  sales: [
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174002",
      units: 52,
      period: "2026-11"
    },
    {
      productId: "123e4567-e89b-42d3-a456-426614174001",
      branchId: "123e4567-e89b-42d3-a456-426614174003",
      units: 19,
      period: "2026-11"
    }
  ],
  customers: [
    {
      id: "123e4567-e89b-42d3-a456-426614174005",
      displayName: "Synthetic Customer A"
    }
  ],
  orders: [
    {
      id: "123e4567-e89b-42d3-a456-426614174006",
      customerId: "123e4567-e89b-42d3-a456-426614174005",
      status: "completed",
      totalSar: 48
    }
  ],
  coupons: [
    {
      id: "123e4567-e89b-42d3-a456-426614174008",
      code: "SYNTHETIC10",
      discountPercent: 10,
      active: false
    }
  ],
  subscriptions: [
    {
      id: "123e4567-e89b-42d3-a456-426614174007",
      customerId: "123e4567-e89b-42d3-a456-426614174005",
      status: "active",
      recurringSar: 99
    }
  ]
});
/** Client may select only these fixed, non-sensitive synthetic prompts. */ export const SYNTHETIC_DIAGNOSTIC_SCENARIOS = Object.freeze({
  ar: "ابحث عن المنتج الخيالي Synthetic Saffron Latte، ثم حلّل مبيعاته ومخزونه الوهميين لشهر 2026-11 وقدّم استنتاجاً موجزاً. استخدم الأدوات للحقائق، ولا تنفذ أي تغيير.",
  en: "Find the fictional Synthetic Saffron Latte product, then analyze its fictional November 2026 sales and inventory and give a brief evidence-based conclusion. Use tools for facts; make no changes.",
  cross_domain: "Compare fictional November 2026 sales and current fictional inventory of Synthetic Saffron Latte across its branches. State the measured facts separately from any recommendation. Make no changes."
});
/** Read-only capabilities for exercising the production agent orchestrator. */ export function createSyntheticDiagnosticRegistry() {
  const tools = [
    {
      name: "synthetic_search_products",
      description: "Search the isolated fictional product catalog by name.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {
          query: {
            type: "string",
            minLength: 2,
            maxLength: 80
          }
        },
        required: [
          "query"
        ]
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: (input)=>({
          query: input.query
        }),
      contextKey: "synthetic_product_search",
      evidenceKey: "synthetic_product_catalog",
      intentKeywords: [
        "product",
        "catalog",
        "منتج",
        "المنتجات",
        "الكتالوج"
      ]
    },
    {
      name: "synthetic_get_sales",
      description: "Read fictional product sales for a period and branch.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {
          product_id: {
            type: "string"
          },
          period: {
            type: "string",
            enum: [
              "2026-11"
            ]
          },
          branch_id: {
            type: "string"
          }
        },
        required: [
          "product_id",
          "period"
        ]
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: (input)=>({
          ...input
        }),
      requiresContext: "synthetic_product_search",
      entityReferences: {
        product_id: {
          entity: "product",
          contextKey: "synthetic_product_search",
          rowsPath: "products",
          idField: "id",
          labelFields: [
            "name"
          ]
        }
      },
      evidenceKey: "synthetic_sales",
      intentKeywords: [
        "sales",
        "sold",
        "revenue",
        "مبيعات",
        "المبيعات"
      ]
    },
    {
      name: "synthetic_get_inventory",
      description: "Read fictional on-hand inventory by product and branch.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {
          product_id: {
            type: "string"
          },
          branch_id: {
            type: "string"
          }
        },
        required: [
          "product_id"
        ]
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: (input)=>({
          ...input
        }),
      requiresContext: "synthetic_product_search",
      entityReferences: {
        product_id: {
          entity: "product",
          contextKey: "synthetic_product_search",
          rowsPath: "products",
          idField: "id",
          labelFields: [
            "name"
          ]
        }
      },
      evidenceKey: "synthetic_inventory",
      intentKeywords: [
        "inventory",
        "stock",
        "مخزون",
        "المخزون"
      ]
    },
    {
      name: "synthetic_compare_branches",
      description: "Read fictional branch names for comparison.",
      parameters: {
        type: "object",
        additionalProperties: false,
        properties: {}
      },
      permission: "diagnostics.read",
      risk: "read_only",
      rpc: "synthetic_fixture_only",
      args: ()=>({}),
      contextKey: "synthetic_branches",
      evidenceKey: "synthetic_branches",
      intentKeywords: [
        "branch",
        "branches",
        "فرع",
        "الفروع"
      ]
    }
  ];
  return createCapabilityRegistry(tools);
}
/** Execute only against the in-memory fixture; this function has no DB client. */ export async function executeSyntheticDiagnosticTool(tool, input) {
  const data = SYNTHETIC_ADMIN_DIAGNOSTIC_DATA;
  switch(tool.name){
    case "synthetic_search_products":
      {
        const query = String(input.query ?? "").toLocaleLowerCase();
        return {
          dataset: data.dataset,
          products: data.products.filter((product)=>product.name.toLocaleLowerCase().includes(query))
        };
      }
    case "synthetic_get_sales":
      return {
        dataset: data.dataset,
        sales: data.sales.filter((row)=>row.productId === input.product_id && row.period === input.period && (input.branch_id === undefined || row.branchId === input.branch_id))
      };
    case "synthetic_get_inventory":
      return {
        dataset: data.dataset,
        inventory: data.inventory.filter((row)=>row.productId === input.product_id && (input.branch_id === undefined || row.branchId === input.branch_id))
      };
    case "synthetic_compare_branches":
      return {
        dataset: data.dataset,
        branches: data.branches
      };
    default:
      throw new Error("synthetic_tool_not_found");
  }
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvdGVzdC1maXh0dXJlcy9zeW50aGV0aWMtYnVzaW5lc3MudHMiXSwic291cmNlc0NvbnRlbnQiOlsiLyoqXG4gKiBJc29sYXRlZCBmaWN0aW9uYWwgZml4dHVyZSBmb3IgbW9kZWwtZHJpdmVuIGRpYWdub3N0aWNzIGFmdGVyIHByb3ZpZGVyXG4gKiBwb2xpY3kgYXBwcm92YWwuIE5ldmVyIGltcG9ydCBpbnRvIHByb2R1Y3Rpb24gdG9vbHMgb3IgYSBkYXRhYmFzZSBzZWVkLlxuICovXG5pbXBvcnQgdHlwZSB7IEFnZW50VG9vbCB9IGZyb20gXCIuLi9hZG1pbi1hZ2VudC50c1wiO1xuaW1wb3J0IHsgY3JlYXRlQ2FwYWJpbGl0eVJlZ2lzdHJ5IH0gZnJvbSBcIi4uL2NhcGFiaWxpdHktcmVnaXN0cnkudHNcIjtcblxuZXhwb3J0IGNvbnN0IFNZTlRIRVRJQ19BRE1JTl9ESUFHTk9TVElDX0RBVEEgPSBPYmplY3QuZnJlZXplKHtcbiAgZGF0YXNldDogXCJTWU5USEVUSUNfT05MWV9ET19OT1RfUEVSU0lTVFwiLFxuICBicmFuY2hlczogW1xuICAgIHtcbiAgICAgIGlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMlwiLFxuICAgICAgbmFtZTogXCJTeW50aGV0aWMgUml5YWRoIEJyYW5jaFwiLFxuICAgIH0sXG4gICAge1xuICAgICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAzXCIsXG4gICAgICBuYW1lOiBcIlN5bnRoZXRpYyBKZWRkYWggQnJhbmNoXCIsXG4gICAgfSxcbiAgXSxcbiAgY2F0ZWdvcmllczogW3tcbiAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDRcIixcbiAgICBuYW1lOiBcIlN5bnRoZXRpYyBCZXZlcmFnZXNcIixcbiAgfV0sXG4gIHByb2R1Y3RzOiBbe1xuICAgIGlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMVwiLFxuICAgIG5hbWU6IFwiU3ludGhldGljIFNhZmZyb24gTGF0dGVcIixcbiAgICBjYXRlZ29yeUlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwNFwiLFxuICAgIHByaWNlU2FyOiAyNCxcbiAgICBhY3RpdmU6IHRydWUsXG4gIH1dLFxuICBpbnZlbnRvcnk6IFtcbiAgICB7XG4gICAgICBwcm9kdWN0SWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAxXCIsXG4gICAgICBicmFuY2hJZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDJcIixcbiAgICAgIG9uSGFuZDogOCxcbiAgICB9LFxuICAgIHtcbiAgICAgIHByb2R1Y3RJZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgIGJyYW5jaElkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwM1wiLFxuICAgICAgb25IYW5kOiA0MSxcbiAgICB9LFxuICBdLFxuICBzYWxlczogW1xuICAgIHtcbiAgICAgIHByb2R1Y3RJZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgIGJyYW5jaElkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMlwiLFxuICAgICAgdW5pdHM6IDUyLFxuICAgICAgcGVyaW9kOiBcIjIwMjYtMTFcIixcbiAgICB9LFxuICAgIHtcbiAgICAgIHByb2R1Y3RJZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgIGJyYW5jaElkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwM1wiLFxuICAgICAgdW5pdHM6IDE5LFxuICAgICAgcGVyaW9kOiBcIjIwMjYtMTFcIixcbiAgICB9LFxuICBdLFxuICBjdXN0b21lcnM6IFt7XG4gICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDA1XCIsXG4gICAgZGlzcGxheU5hbWU6IFwiU3ludGhldGljIEN1c3RvbWVyIEFcIixcbiAgfV0sXG4gIG9yZGVyczogW3tcbiAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDZcIixcbiAgICBjdXN0b21lcklkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwNVwiLFxuICAgIHN0YXR1czogXCJjb21wbGV0ZWRcIixcbiAgICB0b3RhbFNhcjogNDgsXG4gIH1dLFxuICBjb3Vwb25zOiBbe1xuICAgIGlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwOFwiLFxuICAgIGNvZGU6IFwiU1lOVEhFVElDMTBcIixcbiAgICBkaXNjb3VudFBlcmNlbnQ6IDEwLFxuICAgIGFjdGl2ZTogZmFsc2UsXG4gIH1dLFxuICBzdWJzY3JpcHRpb25zOiBbe1xuICAgIGlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwN1wiLFxuICAgIGN1c3RvbWVySWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDA1XCIsXG4gICAgc3RhdHVzOiBcImFjdGl2ZVwiLFxuICAgIHJlY3VycmluZ1NhcjogOTksXG4gIH1dLFxufSk7XG5cbi8qKiBDbGllbnQgbWF5IHNlbGVjdCBvbmx5IHRoZXNlIGZpeGVkLCBub24tc2Vuc2l0aXZlIHN5bnRoZXRpYyBwcm9tcHRzLiAqL1xuZXhwb3J0IGNvbnN0IFNZTlRIRVRJQ19ESUFHTk9TVElDX1NDRU5BUklPUyA9IE9iamVjdC5mcmVlemUoe1xuICBhcjpcbiAgICBcItin2KjYrdirINi52YYg2KfZhNmF2YbYqtisINin2YTYrtmK2KfZhNmKIFN5bnRoZXRpYyBTYWZmcm9uIExhdHRl2Iwg2KvZhSDYrdmE2ZHZhCDZhdio2YrYudin2KrZhyDZiNmF2K7YstmI2YbZhyDYp9mE2YjZh9mF2YrZitmGINmE2LTZh9ixIDIwMjYtMTEg2YjZgtiv2ZHZhSDYp9iz2KrZhtiq2KfYrNin2Ysg2YXZiNis2LLYp9mLLiDYp9iz2KrYrtiv2YUg2KfZhNij2K/ZiNin2Kog2YTZhNit2YLYp9im2YLYjCDZiNmE2Kcg2KrZhtmB2LAg2KPZiiDYqti62YrZitixLlwiLFxuICBlbjpcbiAgICBcIkZpbmQgdGhlIGZpY3Rpb25hbCBTeW50aGV0aWMgU2FmZnJvbiBMYXR0ZSBwcm9kdWN0LCB0aGVuIGFuYWx5emUgaXRzIGZpY3Rpb25hbCBOb3ZlbWJlciAyMDI2IHNhbGVzIGFuZCBpbnZlbnRvcnkgYW5kIGdpdmUgYSBicmllZiBldmlkZW5jZS1iYXNlZCBjb25jbHVzaW9uLiBVc2UgdG9vbHMgZm9yIGZhY3RzOyBtYWtlIG5vIGNoYW5nZXMuXCIsXG4gIGNyb3NzX2RvbWFpbjpcbiAgICBcIkNvbXBhcmUgZmljdGlvbmFsIE5vdmVtYmVyIDIwMjYgc2FsZXMgYW5kIGN1cnJlbnQgZmljdGlvbmFsIGludmVudG9yeSBvZiBTeW50aGV0aWMgU2FmZnJvbiBMYXR0ZSBhY3Jvc3MgaXRzIGJyYW5jaGVzLiBTdGF0ZSB0aGUgbWVhc3VyZWQgZmFjdHMgc2VwYXJhdGVseSBmcm9tIGFueSByZWNvbW1lbmRhdGlvbi4gTWFrZSBubyBjaGFuZ2VzLlwiLFxufSk7XG5cbi8qKiBSZWFkLW9ubHkgY2FwYWJpbGl0aWVzIGZvciBleGVyY2lzaW5nIHRoZSBwcm9kdWN0aW9uIGFnZW50IG9yY2hlc3RyYXRvci4gKi9cbmV4cG9ydCBmdW5jdGlvbiBjcmVhdGVTeW50aGV0aWNEaWFnbm9zdGljUmVnaXN0cnkoKSB7XG4gIGNvbnN0IHRvb2xzOiBBZ2VudFRvb2xbXSA9IFtcbiAgICB7XG4gICAgICBuYW1lOiBcInN5bnRoZXRpY19zZWFyY2hfcHJvZHVjdHNcIixcbiAgICAgIGRlc2NyaXB0aW9uOiBcIlNlYXJjaCB0aGUgaXNvbGF0ZWQgZmljdGlvbmFsIHByb2R1Y3QgY2F0YWxvZyBieSBuYW1lLlwiLFxuICAgICAgcGFyYW1ldGVyczoge1xuICAgICAgICB0eXBlOiBcIm9iamVjdFwiLFxuICAgICAgICBhZGRpdGlvbmFsUHJvcGVydGllczogZmFsc2UsXG4gICAgICAgIHByb3BlcnRpZXM6IHsgcXVlcnk6IHsgdHlwZTogXCJzdHJpbmdcIiwgbWluTGVuZ3RoOiAyLCBtYXhMZW5ndGg6IDgwIH0gfSxcbiAgICAgICAgcmVxdWlyZWQ6IFtcInF1ZXJ5XCJdLFxuICAgICAgfSxcbiAgICAgIHBlcm1pc3Npb246IFwiZGlhZ25vc3RpY3MucmVhZFwiLFxuICAgICAgcmlzazogXCJyZWFkX29ubHlcIixcbiAgICAgIHJwYzogXCJzeW50aGV0aWNfZml4dHVyZV9vbmx5XCIsXG4gICAgICBhcmdzOiAoaW5wdXQpID0+ICh7IHF1ZXJ5OiBpbnB1dC5xdWVyeSB9KSxcbiAgICAgIGNvbnRleHRLZXk6IFwic3ludGhldGljX3Byb2R1Y3Rfc2VhcmNoXCIsXG4gICAgICBldmlkZW5jZUtleTogXCJzeW50aGV0aWNfcHJvZHVjdF9jYXRhbG9nXCIsXG4gICAgICBpbnRlbnRLZXl3b3JkczogW1wicHJvZHVjdFwiLCBcImNhdGFsb2dcIiwgXCLZhdmG2KrYrFwiLCBcItin2YTZhdmG2KrYrNin2KpcIiwgXCLYp9mE2YPYqtin2YTZiNisXCJdLFxuICAgIH0sXG4gICAge1xuICAgICAgbmFtZTogXCJzeW50aGV0aWNfZ2V0X3NhbGVzXCIsXG4gICAgICBkZXNjcmlwdGlvbjogXCJSZWFkIGZpY3Rpb25hbCBwcm9kdWN0IHNhbGVzIGZvciBhIHBlcmlvZCBhbmQgYnJhbmNoLlwiLFxuICAgICAgcGFyYW1ldGVyczoge1xuICAgICAgICB0eXBlOiBcIm9iamVjdFwiLFxuICAgICAgICBhZGRpdGlvbmFsUHJvcGVydGllczogZmFsc2UsXG4gICAgICAgIHByb3BlcnRpZXM6IHtcbiAgICAgICAgICBwcm9kdWN0X2lkOiB7IHR5cGU6IFwic3RyaW5nXCIgfSxcbiAgICAgICAgICBwZXJpb2Q6IHsgdHlwZTogXCJzdHJpbmdcIiwgZW51bTogW1wiMjAyNi0xMVwiXSB9LFxuICAgICAgICAgIGJyYW5jaF9pZDoge1xuICAgICAgICAgICAgdHlwZTogXCJzdHJpbmdcIixcbiAgICAgICAgICB9LFxuICAgICAgICB9LFxuICAgICAgICByZXF1aXJlZDogW1wicHJvZHVjdF9pZFwiLCBcInBlcmlvZFwiXSxcbiAgICAgIH0sXG4gICAgICBwZXJtaXNzaW9uOiBcImRpYWdub3N0aWNzLnJlYWRcIixcbiAgICAgIHJpc2s6IFwicmVhZF9vbmx5XCIsXG4gICAgICBycGM6IFwic3ludGhldGljX2ZpeHR1cmVfb25seVwiLFxuICAgICAgYXJnczogKGlucHV0KSA9PiAoeyAuLi5pbnB1dCB9KSxcbiAgICAgIHJlcXVpcmVzQ29udGV4dDogXCJzeW50aGV0aWNfcHJvZHVjdF9zZWFyY2hcIixcbiAgICAgIGVudGl0eVJlZmVyZW5jZXM6IHtcbiAgICAgICAgcHJvZHVjdF9pZDoge1xuICAgICAgICAgIGVudGl0eTogXCJwcm9kdWN0XCIsXG4gICAgICAgICAgY29udGV4dEtleTogXCJzeW50aGV0aWNfcHJvZHVjdF9zZWFyY2hcIixcbiAgICAgICAgICByb3dzUGF0aDogXCJwcm9kdWN0c1wiLFxuICAgICAgICAgIGlkRmllbGQ6IFwiaWRcIixcbiAgICAgICAgICBsYWJlbEZpZWxkczogW1wibmFtZVwiXSxcbiAgICAgICAgfSxcbiAgICAgIH0sXG4gICAgICBldmlkZW5jZUtleTogXCJzeW50aGV0aWNfc2FsZXNcIixcbiAgICAgIGludGVudEtleXdvcmRzOiBbXCJzYWxlc1wiLCBcInNvbGRcIiwgXCJyZXZlbnVlXCIsIFwi2YXYqNmK2LnYp9iqXCIsIFwi2KfZhNmF2KjZiti52KfYqlwiXSxcbiAgICB9LFxuICAgIHtcbiAgICAgIG5hbWU6IFwic3ludGhldGljX2dldF9pbnZlbnRvcnlcIixcbiAgICAgIGRlc2NyaXB0aW9uOiBcIlJlYWQgZmljdGlvbmFsIG9uLWhhbmQgaW52ZW50b3J5IGJ5IHByb2R1Y3QgYW5kIGJyYW5jaC5cIixcbiAgICAgIHBhcmFtZXRlcnM6IHtcbiAgICAgICAgdHlwZTogXCJvYmplY3RcIixcbiAgICAgICAgYWRkaXRpb25hbFByb3BlcnRpZXM6IGZhbHNlLFxuICAgICAgICBwcm9wZXJ0aWVzOiB7XG4gICAgICAgICAgcHJvZHVjdF9pZDogeyB0eXBlOiBcInN0cmluZ1wiIH0sXG4gICAgICAgICAgYnJhbmNoX2lkOiB7XG4gICAgICAgICAgICB0eXBlOiBcInN0cmluZ1wiLFxuICAgICAgICAgIH0sXG4gICAgICAgIH0sXG4gICAgICAgIHJlcXVpcmVkOiBbXCJwcm9kdWN0X2lkXCJdLFxuICAgICAgfSxcbiAgICAgIHBlcm1pc3Npb246IFwiZGlhZ25vc3RpY3MucmVhZFwiLFxuICAgICAgcmlzazogXCJyZWFkX29ubHlcIixcbiAgICAgIHJwYzogXCJzeW50aGV0aWNfZml4dHVyZV9vbmx5XCIsXG4gICAgICBhcmdzOiAoaW5wdXQpID0+ICh7IC4uLmlucHV0IH0pLFxuICAgICAgcmVxdWlyZXNDb250ZXh0OiBcInN5bnRoZXRpY19wcm9kdWN0X3NlYXJjaFwiLFxuICAgICAgZW50aXR5UmVmZXJlbmNlczoge1xuICAgICAgICBwcm9kdWN0X2lkOiB7XG4gICAgICAgICAgZW50aXR5OiBcInByb2R1Y3RcIixcbiAgICAgICAgICBjb250ZXh0S2V5OiBcInN5bnRoZXRpY19wcm9kdWN0X3NlYXJjaFwiLFxuICAgICAgICAgIHJvd3NQYXRoOiBcInByb2R1Y3RzXCIsXG4gICAgICAgICAgaWRGaWVsZDogXCJpZFwiLFxuICAgICAgICAgIGxhYmVsRmllbGRzOiBbXCJuYW1lXCJdLFxuICAgICAgICB9LFxuICAgICAgfSxcbiAgICAgIGV2aWRlbmNlS2V5OiBcInN5bnRoZXRpY19pbnZlbnRvcnlcIixcbiAgICAgIGludGVudEtleXdvcmRzOiBbXCJpbnZlbnRvcnlcIiwgXCJzdG9ja1wiLCBcItmF2K7YstmI2YZcIiwgXCLYp9mE2YXYrtiy2YjZhlwiXSxcbiAgICB9LFxuICAgIHtcbiAgICAgIG5hbWU6IFwic3ludGhldGljX2NvbXBhcmVfYnJhbmNoZXNcIixcbiAgICAgIGRlc2NyaXB0aW9uOiBcIlJlYWQgZmljdGlvbmFsIGJyYW5jaCBuYW1lcyBmb3IgY29tcGFyaXNvbi5cIixcbiAgICAgIHBhcmFtZXRlcnM6IHtcbiAgICAgICAgdHlwZTogXCJvYmplY3RcIixcbiAgICAgICAgYWRkaXRpb25hbFByb3BlcnRpZXM6IGZhbHNlLFxuICAgICAgICBwcm9wZXJ0aWVzOiB7fSxcbiAgICAgIH0sXG4gICAgICBwZXJtaXNzaW9uOiBcImRpYWdub3N0aWNzLnJlYWRcIixcbiAgICAgIHJpc2s6IFwicmVhZF9vbmx5XCIsXG4gICAgICBycGM6IFwic3ludGhldGljX2ZpeHR1cmVfb25seVwiLFxuICAgICAgYXJnczogKCkgPT4gKHt9KSxcbiAgICAgIGNvbnRleHRLZXk6IFwic3ludGhldGljX2JyYW5jaGVzXCIsXG4gICAgICBldmlkZW5jZUtleTogXCJzeW50aGV0aWNfYnJhbmNoZXNcIixcbiAgICAgIGludGVudEtleXdvcmRzOiBbXCJicmFuY2hcIiwgXCJicmFuY2hlc1wiLCBcItmB2LHYuVwiLCBcItin2YTZgdix2YjYuVwiXSxcbiAgICB9LFxuICBdO1xuICByZXR1cm4gY3JlYXRlQ2FwYWJpbGl0eVJlZ2lzdHJ5KHRvb2xzKTtcbn1cblxuLyoqIEV4ZWN1dGUgb25seSBhZ2FpbnN0IHRoZSBpbi1tZW1vcnkgZml4dHVyZTsgdGhpcyBmdW5jdGlvbiBoYXMgbm8gREIgY2xpZW50LiAqL1xuZXhwb3J0IGFzeW5jIGZ1bmN0aW9uIGV4ZWN1dGVTeW50aGV0aWNEaWFnbm9zdGljVG9vbChcbiAgdG9vbDogQWdlbnRUb29sLFxuICBpbnB1dDogUmVjb3JkPHN0cmluZywgdW5rbm93bj4sXG4pOiBQcm9taXNlPHVua25vd24+IHtcbiAgY29uc3QgZGF0YSA9IFNZTlRIRVRJQ19BRE1JTl9ESUFHTk9TVElDX0RBVEE7XG4gIHN3aXRjaCAodG9vbC5uYW1lKSB7XG4gICAgY2FzZSBcInN5bnRoZXRpY19zZWFyY2hfcHJvZHVjdHNcIjoge1xuICAgICAgY29uc3QgcXVlcnkgPSBTdHJpbmcoaW5wdXQucXVlcnkgPz8gXCJcIikudG9Mb2NhbGVMb3dlckNhc2UoKTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGRhdGFzZXQ6IGRhdGEuZGF0YXNldCxcbiAgICAgICAgcHJvZHVjdHM6IGRhdGEucHJvZHVjdHMuZmlsdGVyKChwcm9kdWN0KSA9PlxuICAgICAgICAgIHByb2R1Y3QubmFtZS50b0xvY2FsZUxvd2VyQ2FzZSgpLmluY2x1ZGVzKHF1ZXJ5KVxuICAgICAgICApLFxuICAgICAgfTtcbiAgICB9XG4gICAgY2FzZSBcInN5bnRoZXRpY19nZXRfc2FsZXNcIjpcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGRhdGFzZXQ6IGRhdGEuZGF0YXNldCxcbiAgICAgICAgc2FsZXM6IGRhdGEuc2FsZXMuZmlsdGVyKChyb3cpID0+XG4gICAgICAgICAgcm93LnByb2R1Y3RJZCA9PT0gaW5wdXQucHJvZHVjdF9pZCAmJiByb3cucGVyaW9kID09PSBpbnB1dC5wZXJpb2QgJiZcbiAgICAgICAgICAoaW5wdXQuYnJhbmNoX2lkID09PSB1bmRlZmluZWQgfHwgcm93LmJyYW5jaElkID09PSBpbnB1dC5icmFuY2hfaWQpXG4gICAgICAgICksXG4gICAgICB9O1xuICAgIGNhc2UgXCJzeW50aGV0aWNfZ2V0X2ludmVudG9yeVwiOlxuICAgICAgcmV0dXJuIHtcbiAgICAgICAgZGF0YXNldDogZGF0YS5kYXRhc2V0LFxuICAgICAgICBpbnZlbnRvcnk6IGRhdGEuaW52ZW50b3J5LmZpbHRlcigocm93KSA9PlxuICAgICAgICAgIHJvdy5wcm9kdWN0SWQgPT09IGlucHV0LnByb2R1Y3RfaWQgJiZcbiAgICAgICAgICAoaW5wdXQuYnJhbmNoX2lkID09PSB1bmRlZmluZWQgfHwgcm93LmJyYW5jaElkID09PSBpbnB1dC5icmFuY2hfaWQpXG4gICAgICAgICksXG4gICAgICB9O1xuICAgIGNhc2UgXCJzeW50aGV0aWNfY29tcGFyZV9icmFuY2hlc1wiOlxuICAgICAgcmV0dXJuIHsgZGF0YXNldDogZGF0YS5kYXRhc2V0LCBicmFuY2hlczogZGF0YS5icmFuY2hlcyB9O1xuICAgIGRlZmF1bHQ6XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJzeW50aGV0aWNfdG9vbF9ub3RfZm91bmRcIik7XG4gIH1cbn1cbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQTs7O0NBR0MsR0FFRCxTQUFTLHdCQUF3QixRQUFRLDRCQUE0QjtBQUVyRSxPQUFPLE1BQU0sa0NBQWtDLE9BQU8sTUFBTSxDQUFDO0VBQzNELFNBQVM7RUFDVCxVQUFVO0lBQ1I7TUFDRSxJQUFJO01BQ0osTUFBTTtJQUNSO0lBQ0E7TUFDRSxJQUFJO01BQ0osTUFBTTtJQUNSO0dBQ0Q7RUFDRCxZQUFZO0lBQUM7TUFDWCxJQUFJO01BQ0osTUFBTTtJQUNSO0dBQUU7RUFDRixVQUFVO0lBQUM7TUFDVCxJQUFJO01BQ0osTUFBTTtNQUNOLFlBQVk7TUFDWixVQUFVO01BQ1YsUUFBUTtJQUNWO0dBQUU7RUFDRixXQUFXO0lBQ1Q7TUFDRSxXQUFXO01BQ1gsVUFBVTtNQUNWLFFBQVE7SUFDVjtJQUNBO01BQ0UsV0FBVztNQUNYLFVBQVU7TUFDVixRQUFRO0lBQ1Y7R0FDRDtFQUNELE9BQU87SUFDTDtNQUNFLFdBQVc7TUFDWCxVQUFVO01BQ1YsT0FBTztNQUNQLFFBQVE7SUFDVjtJQUNBO01BQ0UsV0FBVztNQUNYLFVBQVU7TUFDVixPQUFPO01BQ1AsUUFBUTtJQUNWO0dBQ0Q7RUFDRCxXQUFXO0lBQUM7TUFDVixJQUFJO01BQ0osYUFBYTtJQUNmO0dBQUU7RUFDRixRQUFRO0lBQUM7TUFDUCxJQUFJO01BQ0osWUFBWTtNQUNaLFFBQVE7TUFDUixVQUFVO0lBQ1o7R0FBRTtFQUNGLFNBQVM7SUFBQztNQUNSLElBQUk7TUFDSixNQUFNO01BQ04saUJBQWlCO01BQ2pCLFFBQVE7SUFDVjtHQUFFO0VBQ0YsZUFBZTtJQUFDO01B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
// denoCacheMetadata=12031650736015464694,8336187300599501190