import { ADMIN_AGENT_TOOLS, ADMIN_CAPABILITY_REGISTRY, buildAgentResultCard, buildExplicitCatalogSearchPlan, buildExplicitProductCreationPlan, canonicalizeOpenRouterModel, createCallerRpc, createProviderPrivacyContext, getAvailableAgentTools, parseOpenAiToolReply, parseStructuredToolPlan, parseToolArguments, protectProviderValue, relevantAdminTools, resolveProviderOpaqueReferences, resolveVerifiedEntityReferences, runAdminAgent, sanitizeAgentContinuationContext, selectOpenRouterProvider } from "./admin-agent.ts";
import { buildAdminAgentSystemPrompt } from "./admin-agent-prompt.ts";
import { createSyntheticDiagnosticRegistry, executeSyntheticDiagnosticTool, SYNTHETIC_ADMIN_DIAGNOSTIC_DATA } from "./test-fixtures/synthetic-business.ts";
Deno.test("synthetic diagnostic dataset is clearly isolated and complete", ()=>{
  assertEquals(SYNTHETIC_ADMIN_DIAGNOSTIC_DATA.dataset, "SYNTHETIC_ONLY_DO_NOT_PERSIST");
  for (const domain of [
    "branches",
    "categories",
    "products",
    "inventory",
    "sales",
    "customers",
    "orders",
    "coupons",
    "subscriptions"
  ]){
    assertEquals(SYNTHETIC_ADMIN_DIAGNOSTIC_DATA[domain].length > 0, true);
  }
  assertEquals(JSON.stringify(SYNTHETIC_ADMIN_DIAGNOSTIC_DATA).includes("@"), false);
});
Deno.test("production orchestrator executes a model-planned synthetic cross-domain read", async ()=>{
  const registry = createSyntheticDiagnosticRegistry();
  const selected = [];
  const datasetsSeen = [];
  let turn = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze Synthetic Saffron Latte sales and inventory for November 2026."
    }
  ], {
    registry,
    readOnlyDiagnostic: true,
    maxIterations: 4,
    maxToolCalls: 4,
    ask: async (_messages, offeredTools)=>{
      turn++;
      if (turn === 1) {
        const search = offeredTools.find((tool)=>tool.name === "synthetic_search_products");
        if (!search) throw new Error("synthetic_search_not_offered");
        selected.push(search.name);
        return {
          calls: [
            {
              id: "model-search-product",
              name: search.name,
              arguments: JSON.stringify({
                query: "Saffron Latte"
              })
            }
          ]
        };
      }
      if (turn === 2) {
        const product = "123e4567-e89b-42d3-a456-426614174001";
        const calls = [
          {
            name: "synthetic_get_sales",
            arguments: {
              product_id: product,
              period: "2026-11"
            }
          },
          {
            name: "synthetic_get_inventory",
            arguments: {
              product_id: product
            }
          }
        ].filter(({ name })=>offeredTools.some((tool)=>tool.name === name));
        selected.push(...calls.map(({ name })=>name));
        return {
          calls: calls.map(({ name, arguments: args })=>({
              id: `model-${name}`,
              name,
              arguments: JSON.stringify(args)
            }))
        };
      }
      return {
        text: "Synthetic evidence: Riyadh sold 52 units and has 8 on hand; Jeddah sold 19 and has 41. Review Riyadh replenishment first."
      };
    },
    execute: async (tool, input)=>{
      const data = await executeSyntheticDiagnosticTool(tool, input);
      if (data && typeof data === "object" && typeof data.dataset === "string") {
        datasetsSeen.push(data.dataset);
      }
      return data;
    }
  });
  assertEquals(result.state, "completed");
  assertEquals(selected, [
    "synthetic_search_products",
    "synthetic_get_sales",
    "synthetic_get_inventory"
  ]);
  assertEquals(result.trace.map((entry)=>entry.ok), [
    true,
    true,
    true
  ]);
  assertEquals(turn, 3);
  assertEquals(result.text.includes("52 units"), true);
  assertEquals(datasetsSeen.length, 3);
  assertEquals(datasetsSeen.every((name)=>name === "SYNTHETIC_ONLY_DO_NOT_PERSIST"), true);
});
Deno.test("provider privacy redacts PII and aliases authorized entity identifiers", ()=>{
  const privacy = createProviderPrivacyContext();
  const businessRow = {
    product_id: "123e4567-e89b-42d3-a456-426614174000",
    customer: {
      name: "Mona Example",
      email: "mona@example.test",
      phone: "+966 50 123 4567",
      address: "12 Example Street"
    },
    payment: {
      card_number: "4111 1111 1111 1111"
    },
    sales: 120.5,
    from: "2026-12-03"
  };
  const protectedResult = protectProviderValue(businessRow, privacy, {
    registerEntityIds: true
  });
  const opaqueId = protectedResult.product_id;
  if (opaqueId === businessRow.product_id || !/^\w{8}-/.test(opaqueId)) {
    throw new Error("authorized_entity_id_was_not_opaqued");
  }
  const customer = protectedResult.customer;
  if (customer.name !== "[redacted]" || customer.email !== "[redacted]" || customer.phone !== "[redacted]" || customer.address !== "[redacted]" || protectedResult.payment !== "[redacted]" || protectedResult.sales !== 120.5 || protectedResult.from !== "2026-12-03") throw new Error("privacy_projection_did_not_preserve_safe_business_facts");
  const restored = resolveProviderOpaqueReferences({
    product_id: opaqueId
  }, privacy);
  if (restored.product_id !== businessRow.product_id) {
    throw new Error("opaque_reference_did_not_resolve_to_authorized_record");
  }
});
Deno.test("provider privacy redacts unverified identifiers and PII in text", ()=>{
  const privacy = createProviderPrivacyContext();
  const untrusted = protectProviderValue("Search customer 323e4567-e89b-42d3-a456-426614174000, a@example.test, +966 50 123 4567, deliver to 12 King Road, شارع الملك فهد، please", privacy);
  if (untrusted.includes("323e4567-e89b-42d3-a456-426614174000") || untrusted.includes("a@example.test") || untrusted.includes("+966 50") || untrusted.includes("12 King Road") || untrusted.includes("شارع الملك فهد")) throw new Error("provider_bound_text_retained_sensitive_data");
  if (privacy.opaqueToActual.size !== 0) {
    throw new Error("untrusted_identifier_was_registered_as_authorized");
  }
  let rejected = false;
  try {
    resolveProviderOpaqueReferences({
      product_id: "323e4567-e89b-42d3-a456-426614174000"
    }, privacy);
  } catch (error) {
    rejected = error instanceof Error && error.message === "unverified_entity_reference";
  }
  if (!rejected) throw new Error("invented_entity_reference_was_accepted");
});
Deno.test("agent sanitizes prior customer context before provider requests", async ()=>{
  const privateId = "123e4567-e89b-42d3-a456-426614174000";
  let providerRequest = "";
  await runAdminAgent([
    {
      role: "user",
      content: "Continue with that customer"
    }
  ], {
    initialContext: {
      customer_search: {
        rows: [
          {
            id: privateId,
            full_name: "Mona Example"
          }
        ]
      }
    },
    ask: async (messages)=>{
      providerRequest = JSON.stringify(messages);
      return {
        text: "I need more information to continue."
      };
    },
    execute: async ()=>{
      throw new Error("unexpected_tool_execution");
    }
  });
  if (providerRequest.includes(privateId) || providerRequest.includes("Mona Example") || !/[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}/i.test(providerRequest)) {
    throw new Error("provider_request_exposed_or_lost_private_context");
  }
});
Deno.test("combined sales and stock prompt plans one sales read before scoped stock reads", ()=>{
  const prompt = buildAdminAgentSystemPrompt({}, "حلل مبيعات أمريكانو ومخزونه الحالي في الفروع المصرح بها");
  assert(prompt.includes("fetch product performance once"));
  assert(prompt.includes("do not repeat the sales query once per branch"));
  assert(prompt.includes("Do not claim a combined analysis until both domains returned data"));
});
Deno.test("combined sales and inventory presents only the three necessary read schemas", ()=>{
  const selected = relevantAdminTools([
    ...ADMIN_CAPABILITY_REGISTRY.all()
  ], "حلل مبيعات أمريكانو ومخزونه الحالي من بيانات النظام").map((tool)=>tool.name).sort();
  assertEquals(selected, [
    "get_product_performance",
    "get_product_stock",
    "list_managed_product_branches"
  ]);
});
Deno.test("continuation context accepts only bounded record references", ()=>{
  const context = sanitizeAgentContinuationContext({
    customer_search: {
      rows: [
        {
          id: "123e4567-e89b-42d3-a456-426614174000",
          full_name: "Mona",
          email: "secret@example.test"
        }
      ]
    },
    product_performance: {
      products: [
        {
          product_id: "123e4567-e89b-42d3-a456-426614174001",
          name_en: "Tea",
          cost: 99
        }
      ]
    },
    catalog_search: {
      total: 1,
      products: [
        {
          id: "123e4567-e89b-42d3-a456-426614174002",
          name_en: "Iced latte",
          base_price: 24
        }
      ]
    },
    managed_product_branches: [
      {
        id: "223e4567-e89b-42d3-a456-426614174001",
        code: "NORTH",
        name_en: "North",
        is_active: true,
        orders_30d: 999
      }
    ],
    banner_directory: {
      total: 1,
      truncated: false,
      banners: [
        {
          id: "223e4567-e89b-42d3-a456-426614174003",
          title_ar: "رمضان",
          title_en: "Ramadan",
          is_published: false,
          image_url: "private"
        }
      ]
    },
    delivery_zone_search: {
      total: 1,
      truncated: false,
      zones: [
        {
          id: "223e4567-e89b-42d3-a456-426614174002",
          name_ar: "المطار",
          name_en: "Airport",
          branch_ids: [
            "223e4567-e89b-42d3-a456-426614174001"
          ],
          polygon: {
            secret: true
          }
        }
      ]
    }
  });
  assertEquals(context, {
    customer_search: {
      rows: [
        {
          id: "123e4567-e89b-42d3-a456-426614174000",
          full_name: "Mona"
        }
      ]
    },
    product_performance: {
      products: [
        {
          product_id: "123e4567-e89b-42d3-a456-426614174001",
          name_en: "Tea"
        }
      ]
    },
    catalog_search: {
      total: 1,
      products: [
        {
          id: "123e4567-e89b-42d3-a456-426614174002",
          name_en: "Iced latte"
        }
      ]
    },
    delivery_zone_search: {
      zones: [
        {
          id: "223e4567-e89b-42d3-a456-426614174002",
          name_ar: "المطار",
          name_en: "Airport",
          branch_ids: [
            "223e4567-e89b-42d3-a456-426614174001"
          ]
        }
      ],
      total: 1,
      truncated: false
    },
    banner_directory: {
      banners: [
        {
          id: "223e4567-e89b-42d3-a456-426614174003",
          title_ar: "رمضان",
          title_en: "Ramadan",
          is_published: false
        }
      ],
      total: 1,
      truncated: false,
      complete: true
    },
    managed_product_branches: [
      {
        id: "223e4567-e89b-42d3-a456-426614174001",
        code: "NORTH",
        name_en: "North",
        is_active: true
      }
    ]
  });
  assertEquals(sanitizeAgentContinuationContext({
    arbitrary: {
      rows: []
    }
  }), null);
  assertEquals(sanitizeAgentContinuationContext({
    order_search: {
      rows: Array(26).fill({
        order_number: "1"
      })
    }
  }), null);
  const categoryContext = sanitizeAgentContinuationContext({
    category_search: {
      total: 1,
      truncated: false,
      categories: [
        {
          id: "123e4567-e89b-42d3-a456-426614174099",
          name_ar: "مشروبات ساخنة",
          name_en: "Hot drinks",
          description_ar: null,
          description_en: "",
          is_active: true,
          private_column: "drop me"
        }
      ]
    }
  });
  assert(categoryContext);
  assertEquals(categoryContext.category_search, {
    categories: [
      {
        id: "123e4567-e89b-42d3-a456-426614174099",
        name_ar: "مشروبات ساخنة",
        name_en: "Hot drinks",
        description_ar: null,
        description_en: "",
        is_active: true
      }
    ],
    total: 1,
    truncated: false
  });
});
function assert(value) {
  if (!value) throw new Error("assertion failed");
}
function assertEquals(actual, expected) {
  if (JSON.stringify(actual) !== JSON.stringify(expected)) {
    throw new Error(`assertion failed: ${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);
  }
}
Deno.test("admin registry exposes reviewed read tools and confirmation-gated previews", ()=>{
  assertEquals(ADMIN_AGENT_TOOLS.length, 52);
  assert(ADMIN_AGENT_TOOLS.filter((tool)=>tool.risk === "read_only").length === 35);
  assertEquals(ADMIN_AGENT_TOOLS.filter((tool)=>tool.risk === "write_preview").length, 17);
  assert(ADMIN_AGENT_TOOLS.filter((tool)=>tool.risk === "write_preview").every((tool)=>tool.rpc.includes("prepare") || tool.rpc.includes("preview")));
});
Deno.test("banner directory is bounded and strips image and linked record data", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("search_banners");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "settings.write",
    "read_only",
    "admin_assistant_banner_directory"
  ]);
  assertEquals(capability.args({
    query: "Ramadan",
    limit: 10,
    is_published: false
  }), {
    p_search: "Ramadan",
    p_limit: 10,
    p_is_published: false
  });
  const result = capability.normalizeResult?.({
    total: 1,
    truncated: false,
    banners: [
      {
        id: "private-id",
        title_en: "Ramadan",
        title_ar: "رمضان",
        display_location: "hero",
        is_published: false,
        linked_product_count: 3,
        image_url: "private-image",
        linked_product_ids: [
          "private-product"
        ]
      }
    ]
  });
  const row = result.banners[0];
  assertEquals(row.title_en, "Ramadan");
  assertEquals("image_url" in row, false);
  assertEquals("linked_product_ids" in row, false);
  assertEquals(buildAgentResultCard("search_banners", result)?.component, "records");
});
Deno.test("untargeted campaign drafts do not require audience read permission", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_campaign_draft");
  assert(capability);
  assertEquals(capability.permission, "marketing.create");
  assertEquals(capability.additionalPermissions ?? [], []);
});
Deno.test("pickup schedule read requires a complete managed settings branch directory", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_branch_pickup_schedule");
  assert(capability);
  const branchId = "123e4567-e89b-42d3-a456-426614174022";
  assertEquals(capability.permission, "settings.write");
  assertEquals(capability.args({
    branch_id: branchId
  }), {
    p_branch_id: branchId
  });
  assertEquals(capability.beforeExecute?.({
    branch_id: branchId
  }, {
    managed_settings_branches: {
      complete: true,
      branches: [
        {
          id: branchId
        }
      ]
    }
  }), undefined);
  assertEquals(capability.beforeExecute?.({
    branch_id: branchId
  }, {
    managed_settings_branches: {
      complete: false,
      branches: [
        {
          id: branchId
        }
      ]
    }
  }), "branch_directory_incomplete");
  assertEquals(capability.beforeExecute?.({
    branch_id: branchId
  }, {
    managed_settings_branches: {
      complete: true,
      branches: []
    }
  }), "branch_must_be_resolved_from_authorized_directory");
  const projected = capability.normalizeResult?.({
    branch_id: branchId,
    branch_name_en: "Jeddah",
    time_zone: "Asia/Riyadh",
    windows_total: 1,
    windows_complete: true,
    windows: [
      {
        weekday: 1,
        opens_at: "09:00",
        id: "private-window"
      }
    ],
    exceptions: [
      {
        date: "2026-12-02",
        closed: true,
        id: "private-exception"
      }
    ]
  });
  const card = buildAgentResultCard("get_branch_pickup_schedule", projected);
  assertEquals(card?.component, "records");
  assertEquals(JSON.stringify(card).includes("private-window"), false);
  assertEquals(JSON.stringify(card).includes("private-exception"), false);
});
Deno.test("banner publication preview is bound to an exact complete directory result", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_banner_state");
  assert(capability);
  const bannerId = "123e4567-e89b-42d3-a456-426614174012";
  const context = {
    banner_directory: {
      total: 1,
      truncated: false,
      complete: true,
      banners: [
        {
          id: bannerId,
          title_ar: "رمضان",
          title_en: "Ramadan",
          is_published: false
        }
      ]
    }
  };
  assertEquals(capability.beforeExecute?.({
    banner_id: bannerId,
    is_published: true
  }, context), undefined);
  assertEquals(capability.beforeExecute?.({
    banner_id: "123e4567-e89b-42d3-a456-426614174013",
    is_published: true
  }, context), "banner_must_be_resolved_from_authorized_search");
  assertEquals(capability.beforeExecute?.({
    banner_id: bannerId,
    is_published: false
  }, context), "banner_already_in_requested_publication_state");
  const confirmation = capability.makeConfirmation?.({
    preview_id: "preview-token",
    expires_at: "2026-12-01T10:00:00Z"
  }, {
    banner_id: bannerId,
    is_published: true
  }, {}, context);
  assertEquals(confirmation?.proposal, {
    operation: "prepare_banner_state",
    banner_id: bannerId,
    title_ar: "رمضان",
    title_en: "Ramadan",
    before_is_published: false,
    is_published: true
  });
});
Deno.test("audience segment search returns bounded names without criteria values", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("search_audience_segments");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "marketing.audience.read",
    "read_only",
    "admin_assistant_audience_segment_directory"
  ]);
  assertEquals(capability.args({
    query: "loyal",
    limit: 12
  }), {
    p_search: "loyal",
    p_limit: 12
  });
  const result = capability.normalizeResult?.({
    total: 1,
    truncated: false,
    complete: true,
    segments: [
      {
        id: "123e4567-e89b-42d3-a456-426614174014",
        name: "Loyal guests",
        description: "Frequent customers",
        segment_type: "dynamic",
        condition_count: 2,
        definition: {
          conditions: [
            {
              value: "private"
            }
          ]
        }
      }
    ]
  });
  const segment = result.segments[0];
  assertEquals(segment.name, "Loyal guests");
  assertEquals("definition" in segment, false);
  assertEquals("condition_count" in segment, true);
  assertEquals(buildAgentResultCard("search_audience_segments", result)?.component, "records");
});
Deno.test("targeted campaign draft requires an exact active segment result", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_targeted_campaign_draft");
  assert(capability);
  assertEquals(capability.permission, "marketing.create");
  assertEquals(capability.additionalPermissions, [
    "marketing.audience.read"
  ]);
  const segmentId = "123e4567-e89b-42d3-a456-426614174015";
  const context = {
    audience_segment_directory: {
      total: 1,
      truncated: false,
      complete: true,
      segments: [
        {
          id: segmentId,
          name: "Frequent guests"
        }
      ]
    }
  };
  const input = {
    name: "Loyalty thank you",
    channel: "push",
    purpose: "loyalty_marketing",
    title_ar: "شكراً لولائكم",
    title_en: "Thank you",
    body_ar: "نقدّر زيارتكم",
    body_en: "We appreciate your visits",
    segment_id: segmentId
  };
  assertEquals(capability.beforeExecute?.(input, context), undefined);
  assertEquals(capability.beforeExecute?.({
    ...input,
    segment_id: "123e4567-e89b-42d3-a456-426614174016"
  }, context), "audience_segment_must_be_resolved_from_authorized_search");
  assertEquals(capability.args(input).p_segment_id, segmentId);
  const confirmation = capability.makeConfirmation?.({
    preview_id: "preview-token",
    expires_at: "2026-12-01T10:00:00Z",
    segment_name: "Frequent guests"
  }, input, {}, context);
  assertEquals(confirmation?.proposal, {
    operation: "prepare_targeted_campaign_draft",
    ...input,
    segment_name: "Frequent guests",
    audience_scope: "selected_segment",
    status_after_save: "draft"
  });
});
Deno.test("financial reconciliation is bounded and projects aggregates only", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_financial_reconciliation");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "payments.read",
    "read_only",
    "admin_assistant_financial_reconciliation"
  ]);
  assertEquals(capability.args({
    from: "2026-01-01",
    until: "2026-01-31",
    branch_id: "branch"
  }), {
    p_from: "2026-01-01",
    p_until: "2026-01-31",
    p_branch_id: "branch"
  });
  const result = capability.normalizeResult?.({
    from: "2026-01-01",
    until: "2026-01-31",
    orders: {
      paid_count: 3,
      paid_total: 150,
      missing_invoice_count: 1,
      missing_invoice_order_ids: [
        "secret"
      ]
    },
    invoice_documents: {
      not_ready_count: 2,
      failed_count: 1
    },
    duplicate_invoice_order_count: 4,
    payment_invoice_mismatch_count: 5,
    refunds: {
      confirmed_amount: 12,
      pending_count: 2
    },
    net_sales: {
      net_taxable_sales: 100,
      net_vat: 15
    },
    payment_invoice_mismatches: [
      {
        order_id: "secret"
      }
    ]
  });
  assertEquals(result.paid_count, 3);
  assertEquals(result.payment_invoice_mismatch_count, 5);
  assertEquals(result.net_taxable_sales, 100);
  assertEquals("payment_invoice_mismatches" in result, false);
  assertEquals("missing_invoice_order_ids" in result, false);
  const card = buildAgentResultCard("get_financial_reconciliation", result);
  assertEquals(card?.component, "metrics");
});
Deno.test("notification metrics use aggregate fields behind notifications.read", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_notification_metrics");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "notifications.read",
    "read_only",
    "admin_notification_metrics"
  ]);
  assertEquals(capability.args({}), {});
  const result = capability.normalizeResult?.({
    total: 15,
    unread: 4,
    by_type: {
      promo: 3,
      system: 5
    },
    push: {
      sent: 90,
      failed: 10
    },
    push_success_rate: 90,
    customer_id: "private",
    notification_text: "private"
  });
  assertEquals(result.total, 15);
  assertEquals(result.unread, 4);
  assertEquals(result.promo, 3);
  assertEquals(result.system, 5);
  assertEquals(result.push_sent_30d, 90);
  assertEquals(result.push_failed_30d, 10);
  assertEquals(result.push_success_rate, 90);
  assertEquals("customer_id" in result, false);
  assertEquals("notification_text" in result, false);
  assertEquals(buildAgentResultCard("get_notification_metrics", result), {
    tool: "get_notification_metrics",
    component: "metrics",
    data: {
      metrics: result,
      rows: []
    }
  });
});
Deno.test("delivery zone updates are bound to a complete scoped search", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_delivery_zone_update");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "settings.write",
    "write_preview",
    "admin_assistant_prepare_delivery_zone_update"
  ]);
  const zoneId = "223e4567-e89b-42d3-a456-426614174002";
  const branchId = "223e4567-e89b-42d3-a456-426614174001";
  const context = {
    delivery_zone_search: {
      total: 1,
      truncated: false,
      zones: [
        {
          id: zoneId,
          branch_ids: [
            branchId
          ]
        }
      ]
    }
  };
  assertEquals(capability.beforeExecute?.({
    zone_id: zoneId,
    branch_id: branchId,
    changes: {
      delivery_fee: 12
    }
  }, context), undefined);
  assertEquals(capability.beforeExecute?.({
    zone_id: zoneId,
    branch_id: "323e4567-e89b-42d3-a456-426614174001",
    changes: {
      delivery_fee: 12
    }
  }, context), "delivery_zone_branch_must_be_resolved_from_search");
  assertEquals(capability.args({
    zone_id: zoneId,
    branch_id: branchId,
    changes: {
      delivery_fee: 12
    }
  }), {
    p_zone_id: zoneId,
    p_branch_id: branchId,
    p_changes: {
      delivery_fee: 12
    }
  });
});
Deno.test("delivery zone search is permissioned and strips geometry", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("search_delivery_zones");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "settings.write",
    "read_only",
    "admin_assistant_delivery_zone_directory"
  ]);
  assertEquals(capability.args({
    query: "Airport",
    branch_id: "branch-1"
  }), {
    p_search: "Airport",
    p_branch_id: "branch-1",
    p_limit: 30
  });
  assertEquals(capability.normalizeResult?.({
    total: 1,
    truncated: false,
    zones: [
      {
        id: "zone-1",
        name_en: "Airport",
        polygon: {
          secret: true
        },
        center_latitude: 24.7,
        branch_ids: [
          "branch-1"
        ],
        branch_names: [
          "Airport"
        ]
      }
    ]
  }), {
    zones: [
      {
        id: "zone-1",
        name_ar: "",
        name_en: "Airport",
        delivery_fee: undefined,
        min_order_amount: undefined,
        estimated_minutes: undefined,
        fee_method: undefined,
        fee_per_km: undefined,
        max_delivery_fee: undefined,
        free_delivery_over: undefined,
        is_active: false,
        coverage_type: undefined,
        radius_km: undefined,
        branch_ids: [
          "branch-1"
        ],
        branch_names: [
          "Airport"
        ]
      }
    ],
    total: 1,
    limit: 1,
    truncated: false,
    branch_id: null
  });
});
Deno.test("admin capability discovery includes deterministic product sales analysis", ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_product_performance");
  assert(capability);
  assertEquals(capability.permission, "orders.read");
  assertEquals(capability.risk, "read_only");
  assertEquals(capability.rpc, "admin_assistant_product_performance");
  assertEquals(capability.args({
    limit: 7
  }), {
    p_from: null,
    p_until: null,
    p_branch_id: null,
    p_limit: 7
  });
});
Deno.test("customer metrics use branch-scoped RPC and expose comparison card fields", async ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_customer_metrics");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "customers.read",
    "read_only",
    "admin_assistant_customer_metrics"
  ]);
  assertEquals(capability.args({
    branch_id: "branch-1"
  }), {
    p_from: null,
    p_until: null,
    p_branch_id: "branch-1"
  });
  const call = createCallerRpc({
    rpc: async (name, args)=>{
      assertEquals(name, "admin_assistant_customer_metrics");
      assertEquals(args.p_branch_id, "branch-1");
      return {
        data: {
          active_customers: 8,
          repeat_customers: 3,
          orders: 17,
          comparison_active_customers: 6,
          spend_by_currency: [
            {
              currency_code: "SAR",
              current_spend: 425,
              comparison_spend: 310
            }
          ],
          private_customer_ids: [
            "omit"
          ]
        },
        error: null
      };
    }
  });
  const safeMetrics = await call(capability, {
    branch_id: "branch-1"
  });
  assertEquals(safeMetrics, {
    active_customers: 8,
    repeat_customers: 3,
    orders: 17,
    comparison_active_customers: 6,
    spend_by_currency: [
      {
        currency_code: "SAR",
        current_spend: 425,
        comparison_spend: 310
      }
    ]
  });
  const card = buildAgentResultCard("get_customer_metrics", {
    ...safeMetrics,
    secret: "omit"
  });
  assertEquals(card?.data.metrics, {
    active_customers: 8,
    repeat_customers: 3,
    orders: 17,
    comparison_active_customers: 6
  });
  assertEquals(card?.data.rows, [
    {
      currency_code: "SAR",
      current_spend: 425,
      comparison_spend: 310
    }
  ]);
});
Deno.test("loyalty overview uses the existing permission-checked aggregate RPC", async ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_loyalty_overview");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "loyalty.read",
    "read_only",
    "admin_loyalty_overview"
  ]);
  assertEquals(capability.args({}), {});
  const call = createCallerRpc({
    rpc: async ()=>({
        data: {
          metrics: {
            members: 120,
            points_outstanding: 9000,
            active_rewards: 4,
            transactions: 80,
            private_members: [
              "omit"
            ]
          },
          rule: {
            is_current: true,
            secret: "omit"
          },
          private_data: "omit"
        },
        error: null
      })
  });
  assertEquals(await call(capability, {}), {
    members: 120,
    points_outstanding: 9000,
    active_rewards: 4,
    transactions: 80,
    rule_active: true
  });
});
Deno.test("abandoned cart metrics return aggregate counts without customer data", async ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_abandoned_cart_metrics");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.rpc,
    capability.args({})
  ], [
    "orders.read",
    "admin_assistant_abandoned_cart_metrics",
    {
      p_min_age_hours: 24
    }
  ]);
  let args;
  const call = createCallerRpc({
    rpc: async (_name, received)=>{
      args = received;
      return {
        data: {
          eligible_carts: 9,
          stale_carts: 4,
          min_age_hours: 48,
          branches: [
            {
              branch_name_en: "Jeddah",
              eligible_carts: 9,
              stale_carts: 4,
              customer_email: "omit"
            }
          ],
          customer_ids: [
            "omit"
          ]
        },
        error: null
      };
    }
  });
  const result = await call(capability, {
    min_age_hours: 48
  });
  assertEquals(args, {
    p_min_age_hours: 48
  });
  assertEquals(result, {
    eligible_carts: 9,
    stale_carts: 4,
    min_age_hours: 48,
    branches: [
      {
        branch_name_en: "Jeddah",
        eligible_carts: 9,
        stale_carts: 4
      }
    ]
  });
  const card = buildAgentResultCard(capability.name, result);
  assertEquals(card?.data.metrics, {
    eligible_carts: 9,
    stale_carts: 4,
    min_age_hours: 48
  });
  assertEquals(card?.data.rows, [
    {
      branch_name_en: "Jeddah",
      eligible_carts: 9,
      stale_carts: 4
    }
  ]);
});
Deno.test("subscription metrics require management permission and strip record fields", async ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_subscription_metrics");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "subscriptions.manage",
    "read_only",
    "admin_assistant_subscription_metrics"
  ]);
  assertEquals(capability.args({}), {});
  const call = createCallerRpc({
    rpc: async (name, args)=>{
      assertEquals(name, "admin_assistant_subscription_metrics");
      assertEquals(args, {});
      return {
        data: {
          total: 40,
          active: 24,
          expiring_30_days: 5,
          unused_cups_active: 160,
          customers: [
            {
              email: "omit"
            }
          ],
          payment_reference: "omit"
        },
        error: null
      };
    }
  });
  const result = await call(capability, {});
  assertEquals(result, {
    total: 40,
    active: 24,
    expiring_30_days: 5,
    unused_cups_active: 160
  });
  assertEquals(buildAgentResultCard(capability.name, result)?.data.metrics, result);
});
Deno.test("coupon draft capabilities bound directory data and reject unsafe previews", ()=>{
  const list = ADMIN_CAPABILITY_REGISTRY.find("list_coupons_for_draft");
  const prepare = ADMIN_CAPABILITY_REGISTRY.find("prepare_coupon_creation");
  assert(list && prepare);
  assertEquals([
    list.permission,
    list.risk,
    list.rpc
  ], [
    "settings.write",
    "read_only",
    "admin_coupons"
  ]);
  const normalized = list.normalizeResult(Array.from({
    length: 201
  }, (_, i)=>({
      id: "123e4567-e89b-42d3-a456-426614174000",
      code: `CODE${i}`,
      title_ar: "عنوان",
      title_en: "Title",
      is_active: false,
      recipients: [
        "must not reach the model"
      ]
    })));
  assertEquals(normalized.complete, false);
  assertEquals(normalized.truncated, true);
  assertEquals(normalized.rows.length, 200);
  assertEquals(normalized.rows[0], {
    id: "123e4567-e89b-42d3-a456-426614174000",
    code: "CODE0",
    title_ar: "عنوان",
    title_en: "Title",
    is_active: false,
    usage_limit: null,
    redemptions_count: 0,
    ends_at: null
  });
  const input = {
    code: "WELCOME10",
    title_ar: "خصم ترحيبي",
    title_en: "Welcome discount",
    discount_type: "percentage",
    discount_value: 10
  };
  const completeEmpty = list.normalizeResult([]);
  assertEquals(prepare.beforeExecute?.(input, {
    coupon_directory: completeEmpty
  }), undefined);
  assertEquals(prepare.beforeExecute?.(input, {
    coupon_directory: list.normalizeResult([
      {
        code: "welcome10"
      }
    ])
  }), "duplicate_coupon_code");
  assertEquals(prepare.beforeExecute?.({
    ...input,
    discount_value: 101
  }, {
    coupon_directory: completeEmpty
  }), "percentage_discount_exceeds_100");
  assertEquals(prepare.beforeExecute?.(input, {
    coupon_directory: normalized
  }), "coupon_directory_truncated_review_manually");
  assertEquals(prepare.args(input), {
    p_coupon: {
      code: "WELCOME10",
      title_ar: "خصم ترحيبي",
      title_en: "Welcome discount",
      description_ar: null,
      description_en: null,
      discount_type: "percentage",
      discount_value: 10,
      max_discount: null,
      min_order_amount: 0,
      applies_to: "all",
      category_ids: [],
      product_ids: [],
      usage_limit: null,
      per_user_limit: 1,
      starts_at: null,
      ends_at: null,
      is_active: false
    }
  });
  const zeroDiscount = parseToolArguments(JSON.stringify({
    ...input,
    discount_value: 0
  }), prepare.name);
  assertEquals(prepare.beforeExecute?.(zeroDiscount, {
    coupon_directory: completeEmpty
  }), "invalid_coupon_discount");
  const activation = ADMIN_CAPABILITY_REGISTRY.find("prepare_coupon_activation");
  assert(activation);
  const couponId = "123e4567-e89b-42d3-a456-426614174000";
  const couponContext = {
    coupon_directory: list.normalizeResult([
      {
        id: couponId,
        code: "WELCOME10",
        is_active: false,
        usage_limit: 20,
        redemptions_count: 4,
        ends_at: null
      }
    ])
  };
  assertEquals(activation.beforeExecute?.({
    coupon_id: couponId,
    active: true
  }, couponContext), undefined);
  assertEquals(activation.args({
    coupon_id: couponId,
    active: true
  }), {
    p_coupon_id: couponId,
    p_active: true
  });
  assertEquals(activation.beforeExecute?.({
    coupon_id: couponId,
    active: false
  }, couponContext), "coupon_already_in_requested_state");
  assertEquals(activation.beforeExecute?.({
    coupon_id: couponId,
    active: true
  }, {
    coupon_directory: list.normalizeResult([
      {
        id: couponId,
        code: "WELCOME10",
        is_active: false,
        usage_limit: 5,
        redemptions_count: 5
      }
    ])
  }), "exhausted_coupon_cannot_be_activated");
});
Deno.test("agent prepares only a duplicate-checked inactive coupon draft", async ()=>{
  let asks = 0;
  const input = {
    code: "WELCOME10",
    title_ar: "خصم ترحيبي",
    title_en: "Welcome discount",
    discount_type: "percentage",
    discount_value: 10
  };
  let previewArgs;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create a welcome coupon"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "list",
            name: "list_coupons_for_draft",
            arguments: "{}"
          }
        ]
      } : {
        calls: [
          {
            id: "preview",
            name: "prepare_coupon_creation",
            arguments: JSON.stringify(input)
          }
        ]
      },
    execute: async (tool, args)=>{
      if (tool.name === "list_coupons_for_draft") return [
        {
          code: "EXISTING"
        }
      ];
      previewArgs = tool.args(args);
      return {
        preview_id: "coupon-preview",
        expires_at: "2026-11-30T12:00:00Z"
      };
    }
  });
  assertEquals(previewArgs?.p_coupon && previewArgs.p_coupon.is_active, false);
  const pending = result.pendingConfirmation;
  assertEquals(pending.proposal.operation, "prepare_coupon_creation");
  assertEquals(result.trace, [
    {
      tool: "list_coupons_for_draft",
      ok: true
    },
    {
      tool: "prepare_coupon_creation",
      ok: true
    }
  ]);
});
Deno.test("duplicate coupon code is blocked before the preview RPC", async ()=>{
  let asks = 0;
  let previewCalled = false;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create a welcome coupon"
    }
  ], {
    ask: async ()=>{
      asks++;
      if (asks === 1) {
        return {
          calls: [
            {
              id: "list",
              name: "list_coupons_for_draft",
              arguments: "{}"
            }
          ]
        };
      }
      if (asks === 2) {
        return {
          calls: [
            {
              id: "preview",
              name: "prepare_coupon_creation",
              arguments: JSON.stringify({
                code: "WELCOME10",
                title_ar: "خصم ترحيبي",
                title_en: "Welcome discount",
                discount_type: "percentage",
                discount_value: 10
              })
            }
          ]
        };
      }
      return {
        text: "That coupon code already exists."
      };
    },
    execute: async (tool)=>{
      if (tool.name === "prepare_coupon_creation") previewCalled = true;
      return [
        {
          code: "WELCOME10"
        }
      ];
    }
  });
  assertEquals(previewCalled, false);
  assertEquals(result.trace, [
    {
      tool: "list_coupons_for_draft",
      ok: true
    },
    {
      tool: "prepare_coupon_creation",
      ok: false
    }
  ]);
});
Deno.test("coupon activation is previewed only for an authorized directory record", async ()=>{
  const couponId = "123e4567-e89b-42d3-a456-426614174000";
  let asks = 0;
  let activationArgs;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Activate WELCOME10"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "list",
            name: "list_coupons_for_draft",
            arguments: "{}"
          }
        ]
      } : {
        calls: [
          {
            id: "activate",
            name: "prepare_coupon_activation",
            arguments: JSON.stringify({
              coupon_id: couponId,
              active: true
            })
          }
        ]
      },
    execute: async (tool, input)=>{
      if (tool.name === "list_coupons_for_draft") {
        return [
          {
            id: couponId,
            code: "WELCOME10",
            is_active: false,
            usage_limit: 25,
            redemptions_count: 3
          }
        ];
      }
      activationArgs = tool.args(input);
      return {
        preview_id: "activation-preview",
        expires_at: "2026-11-30T12:00:00Z"
      };
    }
  });
  assertEquals(activationArgs, {
    p_coupon_id: couponId,
    p_active: true
  });
  const pending = result.pendingConfirmation;
  assertEquals(pending.proposal, {
    operation: "prepare_coupon_activation",
    coupon_id: couponId,
    code: "WELCOME10",
    before_active: false,
    active: true
  });
  assertEquals(result.trace, [
    {
      tool: "list_coupons_for_draft",
      ok: true
    },
    {
      tool: "prepare_coupon_activation",
      ok: true
    }
  ]);
});
Deno.test("marketing campaign report is bounded and excludes internal identifiers", async ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_marketing_campaign_metrics");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "marketing.read",
    "read_only",
    "admin_assistant_marketing_campaign_metrics"
  ]);
  assertEquals(capability.args({
    limit: 7
  }), {
    p_limit: 7
  });
  let args;
  const call = createCallerRpc({
    rpc: async (_name, received)=>{
      args = received;
      return {
        data: {
          campaigns_total: 12,
          completed: 4,
          sent_total: 55,
          unknown_delivery_total: 2,
          campaign_ids: [
            "omit"
          ],
          campaigns: [
            {
              name: "Weekend offer",
              channel: "push",
              purpose: "offers",
              status: "completed",
              sent_total: 55,
              unknown_total: 2,
              segment_id: "omit",
              created_by: "omit",
              recipients: [
                {
                  email: "omit"
                }
              ]
            }
          ]
        },
        error: null
      };
    }
  });
  const result = await call(capability, {
    limit: 7
  });
  assertEquals(args, {
    p_limit: 7
  });
  assertEquals(result, {
    campaigns_total: 12,
    completed: 4,
    sent_total: 55,
    unknown_delivery_total: 2,
    campaigns: [
      {
        name: "Weekend offer",
        channel: "push",
        purpose: "offers",
        status: "completed",
        sent_total: 55,
        unknown_total: 2
      }
    ]
  });
  const card = buildAgentResultCard(capability.name, result);
  assertEquals(card?.data.metrics, {
    campaigns_total: 12,
    completed: 4,
    sent_total: 55,
    unknown_delivery_total: 2
  });
  assertEquals(card?.data.rows, [
    {
      name: "Weekend offer",
      channel: "push",
      purpose: "offers",
      status: "completed",
      sent_total: 55,
      unknown_total: 2
    }
  ]);
});
Deno.test("product stock follow-up validates a product ID from the prior report", async ()=>{
  const productId = "123e4567-e89b-42d3-a456-426614174000";
  const branchId = "223e4567-e89b-42d3-a456-426614174000";
  const stock = ADMIN_CAPABILITY_REGISTRY.find("get_product_stock");
  assert(stock);
  const parsed = parseToolArguments(JSON.stringify({
    product_ids: [
      productId
    ],
    branch_id: branchId
  }), stock.name);
  assertEquals(stock.args(parsed), {
    p_product_ids: [
      productId
    ],
    p_branch_id: branchId
  });
  assertEquals(stock.beforeExecute?.(parsed, {
    product_performance: {
      products: [
        {
          product_id: productId
        }
      ]
    },
    managed_product_branches: [
      {
        id: branchId,
        is_active: true
      }
    ]
  }), undefined);
  assertEquals(stock.beforeExecute?.({
    ...parsed,
    product_ids: [
      branchId
    ]
  }, {
    product_performance: {
      products: [
        {
          product_id: productId
        }
      ]
    },
    managed_product_branches: [
      {
        id: branchId,
        is_active: true
      }
    ]
  }), "products_must_be_resolved_from_performance_report");
  assertEquals(stock.beforeExecute?.(parsed, {
    product_performance: {
      products: [
        {
          product_id: productId
        }
      ]
    },
    managed_product_branches: [
      {
        id: "323e4567-e89b-42d3-a456-426614174000",
        is_active: true
      }
    ]
  }), "branch_must_be_resolved_from_managed_branch_directory");
  let tooManyRejected = false;
  try {
    parseToolArguments(JSON.stringify({
      product_ids: Array.from({
        length: 31
      }, ()=>productId),
      branch_id: branchId
    }), stock.name);
  } catch  {
    tooManyRejected = true;
  }
  assert(tooManyRejected);
});
Deno.test("verified entity references resolve exact names and reject unverified IDs", ()=>{
  const stock = ADMIN_CAPABILITY_REGISTRY.find("get_product_stock");
  const productId = "123e4567-e89b-42d3-a456-426614174000";
  const branchId = "223e4567-e89b-42d3-a456-426614174000";
  const context = {
    product_performance: {
      products: [
        {
          product_id: productId,
          name_ar: "أمريكانو",
          name_en: "Americano"
        }
      ]
    },
    managed_product_branches: [
      {
        id: branchId,
        name_en: "Central",
        is_active: true
      }
    ]
  };
  assertEquals(resolveVerifiedEntityReferences(stock, {
    product_ids: [
      {
        entity: "product",
        name: "americano"
      }
    ],
    branch_id: {
      entity: "branch",
      name: "Central"
    }
  }, context), {
    product_ids: [
      productId
    ],
    branch_id: branchId
  });
  let inventedIdRejected = false;
  try {
    resolveVerifiedEntityReferences(stock, {
      product_ids: [
        "323e4567-e89b-42d3-a456-426614174000"
      ],
      branch_id: branchId
    }, context);
  } catch (error) {
    inventedIdRejected = error instanceof Error && error.message === "entity_reference_not_verified";
  }
  assert(inventedIdRejected);
});
Deno.test("dependent tools stay hidden until each verified context exists", ()=>{
  const stock = ADMIN_CAPABILITY_REGISTRY.find("get_product_stock");
  const branchDirectory = ADMIN_CAPABILITY_REGISTRY.find("list_managed_product_branches");
  assert(!getAvailableAgentTools([
    stock,
    branchDirectory
  ], {}).includes(stock));
  assert(getAvailableAgentTools([
    stock,
    branchDirectory
  ], {
    product_performance: {
      products: []
    }
  }).includes(branchDirectory));
  assert(getAvailableAgentTools([
    stock,
    branchDirectory
  ], {
    product_performance: {
      products: []
    },
    managed_product_branches: []
  }).includes(stock));
  assert(!getAvailableAgentTools([
    stock,
    branchDirectory
  ], {
    product_performance: {
      products: []
    },
    managed_product_branches: []
  }).includes(branchDirectory));
});
Deno.test("agent can use a product performance result in a dependent stock read", async ()=>{
  const productId = "123e4567-e89b-42d3-a456-426614174000";
  const branchId = "223e4567-e89b-42d3-a456-426614174000";
  const replies = [
    {
      calls: [
        {
          id: "call-1",
          name: "get_product_performance",
          arguments: "{}"
        },
        {
          id: "call-branches",
          name: "list_managed_product_branches",
          arguments: "{}"
        }
      ]
    },
    {
      calls: [
        {
          id: "call-2",
          name: "get_product_stock",
          arguments: JSON.stringify({
            product_ids: [
              productId
            ],
            branch_id: branchId
          })
        }
      ]
    },
    {
      text: "The product inventory read is complete."
    }
  ];
  const executed = [];
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze and review stock"
    }
  ], {
    ask: async ()=>replies.shift() ?? {
        text: "done"
      },
    execute: async (tool)=>{
      executed.push(tool.name);
      if (tool.name === "get_product_performance") {
        return {
          products: [
            {
              product_id: productId,
              units_sold: 1
            }
          ]
        };
      }
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            name_en: "Central",
            is_active: true
          }
        ];
      }
      return {
        branch: {
          name_en: "Central"
        },
        products: [
          {
            name_en: "Latte",
            tracked: false
          }
        ]
      };
    }
  });
  assertEquals(executed, [
    "get_product_performance",
    "list_managed_product_branches",
    "get_product_stock"
  ]);
  assertEquals(result.trace, [
    {
      tool: "get_product_performance",
      ok: true
    },
    {
      tool: "list_managed_product_branches",
      ok: true
    },
    {
      tool: "get_product_stock",
      ok: true
    }
  ]);
});
Deno.test("repeated wrong argument types stop without an RPC", async ()=>{
  let asks = 0;
  let executions = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "List branches I can manage"
    }
  ], {
    ask: async ()=>{
      asks++;
      return {
        calls: [
          {
            id: `invalid-${asks}`,
            name: "list_managed_product_branches",
            arguments: "null"
          }
        ]
      };
    },
    execute: async ()=>{
      executions++;
      return [];
    }
  });
  assertEquals(asks, 2);
  assertEquals(executions, 0);
  assertEquals(result.state, "blocked");
  assert(result.trace.some((entry)=>entry.tool === "repeated_invalid_tool_selection"));
});
Deno.test("combined sales and inventory advances to stock after one verified sales read", async ()=>{
  const productId = "123e4567-e89b-42d3-a456-426614174000";
  const branchId = "223e4567-e89b-42d3-a456-426614174000";
  const deliveredTools = [];
  const toolChoices = [];
  const executedTools = [];
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze product sales and inventory"
    }
  ], {
    ask: async (_messages, tools, options)=>{
      deliveredTools.push(tools.map((tool)=>tool.name));
      toolChoices.push(options?.toolChoice);
      if (deliveredTools.length === 1) {
        return {
          calls: [
            {
              id: "sales",
              name: "get_product_performance",
              arguments: JSON.stringify({
                limit: 5
              })
            },
            {
              id: "duplicate-sales",
              name: "get_product_performance",
              arguments: JSON.stringify({
                limit: 5
              })
            },
            {
              id: "branches",
              name: "list_managed_product_branches",
              arguments: "{}"
            }
          ]
        };
      }
      if (deliveredTools.length === 2) {
        return {
          text: "The sales read is complete."
        };
      }
      if (deliveredTools.length === 3) {
        return {
          calls: [
            {
              id: "stock",
              name: "get_product_stock",
              arguments: JSON.stringify({
                product_ids: [
                  productId
                ],
                branch_id: branchId
              })
            }
          ]
        };
      }
      return {
        text: "Sales and inventory were both checked."
      };
    },
    execute: async (tool)=>{
      executedTools.push(tool.name);
      if (tool.name === "get_product_performance") {
        return {
          products: [
            {
              product_id: productId,
              units_sold: 4
            }
          ]
        };
      }
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            name_en: "Central",
            is_active: true
          }
        ];
      }
      return {
        branch: {
          id: branchId,
          name_en: "Central"
        },
        products: [
          {
            product_id: productId,
            tracked: true,
            quantity: 7
          }
        ]
      };
    }
  });
  assertEquals(result.state, "completed");
  assertEquals(result.trace.map((entry)=>entry.tool), [
    "get_product_performance",
    "get_product_performance",
    "list_managed_product_branches",
    "get_product_stock"
  ]);
  assertEquals(result.trace[1].reused, true);
  assertEquals(executedTools, [
    "get_product_performance",
    "list_managed_product_branches",
    "get_product_stock"
  ]);
  assert(deliveredTools[2].includes("get_product_stock"));
  // A different performance window remains a legitimate read; only the
  // completed, parameterless branch-directory operation should be hidden.
  assert(deliveredTools[2].includes("get_product_performance"));
  assert(!deliveredTools[2].includes("list_managed_product_branches"));
  assertEquals(toolChoices, [
    "required",
    "required",
    "required",
    "auto"
  ]);
});
Deno.test("combined planning reuses one branch directory then requires each missing domain", async ()=>{
  const productId = "123e4567-e89b-42d3-a456-426614174000";
  const branchId = "223e4567-e89b-42d3-a456-426614174000";
  const toolsByTurn = [];
  const choices = [];
  const executions = [];
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze product sales and inventory"
    }
  ], {
    ask: async (_messages, tools, options)=>{
      toolsByTurn.push(tools.map((tool)=>tool.name));
      choices.push(options?.toolChoice);
      if (toolsByTurn.length === 1) {
        return {
          calls: [
            {
              id: "branches",
              name: "list_managed_product_branches",
              arguments: "{}"
            },
            {
              id: "branches-again",
              name: "list_managed_product_branches",
              arguments: "{}"
            }
          ]
        };
      }
      if (toolsByTurn.length === 2) {
        return {
          calls: [
            {
              id: "sales",
              name: "get_product_performance",
              arguments: "{}"
            }
          ]
        };
      }
      if (toolsByTurn.length === 3) {
        return {
          calls: [
            {
              id: "stock",
              name: "get_product_stock",
              arguments: JSON.stringify({
                product_ids: [
                  productId
                ],
                branch_id: branchId
              })
            }
          ]
        };
      }
      return {
        text: "Both authorized domains were read and correlated."
      };
    },
    execute: async (tool)=>{
      executions.push(tool.name);
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            name_en: "Central",
            is_active: true
          }
        ];
      }
      return tool.name === "get_product_performance" ? {
        products: [
          {
            product_id: productId,
            units_sold: 4
          }
        ]
      } : {
        products: [
          {
            product_id: productId,
            tracked: true,
            quantity: 7
          }
        ]
      };
    }
  });
  assertEquals(result.state, "completed");
  assertEquals(executions, [
    "list_managed_product_branches",
    "get_product_performance",
    "get_product_stock"
  ]);
  assertEquals(result.trace[1].reused, true);
  assert(!toolsByTurn[1].includes("list_managed_product_branches"));
  assertEquals(choices, [
    "required",
    "required",
    "required",
    "auto"
  ]);
});
Deno.test("agent stops repeated malformed prerequisite selections before another model turn", async ()=>{
  let asks = 0;
  const executed = [];
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze Americano sales and inventory"
    }
  ], {
    maxIterations: 6,
    ask: async ()=>{
      asks++;
      if (asks === 1) {
        return {
          calls: [
            {
              id: "sales",
              name: "get_product_performance",
              arguments: "{}"
            }
          ]
        };
      }
      if (asks === 2) {
        return {
          calls: [
            {
              id: "branches-one",
              name: "list_managed_product_branches",
              arguments: JSON.stringify({
                product_id: "invented-ref"
              })
            }
          ]
        };
      }
      if (asks === 3) {
        return {
          calls: [
            {
              id: "branches-two",
              name: "list_managed_product_branches",
              arguments: JSON.stringify({
                product_id: 17
              })
            }
          ]
        };
      }
      throw new Error("model_turn_after_no_progress_limit");
    },
    execute: async (tool)=>{
      executed.push(tool.name);
      return {
        products: [
          {
            product_id: "123e4567-e89b-42d3-a456-426614174000",
            name_en: "Americano",
            units_sold: 4
          }
        ]
      };
    }
  });
  assertEquals(asks, 3);
  assertEquals(executed, [
    "get_product_performance"
  ]);
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace.slice(1, 3), [
    {
      tool: "list_managed_product_branches",
      ok: false
    },
    {
      tool: "list_managed_product_branches",
      ok: false
    }
  ]);
  assertEquals(result.trace.slice(-1), [
    {
      tool: "no_execution_progress",
      ok: false
    }
  ]);
});
Deno.test("order, customer and coupon reads map to scoped assistant RPCs", ()=>{
  const byName = new Map(ADMIN_AGENT_TOOLS.map((tool)=>[
      tool.name,
      tool
    ]));
  const orders = byName.get("search_orders");
  const customers = byName.get("search_customers");
  const customerOrders = byName.get("get_customer_orders");
  const coupons = byName.get("get_coupon_report");
  const orderAction = byName.get("prepare_order_action");
  assertEquals([
    orders.permission,
    orders.rpc
  ], [
    "orders.read",
    "admin_assistant_order_search"
  ]);
  assertEquals(orders.args({
    query: "A-100",
    limit: 5
  }), {
    p_search: "A-100",
    p_limit: 5
  });
  assertEquals(orderAction.permission, "orders.read");
  assertEquals(orderAction.rpc, "admin_assistant_order_action_preview");
  assertEquals(orderAction.requiresContext, "order_search");
  assertEquals(orderAction.args({
    order_number: "A-100",
    action: "status",
    target_status: "ready"
  }), {
    p_order_number: "A-100",
    p_action: "status",
    p_target_status: "ready",
    p_reason: null
  });
  assertEquals([
    customers.permission,
    customers.rpc
  ], [
    "customers.read",
    "admin_assistant_customer_directory"
  ]);
  assertEquals(customers.args({
    query: "Ahmed"
  }), {
    p_search: "Ahmed",
    p_limit: 20
  });
  assertEquals(customerOrders.args({
    customer_id: "customer-id"
  }), {
    p_customer_id: "customer-id",
    p_limit: 5
  });
  assertEquals(customerOrders.requiresContext, "customer_search");
  assertEquals([
    coupons.permission,
    coupons.rpc
  ], [
    "coupons.read",
    "admin_assistant_coupon_report"
  ]);
  assertEquals(coupons.args({}), {
    p_limit: 100
  });
});
Deno.test("order status preview is bound to a searched order and explicit approval", async ()=>{
  let asks = 0;
  const called = [];
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Move A-100 to ready"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "s",
            name: "search_orders",
            arguments: '{"query":"A-100"}'
          }
        ]
      } : {
        calls: [
          {
            id: "p",
            name: "prepare_order_action",
            arguments: '{"order_number":"A-100","action":"status","target_status":"ready"}'
          }
        ]
      },
    execute: async (tool)=>{
      called.push(tool.name);
      if (tool.name === "search_orders") {
        return {
          truncated: false,
          rows: [
            {
              order_number: "A-100"
            }
          ]
        };
      }
      return {
        approval_token: "a".repeat(64),
        expires_at: "2026-11-30T12:00:00Z",
        order_number: "A-100",
        old_status: "preparing",
        new_status: "ready"
      };
    }
  });
  assertEquals(called, [
    "search_orders",
    "prepare_order_action"
  ]);
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.operation, "prepare_order_action");
  assertEquals(confirmation.approval_token, "a".repeat(64));
});
Deno.test("customer order history requires an ID returned by scoped search", async ()=>{
  let asks = 0;
  const customerId = "123e4567-e89b-12d3-a456-426614174000";
  const called = [];
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Find Ahmed's recent orders"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "s",
            name: "search_customers",
            arguments: '{"query":"Ahmed"}'
          }
        ]
      } : asks === 2 ? {
        calls: [
          {
            id: "o",
            name: "get_customer_orders",
            arguments: `{"customer_id":"${customerId}"}`
          }
        ]
      } : {
        text: "Found recent orders."
      },
    execute: async (tool, input)=>{
      called.push(tool.name);
      if (tool.name === "search_customers") {
        return {
          rows: [
            {
              id: customerId,
              full_name: "Ahmed"
            }
          ]
        };
      }
      assertEquals(input.customer_id, customerId);
      return [
        {
          id: "order-1"
        }
      ];
    }
  });
  assertEquals(called, [
    "search_customers",
    "get_customer_orders"
  ]);
  assertEquals(result.trace, [
    {
      tool: "search_customers",
      ok: true
    },
    {
      tool: "get_customer_orders",
      ok: true
    }
  ]);
  assertEquals(result.state, "completed");
});
Deno.test("agent continuation context resolves a customer follow-up", async ()=>{
  const customerId = "123e4567-e89b-12d3-a456-426614174000";
  let asks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Show her recent orders"
    }
  ], {
    initialContext: {
      customer_search: {
        rows: [
          {
            id: customerId,
            full_name: "Mona"
          }
        ]
      }
    },
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "follow-up",
            name: "get_customer_orders",
            arguments: JSON.stringify({
              customer_id: customerId
            })
          }
        ]
      } : {
        text: "Recent orders loaded."
      },
    execute: async (tool)=>{
      assertEquals(tool.name, "get_customer_orders");
      assertEquals(tool.args, {
        p_customer_id: customerId,
        p_limit: 5
      });
      return {
        rows: []
      };
    }
  });
  assertEquals(result.continuationContext, {
    customer_search: {
      rows: [
        {
          id: customerId,
          full_name: "Mona"
        }
      ]
    }
  });
});
Deno.test("provider selection never falls back when admin config names another provider", ()=>{
  const providers = [
    {
      name: "openrouter"
    },
    {
      name: "gemini"
    }
  ];
  assertEquals(selectOpenRouterProvider(providers, "gemini"), null);
  assertEquals(selectOpenRouterProvider(providers, "openrouter"), providers[0]);
  assertEquals(selectOpenRouterProvider(providers, null), null);
});
Deno.test("structured result cards keep only display-safe aggregate fields", ()=>{
  const card = buildAgentResultCard("get_order_metrics", {
    orders: 12,
    secret: "omit",
    branch_comparison: [
      {
        branch_name_ar: "جدة",
        branch_name_en: "Jeddah",
        currency_code: "SAR",
        orders: 12,
        order_total: 240,
        user_id: "omit"
      }
    ]
  });
  assertEquals(card, {
    tool: "get_order_metrics",
    component: "records",
    data: {
      metrics: {
        orders: 12
      },
      rows: [
        {
          branch_name_ar: "جدة",
          branch_name_en: "Jeddah",
          currency_code: "SAR",
          orders: 12,
          order_total: 240
        }
      ]
    }
  });
  const customerCard = buildAgentResultCard("search_customers", {
    rows: [
      {
        id: "private-id",
        full_name: "Ahmed",
        orders_count: 2
      }
    ]
  });
  assertEquals(customerCard?.data.rows, [
    {
      full_name: "Ahmed",
      orders_count: 2
    }
  ]);
  const performanceCard = buildAgentResultCard("get_product_performance", {
    from: "2026-01-01T00:00:00Z",
    until: "2026-02-01T00:00:00Z",
    products: [
      {
        name_ar: "قهوة",
        units_sold: 4,
        line_sales: 80,
        customer_id: "omit"
      }
    ]
  });
  assertEquals(performanceCard?.data.products, [
    {
      name_ar: "قهوة",
      units_sold: 4,
      line_sales: 80
    }
  ]);
});
Deno.test("OpenRouter Gemini aliases are canonicalized to the registered model slug", ()=>{
  assertEquals(canonicalizeOpenRouterModel("gemini-3.8-flash"), "google/gemini-3.8-flash");
  assertEquals(canonicalizeOpenRouterModel("google/gemini-3.8-flash"), "google/gemini-3.8-flash");
  assertEquals(canonicalizeOpenRouterModel("openai/gpt-4o-mini"), "openai/gpt-4o-mini");
});
Deno.test("tool argument validation rejects malformed and overlong windows", ()=>{
  let badJson = false;
  try {
    parseToolArguments("not-json");
  } catch  {
    badJson = true;
  }
  assert(badJson);
  let extra = false;
  try {
    parseToolArguments('{"sql":"select 1"}');
  } catch  {
    extra = true;
  }
  assert(extra);
  let window = false;
  try {
    parseToolArguments('{"from":"2025-01-01T00:00:00Z","until":"2026-04-01T00:00:00Z"}');
  } catch  {
    window = true;
  }
  assert(window);
});
Deno.test("tool argument validation is specific to the selected capability", ()=>{
  let unexpected = false;
  try {
    parseToolArguments('{"query":"latte","base_price":22}', "search_catalog");
  } catch  {
    unexpected = true;
  }
  assert(unexpected);
  let missing = false;
  try {
    parseToolArguments("{}", "prepare_product_creation");
  } catch  {
    missing = true;
  }
  assert(missing);
});
Deno.test("nullable delivery-zone fields validate their non-null types", ()=>{
  const valid = parseToolArguments(JSON.stringify({
    zone_id: "323e4567-e89b-42d3-a456-426614174001",
    branch_id: "323e4567-e89b-42d3-a456-426614174002",
    changes: {
      estimated_minutes: null,
      description: null
    }
  }), "prepare_delivery_zone_update");
  assertEquals(valid.changes, {
    estimated_minutes: null,
    description: null
  });
  let invalid = false;
  try {
    parseToolArguments(JSON.stringify({
      zone_id: "323e4567-e89b-42d3-a456-426614174001",
      branch_id: "323e4567-e89b-42d3-a456-426614174002",
      changes: {
        estimated_minutes: "soon"
      }
    }), "prepare_delivery_zone_update");
  } catch  {
    invalid = true;
  }
  assert(invalid);
});
Deno.test("order action arguments require a cancellation reason or target status", ()=>{
  const tool = ADMIN_AGENT_TOOLS.find((item)=>item.name === "prepare_order_action");
  assertEquals(tool.beforeExecute?.({
    order_number: "A-100",
    action: "status"
  }, {
    order_search: {
      rows: [
        {
          order_number: "A-100"
        }
      ]
    }
  }), "target_status_required");
  assertEquals(tool.beforeExecute?.({
    order_number: "A-100",
    action: "cancel"
  }, {
    order_search: {
      rows: [
        {
          order_number: "A-100"
        }
      ]
    }
  }), "cancellation_reason_required");
  assertEquals(tool.beforeExecute?.({
    order_number: "A-101",
    action: "status",
    target_status: "ready"
  }, {
    order_search: {
      rows: [
        {
          order_number: "A-100"
        }
      ]
    }
  }), "order_must_be_resolved_from_authorized_search");
});
Deno.test("product update accepts only a nonempty, validated field patch", ()=>{
  const valid = parseToolArguments('{"product_id":"123e4567-e89b-12d3-a456-426614174000","changes":{"base_price":18,"is_active":false}}', "prepare_product_update");
  assertEquals(valid.changes, {
    base_price: 18,
    is_active: false
  });
  let emptyPatchRejected = false;
  try {
    parseToolArguments('{"product_id":"123e4567-e89b-12d3-a456-426614174000","changes":{}}', "prepare_product_update");
  } catch  {
    emptyPatchRejected = true;
  }
  assert(emptyPatchRejected);
});
Deno.test("provider response parser validates tool calls and usage", ()=>{
  const parsed = parseOpenAiToolReply({
    choices: [
      {
        message: {
          content: null,
          tool_calls: [
            {
              id: "call_1",
              function: {
                name: "get_order_metrics",
                arguments: "{}"
              }
            }
          ]
        }
      }
    ],
    usage: {
      prompt_tokens: 10,
      completion_tokens: 4,
      total_tokens: 14
    }
  });
  assertEquals(parsed.calls?.[0], {
    id: "call_1",
    name: "get_order_metrics",
    arguments: "{}"
  });
  assertEquals(parsed.usage, {
    promptTokens: 10,
    completionTokens: 4,
    totalTokens: 14
  });
  let malformed = false;
  try {
    parseOpenAiToolReply({
      choices: [
        {
          message: {
            tool_calls: [
              {
                id: "",
                function: {}
              }
            ]
          }
        }
      ]
    });
  } catch  {
    malformed = true;
  }
  assert(malformed);
  assertEquals(parseOpenAiToolReply({
    choices: [
      {
        message: {
          content: [
            {
              type: "text",
              text: "hello"
            }
          ]
        }
      }
    ]
  }).text, "hello");
});
Deno.test("structured recovery plan is strict and limited to supplied schemas", ()=>{
  const search = ADMIN_AGENT_TOOLS.find((tool)=>tool.name === "search_catalog");
  const calls = parseStructuredToolPlan('{"version":1,"calls":[{"tool":"search_catalog","arguments":{"query":"لاتيه"}}]}', [
    search
  ], 2);
  assertEquals(calls[0].name, "search_catalog");
  let rejected = false;
  try {
    parseStructuredToolPlan('{"version":1,"calls":[{"tool":"prepare_product_creation","arguments":{"name_ar":"x"}}]}', [
      search
    ], 2);
  } catch  {
    rejected = true;
  }
  assert(rejected);
});
Deno.test("structured plans validate task dependencies and required evidence", ()=>{
  const tools = [
    ADMIN_CAPABILITY_REGISTRY.find("get_product_performance"),
    ADMIN_CAPABILITY_REGISTRY.find("list_managed_product_branches"),
    ADMIN_CAPABILITY_REGISTRY.find("get_product_stock")
  ];
  const calls = parseStructuredToolPlan(JSON.stringify({
    version: 2,
    objective: "Correlate product sales with current stock",
    requiredEvidence: [
      "product_stock"
    ],
    tasks: [
      {
        id: "stock",
        tool: "get_product_stock",
        arguments: {
          product_ids: [
            {
              entity: "product",
              name: "Americano"
            }
          ],
          branch_id: {
            entity: "branch",
            name: "Central"
          }
        },
        dependsOn: [
          "sales",
          "branches"
        ],
        requiresEvidence: [
          "product_performance",
          "managed_product_branches"
        ]
      },
      {
        id: "sales",
        tool: "get_product_performance",
        arguments: {}
      },
      {
        id: "branches",
        tool: "list_managed_product_branches",
        arguments: {}
      }
    ]
  }), tools, 3);
  assertEquals(calls.map((call)=>call.id), [
    "plan_sales",
    "plan_branches",
    "plan_stock"
  ]);
  assertEquals(calls[2].dependsOn, [
    "plan_sales",
    "plan_branches"
  ]);
  assertEquals(calls[2].planRequiredEvidence, [
    "product_stock"
  ]);
  let missingEvidenceRejected = false;
  try {
    parseStructuredToolPlan(JSON.stringify({
      version: 2,
      objective: "Bad plan",
      tasks: [
        {
          id: "stock",
          tool: "get_product_stock",
          arguments: {
            product_ids: [
              {
                entity: "product",
                name: "Americano"
              }
            ],
            branch_id: {
              entity: "branch",
              name: "Central"
            }
          },
          requiresEvidence: [
            "unknown_evidence"
          ]
        }
      ]
    }), tools, 3);
  } catch  {
    missingEvidenceRejected = true;
  }
  assert(missingEvidenceRejected);
});
Deno.test("structured plan scheduler waits for verified evidence dependencies", async ()=>{
  const productId = "123e4567-e89b-42d3-a456-426614174000";
  const branchId = "223e4567-e89b-42d3-a456-426614174000";
  const executed = [];
  const plan = {
    version: 2,
    objective: "Analyze product sales and inventory",
    requiredEvidence: [
      "product_stock"
    ],
    tasks: [
      {
        id: "stock",
        tool: "get_product_stock",
        arguments: {
          product_ids: [
            {
              entity: "product",
              name: "Americano"
            }
          ],
          branch_id: {
            entity: "branch",
            name: "Central"
          }
        },
        dependsOn: [
          "sales",
          "branches"
        ],
        requiresEvidence: [
          "product_performance",
          "managed_product_branches"
        ]
      },
      {
        id: "sales",
        tool: "get_product_performance",
        arguments: {}
      },
      {
        id: "branches",
        tool: "list_managed_product_branches",
        arguments: {}
      }
    ]
  };
  let modelTurns = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze product sales and inventory"
    }
  ], {
    ask: async ()=>{
      modelTurns++;
      if (modelTurns === 1) throw new Error("invalid_provider_response");
      return {
        text: "Sales and stock evidence are verified."
      };
    },
    askStructuredPlan: async ()=>({
        text: JSON.stringify(plan)
      }),
    execute: async (tool)=>{
      executed.push(tool.name);
      if (tool.name === "get_product_performance") {
        return {
          products: [
            {
              product_id: productId,
              name_en: "Americano"
            }
          ]
        };
      }
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            name_en: "Central",
            is_active: true
          }
        ];
      }
      return {
        branch: {
          id: branchId
        },
        products: [
          {
            product_id: productId
          }
        ]
      };
    }
  });
  assertEquals(executed.slice(0, 2).sort(), [
    "get_product_performance",
    "list_managed_product_branches"
  ]);
  assertEquals(executed[2], "get_product_stock");
  assertEquals(result.state, "completed");
  assert(result.planningSources.includes("structured_model"));
});
Deno.test("malformed native tool response recovers only through validated structured plan", async ()=>{
  let executed = "";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "ابحث عن لاتيه"
    }
  ], {
    ask: async ()=>{
      throw new Error("invalid_provider_response");
    },
    askStructuredPlan: async ()=>({
        text: '{"version":1,"calls":[{"tool":"search_catalog","arguments":{"query":"لاتيه"}}]}'
      }),
    execute: async (tool)=>{
      executed = tool.name;
      return {
        products: [],
        categories: []
      };
    }
  });
  assertEquals(executed, "search_catalog");
  assertEquals(result.trace[0], {
    tool: "search_catalog",
    ok: true
  });
});
Deno.test("explicit product preview recovery resolves category from verified catalog data", ()=>{
  const tools = ADMIN_AGENT_TOOLS.filter((tool)=>[
      "search_catalog",
      "prepare_product_creation"
    ].includes(tool.name));
  const messages = [
    {
      role: "user",
      content: 'جهز معاينة فقط لإنشاء منتج اختبار باسم "AI_TEST_ONLY_123" والاسم العربي "اختبار الوكيل 123"، بسعر 1 ريال، ضمن فئة "اختبار مرحلي 1.3 (غير نشط)".'
    }
  ];
  const search = buildExplicitProductCreationPlan(messages, tools, {});
  assertEquals(search?.[0].name, "search_catalog");
  const preview = buildExplicitProductCreationPlan(messages, tools, {
    catalog_search: {
      products: [],
      categories: [
        {
          id: "123e4567-e89b-42d3-a456-426614174000",
          name_ar: "اختبار مرحلي 1.3 (غير نشط)",
          name_en: "PHASE 1.3 TEST ONLY - INACTIVE"
        }
      ]
    }
  });
  assertEquals(preview?.[0].name, "prepare_product_creation");
  assertEquals(JSON.parse(preview[0].arguments).category_id, "123e4567-e89b-42d3-a456-426614174000");
});
Deno.test("deterministic Arabic catalog search extracts only the requested search term", ()=>{
  const search = ADMIN_AGENT_TOOLS.filter((tool)=>tool.name === "search_catalog");
  const result = buildExplicitCatalogSearchPlan([
    {
      role: "user",
      content: "تحقق من عدم وجود المنتج AI_TEST_CANCEL_ONLY_123 في الكتالوج"
    }
  ], search);
  assertEquals(JSON.parse(result[0].arguments), {
    query: "AI_TEST_CANCEL_ONLY_123"
  });
  assertEquals(buildExplicitCatalogSearchPlan([
    {
      role: "user",
      content: "help me think about products"
    }
  ], search), null);
});
Deno.test("rate limit is not retried through the structured recovery path", async ()=>{
  let fallbacks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Show sales"
    }
  ], {
    ask: async ()=>{
      throw new Error("provider_http_429");
    },
    askStructuredPlan: async ()=>{
      fallbacks++;
      return {
        text: "{}"
      };
    },
    execute: async ()=>null
  });
  assertEquals(fallbacks, 0);
  assertEquals(result.state, "blocked");
  assertEquals(result.trace[0], {
    tool: "provider_rate_limited",
    ok: false
  });
});
Deno.test("explicit product preview can recover deterministically after rate limit", async ()=>{
  const tools = ADMIN_AGENT_TOOLS.filter((tool)=>[
      "search_catalog",
      "prepare_product_creation"
    ].includes(tool.name));
  const messages = [
    {
      role: "user",
      content: 'جهز معاينة فقط لإنشاء منتج اختبار باسم "AI_TEST_ONLY_123" والاسم العربي "اختبار الوكيل 123"، بسعر 1 ريال، ضمن فئة "اختبار مرحلي 1.3 (غير نشط)".'
    }
  ];
  const result = await runAdminAgent(messages, {
    ask: async ()=>{
      throw new Error("provider_http_429");
    },
    deterministicPlan: (history, offered, context)=>buildExplicitProductCreationPlan(history, offered, context),
    execute: async (tool)=>tool.name === "search_catalog" ? {
        total: 0,
        products: [],
        categories: [
          {
            id: "123e4567-e89b-42d3-a456-426614174000",
            name_ar: "اختبار مرحلي 1.3 (غير نشط)"
          }
        ]
      } : {
        preview_id: "preview-only"
      }
  });
  assertEquals(result.pendingConfirmation !== undefined, true);
  assertEquals(result.trace.map((entry)=>entry.tool), [
    "search_catalog",
    "prepare_product_creation"
  ]);
});
Deno.test("RPC execution uses only the registered procedure and mapped arguments", async ()=>{
  let name = "";
  let args = {};
  const call = createCallerRpc({
    rpc: async (rpcName, rpcArgs)=>{
      name = rpcName;
      args = rpcArgs;
      return {
        data: {
          orders: 4
        },
        error: null
      };
    }
  });
  const tool = ADMIN_AGENT_TOOLS.find((item)=>item.name === "get_order_metrics");
  const result = await call(tool, {
    from: "2026-01-01T00:00:00Z"
  });
  assertEquals(name, "admin_assistant_order_metrics");
  assertEquals(args, {
    p_from: "2026-01-01T00:00:00Z",
    p_until: null,
    p_branch_id: null
  });
  assertEquals(result, {
    orders: 4
  });
});
Deno.test("product option RPC projects only bounded reviewed fields", async ()=>{
  const capability = ADMIN_CAPABILITY_REGISTRY.find("get_product_options");
  assert(capability);
  let rpcName = "";
  let rpcArgs = {};
  const call = createCallerRpc({
    rpc: async (name, args)=>{
      rpcName = name;
      rpcArgs = args;
      return {
        data: {
          product: {
            id: "123e4567-e89b-42d3-a456-426614174031",
            name_en: "Iced latte",
            base_price: 20,
            supplier_cost: 9
          },
          group_count: 1,
          value_count: 1,
          truncated: false,
          groups: [
            {
              id: "223e4567-e89b-42d3-a456-426614174032",
              name_en: "Size",
              selection_type: "single",
              is_required: false,
              values: [
                {
                  id: "323e4567-e89b-42d3-a456-426614174033",
                  name_en: "Large",
                  price_delta: 3,
                  is_price_override: true,
                  is_default: true,
                  internal_note: "omit"
                }
              ]
            }
          ]
        },
        error: null
      };
    }
  });
  const result = await call(capability, {
    product_id: "123e4567-e89b-42d3-a456-426614174031"
  });
  assertEquals(rpcName, "admin_assistant_product_options");
  assertEquals(rpcArgs, {
    p_product_id: "123e4567-e89b-42d3-a456-426614174031"
  });
  assertEquals(result.product.supplier_cost, undefined);
  assertEquals(result.groups[0].values[0].internal_note, undefined);
  assertEquals(result.groups[0].values[0].price_delta, 3);
  assertEquals(result.groups[0].values[0].is_price_override, true);
});
Deno.test("catalog and branch tool outputs expose only reviewed fields", async ()=>{
  const call = createCallerRpc({
    rpc: async (name)=>name === "admin_catalog_snapshot" ? {
        data: {
          products: [
            {
              id: "p",
              name_ar: "لاتيه",
              base_price: 22,
              secret: "omit"
            }
          ],
          categories: [
            {
              id: "c",
              name_ar: "قهوة",
              secret: "omit"
            }
          ],
          total: 1,
          private: "omit"
        },
        error: null
      } : {
        data: {
          branches: [
            {
              id: "b",
              code: "JED",
              name_ar: "جدة",
              opens_at: "08:00",
              closes_at: "22:00",
              phone: "omit"
            }
          ],
          truncated: false,
          metrics: {
            total: 1,
            active: 1,
            private: "omit"
          },
          private: "omit"
        },
        error: null
      }
  });
  const catalog = await call(ADMIN_AGENT_TOOLS.find((tool)=>tool.name === "search_catalog"), {
    query: "لاتيه"
  });
  assertEquals(catalog, {
    branch_id: null,
    total: 1,
    products: [
      {
        id: "p",
        name_ar: "لاتيه",
        base_price: 22
      }
    ],
    categories: [
      {
        id: "c",
        name_ar: "قهوة"
      }
    ]
  });
  const branches = await call(ADMIN_AGENT_TOOLS.find((tool)=>tool.name === "list_authorized_branches"), {});
  const branchTool = ADMIN_AGENT_TOOLS.find((tool)=>tool.name === "list_authorized_branches");
  assertEquals([
    branchTool.permission,
    branchTool.rpc
  ], [
    "settings.write",
    "admin_assistant_managed_branches"
  ]);
  assertEquals(branches, {
    truncated: false,
    metrics: {
      total: 1,
      active: 1
    },
    branches: [
      {
        id: "b",
        code: "JED",
        name_ar: "جدة",
        opens_at: "08:00",
        closes_at: "22:00"
      }
    ]
  });
  assertEquals(buildAgentResultCard(branchTool.name, branches)?.data, {
    truncated: false,
    metrics: {
      total: 1,
      active: 1
    },
    rows: [
      {
        code: "JED",
        name_ar: "جدة",
        opens_at: "08:00",
        closes_at: "22:00"
      }
    ]
  });
});
Deno.test("order search response is projected before reaching the model", async ()=>{
  const call = createCallerRpc({
    rpc: async ()=>({
        data: {
          truncated: false,
          raw_secret: "omit",
          rows: [
            {
              order_number: "A-100",
              status: "ready",
              customer_name: "Ahmed",
              items: [
                {
                  product_name_en: "Latte",
                  quantity: 1
                }
              ],
              cancellation_note: "omit"
            }
          ]
        },
        error: null
      })
  });
  const result = await call(ADMIN_AGENT_TOOLS.find((item)=>item.name === "search_orders"), {
    query: "A-100"
  });
  assertEquals(result, {
    truncated: false,
    rows: [
      {
        order_number: "A-100",
        status: "ready",
        customer_name: "Ahmed",
        items: [
          {
            product_name_en: "Latte",
            quantity: 1
          }
        ]
      }
    ]
  });
});
Deno.test("inventory tools use scoped RPCs and omit unreviewed notes", async ()=>{
  const byName = new Map(ADMIN_AGENT_TOOLS.map((tool)=>[
      tool.name,
      tool
    ]));
  const metrics = byName.get("get_inventory_metrics");
  const directory = byName.get("search_inventory_materials");
  assertEquals([
    metrics.permission,
    metrics.rpc
  ], [
    "inventory.read",
    "admin_inventory_metrics"
  ]);
  assertEquals(metrics.args({}), {
    p_branch_id: null
  });
  assertEquals([
    directory.permission,
    directory.rpc
  ], [
    "inventory.read",
    "admin_inventory_directory"
  ]);
  assertEquals(directory.args({
    query: "milk",
    status: "low"
  }), {
    p_search: "milk",
    p_category: null,
    p_status: "low",
    p_branch_id: null,
    p_limit: 20,
    p_offset: 0
  });
  const call = createCallerRpc({
    rpc: async ()=>({
        data: {
          total: 1,
          secret: "omit",
          rows: [
            {
              id: "material-1",
              name_en: "Whole milk",
              quantity_on_hand: 2,
              status: "low",
              notes: "private operational note"
            }
          ]
        },
        error: null
      })
  });
  assertEquals(await call(directory, {
    query: "milk"
  }), {
    total: 1,
    rows: [
      {
        id: "material-1",
        name_en: "Whole milk",
        quantity_on_hand: 2,
        status: "low"
      }
    ]
  });
});
Deno.test("kitchen and review metrics reuse scoped admin RPCs and project aggregates only", async ()=>{
  const kitchen = ADMIN_CAPABILITY_REGISTRY.find("get_kitchen_metrics");
  const reviews = ADMIN_CAPABILITY_REGISTRY.find("get_review_metrics");
  assertEquals([
    kitchen.permission,
    kitchen.risk,
    kitchen.rpc
  ], [
    "kitchen.read",
    "read_only",
    "admin_kitchen_metrics"
  ]);
  assertEquals([
    reviews.permission,
    reviews.risk,
    reviews.rpc
  ], [
    "reviews.moderate",
    "read_only",
    "admin_review_metrics"
  ]);
  assertEquals(kitchen.args({}), {
    p_branch_id: null
  });
  assertEquals(reviews.args({}), {});
  const branchId = "123e4567-e89b-42d3-a456-426614174000";
  assertEquals(kitchen.args({
    branch_id: branchId
  }), {
    p_branch_id: branchId
  });
  const calls = [];
  const call = createCallerRpc({
    rpc: async (name, args)=>{
      calls.push([
        name,
        args
      ]);
      return {
        data: name === "admin_kitchen_metrics" ? {
          queued: 3,
          late: 1,
          avg_prep_minutes: 8.5,
          ticket_ids: [
            "secret"
          ]
        } : {
          total: 20,
          average_rating: 4.2,
          distribution: {
            "1": 1,
            "2": 2,
            "3": 3,
            "4": 4,
            "5": 10
          },
          review_text: "private"
        },
        error: null
      };
    }
  });
  const kitchenResult = await call(kitchen, {
    branch_id: branchId
  });
  assertEquals(kitchenResult, {
    queued: 3,
    late: 1,
    avg_prep_minutes: 8.5
  });
  const reviewResult = await call(reviews, {});
  assertEquals(reviewResult, {
    total: 20,
    average_rating: 4.2,
    distribution: {
      "1": 1,
      "2": 2,
      "3": 3,
      "4": 4,
      "5": 10
    }
  });
  assertEquals(calls, [
    [
      "admin_kitchen_metrics",
      {
        p_branch_id: branchId
      }
    ],
    [
      "admin_review_metrics",
      {}
    ]
  ]);
  assertEquals(buildAgentResultCard("get_review_metrics", reviewResult)?.data, {
    metrics: {
      total: 20,
      average_rating: 4.2,
      rating_1: 1,
      rating_2: 2,
      rating_3: 3,
      rating_4: 4,
      rating_5: 10
    },
    rows: []
  });
});
Deno.test("kitchen branch lookup binds a later branch metrics call", async ()=>{
  const directory = ADMIN_CAPABILITY_REGISTRY.find("list_kitchen_branches");
  const metrics = ADMIN_CAPABILITY_REGISTRY.find("get_kitchen_metrics");
  assertEquals([
    directory.permission,
    directory.rpc
  ], [
    "kitchen.read",
    "admin_kitchen_filters"
  ]);
  const branchId = "123e4567-e89b-42d3-a456-426614174000";
  const normalized = directory.normalizeResult({
    branches: [
      {
        id: branchId,
        code: "JED",
        name_en: "Jeddah",
        is_active: true,
        internal_note: "private"
      }
    ]
  });
  assertEquals(normalized, {
    complete: true,
    branches: [
      {
        id: branchId,
        code: "JED",
        name_ar: "",
        name_en: "Jeddah",
        is_active: true
      }
    ]
  });
  assertEquals(metrics.beforeExecute?.({
    branch_id: branchId
  }, {}), "branch_not_in_kitchen_directory");
  assertEquals(metrics.beforeExecute?.({
    branch_id: branchId
  }, {
    kitchen_branches: normalized
  }), undefined);
  let turn = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Show the Jeddah kitchen queue"
    }
  ], {
    ask: async ()=>{
      turn++;
      return turn === 1 ? {
        calls: [
          {
            id: "lookup",
            name: directory.name,
            arguments: "{}"
          }
        ]
      } : turn === 2 ? {
        calls: [
          {
            id: "metrics",
            name: metrics.name,
            arguments: JSON.stringify({
              branch_id: branchId
            })
          }
        ]
      } : {
        text: "Jeddah has 2 queued tickets."
      };
    },
    execute: createCallerRpc({
      rpc: async (name)=>({
          data: name === directory.rpc ? {
            branches: [
              {
                id: branchId,
                name_en: "Jeddah",
                internal_note: "private"
              }
            ]
          } : {
            queued: 2,
            customer_ids: [
              "private"
            ]
          },
          error: null
        })
    })
  });
  assertEquals(result.state, "completed");
  assertEquals(result.trace, [
    {
      tool: directory.name,
      ok: true
    },
    {
      tool: metrics.name,
      ok: true
    }
  ]);
  assert(!JSON.stringify(result.resultCards).includes("private"));
});
Deno.test("kitchen board returns bounded operational rows without customer or ticket details", async ()=>{
  const tool = ADMIN_CAPABILITY_REGISTRY.find("get_kitchen_board");
  const branchId = "123e4567-e89b-42d3-a456-426614174000";
  assertEquals([
    tool.permission,
    tool.risk,
    tool.rpc
  ], [
    "kitchen.read",
    "read_only",
    "admin_kitchen_board"
  ]);
  assertEquals(tool.args({
    branch_id: branchId,
    limit: 5
  }), {
    p_branch_id: branchId,
    p_search: null,
    p_limit: 5
  });
  assertEquals(tool.beforeExecute?.({
    branch_id: branchId
  }, {}), "branch_not_in_kitchen_directory");
  assertEquals(tool.beforeExecute?.({
    branch_id: branchId
  }, {
    kitchen_branches: {
      branches: [
        {
          id: branchId
        }
      ]
    }
  }), undefined);
  const call = createCallerRpc({
    rpc: async ()=>({
        data: {
          total: 2,
          rows: [
            {
              id: "private-ticket",
              order_id: "private-order",
              order_number: "K-100",
              status: "queued",
              branch_name_en: "Jeddah",
              item_count: 2,
              ready_count: 0,
              customer_name: "private-customer",
              customer_note: "private-note",
              items: [
                {
                  note: "private-item"
                }
              ]
            }
          ]
        },
        error: null
      })
  });
  const result = await call(tool, {
    limit: 5
  });
  assertEquals(result, {
    total: 2,
    truncated: true,
    rows: [
      {
        order_number: "K-100",
        status: "queued",
        branch_name_en: "Jeddah",
        item_count: 2,
        ready_count: 0
      }
    ]
  });
  assertEquals(buildAgentResultCard(tool.name, result)?.data, result);
  assert(!JSON.stringify(result).includes("private"));
});
Deno.test("kitchen ticket status is previewed as a confirmation-gated business action", async ()=>{
  const tool = ADMIN_CAPABILITY_REGISTRY.find("prepare_kitchen_ticket_status");
  assertEquals([
    tool.permission,
    tool.risk,
    tool.rpc
  ], [
    "kitchen.manage",
    "write_preview",
    "admin_assistant_prepare_kitchen_ticket_status"
  ]);
  assertEquals(tool.args({
    order_number: "K-100",
    target_status: "preparing"
  }), {
    p_order_number: "K-100",
    p_target_status: "preparing"
  });
  const preview = {
    preview_id: "123e4567-e89b-42d3-a456-426614174001",
    order_number: "K-100",
    branch_name_en: "Jeddah",
    before: {
      ticket_status: "queued",
      order_status: "pending"
    },
    target_status: "preparing",
    expected_order_status: "preparing"
  };
  assertEquals(tool.makeConfirmation?.(preview, {
    order_number: " K-100 ",
    target_status: "preparing"
  }, {}, {}), {
    ...preview,
    proposal: {
      operation: "prepare_kitchen_ticket_status",
      order_number: "K-100",
      target_status: "preparing"
    }
  });
});
Deno.test("product review performance omits text and reviewer identity", async ()=>{
  const tool = ADMIN_CAPABILITY_REGISTRY.find("get_product_review_performance");
  assertEquals([
    tool.permission,
    tool.risk,
    tool.rpc
  ], [
    "reviews.moderate",
    "read_only",
    "admin_assistant_product_review_performance"
  ]);
  assertEquals(tool.args({
    query: "latte"
  }), {
    p_search: "latte",
    p_limit: 10
  });
  const call = createCallerRpc({
    rpc: async ()=>({
        data: {
          truncated: false,
          products: [
            {
              product_id: "123e4567-e89b-42d3-a456-426614174000",
              name_en: "Latte",
              review_count: 12,
              low_ratings: 2,
              average_rating: 4.1,
              reviewer_email: "private@example.test",
              body_en: "private review text"
            }
          ],
          customer_ids: [
            "private"
          ]
        },
        error: null
      })
  });
  const result = await call(tool, {
    query: "latte"
  });
  assertEquals(result, {
    truncated: false,
    products: [
      {
        product_id: "123e4567-e89b-42d3-a456-426614174000",
        name_en: "Latte",
        review_count: 12,
        average_rating: 4.1,
        low_ratings: 2
      }
    ]
  });
  const card = buildAgentResultCard(tool.name, result);
  assertEquals(card?.data, {
    metrics: {
      truncated: false
    },
    rows: [
      {
        name_en: "Latte",
        review_count: 12,
        average_rating: 4.1,
        low_ratings: 2
      }
    ]
  });
  assert(!JSON.stringify(result).includes("private"));
});
Deno.test("provider failure after a read preserves its result as partial work", async ()=>{
  let replies = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Summarize orders and then explain them"
    }
  ], {
    ask: async ()=>{
      replies++;
      if (replies === 1) {
        return {
          calls: [
            {
              id: "read-1",
              name: "get_order_metrics",
              arguments: "{}"
            }
          ]
        };
      }
      throw new Error("upstream secret error");
    },
    execute: async ()=>({
        orders: 7
      })
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace, [
    {
      tool: "get_order_metrics",
      ok: true
    },
    {
      tool: "provider_unavailable",
      ok: false
    }
  ]);
  assertEquals(result.resultCards[0].data.metrics, {
    orders: 7
  });
  assert(!JSON.stringify(result).includes("upstream secret"));
});
Deno.test("catalog tool context is compact while the verified card remains intact", async ()=>{
  let asks = 0;
  let compactReply = "";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Find Americano in the product catalog"
    }
  ], {
    ask: async (messages)=>{
      if (++asks === 1) {
        return {
          calls: [
            {
              id: "catalog-1",
              name: "search_catalog",
              arguments: JSON.stringify({
                query: "Americano"
              })
            }
          ]
        };
      }
      compactReply = messages.find((message)=>message.role === "tool")?.content ?? "";
      return {
        text: "I found the matching product."
      };
    },
    execute: async ()=>({
        total: 1,
        truncated: false,
        products: [
          {
            product_id: "product-123",
            name_en: "Americano",
            base_price: 12,
            category_name_en: "Coffee",
            description_en: "private long description that should not enter reasoning context"
          }
        ]
      })
  });
  assertEquals(result.state, "completed");
  assert(compactReply.includes("product-123"));
  assert(compactReply.includes("Americano"));
  assert(!compactReply.includes("private long description"));
  const cardData = result.resultCards[0].data;
  assertEquals(cardData.products[0].name_en, "Americano");
});
Deno.test("truncated provider final answer cannot claim completed work", async ()=>{
  let asks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Summarize orders"
    }
  ], {
    ask: async ()=>{
      if (++asks === 1) {
        return {
          calls: [
            {
              id: "read-1",
              name: "get_order_metrics",
              arguments: "{}"
            }
          ]
        };
      }
      throw new Error("provider_output_truncated");
    },
    execute: async ()=>({
        orders: 7
      })
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace, [
    {
      tool: "get_order_metrics",
      ok: true
    },
    {
      tool: "provider_output_truncated",
      ok: false
    }
  ]);
  assertEquals(result.resultCards[0].data.metrics, {
    orders: 7
  });
  assert(result.text.startsWith("Only part of the request completed."));
});
Deno.test("agent reuses duplicate read results and exposes bounded execution progress", async ()=>{
  let asks = 0;
  let executions = 0;
  let progressVisible = false;
  const repeated = {
    id: "catalog-a",
    name: "search_catalog",
    arguments: JSON.stringify({
      query: "Americano"
    })
  };
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Find Americano in the catalog"
    }
  ], {
    ask: async (messages)=>{
      asks++;
      if (asks === 1) {
        return {
          calls: [
            repeated,
            {
              ...repeated,
              id: "catalog-b"
            }
          ]
        };
      }
      if (asks === 2) {
        progressVisible = messages.some((message)=>message.role === "system" && message.content.includes("verified read tools: search_catalog") && message.content.includes("Do not repeat a read with the same arguments"));
        return {
          calls: [
            {
              ...repeated,
              id: "catalog-c"
            }
          ]
        };
      }
      return {
        text: "I found the authorized catalog result."
      };
    },
    execute: async ()=>{
      executions++;
      return {
        total: 1,
        products: [
          {
            id: "product-1",
            name_en: "Americano",
            base_price: 12
          }
        ]
      };
    }
  });
  assertEquals(result.state, "completed");
  assertEquals(executions, 1);
  assertEquals(progressVisible, true);
  assertEquals(result.resultCards.length, 1);
  assertEquals(result.trace, [
    {
      tool: "search_catalog",
      ok: true
    },
    {
      tool: "search_catalog",
      ok: true,
      reused: true
    },
    {
      tool: "search_catalog",
      ok: true,
      reused: true
    }
  ]);
});
Deno.test("follow-up inference compacts verified performance evidence", async ()=>{
  let followupPrompt = "";
  let asks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Summarize product sales"
    }
  ], {
    ask: async (messages)=>{
      asks++;
      if (asks === 1) {
        return {
          calls: [
            {
              id: "performance",
              name: "get_product_performance",
              arguments: JSON.stringify({
                limit: 100
              })
            }
          ]
        };
      }
      followupPrompt = JSON.stringify(messages);
      return {
        text: "The verified report is ready."
      };
    },
    execute: async ()=>({
        products: Array.from({
          length: 100
        }, (_, index)=>({
            product_id: `123e4567-e89b-42d3-a456-${String(index).padStart(12, "0")}`,
            name_en: `Product ${index}`,
            units_sold: index,
            private_note: "PRIVATE_RAW_RESULT_SHOULD_NOT_REACH_MODEL"
          }))
      })
  });
  assertEquals(result.state, "completed");
  assert(followupPrompt.length > 0);
  assert(followupPrompt.length < 20_000);
  assert(!followupPrompt.includes("PRIVATE_RAW_RESULT_SHOULD_NOT_REACH_MODEL"));
  assert(followupPrompt.includes("Product 0"));
});
Deno.test("combined sales and inventory cannot complete without both read domains", async ()=>{
  let asks = 0;
  let requiredAfterPrematureAnswer = false;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze Americano sales and current inventory"
    }
  ], {
    ask: async (_messages, _tools, options)=>{
      asks++;
      if (asks === 2) {
        requiredAfterPrematureAnswer = options?.toolChoice === "required";
      }
      return asks === 1 ? {
        calls: [
          {
            id: "sales",
            name: "get_product_performance",
            arguments: "{}"
          }
        ]
      } : {
        text: "Sales and inventory are both confirmed."
      };
    },
    execute: async ()=>({
        products: [
          {
            name_en: "Americano",
            units_sold: 3
          }
        ]
      }),
    maxIterations: 2
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace.at(-1), {
    tool: "required_evidence_missing",
    ok: false
  });
  assertEquals(requiredAfterPrematureAnswer, true);
  assert(result.text.startsWith("Only part of the request completed."));
});
Deno.test("planning limit keeps successful reads and refuses completion claims", async ()=>{
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Analyze both domains"
    }
  ], {
    ask: async ()=>({
        calls: [
          {
            id: "read-1",
            name: "get_order_metrics",
            arguments: "{}"
          }
        ]
      }),
    execute: async ()=>({
        orders: 3
      }),
    maxIterations: 1
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace.at(-1), {
    tool: "agent_iteration_limit",
    ok: false
  });
  assertEquals(result.resultCards[0].data.metrics, {
    orders: 3
  });
  assert(result.text.startsWith("Only part of the request completed."));
});
Deno.test("tool call limit prevents the excess batch from executing", async ()=>{
  let executions = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Get order and payment metrics"
    }
  ], {
    ask: async ()=>({
        calls: [
          {
            id: "read-1",
            name: "get_order_metrics",
            arguments: "{}"
          },
          {
            id: "read-2",
            name: "get_payment_metrics",
            arguments: "{}"
          }
        ]
      }),
    execute: async ()=>{
      executions++;
      return {};
    },
    maxToolCalls: 1
  });
  assertEquals(executions, 0);
  assertEquals(result.state, "blocked");
  assertEquals(result.trace, [
    {
      tool: "tool_call_limit",
      ok: false
    }
  ]);
});
Deno.test("model-selected write schemas keep reads and replan an omitted write", async ()=>{
  const shownTools = [];
  let executed = false;
  let reportedUsage = false;
  let turns = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Update product details"
    }
  ], {
    selectWriteTools: async ()=>({
        names: [],
        usage: {
          totalTokens: 5
        }
      }),
    onUsage: async (usage)=>{
      if (usage?.totalTokens === 5) {
        reportedUsage = true;
      }
    },
    ask: async (_messages, tools)=>{
      shownTools.push(tools.map((tool)=>tool.name));
      turns++;
      return turns === 1 ? {
        calls: [
          {
            id: "hidden-write",
            name: "prepare_product_update",
            arguments: "{}"
          }
        ]
      } : {
        text: "The write was not available."
      };
    },
    execute: async ()=>{
      executed = true;
      return {};
    }
  });
  assert(shownTools[0].includes("search_catalog"));
  assert(!shownTools[0].includes("prepare_product_update"));
  assert(shownTools[1].includes("search_catalog"));
  assert(!shownTools[1].includes("prepare_product_update"));
  assertEquals(executed, false);
  assertEquals(reportedUsage, true);
  assertEquals(result.state, "blocked");
  assertEquals(result.trace[0], {
    tool: "prepare_product_update",
    ok: false
  });
});
Deno.test("invalid write selection stays within reviewed available dependencies", async ()=>{
  let shownTools = [];
  await runAdminAgent([
    {
      role: "user",
      content: "Prepare a product"
    }
  ], {
    selectWriteTools: async ()=>({
        names: [
          "run_sql"
        ]
      }),
    ask: async (_messages, tools)=>{
      shownTools = tools.map((tool)=>tool.name);
      return {
        text: "Ready"
      };
    },
    execute: async ()=>null
  });
  assert(shownTools.includes("search_catalog"));
  assert(!shownTools.includes("prepare_product_creation"));
  assert(!shownTools.includes("run_sql"));
});
Deno.test("valid discovery exposes only selected write-preview schemas", async ()=>{
  let shownTools = [];
  let turn = 0;
  await runAdminAgent([
    {
      role: "user",
      content: "Prepare one product"
    }
  ], {
    selectWriteTools: async ()=>({
        names: [
          "prepare_product_creation"
        ]
      }),
    ask: async (_messages, tools)=>{
      shownTools = tools;
      turn++;
      if (turn === 1) {
        assert(!tools.some((tool)=>tool.name === "prepare_product_creation"));
        return {
          calls: [
            {
              id: "catalog-for-preview",
              name: "search_catalog",
              arguments: '{"query":"test product"}'
            }
          ]
        };
      }
      return {
        text: "Need the product details."
      };
    },
    execute: async (tool)=>tool.name === "search_catalog" ? {
        total: 0,
        products: [],
        categories: []
      } : null
  });
  assertEquals(shownTools.filter((tool)=>tool.risk === "write_preview").map((tool)=>tool.name), [
    "prepare_product_creation"
  ]);
  assert(shownTools.some((tool)=>tool.name === "search_catalog"));
});
Deno.test("product update preview merges only requested changes into the searched record", async ()=>{
  const tool = ADMIN_AGENT_TOOLS.find((item)=>item.name === "prepare_product_update");
  let calledRpc = "";
  let calledArgs = {};
  const call = createCallerRpc({
    rpc: async (name, args)=>{
      calledRpc = name;
      calledArgs = args;
      return {
        data: {
          preview_id: "preview",
          expires_at: "2026-11-30T12:00:00Z"
        },
        error: null
      };
    }
  });
  await call(tool, {
    product_id: "123e4567-e89b-12d3-a456-426614174000",
    changes: {
      base_price: 18
    },
    __current_product: {
      id: "123e4567-e89b-12d3-a456-426614174000",
      name_ar: "لاتيه",
      name_en: "Latte",
      base_price: 22,
      is_active: true,
      category_id: null,
      description_ar: null,
      description_en: null,
      sku: "LATTE",
      slug: "latte",
      compare_at_price: null,
      image_url: null,
      is_featured: false,
      prep_minutes: null,
      discount_percentage: null,
      discount_starts_at: null,
      discount_ends_at: null,
      calories: null,
      allergens: []
    }
  });
  assertEquals(calledRpc, "admin_assistant_prepare_product");
  const payload = calledArgs.p_payload;
  assertEquals(payload.base_price, 18);
  assertEquals(payload.name_ar, "لاتيه");
  assertEquals(payload.name_en, "Latte");
  assertEquals(payload.is_active, true);
  assertEquals(payload.id, undefined);
});
Deno.test("agent executes a registered tool, feeds result back, then answers", async ()=>{
  const messages = [
    {
      role: "user",
      content: "Compare orders this month"
    }
  ];
  let calls = 0;
  let executed = 0;
  const result = await runAdminAgent(messages, {
    ask: async ()=>++calls === 1 ? {
        calls: [
          {
            id: "call-1",
            name: "get_order_metrics",
            arguments: "{}"
          }
        ]
      } : {
        text: "The report shows 12 orders."
      },
    execute: async ()=>{
      executed++;
      return {
        orders: 12
      };
    }
  });
  assertEquals(executed, 1);
  assertEquals(result.iterations, 2);
  assertEquals(result.trace, [
    {
      tool: "get_order_metrics",
      ok: true
    }
  ]);
  assertEquals(result.resultCards, [
    {
      tool: "get_order_metrics",
      component: "metrics",
      data: {
        metrics: {
          orders: 12
        },
        rows: []
      }
    }
  ]);
  assertEquals(result.text, "The report shows 12 orders.");
  assert(messages.some((message)=>message.role === "tool" && message.content.includes('"orders":12')));
});
Deno.test("agent reports measured latency for each successful model reply", async ()=>{
  const samples = [];
  await runAdminAgent([
    {
      role: "user",
      content: "Summarize"
    }
  ], {
    ask: async ()=>({
        text: "Ready",
        usage: {
          totalTokens: 3
        }
      }),
    execute: async ()=>{
      throw new Error("No tool was requested");
    },
    onUsage: async (_usage, latencyMs)=>{
      samples.push(latencyMs);
    }
  });
  assertEquals(samples.length, 1);
  assert(Number.isInteger(samples[0]) && samples[0] >= 0);
});
Deno.test("agent completes when usage telemetry fails", async ()=>{
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Summarize"
    }
  ], {
    ask: async ()=>({
        text: "Ready"
      }),
    execute: async ()=>{
      throw new Error("No tool was requested");
    },
    onUsage: async ()=>{
      throw new Error("Telemetry unavailable");
    }
  });
  assertEquals(result.text, "Ready");
});
Deno.test("failed tools cannot be described as completed by final model prose", async ()=>{
  let asks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Compare orders and notifications"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "orders",
            name: "get_order_metrics",
            arguments: "{}"
          },
          {
            id: "notifications",
            name: "get_notification_metrics",
            arguments: "{}"
          }
        ]
      } : {
        text: "Everything succeeded, including notifications."
      },
    execute: async (tool)=>{
      if (tool.name === "get_notification_metrics") {
        throw new Error("business_tool_failed");
      }
      return {
        orders: 12
      };
    }
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace, [
    {
      tool: "get_order_metrics",
      ok: true
    },
    {
      tool: "get_notification_metrics",
      ok: false
    }
  ]);
  assertEquals(result.text, "Only part of the request completed. Review the successful results and failed steps below before continuing.");
  assertEquals(result.resultCards.length, 1);
});
Deno.test("Arabic failed task gets a deterministic blocked answer", async ()=>{
  let asks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "حلل الطلبات"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "orders",
            name: "get_order_metrics",
            arguments: "{}"
          }
        ]
      } : {
        text: "تم التحليل بنجاح."
      },
    execute: async ()=>{
      throw new Error("business_tool_failed");
    }
  });
  assertEquals(result.state, "blocked");
  assertEquals(result.text, "تعذر إكمال الطلب. راجع الخطوات التي فشلت أدناه ثم أعد المحاولة.");
});
Deno.test("agent requires catalog duplicate search before product preview", async ()=>{
  let executed = false;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create a product"
    }
  ], {
    ask: async (messages)=>messages.some((message)=>message.role === "tool") ? {
        text: "A catalog search is required first."
      } : {
        calls: [
          {
            id: "p1",
            name: "prepare_product_creation",
            arguments: '{"name_ar":"آيس سبانش لاتيه","base_price":22}'
          }
        ]
      },
    execute: async ()=>{
      executed = true;
      return {
        preview_id: "secret"
      };
    }
  });
  assertEquals(executed, false);
  assertEquals(result.trace, [
    {
      tool: "prepare_product_creation",
      ok: false
    }
  ]);
});
Deno.test("model can search, then prepare a product preview and stop pending confirmation", async ()=>{
  let asks = 0;
  let rpcCalls = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Add iced latte for 22"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "s1",
            name: "search_catalog",
            arguments: '{"query":"آيس لاتيه"}'
          }
        ]
      } : {
        calls: [
          {
            id: "p1",
            name: "prepare_product_creation",
            arguments: '{"name_ar":"آيس لاتيه","base_price":22}'
          }
        ]
      },
    execute: async (tool)=>{
      rpcCalls++;
      return tool.risk === "write_preview" ? {
        preview_id: "opaque-preview",
        expires_at: "2026-11-30T12:00:00Z"
      } : {
        products: [],
        categories: []
      };
    }
  });
  assertEquals(asks, 2);
  assertEquals(rpcCalls, 2);
  assertEquals(result.trace.map((entry)=>entry.tool), [
    "search_catalog",
    "prepare_product_creation"
  ]);
  assert(result.pendingConfirmation !== undefined);
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.preview_id, "opaque-preview");
  assertEquals(confirmation.proposal.name_ar, "آيس لاتيه");
});
Deno.test("campaign draft uses a confirmation preview without audience targeting", async ()=>{
  let captured;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Prepare a bilingual campaign draft"
    }
  ], {
    ask: async ()=>({
        calls: [
          {
            id: "campaign-1",
            name: "prepare_campaign_draft",
            arguments: JSON.stringify({
              name: " Weekend offer ",
              channel: "push",
              purpose: "promotions",
              title_ar: "عرض نهاية الأسبوع",
              title_en: "Weekend offer",
              body_ar: "خصم خاص",
              body_en: "A special offer"
            })
          }
        ]
      }),
    execute: async (tool, args)=>{
      captured = {
        rpc: tool.rpc,
        args
      };
      return {
        preview_id: "campaign-preview",
        expires_at: "2026-11-30T12:00:00Z"
      };
    }
  });
  assertEquals(result.trace, [
    {
      tool: "prepare_campaign_draft",
      ok: true
    }
  ]);
  assert(captured);
  assertEquals(captured.rpc, "admin_assistant_prepare_campaign_draft");
  assertEquals(captured.args, {
    name: " Weekend offer ",
    channel: "push",
    purpose: "promotions",
    title_ar: "عرض نهاية الأسبوع",
    title_en: "Weekend offer",
    body_ar: "خصم خاص",
    body_en: "A special offer"
  });
  assertEquals(ADMIN_CAPABILITY_REGISTRY.find("prepare_campaign_draft")?.args(captured.args), {
    p_campaign: {
      name: "Weekend offer",
      channel: "push",
      purpose: "promotions",
      title_ar: "عرض نهاية الأسبوع",
      title_en: "Weekend offer",
      body_ar: "خصم خاص",
      body_en: "A special offer"
    }
  });
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.audience_scope, "not_selected");
  assertEquals(confirmation.proposal.status_after_save, "draft");
});
Deno.test("branch discount preview requires searched product and managed branch", async ()=>{
  let askCount = 0;
  const calls = [];
  const productId = "123e4567-e89b-42d3-a456-426614174011";
  const branchId = "223e4567-e89b-42d3-a456-426614174012";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Set iced latte to a 15 percent discount at North branch"
    }
  ], {
    ask: async ()=>++askCount === 1 ? {
        calls: [
          {
            id: "catalog",
            name: "search_catalog",
            arguments: '{"query":"iced latte"}'
          },
          {
            id: "branches",
            name: "list_managed_product_branches",
            arguments: "{}"
          }
        ]
      } : {
        calls: [
          {
            id: "discount",
            name: "prepare_branch_discount",
            arguments: JSON.stringify({
              product_id: productId,
              branch_id: branchId,
              discount_percentage: 15,
              use_general_discount: false
            })
          }
        ]
      },
    execute: async (tool, args)=>{
      calls.push({
        name: tool.name,
        args
      });
      if (tool.name === "search_catalog") {
        return {
          total: 1,
          products: [
            {
              id: productId,
              name_ar: "لاتيه مثلج",
              name_en: "Iced latte"
            }
          ]
        };
      }
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            code: "NORTH",
            name_ar: "الشمال",
            name_en: "North",
            is_active: true
          }
        ];
      }
      return {
        preview_id: "branch-discount-preview",
        expires_at: "2026-11-30T12:00:00Z",
        before: {
          exists: false
        }
      };
    }
  });
  assertEquals(askCount, 2);
  assertEquals(calls.map((call)=>call.name), [
    "search_catalog",
    "list_managed_product_branches",
    "prepare_branch_discount"
  ]);
  assertEquals(calls[2].args, {
    product_id: productId,
    branch_id: branchId,
    discount_percentage: 15,
    use_general_discount: false
  });
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_branch_discount");
  assert(capability);
  assertEquals(capability.permission, "catalog.product.write");
  assertEquals(capability.risk, "write_preview");
  assertEquals(capability.args(calls[2].args), {
    p_product_id: productId,
    p_branch_id: branchId,
    p_discount_percentage: 15,
    p_discount_starts_at: null,
    p_discount_ends_at: null,
    p_use_general_discount: false,
    p_clear_discount_starts_at: false,
    p_clear_discount_ends_at: false
  });
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.branch_name_en, "North");
  assertEquals(confirmation.proposal.product_name, "لاتيه مثلج");
});
Deno.test("branch availability preview is exact-product and managed-branch bound", async ()=>{
  let askCount = 0;
  const calls = [];
  const productId = "123e4567-e89b-42d3-a456-426614174061";
  const branchId = "223e4567-e89b-42d3-a456-426614174062";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Disable iced latte at North"
    }
  ], {
    ask: async ()=>++askCount === 1 ? {
        calls: [
          {
            id: "catalog",
            name: "search_catalog",
            arguments: '{"query":"iced latte"}'
          },
          {
            id: "branches",
            name: "list_managed_product_branches",
            arguments: "{}"
          }
        ]
      } : {
        calls: [
          {
            id: "availability",
            name: "prepare_branch_availability",
            arguments: JSON.stringify({
              product_id: productId,
              branch_id: branchId,
              is_available: false
            })
          }
        ]
      },
    execute: async (tool, args)=>{
      calls.push(tool.name);
      if (tool.name === "search_catalog") {
        return {
          total: 1,
          products: [
            {
              id: productId,
              name_ar: "لاتيه مثلج",
              name_en: "Iced latte"
            }
          ]
        };
      }
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            name_ar: "الشمال",
            name_en: "North",
            is_active: true
          }
        ];
      }
      assertEquals(args, {
        product_id: productId,
        branch_id: branchId,
        is_available: false
      });
      return {
        preview_id: "availability-preview",
        expires_at: "2026-11-30T12:00:00Z",
        before: {
          exists: true,
          is_available: true
        }
      };
    }
  });
  assertEquals(calls, [
    "search_catalog",
    "list_managed_product_branches",
    "prepare_branch_availability"
  ]);
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_branch_availability");
  assert(capability);
  assertEquals(capability.permission, "catalog.product.write");
  assertEquals(capability.risk, "write_preview");
  assertEquals(capability.rpc, "admin_assistant_prepare_branch_availability");
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.is_available, false);
  assertEquals(confirmation.proposal.scope, "this branch only");
  assertEquals(confirmation.proposal.branch_name_en, "North");
});
Deno.test("branch product price preview supports a one-branch override", async ()=>{
  let askCount = 0;
  const calls = [];
  const productId = "123e4567-e89b-42d3-a456-426614174071";
  const branchId = "223e4567-e89b-42d3-a456-426614174072";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Set iced latte to 18 at North"
    }
  ], {
    ask: async ()=>++askCount === 1 ? {
        calls: [
          {
            id: "catalog",
            name: "search_catalog",
            arguments: '{"query":"iced latte"}'
          },
          {
            id: "branches",
            name: "list_managed_product_branches",
            arguments: "{}"
          }
        ]
      } : {
        calls: [
          {
            id: "price",
            name: "prepare_branch_product_price",
            arguments: JSON.stringify({
              product_id: productId,
              branch_id: branchId,
              price_override: 18,
              clear_override: false
            })
          }
        ]
      },
    execute: async (tool, args)=>{
      calls.push({
        name: tool.name,
        args
      });
      if (tool.name === "search_catalog") {
        return {
          total: 1,
          products: [
            {
              id: productId,
              name_ar: "لاتيه مثلج",
              name_en: "Iced latte",
              is_active: true
            }
          ]
        };
      }
      if (tool.name === "list_managed_product_branches") {
        return [
          {
            id: branchId,
            name_ar: "الشمال",
            name_en: "North",
            is_active: true
          }
        ];
      }
      return {
        preview_id: "price-preview",
        expires_at: "2026-11-30T12:00:00Z",
        before: {
          exists: true,
          price_override: 16
        },
        base_price: 20,
        effective_price: 18
      };
    }
  });
  assertEquals(calls.map((call)=>call.name), [
    "search_catalog",
    "list_managed_product_branches",
    "prepare_branch_product_price"
  ]);
  assertEquals(calls[2].args, {
    product_id: productId,
    branch_id: branchId,
    price_override: 18,
    clear_override: false
  });
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_branch_product_price");
  assert(capability);
  assertEquals(capability.permission, "catalog.product.write");
  assertEquals(capability.risk, "write_preview");
  assertEquals(capability.rpc, "admin_assistant_prepare_branch_price");
  assertEquals(capability.args(calls[2].args), {
    p_product_id: productId,
    p_branch_id: branchId,
    p_price_override: 18,
    p_clear_override: false
  });
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.price_override, 18);
  assertEquals(confirmation.proposal.scope, "this branch only");
});
Deno.test("product modifier lookup is search-bound and returns structured details", async ()=>{
  let askCount = 0;
  let optionExecutions = 0;
  const productId = "123e4567-e89b-42d3-a456-426614174021";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Show the options for iced latte"
    }
  ], {
    ask: async ()=>++askCount === 1 ? {
        calls: [
          {
            id: "catalog-options",
            name: "search_catalog",
            arguments: '{"query":"iced latte"}'
          }
        ]
      } : askCount === 2 ? {
        calls: [
          {
            id: "product-options",
            name: "get_product_options",
            arguments: JSON.stringify({
              product_id: productId
            })
          }
        ]
      } : {
        text: "The product has one size option."
      },
    execute: async (tool)=>{
      if (tool.name === "search_catalog") {
        return {
          total: 1,
          products: [
            {
              id: productId,
              name_en: "Iced latte"
            }
          ]
        };
      }
      optionExecutions++;
      return {
        product: {
          id: productId,
          name_en: "Iced latte",
          base_price: 20,
          supplier_cost: 2
        },
        group_count: 1,
        value_count: 1,
        groups: [
          {
            id: "223e4567-e89b-42d3-a456-426614174022",
            name_en: "Size",
            selection_type: "single",
            min_select: 0,
            max_select: 1,
            is_required: false,
            values: [
              {
                id: "323e4567-e89b-42d3-a456-426614174023",
                name_en: "Large",
                price_delta: 3,
                is_default: true
              }
            ]
          }
        ]
      };
    }
  });
  assertEquals(askCount, 3);
  assertEquals(optionExecutions, 1);
  assertEquals(result.trace.map((entry)=>entry.tool), [
    "search_catalog",
    "get_product_options"
  ]);
  assertEquals(result.resultCards[1].component, "records");
  assertEquals(result.resultCards[1].data.rows, [
    {
      option_group_ar: undefined,
      option_group_en: "Size",
      selection_type: "single",
      is_required: false,
      name_ar: undefined,
      name_en: "Large",
      price_delta: 3,
      is_default: true
    }
  ]);
  const continued = result.continuationContext;
  assertEquals(continued.product_options.product.name_en, "Iced latte");
  assertEquals(continued.product_options.groups[0].values[0].price_delta, 3);
});
Deno.test("option price override requires the exact product option and previews scoped execution", async ()=>{
  let askCount = 0;
  const executed = [];
  const productId = "123e4567-e89b-42d3-a456-426614174041";
  const groupId = "223e4567-e89b-42d3-a456-426614174042";
  const valueId = "323e4567-e89b-42d3-a456-426614174043";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Set the large size price difference for iced latte to 6"
    }
  ], {
    ask: async ()=>{
      askCount++;
      if (askCount === 1) {
        return {
          calls: [
            {
              id: "catalog-for-option-price",
              name: "search_catalog",
              arguments: '{"query":"iced latte"}'
            }
          ]
        };
      }
      if (askCount === 2) {
        return {
          calls: [
            {
              id: "read-options-for-price",
              name: "get_product_options",
              arguments: JSON.stringify({
                product_id: productId
              })
            }
          ]
        };
      }
      return {
        calls: [
          {
            id: "preview-option-price",
            name: "prepare_option_price_override",
            arguments: JSON.stringify({
              product_id: productId,
              value_id: valueId,
              price_delta: 6
            })
          }
        ]
      };
    },
    execute: async (tool, args)=>{
      executed.push(tool.name);
      if (tool.name === "search_catalog") {
        return {
          total: 1,
          products: [
            {
              id: productId,
              name_en: "Iced latte"
            }
          ]
        };
      }
      if (tool.name === "get_product_options") {
        return {
          product: {
            id: productId,
            name_en: "Iced latte"
          },
          groups: [
            {
              id: groupId,
              name_en: "Size",
              values: [
                {
                  id: valueId,
                  name_en: "Large",
                  price_delta: 4,
                  is_price_override: false
                }
              ]
            }
          ],
          group_count: 1,
          value_count: 1,
          truncated: false
        };
      }
      assertEquals(args, {
        product_id: productId,
        value_id: valueId,
        price_delta: 6
      });
      return {
        preview_id: "option-price-preview",
        expires_at: "2026-11-30T12:00:00Z",
        before: {
          resolved_delta: 4,
          default_delta: 4,
          override_exists: false
        },
        product_name_en: "Iced latte",
        value_name_en: "Large",
        group_name_en: "Size",
        price_delta: 6
      };
    }
  });
  assertEquals(askCount, 3);
  assertEquals(executed, [
    "search_catalog",
    "get_product_options",
    "prepare_option_price_override"
  ]);
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_option_price_override");
  assert(capability);
  assertEquals([
    capability.permission,
    capability.risk,
    capability.rpc
  ], [
    "catalog.product.write",
    "write_preview",
    "admin_assistant_prepare_option_price_override"
  ]);
  assertEquals(capability.args({
    product_id: productId,
    value_id: valueId,
    price_delta: 6
  }), {
    p_product_id: productId,
    p_value_id: valueId,
    p_price_delta: 6
  });
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.scope, "this product only");
  assertEquals(confirmation.proposal.value_name_en, "Large");
  assertEquals(confirmation.before.resolved_delta, 4);
});
Deno.test("agent does not prepare an exact duplicate product", async ()=>{
  let asks = 0;
  let previewExecutions = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create Latte"
    }
  ], {
    ask: async ()=>{
      asks++;
      if (asks === 1) {
        return {
          calls: [
            {
              id: "s",
              name: "search_catalog",
              arguments: '{"query":"لاتيه"}'
            }
          ]
        };
      }
      if (asks === 2) {
        return {
          calls: [
            {
              id: "p",
              name: "prepare_product_creation",
              arguments: '{"name_ar":"لاتيه","base_price":22}'
            }
          ]
        };
      }
      return {
        text: "A matching product already exists; no preview was created."
      };
    },
    execute: async (tool)=>{
      if (tool.risk === "write_preview") previewExecutions++;
      return tool.name === "search_catalog" ? {
        products: [
          {
            id: "existing",
            name_ar: "لاتيه"
          }
        ],
        categories: []
      } : {
        preview_id: "should-not-exist"
      };
    }
  });
  assertEquals(previewExecutions, 0);
  assertEquals(result.trace.at(-1)?.ok, false);
});
Deno.test("agent blocks product creation when duplicate search is incomplete", async ()=>{
  let asks = 0;
  let previewExecutions = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create a new drink"
    }
  ], {
    ask: async ()=>{
      asks++;
      if (asks === 1) {
        return {
          calls: [
            {
              id: "s",
              name: "search_catalog",
              arguments: '{"query":"drink"}'
            }
          ]
        };
      }
      if (asks === 2) {
        return {
          calls: [
            {
              id: "p",
              name: "prepare_product_creation",
              arguments: '{"name_ar":"مشروب جديد","base_price":12}'
            }
          ]
        };
      }
      return {
        text: "Narrow the search before I can safely create this."
      };
    },
    execute: async (tool)=>{
      if (tool.risk === "write_preview") previewExecutions++;
      return tool.name === "search_catalog" ? {
        products: [
          {
            id: "one"
          }
        ],
        categories: [],
        total: 2
      } : {
        preview_id: "must-not-exist"
      };
    }
  });
  assertEquals(previewExecutions, 0);
  assertEquals(result.trace.at(-1)?.ok, false);
});
Deno.test("agent resolves a searched product and prepares only the requested update", async ()=>{
  let asks = 0;
  const captured = {
    updateInput: null
  };
  const current = {
    id: "123e4567-e89b-12d3-a456-426614174000",
    name_ar: "لاتيه",
    name_en: "Latte",
    base_price: 22,
    is_active: true,
    category_id: null,
    category_name_ar: "قهوة",
    description_ar: null,
    description_en: null,
    sku: "LATTE",
    slug: "latte",
    compare_at_price: null,
    image_url: null,
    is_featured: false,
    prep_minutes: null,
    discount_percentage: null,
    discount_starts_at: null,
    discount_ends_at: null,
    calories: null,
    allergens: []
  };
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Change latte to 18"
    }
  ], {
    ask: async ()=>{
      asks++;
      return asks === 1 ? {
        calls: [
          {
            id: "s",
            name: "search_catalog",
            arguments: '{"query":"Latte"}'
          }
        ]
      } : {
        calls: [
          {
            id: "u",
            name: "prepare_product_update",
            arguments: `{"product_id":"${current.id}","changes":{"base_price":18}}`
          }
        ]
      };
    },
    execute: async (tool, input)=>{
      if (tool.name === "search_catalog") {
        return {
          products: [
            current
          ],
          categories: []
        };
      }
      captured.updateInput = input;
      return {
        preview_id: "update-preview",
        expires_at: "2026-11-30T12:00:00Z"
      };
    }
  });
  assert(result.pendingConfirmation !== undefined);
  assert(captured.updateInput !== null);
  assertEquals(captured.updateInput.__current_product.id, current.id);
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.changes, {
    base_price: 18
  });
  assertEquals(confirmation.proposal.before.base_price, 22);
  assertEquals(confirmation.proposal.before_category_name, "قهوة");
});
Deno.test("registry can prepare a duplicate-checked category creation preview", async ()=>{
  let asks = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create a cold drinks category"
    }
  ], {
    ask: async ()=>{
      asks++;
      return asks === 1 ? {
        calls: [
          {
            id: "s",
            name: "search_catalog",
            arguments: '{"query":"Cold drinks"}'
          }
        ]
      } : {
        calls: [
          {
            id: "c",
            name: "prepare_category_creation",
            arguments: '{"name_ar":"مشروبات باردة","name_en":"Cold drinks"}'
          }
        ]
      };
    },
    execute: async (tool)=>tool.name === "search_catalog" ? {
        products: [],
        categories: []
      } : {
        preview_id: "category-preview",
        expires_at: "2026-11-30T12:00:00Z"
      }
  });
  assert(result.pendingConfirmation !== undefined);
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.operation, "prepare_category_creation");
  assertEquals(confirmation.proposal.description_ar, null);
});
Deno.test("category update keeps unrequested fields and requires an exact searched category", async ()=>{
  let asks = 0;
  let preparedInput;
  const categoryId = "123e4567-e89b-42d3-a456-426614174081";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Rename hot drinks category in Arabic"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "s",
            name: "search_categories",
            arguments: '{"query":"Hot drinks"}'
          }
        ]
      } : {
        calls: [
          {
            id: "u",
            name: "prepare_category_update",
            arguments: JSON.stringify({
              category_id: categoryId,
              changes: {
                name_ar: "مشروبات ساخنة"
              }
            })
          }
        ]
      },
    execute: async (tool, input)=>{
      if (tool.name === "search_categories") {
        return {
          categories: [
            {
              id: categoryId,
              name_ar: "مشروبات حارة",
              name_en: "Hot drinks",
              description_ar: "وصف",
              description_en: "Description",
              is_active: true
            }
          ],
          total: 1,
          truncated: false
        };
      }
      preparedInput = input;
      return {
        preview_id: "category-update-preview",
        expires_at: "2026-11-30T12:00:00Z",
        old_values: {
          id: categoryId,
          name_ar: "مشروبات حارة",
          name_en: "Hot drinks",
          description_ar: "وصف",
          description_en: "Description"
        }
      };
    }
  });
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_category_update");
  assert(capability);
  assertEquals(capability.permission, "catalog.category.write");
  assertEquals(capability.risk, "write_preview");
  assertEquals(capability.args(preparedInput), {
    p_category_id: categoryId,
    p_payload: {
      name_ar: "مشروبات ساخنة",
      name_en: "Hot drinks",
      description_ar: "وصف",
      description_en: "Description"
    }
  });
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.expected_fields, {
    name_ar: "مشروبات ساخنة",
    name_en: "Hot drinks",
    description_ar: "وصف",
    description_en: "Description"
  });
  assertEquals(confirmation.proposal.changes, {
    name_ar: "مشروبات ساخنة"
  });
});
Deno.test("category state preview is bound to an exact searched category", async ()=>{
  let asks = 0;
  const categoryId = "123e4567-e89b-42d3-a456-426614174082";
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Deactivate hot drinks"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "s",
            name: "search_categories",
            arguments: '{"query":"Hot drinks"}'
          }
        ]
      } : {
        calls: [
          {
            id: "a",
            name: "prepare_category_state",
            arguments: JSON.stringify({
              category_id: categoryId,
              is_active: false
            })
          }
        ]
      },
    execute: async (tool, args)=>{
      if (tool.name === "search_categories") {
        return {
          categories: [
            {
              id: categoryId,
              name_ar: "مشروبات ساخنة",
              name_en: "Hot drinks",
              description_ar: null,
              description_en: null,
              is_active: true
            }
          ],
          total: 1,
          truncated: false
        };
      }
      assertEquals(args, {
        category_id: categoryId,
        is_active: false
      });
      return {
        preview_id: "category-state-preview",
        expires_at: "2026-11-30T12:00:00Z",
        before_is_active: true
      };
    }
  });
  const capability = ADMIN_CAPABILITY_REGISTRY.find("prepare_category_state");
  assert(capability);
  assertEquals(capability.permission, "catalog.category.write");
  assertEquals(capability.risk, "write_preview");
  assertEquals(capability.args({
    category_id: categoryId,
    is_active: false
  }), {
    p_category_id: categoryId,
    p_is_active: false
  });
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.before_is_active, true);
  assertEquals(confirmation.proposal.is_active, false);
  assertEquals(confirmation.proposal.name_en, "Hot drinks");
});
Deno.test("delivery-zone write follows a searched zone into confirmation", async ()=>{
  const zoneId = "323e4567-e89b-42d3-a456-426614174001";
  const branchId = "323e4567-e89b-42d3-a456-426614174002";
  let asks = 0;
  let executions = 0;
  let observedToolReply;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Set Airport minimum order to 25"
    }
  ], {
    ask: async (messages)=>{
      asks++;
      if (asks === 4) {
        const lastTool = messages.filter((message)=>message.role === "tool").at(-1);
        observedToolReply = lastTool?.content;
      }
      return asks === 1 ? {
        calls: [
          {
            id: "branch-directory",
            name: "list_managed_settings_branches",
            arguments: "{}"
          }
        ]
      } : asks === 2 ? {
        calls: [
          {
            id: "zone-search",
            name: "search_delivery_zones",
            arguments: JSON.stringify({
              query: "Airport",
              branch_id: branchId
            })
          }
        ]
      } : asks === 3 ? {
        calls: [
          {
            id: "zone-preview",
            name: "prepare_delivery_zone_update",
            arguments: JSON.stringify({
              zone_id: zoneId,
              branch_id: branchId,
              changes: {
                min_order_amount: 25
              }
            })
          }
        ]
      } : {
        text: "Preview ready."
      };
    },
    execute: async (tool, args)=>{
      executions++;
      if (tool.name === "list_managed_settings_branches") {
        return {
          total: 1,
          complete: true,
          branches: [
            {
              id: branchId,
              name_en: "Airport branch",
              is_active: true
            }
          ]
        };
      }
      if (tool.name === "search_delivery_zones") {
        return {
          zones: [
            {
              id: zoneId,
              name_ar: "المطار",
              name_en: "Airport",
              branch_ids: [
                branchId
              ],
              branch_names: [
                "Airport branch"
              ],
              delivery_fee: 8,
              min_order_amount: 15,
              is_active: true
            }
          ],
          total: 1,
          limit: 30,
          truncated: false,
          branch_id: branchId
        };
      }
      assertEquals(tool.name, "prepare_delivery_zone_update");
      assertEquals(args, {
        zone_id: zoneId,
        branch_id: branchId,
        changes: {
          min_order_amount: 25
        }
      });
      return {
        preview_id: "delivery-zone-preview",
        expires_at: "2026-11-30T12:00:00Z",
        before: {
          min_order_amount: 15
        },
        after: {
          min_order_amount: 25
        },
        proposal: {
          operation: "prepare_delivery_zone_update",
          changes: {
            min_order_amount: 25
          },
          name_ar: "المطار",
          name_en: "Airport"
        }
      };
    }
  });
  if (executions !== 3) {
    throw new Error(JSON.stringify({
      executions,
      asks,
      state: result.state,
      trace: result.trace,
      text: result.text
    }));
  }
  if (!result.pendingConfirmation) {
    throw new Error(JSON.stringify({
      state: result.state,
      trace: result.trace,
      text: result.text,
      iterations: result.iterations,
      observedToolReply
    }));
  }
  const confirmation = result.pendingConfirmation;
  assertEquals(confirmation.proposal.operation, "prepare_delivery_zone_update");
  assertEquals(confirmation.proposal.zone_id, zoneId);
  assertEquals(confirmation.proposal.branch_id, branchId);
  assertEquals(confirmation.proposal.changes, {
    min_order_amount: 25
  });
});
Deno.test("independent registered read calls execute concurrently", async ()=>{
  const started = [];
  let active = 0;
  let maximumActive = 0;
  let asks = 0;
  await runAdminAgent([
    {
      role: "user",
      content: "Compare order and payment metrics"
    }
  ], {
    ask: async ()=>++asks === 1 ? {
        calls: [
          {
            id: "o1",
            name: "get_order_metrics",
            arguments: "{}"
          },
          {
            id: "p1",
            name: "get_payment_metrics",
            arguments: "{}"
          }
        ]
      } : {
        text: "Done."
      },
    execute: async (tool)=>{
      started.push(tool.name);
      active++;
      maximumActive = Math.max(maximumActive, active);
      await new Promise((resolve)=>setTimeout(resolve, 10));
      active--;
      return {};
    }
  });
  assertEquals(new Set(started).size, 2);
  assert(maximumActive > 1);
});
Deno.test("unknown tool names never reach the executor", async ()=>{
  let executed = false;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "do anything"
    }
  ], {
    ask: async (messages)=>messages.some((message)=>message.role === "tool") ? {
        text: "That capability is not available."
      } : {
        calls: [
          {
            id: "x",
            name: "run_sql",
            arguments: "{}"
          }
        ]
      },
    execute: async ()=>{
      executed = true;
      return null;
    }
  });
  assertEquals(executed, false);
  assertEquals(result.trace[0].ok, false);
});
Deno.test("agent stops at the configured execution bound", async ()=>{
  let attempts = 0;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "report"
    }
  ], {
    maxIterations: 1,
    ask: async ()=>{
      attempts++;
      return {
        calls: [
          {
            id: "x",
            name: "get_order_metrics",
            arguments: "{}"
          }
        ]
      };
    },
    execute: async ()=>({
        orders: 1
      })
  });
  assertEquals(result.state, "partially_completed");
  assertEquals(result.trace.at(-1), {
    tool: "agent_iteration_limit",
    ok: false
  });
  assertEquals(attempts, 1);
});
Deno.test("read-only diagnostics never expose write-preview tools", async ()=>{
  let offered = [];
  let executed;
  const result = await runAdminAgent([
    {
      role: "user",
      content: "Create a product named Test"
    }
  ], {
    readOnlyDiagnostic: true,
    maxIterations: 1,
    ask: async (_messages, tools)=>{
      offered = tools;
      const search = tools.find((tool)=>tool.name === "search_catalog");
      if (!search) throw new Error("search_catalog_missing");
      return {
        calls: [
          {
            id: "diagnostic-read",
            name: search.name,
            arguments: JSON.stringify({
              query: "Test"
            })
          }
        ]
      };
    },
    execute: async (tool)=>{
      executed = tool.name;
      return {
        products: []
      };
    }
  });
  assertEquals(offered.length > 0, true);
  assertEquals(offered.every((tool)=>tool.risk === "read_only"), true);
  assertEquals(executed, "search_catalog");
  assertEquals(result.trace.some((step)=>step.tool.includes("prepare_")), false);
});
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvYWRtaW4tYWdlbnQudGVzdC50cyJdLCJzb3VyY2VzQ29udGVudCI6WyJpbXBvcnQge1xuICBBRE1JTl9BR0VOVF9UT09MUyxcbiAgQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWSxcbiAgdHlwZSBBZ2VudFRvb2wsXG4gIGJ1aWxkQWdlbnRSZXN1bHRDYXJkLFxuICBidWlsZEV4cGxpY2l0Q2F0YWxvZ1NlYXJjaFBsYW4sXG4gIGJ1aWxkRXhwbGljaXRQcm9kdWN0Q3JlYXRpb25QbGFuLFxuICBjYW5vbmljYWxpemVPcGVuUm91dGVyTW9kZWwsXG4gIGNyZWF0ZUNhbGxlclJwYyxcbiAgY3JlYXRlUHJvdmlkZXJQcml2YWN5Q29udGV4dCxcbiAgZ2V0QXZhaWxhYmxlQWdlbnRUb29scyxcbiAgcGFyc2VPcGVuQWlUb29sUmVwbHksXG4gIHBhcnNlU3RydWN0dXJlZFRvb2xQbGFuLFxuICBwYXJzZVRvb2xBcmd1bWVudHMsXG4gIHByb3RlY3RQcm92aWRlclZhbHVlLFxuICByZWxldmFudEFkbWluVG9vbHMsXG4gIHJlc29sdmVQcm92aWRlck9wYXF1ZVJlZmVyZW5jZXMsXG4gIHJlc29sdmVWZXJpZmllZEVudGl0eVJlZmVyZW5jZXMsXG4gIHJ1bkFkbWluQWdlbnQsXG4gIHNhbml0aXplQWdlbnRDb250aW51YXRpb25Db250ZXh0LFxuICBzZWxlY3RPcGVuUm91dGVyUHJvdmlkZXIsXG59IGZyb20gXCIuL2FkbWluLWFnZW50LnRzXCI7XG5pbXBvcnQgeyBidWlsZEFkbWluQWdlbnRTeXN0ZW1Qcm9tcHQgfSBmcm9tIFwiLi9hZG1pbi1hZ2VudC1wcm9tcHQudHNcIjtcbmltcG9ydCB7XG4gIGNyZWF0ZVN5bnRoZXRpY0RpYWdub3N0aWNSZWdpc3RyeSxcbiAgZXhlY3V0ZVN5bnRoZXRpY0RpYWdub3N0aWNUb29sLFxuICBTWU5USEVUSUNfQURNSU5fRElBR05PU1RJQ19EQVRBLFxufSBmcm9tIFwiLi90ZXN0LWZpeHR1cmVzL3N5bnRoZXRpYy1idXNpbmVzcy50c1wiO1xuXG5EZW5vLnRlc3QoXCJzeW50aGV0aWMgZGlhZ25vc3RpYyBkYXRhc2V0IGlzIGNsZWFybHkgaXNvbGF0ZWQgYW5kIGNvbXBsZXRlXCIsICgpID0+IHtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIFNZTlRIRVRJQ19BRE1JTl9ESUFHTk9TVElDX0RBVEEuZGF0YXNldCxcbiAgICBcIlNZTlRIRVRJQ19PTkxZX0RPX05PVF9QRVJTSVNUXCIsXG4gICk7XG4gIGZvciAoXG4gICAgY29uc3QgZG9tYWluIG9mIFtcbiAgICAgIFwiYnJhbmNoZXNcIixcbiAgICAgIFwiY2F0ZWdvcmllc1wiLFxuICAgICAgXCJwcm9kdWN0c1wiLFxuICAgICAgXCJpbnZlbnRvcnlcIixcbiAgICAgIFwic2FsZXNcIixcbiAgICAgIFwiY3VzdG9tZXJzXCIsXG4gICAgICBcIm9yZGVyc1wiLFxuICAgICAgXCJjb3Vwb25zXCIsXG4gICAgICBcInN1YnNjcmlwdGlvbnNcIixcbiAgICBdIGFzIGNvbnN0XG4gICkge1xuICAgIGFzc2VydEVxdWFscyhTWU5USEVUSUNfQURNSU5fRElBR05PU1RJQ19EQVRBW2RvbWFpbl0ubGVuZ3RoID4gMCwgdHJ1ZSk7XG4gIH1cbiAgYXNzZXJ0RXF1YWxzKFxuICAgIEpTT04uc3RyaW5naWZ5KFNZTlRIRVRJQ19BRE1JTl9ESUFHTk9TVElDX0RBVEEpLmluY2x1ZGVzKFwiQFwiKSxcbiAgICBmYWxzZSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm9kdWN0aW9uIG9yY2hlc3RyYXRvciBleGVjdXRlcyBhIG1vZGVsLXBsYW5uZWQgc3ludGhldGljIGNyb3NzLWRvbWFpbiByZWFkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgcmVnaXN0cnkgPSBjcmVhdGVTeW50aGV0aWNEaWFnbm9zdGljUmVnaXN0cnkoKTtcbiAgY29uc3Qgc2VsZWN0ZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IGRhdGFzZXRzU2Vlbjogc3RyaW5nW10gPSBbXTtcbiAgbGV0IHR1cm4gPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDpcbiAgICAgIFwiQW5hbHl6ZSBTeW50aGV0aWMgU2FmZnJvbiBMYXR0ZSBzYWxlcyBhbmQgaW52ZW50b3J5IGZvciBOb3ZlbWJlciAyMDI2LlwiLFxuICB9XSwge1xuICAgIHJlZ2lzdHJ5LFxuICAgIHJlYWRPbmx5RGlhZ25vc3RpYzogdHJ1ZSxcbiAgICBtYXhJdGVyYXRpb25zOiA0LFxuICAgIG1heFRvb2xDYWxsczogNCxcbiAgICBhc2s6IGFzeW5jIChfbWVzc2FnZXMsIG9mZmVyZWRUb29scykgPT4ge1xuICAgICAgdHVybisrO1xuICAgICAgaWYgKHR1cm4gPT09IDEpIHtcbiAgICAgICAgY29uc3Qgc2VhcmNoID0gb2ZmZXJlZFRvb2xzLmZpbmQoKHRvb2wpID0+XG4gICAgICAgICAgdG9vbC5uYW1lID09PSBcInN5bnRoZXRpY19zZWFyY2hfcHJvZHVjdHNcIlxuICAgICAgICApO1xuICAgICAgICBpZiAoIXNlYXJjaCkgdGhyb3cgbmV3IEVycm9yKFwic3ludGhldGljX3NlYXJjaF9ub3Rfb2ZmZXJlZFwiKTtcbiAgICAgICAgc2VsZWN0ZWQucHVzaChzZWFyY2gubmFtZSk7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJtb2RlbC1zZWFyY2gtcHJvZHVjdFwiLFxuICAgICAgICAgICAgbmFtZTogc2VhcmNoLm5hbWUsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgcXVlcnk6IFwiU2FmZnJvbiBMYXR0ZVwiIH0pLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgaWYgKHR1cm4gPT09IDIpIHtcbiAgICAgICAgY29uc3QgcHJvZHVjdCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAxXCI7XG4gICAgICAgIGNvbnN0IGNhbGxzID0gW1xuICAgICAgICAgIHtcbiAgICAgICAgICAgIG5hbWU6IFwic3ludGhldGljX2dldF9zYWxlc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiB7IHByb2R1Y3RfaWQ6IHByb2R1Y3QsIHBlcmlvZDogXCIyMDI2LTExXCIgfSxcbiAgICAgICAgICB9LFxuICAgICAgICAgIHtcbiAgICAgICAgICAgIG5hbWU6IFwic3ludGhldGljX2dldF9pbnZlbnRvcnlcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogeyBwcm9kdWN0X2lkOiBwcm9kdWN0IH0sXG4gICAgICAgICAgfSxcbiAgICAgICAgXS5maWx0ZXIoKHsgbmFtZSB9KSA9PiBvZmZlcmVkVG9vbHMuc29tZSgodG9vbCkgPT4gdG9vbC5uYW1lID09PSBuYW1lKSk7XG4gICAgICAgIHNlbGVjdGVkLnB1c2goLi4uY2FsbHMubWFwKCh7IG5hbWUgfSkgPT4gbmFtZSkpO1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBjYWxscy5tYXAoKHsgbmFtZSwgYXJndW1lbnRzOiBhcmdzIH0pID0+ICh7XG4gICAgICAgICAgICBpZDogYG1vZGVsLSR7bmFtZX1gLFxuICAgICAgICAgICAgbmFtZSxcbiAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoYXJncyksXG4gICAgICAgICAgfSkpLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgcmV0dXJuIHtcbiAgICAgICAgdGV4dDpcbiAgICAgICAgICBcIlN5bnRoZXRpYyBldmlkZW5jZTogUml5YWRoIHNvbGQgNTIgdW5pdHMgYW5kIGhhcyA4IG9uIGhhbmQ7IEplZGRhaCBzb2xkIDE5IGFuZCBoYXMgNDEuIFJldmlldyBSaXlhZGggcmVwbGVuaXNobWVudCBmaXJzdC5cIixcbiAgICAgIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCwgaW5wdXQpID0+IHtcbiAgICAgIGNvbnN0IGRhdGEgPSBhd2FpdCBleGVjdXRlU3ludGhldGljRGlhZ25vc3RpY1Rvb2wodG9vbCwgaW5wdXQpO1xuICAgICAgaWYgKFxuICAgICAgICBkYXRhICYmIHR5cGVvZiBkYXRhID09PSBcIm9iamVjdFwiICYmXG4gICAgICAgIHR5cGVvZiAoZGF0YSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPikuZGF0YXNldCA9PT0gXCJzdHJpbmdcIlxuICAgICAgKSB7XG4gICAgICAgIGRhdGFzZXRzU2Vlbi5wdXNoKChkYXRhIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+KS5kYXRhc2V0IGFzIHN0cmluZyk7XG4gICAgICB9XG4gICAgICByZXR1cm4gZGF0YTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJjb21wbGV0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhzZWxlY3RlZCwgW1xuICAgIFwic3ludGhldGljX3NlYXJjaF9wcm9kdWN0c1wiLFxuICAgIFwic3ludGhldGljX2dldF9zYWxlc1wiLFxuICAgIFwic3ludGhldGljX2dldF9pbnZlbnRvcnlcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2UubWFwKChlbnRyeSkgPT4gZW50cnkub2spLCBbdHJ1ZSwgdHJ1ZSwgdHJ1ZV0pO1xuICBhc3NlcnRFcXVhbHModHVybiwgMyk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudGV4dC5pbmNsdWRlcyhcIjUyIHVuaXRzXCIpLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKGRhdGFzZXRzU2Vlbi5sZW5ndGgsIDMpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgZGF0YXNldHNTZWVuLmV2ZXJ5KChuYW1lKSA9PiBuYW1lID09PSBcIlNZTlRIRVRJQ19PTkxZX0RPX05PVF9QRVJTSVNUXCIpLFxuICAgIHRydWUsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvdmlkZXIgcHJpdmFjeSByZWRhY3RzIFBJSSBhbmQgYWxpYXNlcyBhdXRob3JpemVkIGVudGl0eSBpZGVudGlmaWVyc1wiLCAoKSA9PiB7XG4gIGNvbnN0IHByaXZhY3kgPSBjcmVhdGVQcm92aWRlclByaXZhY3lDb250ZXh0KCk7XG4gIGNvbnN0IGJ1c2luZXNzUm93ID0ge1xuICAgIHByb2R1Y3RfaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCIsXG4gICAgY3VzdG9tZXI6IHtcbiAgICAgIG5hbWU6IFwiTW9uYSBFeGFtcGxlXCIsXG4gICAgICBlbWFpbDogXCJtb25hQGV4YW1wbGUudGVzdFwiLFxuICAgICAgcGhvbmU6IFwiKzk2NiA1MCAxMjMgNDU2N1wiLFxuICAgICAgYWRkcmVzczogXCIxMiBFeGFtcGxlIFN0cmVldFwiLFxuICAgIH0sXG4gICAgcGF5bWVudDogeyBjYXJkX251bWJlcjogXCI0MTExIDExMTEgMTExMSAxMTExXCIgfSxcbiAgICBzYWxlczogMTIwLjUsXG4gICAgZnJvbTogXCIyMDI2LTEyLTAzXCIsXG4gIH07XG4gIGNvbnN0IHByb3RlY3RlZFJlc3VsdCA9IHByb3RlY3RQcm92aWRlclZhbHVlKGJ1c2luZXNzUm93LCBwcml2YWN5LCB7XG4gICAgcmVnaXN0ZXJFbnRpdHlJZHM6IHRydWUsXG4gIH0pIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBjb25zdCBvcGFxdWVJZCA9IHByb3RlY3RlZFJlc3VsdC5wcm9kdWN0X2lkIGFzIHN0cmluZztcbiAgaWYgKG9wYXF1ZUlkID09PSBidXNpbmVzc1Jvdy5wcm9kdWN0X2lkIHx8ICEvXlxcd3s4fS0vLnRlc3Qob3BhcXVlSWQpKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKFwiYXV0aG9yaXplZF9lbnRpdHlfaWRfd2FzX25vdF9vcGFxdWVkXCIpO1xuICB9XG4gIGNvbnN0IGN1c3RvbWVyID0gcHJvdGVjdGVkUmVzdWx0LmN1c3RvbWVyIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBpZiAoXG4gICAgY3VzdG9tZXIubmFtZSAhPT0gXCJbcmVkYWN0ZWRdXCIgfHwgY3VzdG9tZXIuZW1haWwgIT09IFwiW3JlZGFjdGVkXVwiIHx8XG4gICAgY3VzdG9tZXIucGhvbmUgIT09IFwiW3JlZGFjdGVkXVwiIHx8IGN1c3RvbWVyLmFkZHJlc3MgIT09IFwiW3JlZGFjdGVkXVwiIHx8XG4gICAgcHJvdGVjdGVkUmVzdWx0LnBheW1lbnQgIT09IFwiW3JlZGFjdGVkXVwiIHx8XG4gICAgcHJvdGVjdGVkUmVzdWx0LnNhbGVzICE9PSAxMjAuNSB8fFxuICAgIHByb3RlY3RlZFJlc3VsdC5mcm9tICE9PSBcIjIwMjYtMTItMDNcIlxuICApIHRocm93IG5ldyBFcnJvcihcInByaXZhY3lfcHJvamVjdGlvbl9kaWRfbm90X3ByZXNlcnZlX3NhZmVfYnVzaW5lc3NfZmFjdHNcIik7XG4gIGNvbnN0IHJlc3RvcmVkID0gcmVzb2x2ZVByb3ZpZGVyT3BhcXVlUmVmZXJlbmNlcyhcbiAgICB7IHByb2R1Y3RfaWQ6IG9wYXF1ZUlkIH0sXG4gICAgcHJpdmFjeSxcbiAgKSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbiAgaWYgKHJlc3RvcmVkLnByb2R1Y3RfaWQgIT09IGJ1c2luZXNzUm93LnByb2R1Y3RfaWQpIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoXCJvcGFxdWVfcmVmZXJlbmNlX2RpZF9ub3RfcmVzb2x2ZV90b19hdXRob3JpemVkX3JlY29yZFwiKTtcbiAgfVxufSk7XG5cbkRlbm8udGVzdChcInByb3ZpZGVyIHByaXZhY3kgcmVkYWN0cyB1bnZlcmlmaWVkIGlkZW50aWZpZXJzIGFuZCBQSUkgaW4gdGV4dFwiLCAoKSA9PiB7XG4gIGNvbnN0IHByaXZhY3kgPSBjcmVhdGVQcm92aWRlclByaXZhY3lDb250ZXh0KCk7XG4gIGNvbnN0IHVudHJ1c3RlZCA9IHByb3RlY3RQcm92aWRlclZhbHVlKFxuICAgIFwiU2VhcmNoIGN1c3RvbWVyIDMyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMCwgYUBleGFtcGxlLnRlc3QsICs5NjYgNTAgMTIzIDQ1NjcsIGRlbGl2ZXIgdG8gMTIgS2luZyBSb2FkLCDYtNin2LHYuSDYp9mE2YXZhNmDINmB2YfYr9iMIHBsZWFzZVwiLFxuICAgIHByaXZhY3ksXG4gICkgYXMgc3RyaW5nO1xuICBpZiAoXG4gICAgdW50cnVzdGVkLmluY2x1ZGVzKFwiMzIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCIpIHx8XG4gICAgdW50cnVzdGVkLmluY2x1ZGVzKFwiYUBleGFtcGxlLnRlc3RcIikgfHwgdW50cnVzdGVkLmluY2x1ZGVzKFwiKzk2NiA1MFwiKSB8fFxuICAgIHVudHJ1c3RlZC5pbmNsdWRlcyhcIjEyIEtpbmcgUm9hZFwiKSB8fFxuICAgIHVudHJ1c3RlZC5pbmNsdWRlcyhcIti02KfYsdi5INin2YTZhdmE2YMg2YHZh9ivXCIpXG4gICkgdGhyb3cgbmV3IEVycm9yKFwicHJvdmlkZXJfYm91bmRfdGV4dF9yZXRhaW5lZF9zZW5zaXRpdmVfZGF0YVwiKTtcbiAgaWYgKHByaXZhY3kub3BhcXVlVG9BY3R1YWwuc2l6ZSAhPT0gMCkge1xuICAgIHRocm93IG5ldyBFcnJvcihcInVudHJ1c3RlZF9pZGVudGlmaWVyX3dhc19yZWdpc3RlcmVkX2FzX2F1dGhvcml6ZWRcIik7XG4gIH1cbiAgbGV0IHJlamVjdGVkID0gZmFsc2U7XG4gIHRyeSB7XG4gICAgcmVzb2x2ZVByb3ZpZGVyT3BhcXVlUmVmZXJlbmNlcyhcbiAgICAgIHsgcHJvZHVjdF9pZDogXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIiB9LFxuICAgICAgcHJpdmFjeSxcbiAgICApO1xuICB9IGNhdGNoIChlcnJvcikge1xuICAgIHJlamVjdGVkID0gZXJyb3IgaW5zdGFuY2VvZiBFcnJvciAmJlxuICAgICAgZXJyb3IubWVzc2FnZSA9PT0gXCJ1bnZlcmlmaWVkX2VudGl0eV9yZWZlcmVuY2VcIjtcbiAgfVxuICBpZiAoIXJlamVjdGVkKSB0aHJvdyBuZXcgRXJyb3IoXCJpbnZlbnRlZF9lbnRpdHlfcmVmZXJlbmNlX3dhc19hY2NlcHRlZFwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZ2VudCBzYW5pdGl6ZXMgcHJpb3IgY3VzdG9tZXIgY29udGV4dCBiZWZvcmUgcHJvdmlkZXIgcmVxdWVzdHNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBwcml2YXRlSWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBsZXQgcHJvdmlkZXJSZXF1ZXN0ID0gXCJcIjtcbiAgYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiQ29udGludWUgd2l0aCB0aGF0IGN1c3RvbWVyXCIsXG4gIH1dLCB7XG4gICAgaW5pdGlhbENvbnRleHQ6IHtcbiAgICAgIGN1c3RvbWVyX3NlYXJjaDoge1xuICAgICAgICByb3dzOiBbe1xuICAgICAgICAgIGlkOiBwcml2YXRlSWQsXG4gICAgICAgICAgZnVsbF9uYW1lOiBcIk1vbmEgRXhhbXBsZVwiLFxuICAgICAgICB9XSxcbiAgICAgIH0sXG4gICAgfSxcbiAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT4ge1xuICAgICAgcHJvdmlkZXJSZXF1ZXN0ID0gSlNPTi5zdHJpbmdpZnkobWVzc2FnZXMpO1xuICAgICAgcmV0dXJuIHsgdGV4dDogXCJJIG5lZWQgbW9yZSBpbmZvcm1hdGlvbiB0byBjb250aW51ZS5cIiB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4ge1xuICAgICAgdGhyb3cgbmV3IEVycm9yKFwidW5leHBlY3RlZF90b29sX2V4ZWN1dGlvblwiKTtcbiAgICB9LFxuICB9KTtcbiAgaWYgKFxuICAgIHByb3ZpZGVyUmVxdWVzdC5pbmNsdWRlcyhwcml2YXRlSWQpIHx8XG4gICAgcHJvdmlkZXJSZXF1ZXN0LmluY2x1ZGVzKFwiTW9uYSBFeGFtcGxlXCIpIHx8XG4gICAgIS9bMC05YS1mXXs4fS1bMC05YS1mXXs0fS1bMS04XVswLTlhLWZdezN9LVs4OWFiXVswLTlhLWZdezN9LVswLTlhLWZdezEyfS9pXG4gICAgICAudGVzdChwcm92aWRlclJlcXVlc3QpXG4gICkge1xuICAgIHRocm93IG5ldyBFcnJvcihcInByb3ZpZGVyX3JlcXVlc3RfZXhwb3NlZF9vcl9sb3N0X3ByaXZhdGVfY29udGV4dFwiKTtcbiAgfVxufSk7XG5cbkRlbm8udGVzdChcImNvbWJpbmVkIHNhbGVzIGFuZCBzdG9jayBwcm9tcHQgcGxhbnMgb25lIHNhbGVzIHJlYWQgYmVmb3JlIHNjb3BlZCBzdG9jayByZWFkc1wiLCAoKSA9PiB7XG4gIGNvbnN0IHByb21wdCA9IGJ1aWxkQWRtaW5BZ2VudFN5c3RlbVByb21wdChcbiAgICB7fSxcbiAgICBcItit2YTZhCDZhdio2YrYudin2Kog2KPZhdix2YrZg9in2YbZiCDZiNmF2K7YstmI2YbZhyDYp9mE2K3Yp9mE2Yog2YHZiiDYp9mE2YHYsdmI2Lkg2KfZhNmF2LXYsditINio2YfYp1wiLFxuICApO1xuICBhc3NlcnQocHJvbXB0LmluY2x1ZGVzKFwiZmV0Y2ggcHJvZHVjdCBwZXJmb3JtYW5jZSBvbmNlXCIpKTtcbiAgYXNzZXJ0KHByb21wdC5pbmNsdWRlcyhcImRvIG5vdCByZXBlYXQgdGhlIHNhbGVzIHF1ZXJ5IG9uY2UgcGVyIGJyYW5jaFwiKSk7XG4gIGFzc2VydChcbiAgICBwcm9tcHQuaW5jbHVkZXMoXG4gICAgICBcIkRvIG5vdCBjbGFpbSBhIGNvbWJpbmVkIGFuYWx5c2lzIHVudGlsIGJvdGggZG9tYWlucyByZXR1cm5lZCBkYXRhXCIsXG4gICAgKSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJjb21iaW5lZCBzYWxlcyBhbmQgaW52ZW50b3J5IHByZXNlbnRzIG9ubHkgdGhlIHRocmVlIG5lY2Vzc2FyeSByZWFkIHNjaGVtYXNcIiwgKCkgPT4ge1xuICBjb25zdCBzZWxlY3RlZCA9IHJlbGV2YW50QWRtaW5Ub29scyhcbiAgICBbLi4uQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5hbGwoKV0sXG4gICAgXCLYrdmE2YQg2YXYqNmK2LnYp9iqINij2YXYsdmK2YPYp9mG2Ygg2YjZhdiu2LLZiNmG2Ycg2KfZhNit2KfZhNmKINmF2YYg2KjZitin2YbYp9iqINin2YTZhti42KfZhVwiLFxuICApLm1hcCgodG9vbCkgPT4gdG9vbC5uYW1lKS5zb3J0KCk7XG4gIGFzc2VydEVxdWFscyhzZWxlY3RlZCwgW1xuICAgIFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIixcbiAgICBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gICAgXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICBdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJjb250aW51YXRpb24gY29udGV4dCBhY2NlcHRzIG9ubHkgYm91bmRlZCByZWNvcmQgcmVmZXJlbmNlc1wiLCAoKSA9PiB7XG4gIGNvbnN0IGNvbnRleHQgPSBzYW5pdGl6ZUFnZW50Q29udGludWF0aW9uQ29udGV4dCh7XG4gICAgY3VzdG9tZXJfc2VhcmNoOiB7XG4gICAgICByb3dzOiBbe1xuICAgICAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICAgICAgZnVsbF9uYW1lOiBcIk1vbmFcIixcbiAgICAgICAgZW1haWw6IFwic2VjcmV0QGV4YW1wbGUudGVzdFwiLFxuICAgICAgfV0sXG4gICAgfSxcbiAgICBwcm9kdWN0X3BlcmZvcm1hbmNlOiB7XG4gICAgICBwcm9kdWN0czogW3tcbiAgICAgICAgcHJvZHVjdF9pZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgICAgbmFtZV9lbjogXCJUZWFcIixcbiAgICAgICAgY29zdDogOTksXG4gICAgICB9XSxcbiAgICB9LFxuICAgIGNhdGFsb2dfc2VhcmNoOiB7XG4gICAgICB0b3RhbDogMSxcbiAgICAgIHByb2R1Y3RzOiBbe1xuICAgICAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDJcIixcbiAgICAgICAgbmFtZV9lbjogXCJJY2VkIGxhdHRlXCIsXG4gICAgICAgIGJhc2VfcHJpY2U6IDI0LFxuICAgICAgfV0sXG4gICAgfSxcbiAgICBtYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXM6IFt7XG4gICAgICBpZDogXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgIGNvZGU6IFwiTk9SVEhcIixcbiAgICAgIG5hbWVfZW46IFwiTm9ydGhcIixcbiAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICAgIG9yZGVyc18zMGQ6IDk5OSxcbiAgICB9XSxcbiAgICBiYW5uZXJfZGlyZWN0b3J5OiB7XG4gICAgICB0b3RhbDogMSxcbiAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICBiYW5uZXJzOiBbe1xuICAgICAgICBpZDogXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDNcIixcbiAgICAgICAgdGl0bGVfYXI6IFwi2LHZhdi22KfZhlwiLFxuICAgICAgICB0aXRsZV9lbjogXCJSYW1hZGFuXCIsXG4gICAgICAgIGlzX3B1Ymxpc2hlZDogZmFsc2UsXG4gICAgICAgIGltYWdlX3VybDogXCJwcml2YXRlXCIsXG4gICAgICB9XSxcbiAgICB9LFxuICAgIGRlbGl2ZXJ5X3pvbmVfc2VhcmNoOiB7XG4gICAgICB0b3RhbDogMSxcbiAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICB6b25lczogW3tcbiAgICAgICAgaWQ6IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAyXCIsXG4gICAgICAgIG5hbWVfYXI6IFwi2KfZhNmF2LfYp9ixXCIsXG4gICAgICAgIG5hbWVfZW46IFwiQWlycG9ydFwiLFxuICAgICAgICBicmFuY2hfaWRzOiBbXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIl0sXG4gICAgICAgIHBvbHlnb246IHsgc2VjcmV0OiB0cnVlIH0sXG4gICAgICB9XSxcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGNvbnRleHQsIHtcbiAgICBjdXN0b21lcl9zZWFyY2g6IHtcbiAgICAgIHJvd3M6IFt7IGlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiLCBmdWxsX25hbWU6IFwiTW9uYVwiIH1dLFxuICAgIH0sXG4gICAgcHJvZHVjdF9wZXJmb3JtYW5jZToge1xuICAgICAgcHJvZHVjdHM6IFt7XG4gICAgICAgIHByb2R1Y3RfaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAxXCIsXG4gICAgICAgIG5hbWVfZW46IFwiVGVhXCIsXG4gICAgICB9XSxcbiAgICB9LFxuICAgIGNhdGFsb2dfc2VhcmNoOiB7XG4gICAgICB0b3RhbDogMSxcbiAgICAgIHByb2R1Y3RzOiBbe1xuICAgICAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDJcIixcbiAgICAgICAgbmFtZV9lbjogXCJJY2VkIGxhdHRlXCIsXG4gICAgICB9XSxcbiAgICB9LFxuICAgIGRlbGl2ZXJ5X3pvbmVfc2VhcmNoOiB7XG4gICAgICB6b25lczogW3tcbiAgICAgICAgaWQ6IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAyXCIsXG4gICAgICAgIG5hbWVfYXI6IFwi2KfZhNmF2LfYp9ixXCIsXG4gICAgICAgIG5hbWVfZW46IFwiQWlycG9ydFwiLFxuICAgICAgICBicmFuY2hfaWRzOiBbXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIl0sXG4gICAgICB9XSxcbiAgICAgIHRvdGFsOiAxLFxuICAgICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICB9LFxuICAgIGJhbm5lcl9kaXJlY3Rvcnk6IHtcbiAgICAgIGJhbm5lcnM6IFt7XG4gICAgICAgIGlkOiBcIjIyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwM1wiLFxuICAgICAgICB0aXRsZV9hcjogXCLYsdmF2LbYp9mGXCIsXG4gICAgICAgIHRpdGxlX2VuOiBcIlJhbWFkYW5cIixcbiAgICAgICAgaXNfcHVibGlzaGVkOiBmYWxzZSxcbiAgICAgIH1dLFxuICAgICAgdG90YWw6IDEsXG4gICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgY29tcGxldGU6IHRydWUsXG4gICAgfSxcbiAgICBtYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXM6IFt7XG4gICAgICBpZDogXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgIGNvZGU6IFwiTk9SVEhcIixcbiAgICAgIG5hbWVfZW46IFwiTm9ydGhcIixcbiAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICB9XSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBzYW5pdGl6ZUFnZW50Q29udGludWF0aW9uQ29udGV4dCh7IGFyYml0cmFyeTogeyByb3dzOiBbXSB9IH0pLFxuICAgIG51bGwsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBzYW5pdGl6ZUFnZW50Q29udGludWF0aW9uQ29udGV4dCh7XG4gICAgICBvcmRlcl9zZWFyY2g6IHsgcm93czogQXJyYXkoMjYpLmZpbGwoeyBvcmRlcl9udW1iZXI6IFwiMVwiIH0pIH0sXG4gICAgfSksXG4gICAgbnVsbCxcbiAgKTtcbiAgY29uc3QgY2F0ZWdvcnlDb250ZXh0ID0gc2FuaXRpemVBZ2VudENvbnRpbnVhdGlvbkNvbnRleHQoe1xuICAgIGNhdGVnb3J5X3NlYXJjaDoge1xuICAgICAgdG90YWw6IDEsXG4gICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgY2F0ZWdvcmllczogW3tcbiAgICAgICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDk5XCIsXG4gICAgICAgIG5hbWVfYXI6IFwi2YXYtNix2YjYqNin2Kog2LPYp9iu2YbYqVwiLFxuICAgICAgICBuYW1lX2VuOiBcIkhvdCBkcmlua3NcIixcbiAgICAgICAgZGVzY3JpcHRpb25fYXI6IG51bGwsXG4gICAgICAgIGRlc2NyaXB0aW9uX2VuOiBcIlwiLFxuICAgICAgICBpc19hY3RpdmU6IHRydWUsXG4gICAgICAgIHByaXZhdGVfY29sdW1uOiBcImRyb3AgbWVcIixcbiAgICAgIH1dLFxuICAgIH0sXG4gIH0pO1xuICBhc3NlcnQoY2F0ZWdvcnlDb250ZXh0KTtcbiAgYXNzZXJ0RXF1YWxzKGNhdGVnb3J5Q29udGV4dC5jYXRlZ29yeV9zZWFyY2gsIHtcbiAgICBjYXRlZ29yaWVzOiBbe1xuICAgICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDk5XCIsXG4gICAgICBuYW1lX2FyOiBcItmF2LTYsdmI2KjYp9iqINiz2KfYrtmG2KlcIixcbiAgICAgIG5hbWVfZW46IFwiSG90IGRyaW5rc1wiLFxuICAgICAgZGVzY3JpcHRpb25fYXI6IG51bGwsXG4gICAgICBkZXNjcmlwdGlvbl9lbjogXCJcIixcbiAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICB9XSxcbiAgICB0b3RhbDogMSxcbiAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICB9KTtcbn0pO1xuXG5mdW5jdGlvbiBhc3NlcnQodmFsdWU6IHVua25vd24pOiBhc3NlcnRzIHZhbHVlIHtcbiAgaWYgKCF2YWx1ZSkgdGhyb3cgbmV3IEVycm9yKFwiYXNzZXJ0aW9uIGZhaWxlZFwiKTtcbn1cbmZ1bmN0aW9uIGFzc2VydEVxdWFscyhhY3R1YWw6IHVua25vd24sIGV4cGVjdGVkOiB1bmtub3duKSB7XG4gIGlmIChKU09OLnN0cmluZ2lmeShhY3R1YWwpICE9PSBKU09OLnN0cmluZ2lmeShleHBlY3RlZCkpIHtcbiAgICB0aHJvdyBuZXcgRXJyb3IoXG4gICAgICBgYXNzZXJ0aW9uIGZhaWxlZDogJHtKU09OLnN0cmluZ2lmeShhY3R1YWwpfSAhPSAke1xuICAgICAgICBKU09OLnN0cmluZ2lmeShleHBlY3RlZClcbiAgICAgIH1gLFxuICAgICk7XG4gIH1cbn1cblxuRGVuby50ZXN0KFwiYWRtaW4gcmVnaXN0cnkgZXhwb3NlcyByZXZpZXdlZCByZWFkIHRvb2xzIGFuZCBjb25maXJtYXRpb24tZ2F0ZWQgcHJldmlld3NcIiwgKCkgPT4ge1xuICBhc3NlcnRFcXVhbHMoQURNSU5fQUdFTlRfVE9PTFMubGVuZ3RoLCA1Mik7XG4gIGFzc2VydChcbiAgICBBRE1JTl9BR0VOVF9UT09MUy5maWx0ZXIoKHRvb2wpID0+IHRvb2wucmlzayA9PT0gXCJyZWFkX29ubHlcIikubGVuZ3RoID09PSAzNSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIEFETUlOX0FHRU5UX1RPT0xTLmZpbHRlcigodG9vbCkgPT4gdG9vbC5yaXNrID09PSBcIndyaXRlX3ByZXZpZXdcIikubGVuZ3RoLFxuICAgIDE3LFxuICApO1xuICBhc3NlcnQoXG4gICAgQURNSU5fQUdFTlRfVE9PTFMuZmlsdGVyKCh0b29sKSA9PiB0b29sLnJpc2sgPT09IFwid3JpdGVfcHJldmlld1wiKS5ldmVyeSgoXG4gICAgICB0b29sLFxuICAgICkgPT4gdG9vbC5ycGMuaW5jbHVkZXMoXCJwcmVwYXJlXCIpIHx8IHRvb2wucnBjLmluY2x1ZGVzKFwicHJldmlld1wiKSksXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYmFubmVyIGRpcmVjdG9yeSBpcyBib3VuZGVkIGFuZCBzdHJpcHMgaW1hZ2UgYW5kIGxpbmtlZCByZWNvcmQgZGF0YVwiLCAoKSA9PiB7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJzZWFyY2hfYmFubmVyc1wiKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBhc3NlcnRFcXVhbHMoW2NhcGFiaWxpdHkucGVybWlzc2lvbiwgY2FwYWJpbGl0eS5yaXNrLCBjYXBhYmlsaXR5LnJwY10sIFtcbiAgICBcInNldHRpbmdzLndyaXRlXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX2Fzc2lzdGFudF9iYW5uZXJfZGlyZWN0b3J5XCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5hcmdzKHsgcXVlcnk6IFwiUmFtYWRhblwiLCBsaW1pdDogMTAsIGlzX3B1Ymxpc2hlZDogZmFsc2UgfSksXG4gICAge1xuICAgICAgcF9zZWFyY2g6IFwiUmFtYWRhblwiLFxuICAgICAgcF9saW1pdDogMTAsXG4gICAgICBwX2lzX3B1Ymxpc2hlZDogZmFsc2UsXG4gICAgfSxcbiAgKTtcbiAgY29uc3QgcmVzdWx0ID0gY2FwYWJpbGl0eS5ub3JtYWxpemVSZXN1bHQ/Lih7XG4gICAgdG90YWw6IDEsXG4gICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICBiYW5uZXJzOiBbe1xuICAgICAgaWQ6IFwicHJpdmF0ZS1pZFwiLFxuICAgICAgdGl0bGVfZW46IFwiUmFtYWRhblwiLFxuICAgICAgdGl0bGVfYXI6IFwi2LHZhdi22KfZhlwiLFxuICAgICAgZGlzcGxheV9sb2NhdGlvbjogXCJoZXJvXCIsXG4gICAgICBpc19wdWJsaXNoZWQ6IGZhbHNlLFxuICAgICAgbGlua2VkX3Byb2R1Y3RfY291bnQ6IDMsXG4gICAgICBpbWFnZV91cmw6IFwicHJpdmF0ZS1pbWFnZVwiLFxuICAgICAgbGlua2VkX3Byb2R1Y3RfaWRzOiBbXCJwcml2YXRlLXByb2R1Y3RcIl0sXG4gICAgfV0sXG4gIH0pIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBjb25zdCByb3cgPSAocmVzdWx0LmJhbm5lcnMgYXMgQXJyYXk8UmVjb3JkPHN0cmluZywgdW5rbm93bj4+KVswXTtcbiAgYXNzZXJ0RXF1YWxzKHJvdy50aXRsZV9lbiwgXCJSYW1hZGFuXCIpO1xuICBhc3NlcnRFcXVhbHMoXCJpbWFnZV91cmxcIiBpbiByb3csIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKFwibGlua2VkX3Byb2R1Y3RfaWRzXCIgaW4gcm93LCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBidWlsZEFnZW50UmVzdWx0Q2FyZChcInNlYXJjaF9iYW5uZXJzXCIsIHJlc3VsdCk/LmNvbXBvbmVudCxcbiAgICBcInJlY29yZHNcIixcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ1bnRhcmdldGVkIGNhbXBhaWduIGRyYWZ0cyBkbyBub3QgcmVxdWlyZSBhdWRpZW5jZSByZWFkIHBlcm1pc3Npb25cIiwgKCkgPT4ge1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwicHJlcGFyZV9jYW1wYWlnbl9kcmFmdFwiKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBcIm1hcmtldGluZy5jcmVhdGVcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LmFkZGl0aW9uYWxQZXJtaXNzaW9ucyA/PyBbXSwgW10pO1xufSk7XG5cbkRlbm8udGVzdChcInBpY2t1cCBzY2hlZHVsZSByZWFkIHJlcXVpcmVzIGEgY29tcGxldGUgbWFuYWdlZCBzZXR0aW5ncyBicmFuY2ggZGlyZWN0b3J5XCIsICgpID0+IHtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcbiAgICBcImdldF9icmFuY2hfcGlja3VwX3NjaGVkdWxlXCIsXG4gICk7XG4gIGFzc2VydChjYXBhYmlsaXR5KTtcbiAgY29uc3QgYnJhbmNoSWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAyMlwiO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBcInNldHRpbmdzLndyaXRlXCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHsgYnJhbmNoX2lkOiBicmFuY2hJZCB9KSwge1xuICAgIHBfYnJhbmNoX2lkOiBicmFuY2hJZCxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBjYXBhYmlsaXR5LmJlZm9yZUV4ZWN1dGU/Lih7IGJyYW5jaF9pZDogYnJhbmNoSWQgfSwge1xuICAgICAgbWFuYWdlZF9zZXR0aW5nc19icmFuY2hlczoge1xuICAgICAgICBjb21wbGV0ZTogdHJ1ZSxcbiAgICAgICAgYnJhbmNoZXM6IFt7IGlkOiBicmFuY2hJZCB9XSxcbiAgICAgIH0sXG4gICAgfSksXG4gICAgdW5kZWZpbmVkLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5iZWZvcmVFeGVjdXRlPy4oeyBicmFuY2hfaWQ6IGJyYW5jaElkIH0sIHtcbiAgICAgIG1hbmFnZWRfc2V0dGluZ3NfYnJhbmNoZXM6IHtcbiAgICAgICAgY29tcGxldGU6IGZhbHNlLFxuICAgICAgICBicmFuY2hlczogW3sgaWQ6IGJyYW5jaElkIH1dLFxuICAgICAgfSxcbiAgICB9KSxcbiAgICBcImJyYW5jaF9kaXJlY3RvcnlfaW5jb21wbGV0ZVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5iZWZvcmVFeGVjdXRlPy4oeyBicmFuY2hfaWQ6IGJyYW5jaElkIH0sIHtcbiAgICAgIG1hbmFnZWRfc2V0dGluZ3NfYnJhbmNoZXM6IHsgY29tcGxldGU6IHRydWUsIGJyYW5jaGVzOiBbXSB9LFxuICAgIH0pLFxuICAgIFwiYnJhbmNoX211c3RfYmVfcmVzb2x2ZWRfZnJvbV9hdXRob3JpemVkX2RpcmVjdG9yeVwiLFxuICApO1xuICBjb25zdCBwcm9qZWN0ZWQgPSBjYXBhYmlsaXR5Lm5vcm1hbGl6ZVJlc3VsdD8uKHtcbiAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgIHRpbWVfem9uZTogXCJBc2lhL1JpeWFkaFwiLFxuICAgIHdpbmRvd3NfdG90YWw6IDEsXG4gICAgd2luZG93c19jb21wbGV0ZTogdHJ1ZSxcbiAgICB3aW5kb3dzOiBbeyB3ZWVrZGF5OiAxLCBvcGVuc19hdDogXCIwOTowMFwiLCBpZDogXCJwcml2YXRlLXdpbmRvd1wiIH1dLFxuICAgIGV4Y2VwdGlvbnM6IFt7IGRhdGU6IFwiMjAyNi0xMi0wMlwiLCBjbG9zZWQ6IHRydWUsIGlkOiBcInByaXZhdGUtZXhjZXB0aW9uXCIgfV0sXG4gIH0pIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBjb25zdCBjYXJkID0gYnVpbGRBZ2VudFJlc3VsdENhcmQoXCJnZXRfYnJhbmNoX3BpY2t1cF9zY2hlZHVsZVwiLCBwcm9qZWN0ZWQpO1xuICBhc3NlcnRFcXVhbHMoY2FyZD8uY29tcG9uZW50LCBcInJlY29yZHNcIik7XG4gIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShjYXJkKS5pbmNsdWRlcyhcInByaXZhdGUtd2luZG93XCIpLCBmYWxzZSk7XG4gIGFzc2VydEVxdWFscyhKU09OLnN0cmluZ2lmeShjYXJkKS5pbmNsdWRlcyhcInByaXZhdGUtZXhjZXB0aW9uXCIpLCBmYWxzZSk7XG59KTtcblxuRGVuby50ZXN0KFwiYmFubmVyIHB1YmxpY2F0aW9uIHByZXZpZXcgaXMgYm91bmQgdG8gYW4gZXhhY3QgY29tcGxldGUgZGlyZWN0b3J5IHJlc3VsdFwiLCAoKSA9PiB7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJwcmVwYXJlX2Jhbm5lcl9zdGF0ZVwiKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBjb25zdCBiYW5uZXJJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDEyXCI7XG4gIGNvbnN0IGNvbnRleHQgPSB7XG4gICAgYmFubmVyX2RpcmVjdG9yeToge1xuICAgICAgdG90YWw6IDEsXG4gICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgY29tcGxldGU6IHRydWUsXG4gICAgICBiYW5uZXJzOiBbe1xuICAgICAgICBpZDogYmFubmVySWQsXG4gICAgICAgIHRpdGxlX2FyOiBcItix2YXYttin2YZcIixcbiAgICAgICAgdGl0bGVfZW46IFwiUmFtYWRhblwiLFxuICAgICAgICBpc19wdWJsaXNoZWQ6IGZhbHNlLFxuICAgICAgfV0sXG4gICAgfSxcbiAgfTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGNhcGFiaWxpdHkuYmVmb3JlRXhlY3V0ZT8uKHtcbiAgICAgIGJhbm5lcl9pZDogYmFubmVySWQsXG4gICAgICBpc19wdWJsaXNoZWQ6IHRydWUsXG4gICAgfSwgY29udGV4dCksXG4gICAgdW5kZWZpbmVkLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5iZWZvcmVFeGVjdXRlPy4oe1xuICAgICAgYmFubmVyX2lkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAxM1wiLFxuICAgICAgaXNfcHVibGlzaGVkOiB0cnVlLFxuICAgIH0sIGNvbnRleHQpLFxuICAgIFwiYmFubmVyX211c3RfYmVfcmVzb2x2ZWRfZnJvbV9hdXRob3JpemVkX3NlYXJjaFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5iZWZvcmVFeGVjdXRlPy4oe1xuICAgICAgYmFubmVyX2lkOiBiYW5uZXJJZCxcbiAgICAgIGlzX3B1Ymxpc2hlZDogZmFsc2UsXG4gICAgfSwgY29udGV4dCksXG4gICAgXCJiYW5uZXJfYWxyZWFkeV9pbl9yZXF1ZXN0ZWRfcHVibGljYXRpb25fc3RhdGVcIixcbiAgKTtcbiAgY29uc3QgY29uZmlybWF0aW9uID0gY2FwYWJpbGl0eS5tYWtlQ29uZmlybWF0aW9uPy4oXG4gICAge1xuICAgICAgcHJldmlld19pZDogXCJwcmV2aWV3LXRva2VuXCIsXG4gICAgICBleHBpcmVzX2F0OiBcIjIwMjYtMTItMDFUMTA6MDA6MDBaXCIsXG4gICAgfSxcbiAgICB7IGJhbm5lcl9pZDogYmFubmVySWQsIGlzX3B1Ymxpc2hlZDogdHJ1ZSB9LFxuICAgIHt9LFxuICAgIGNvbnRleHQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24/LnByb3Bvc2FsLCB7XG4gICAgb3BlcmF0aW9uOiBcInByZXBhcmVfYmFubmVyX3N0YXRlXCIsXG4gICAgYmFubmVyX2lkOiBiYW5uZXJJZCxcbiAgICB0aXRsZV9hcjogXCLYsdmF2LbYp9mGXCIsXG4gICAgdGl0bGVfZW46IFwiUmFtYWRhblwiLFxuICAgIGJlZm9yZV9pc19wdWJsaXNoZWQ6IGZhbHNlLFxuICAgIGlzX3B1Ymxpc2hlZDogdHJ1ZSxcbiAgfSk7XG59KTtcblxuRGVuby50ZXN0KFwiYXVkaWVuY2Ugc2VnbWVudCBzZWFyY2ggcmV0dXJucyBib3VuZGVkIG5hbWVzIHdpdGhvdXQgY3JpdGVyaWEgdmFsdWVzXCIsICgpID0+IHtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcInNlYXJjaF9hdWRpZW5jZV9zZWdtZW50c1wiKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBhc3NlcnRFcXVhbHMoW2NhcGFiaWxpdHkucGVybWlzc2lvbiwgY2FwYWJpbGl0eS5yaXNrLCBjYXBhYmlsaXR5LnJwY10sIFtcbiAgICBcIm1hcmtldGluZy5hdWRpZW5jZS5yZWFkXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX2Fzc2lzdGFudF9hdWRpZW5jZV9zZWdtZW50X2RpcmVjdG9yeVwiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKGNhcGFiaWxpdHkuYXJncyh7IHF1ZXJ5OiBcImxveWFsXCIsIGxpbWl0OiAxMiB9KSwge1xuICAgIHBfc2VhcmNoOiBcImxveWFsXCIsXG4gICAgcF9saW1pdDogMTIsXG4gIH0pO1xuICBjb25zdCByZXN1bHQgPSBjYXBhYmlsaXR5Lm5vcm1hbGl6ZVJlc3VsdD8uKHtcbiAgICB0b3RhbDogMSxcbiAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgIGNvbXBsZXRlOiB0cnVlLFxuICAgIHNlZ21lbnRzOiBbe1xuICAgICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDE0XCIsXG4gICAgICBuYW1lOiBcIkxveWFsIGd1ZXN0c1wiLFxuICAgICAgZGVzY3JpcHRpb246IFwiRnJlcXVlbnQgY3VzdG9tZXJzXCIsXG4gICAgICBzZWdtZW50X3R5cGU6IFwiZHluYW1pY1wiLFxuICAgICAgY29uZGl0aW9uX2NvdW50OiAyLFxuICAgICAgZGVmaW5pdGlvbjogeyBjb25kaXRpb25zOiBbeyB2YWx1ZTogXCJwcml2YXRlXCIgfV0gfSxcbiAgICB9XSxcbiAgfSkgYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj47XG4gIGNvbnN0IHNlZ21lbnQgPSAocmVzdWx0LnNlZ21lbnRzIGFzIEFycmF5PFJlY29yZDxzdHJpbmcsIHVua25vd24+PilbMF07XG4gIGFzc2VydEVxdWFscyhzZWdtZW50Lm5hbWUsIFwiTG95YWwgZ3Vlc3RzXCIpO1xuICBhc3NlcnRFcXVhbHMoXCJkZWZpbml0aW9uXCIgaW4gc2VnbWVudCwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoXCJjb25kaXRpb25fY291bnRcIiBpbiBzZWdtZW50LCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGJ1aWxkQWdlbnRSZXN1bHRDYXJkKFwic2VhcmNoX2F1ZGllbmNlX3NlZ21lbnRzXCIsIHJlc3VsdCk/LmNvbXBvbmVudCxcbiAgICBcInJlY29yZHNcIixcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0YXJnZXRlZCBjYW1wYWlnbiBkcmFmdCByZXF1aXJlcyBhbiBleGFjdCBhY3RpdmUgc2VnbWVudCByZXN1bHRcIiwgKCkgPT4ge1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFxuICAgIFwicHJlcGFyZV90YXJnZXRlZF9jYW1wYWlnbl9kcmFmdFwiLFxuICApO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnBlcm1pc3Npb24sIFwibWFya2V0aW5nLmNyZWF0ZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNhcGFiaWxpdHkuYWRkaXRpb25hbFBlcm1pc3Npb25zLCBbXCJtYXJrZXRpbmcuYXVkaWVuY2UucmVhZFwiXSk7XG4gIGNvbnN0IHNlZ21lbnRJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDE1XCI7XG4gIGNvbnN0IGNvbnRleHQgPSB7XG4gICAgYXVkaWVuY2Vfc2VnbWVudF9kaXJlY3Rvcnk6IHtcbiAgICAgIHRvdGFsOiAxLFxuICAgICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICAgIGNvbXBsZXRlOiB0cnVlLFxuICAgICAgc2VnbWVudHM6IFt7IGlkOiBzZWdtZW50SWQsIG5hbWU6IFwiRnJlcXVlbnQgZ3Vlc3RzXCIgfV0sXG4gICAgfSxcbiAgfTtcbiAgY29uc3QgaW5wdXQgPSB7XG4gICAgbmFtZTogXCJMb3lhbHR5IHRoYW5rIHlvdVwiLFxuICAgIGNoYW5uZWw6IFwicHVzaFwiLFxuICAgIHB1cnBvc2U6IFwibG95YWx0eV9tYXJrZXRpbmdcIixcbiAgICB0aXRsZV9hcjogXCLYtNmD2LHYp9mLINmE2YjZhNin2KbZg9mFXCIsXG4gICAgdGl0bGVfZW46IFwiVGhhbmsgeW91XCIsXG4gICAgYm9keV9hcjogXCLZhtmC2K/ZkdixINiy2YrYp9ix2KrZg9mFXCIsXG4gICAgYm9keV9lbjogXCJXZSBhcHByZWNpYXRlIHlvdXIgdmlzaXRzXCIsXG4gICAgc2VnbWVudF9pZDogc2VnbWVudElkLFxuICB9O1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5iZWZvcmVFeGVjdXRlPy4oaW5wdXQsIGNvbnRleHQpLCB1bmRlZmluZWQpO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5iZWZvcmVFeGVjdXRlPy4oe1xuICAgICAgLi4uaW5wdXQsXG4gICAgICBzZWdtZW50X2lkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAxNlwiLFxuICAgIH0sIGNvbnRleHQpLFxuICAgIFwiYXVkaWVuY2Vfc2VnbWVudF9tdXN0X2JlX3Jlc29sdmVkX2Zyb21fYXV0aG9yaXplZF9zZWFyY2hcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKGNhcGFiaWxpdHkuYXJncyhpbnB1dCkucF9zZWdtZW50X2lkLCBzZWdtZW50SWQpO1xuICBjb25zdCBjb25maXJtYXRpb24gPSBjYXBhYmlsaXR5Lm1ha2VDb25maXJtYXRpb24/LihcbiAgICB7XG4gICAgICBwcmV2aWV3X2lkOiBcInByZXZpZXctdG9rZW5cIixcbiAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMi0wMVQxMDowMDowMFpcIixcbiAgICAgIHNlZ21lbnRfbmFtZTogXCJGcmVxdWVudCBndWVzdHNcIixcbiAgICB9LFxuICAgIGlucHV0LFxuICAgIHt9LFxuICAgIGNvbnRleHQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24/LnByb3Bvc2FsLCB7XG4gICAgb3BlcmF0aW9uOiBcInByZXBhcmVfdGFyZ2V0ZWRfY2FtcGFpZ25fZHJhZnRcIixcbiAgICAuLi5pbnB1dCxcbiAgICBzZWdtZW50X25hbWU6IFwiRnJlcXVlbnQgZ3Vlc3RzXCIsXG4gICAgYXVkaWVuY2Vfc2NvcGU6IFwic2VsZWN0ZWRfc2VnbWVudFwiLFxuICAgIHN0YXR1c19hZnRlcl9zYXZlOiBcImRyYWZ0XCIsXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImZpbmFuY2lhbCByZWNvbmNpbGlhdGlvbiBpcyBib3VuZGVkIGFuZCBwcm9qZWN0cyBhZ2dyZWdhdGVzIG9ubHlcIiwgKCkgPT4ge1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFxuICAgIFwiZ2V0X2ZpbmFuY2lhbF9yZWNvbmNpbGlhdGlvblwiLFxuICApO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwicGF5bWVudHMucmVhZFwiLFxuICAgIFwicmVhZF9vbmx5XCIsXG4gICAgXCJhZG1pbl9hc3Npc3RhbnRfZmluYW5jaWFsX3JlY29uY2lsaWF0aW9uXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2FwYWJpbGl0eS5hcmdzKHtcbiAgICAgIGZyb206IFwiMjAyNi0wMS0wMVwiLFxuICAgICAgdW50aWw6IFwiMjAyNi0wMS0zMVwiLFxuICAgICAgYnJhbmNoX2lkOiBcImJyYW5jaFwiLFxuICAgIH0pLFxuICAgIHtcbiAgICAgIHBfZnJvbTogXCIyMDI2LTAxLTAxXCIsXG4gICAgICBwX3VudGlsOiBcIjIwMjYtMDEtMzFcIixcbiAgICAgIHBfYnJhbmNoX2lkOiBcImJyYW5jaFwiLFxuICAgIH0sXG4gICk7XG4gIGNvbnN0IHJlc3VsdCA9IGNhcGFiaWxpdHkubm9ybWFsaXplUmVzdWx0Py4oe1xuICAgIGZyb206IFwiMjAyNi0wMS0wMVwiLFxuICAgIHVudGlsOiBcIjIwMjYtMDEtMzFcIixcbiAgICBvcmRlcnM6IHtcbiAgICAgIHBhaWRfY291bnQ6IDMsXG4gICAgICBwYWlkX3RvdGFsOiAxNTAsXG4gICAgICBtaXNzaW5nX2ludm9pY2VfY291bnQ6IDEsXG4gICAgICBtaXNzaW5nX2ludm9pY2Vfb3JkZXJfaWRzOiBbXCJzZWNyZXRcIl0sXG4gICAgfSxcbiAgICBpbnZvaWNlX2RvY3VtZW50czogeyBub3RfcmVhZHlfY291bnQ6IDIsIGZhaWxlZF9jb3VudDogMSB9LFxuICAgIGR1cGxpY2F0ZV9pbnZvaWNlX29yZGVyX2NvdW50OiA0LFxuICAgIHBheW1lbnRfaW52b2ljZV9taXNtYXRjaF9jb3VudDogNSxcbiAgICByZWZ1bmRzOiB7IGNvbmZpcm1lZF9hbW91bnQ6IDEyLCBwZW5kaW5nX2NvdW50OiAyIH0sXG4gICAgbmV0X3NhbGVzOiB7IG5ldF90YXhhYmxlX3NhbGVzOiAxMDAsIG5ldF92YXQ6IDE1IH0sXG4gICAgcGF5bWVudF9pbnZvaWNlX21pc21hdGNoZXM6IFt7IG9yZGVyX2lkOiBcInNlY3JldFwiIH1dLFxuICB9KSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5wYWlkX2NvdW50LCAzKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5wYXltZW50X2ludm9pY2VfbWlzbWF0Y2hfY291bnQsIDUpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0Lm5ldF90YXhhYmxlX3NhbGVzLCAxMDApO1xuICBhc3NlcnRFcXVhbHMoXCJwYXltZW50X2ludm9pY2VfbWlzbWF0Y2hlc1wiIGluIHJlc3VsdCwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoXCJtaXNzaW5nX2ludm9pY2Vfb3JkZXJfaWRzXCIgaW4gcmVzdWx0LCBmYWxzZSk7XG4gIGNvbnN0IGNhcmQgPSBidWlsZEFnZW50UmVzdWx0Q2FyZChcImdldF9maW5hbmNpYWxfcmVjb25jaWxpYXRpb25cIiwgcmVzdWx0KTtcbiAgYXNzZXJ0RXF1YWxzKGNhcmQ/LmNvbXBvbmVudCwgXCJtZXRyaWNzXCIpO1xufSk7XG5cbkRlbm8udGVzdChcIm5vdGlmaWNhdGlvbiBtZXRyaWNzIHVzZSBhZ2dyZWdhdGUgZmllbGRzIGJlaGluZCBub3RpZmljYXRpb25zLnJlYWRcIiwgKCkgPT4ge1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwiZ2V0X25vdGlmaWNhdGlvbl9tZXRyaWNzXCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwibm90aWZpY2F0aW9ucy5yZWFkXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX25vdGlmaWNhdGlvbl9tZXRyaWNzXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHt9KSwge30pO1xuICBjb25zdCByZXN1bHQgPSBjYXBhYmlsaXR5Lm5vcm1hbGl6ZVJlc3VsdD8uKHtcbiAgICB0b3RhbDogMTUsXG4gICAgdW5yZWFkOiA0LFxuICAgIGJ5X3R5cGU6IHsgcHJvbW86IDMsIHN5c3RlbTogNSB9LFxuICAgIHB1c2g6IHsgc2VudDogOTAsIGZhaWxlZDogMTAgfSxcbiAgICBwdXNoX3N1Y2Nlc3NfcmF0ZTogOTAsXG4gICAgY3VzdG9tZXJfaWQ6IFwicHJpdmF0ZVwiLFxuICAgIG5vdGlmaWNhdGlvbl90ZXh0OiBcInByaXZhdGVcIixcbiAgfSkgYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj47XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudG90YWwsIDE1KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC51bnJlYWQsIDQpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnByb21vLCAzKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zeXN0ZW0sIDUpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnB1c2hfc2VudF8zMGQsIDkwKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5wdXNoX2ZhaWxlZF8zMGQsIDEwKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5wdXNoX3N1Y2Nlc3NfcmF0ZSwgOTApO1xuICBhc3NlcnRFcXVhbHMoXCJjdXN0b21lcl9pZFwiIGluIHJlc3VsdCwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoXCJub3RpZmljYXRpb25fdGV4dFwiIGluIHJlc3VsdCwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoYnVpbGRBZ2VudFJlc3VsdENhcmQoXCJnZXRfbm90aWZpY2F0aW9uX21ldHJpY3NcIiwgcmVzdWx0KSwge1xuICAgIHRvb2w6IFwiZ2V0X25vdGlmaWNhdGlvbl9tZXRyaWNzXCIsXG4gICAgY29tcG9uZW50OiBcIm1ldHJpY3NcIixcbiAgICBkYXRhOiB7XG4gICAgICBtZXRyaWNzOiByZXN1bHQsXG4gICAgICByb3dzOiBbXSxcbiAgICB9LFxuICB9KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJkZWxpdmVyeSB6b25lIHVwZGF0ZXMgYXJlIGJvdW5kIHRvIGEgY29tcGxldGUgc2NvcGVkIHNlYXJjaFwiLCAoKSA9PiB7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXG4gICAgXCJwcmVwYXJlX2RlbGl2ZXJ5X3pvbmVfdXBkYXRlXCIsXG4gICk7XG4gIGFzc2VydChjYXBhYmlsaXR5KTtcbiAgYXNzZXJ0RXF1YWxzKFtjYXBhYmlsaXR5LnBlcm1pc3Npb24sIGNhcGFiaWxpdHkucmlzaywgY2FwYWJpbGl0eS5ycGNdLCBbXG4gICAgXCJzZXR0aW5ncy53cml0ZVwiLFxuICAgIFwid3JpdGVfcHJldmlld1wiLFxuICAgIFwiYWRtaW5fYXNzaXN0YW50X3ByZXBhcmVfZGVsaXZlcnlfem9uZV91cGRhdGVcIixcbiAgXSk7XG4gIGNvbnN0IHpvbmVJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAyXCI7XG4gIGNvbnN0IGJyYW5jaElkID0gXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIjtcbiAgY29uc3QgY29udGV4dCA9IHtcbiAgICBkZWxpdmVyeV96b25lX3NlYXJjaDoge1xuICAgICAgdG90YWw6IDEsXG4gICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgem9uZXM6IFt7IGlkOiB6b25lSWQsIGJyYW5jaF9pZHM6IFticmFuY2hJZF0gfV0sXG4gICAgfSxcbiAgfTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGNhcGFiaWxpdHkuYmVmb3JlRXhlY3V0ZT8uKHtcbiAgICAgIHpvbmVfaWQ6IHpvbmVJZCxcbiAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICBjaGFuZ2VzOiB7IGRlbGl2ZXJ5X2ZlZTogMTIgfSxcbiAgICB9LCBjb250ZXh0KSxcbiAgICB1bmRlZmluZWQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBjYXBhYmlsaXR5LmJlZm9yZUV4ZWN1dGU/Lih7XG4gICAgICB6b25lX2lkOiB6b25lSWQsXG4gICAgICBicmFuY2hfaWQ6IFwiMzIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAxXCIsXG4gICAgICBjaGFuZ2VzOiB7IGRlbGl2ZXJ5X2ZlZTogMTIgfSxcbiAgICB9LCBjb250ZXh0KSxcbiAgICBcImRlbGl2ZXJ5X3pvbmVfYnJhbmNoX211c3RfYmVfcmVzb2x2ZWRfZnJvbV9zZWFyY2hcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGNhcGFiaWxpdHkuYXJncyh7XG4gICAgICB6b25lX2lkOiB6b25lSWQsXG4gICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgICAgY2hhbmdlczogeyBkZWxpdmVyeV9mZWU6IDEyIH0sXG4gICAgfSksXG4gICAge1xuICAgICAgcF96b25lX2lkOiB6b25lSWQsXG4gICAgICBwX2JyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICBwX2NoYW5nZXM6IHsgZGVsaXZlcnlfZmVlOiAxMiB9LFxuICAgIH0sXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiZGVsaXZlcnkgem9uZSBzZWFyY2ggaXMgcGVybWlzc2lvbmVkIGFuZCBzdHJpcHMgZ2VvbWV0cnlcIiwgKCkgPT4ge1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwic2VhcmNoX2RlbGl2ZXJ5X3pvbmVzXCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwic2V0dGluZ3Mud3JpdGVcIixcbiAgICBcInJlYWRfb25seVwiLFxuICAgIFwiYWRtaW5fYXNzaXN0YW50X2RlbGl2ZXJ5X3pvbmVfZGlyZWN0b3J5XCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHsgcXVlcnk6IFwiQWlycG9ydFwiLCBicmFuY2hfaWQ6IFwiYnJhbmNoLTFcIiB9KSwge1xuICAgIHBfc2VhcmNoOiBcIkFpcnBvcnRcIixcbiAgICBwX2JyYW5jaF9pZDogXCJicmFuY2gtMVwiLFxuICAgIHBfbGltaXQ6IDMwLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGNhcGFiaWxpdHkubm9ybWFsaXplUmVzdWx0Py4oe1xuICAgICAgdG90YWw6IDEsXG4gICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgem9uZXM6IFt7XG4gICAgICAgIGlkOiBcInpvbmUtMVwiLFxuICAgICAgICBuYW1lX2VuOiBcIkFpcnBvcnRcIixcbiAgICAgICAgcG9seWdvbjogeyBzZWNyZXQ6IHRydWUgfSxcbiAgICAgICAgY2VudGVyX2xhdGl0dWRlOiAyNC43LFxuICAgICAgICBicmFuY2hfaWRzOiBbXCJicmFuY2gtMVwiXSxcbiAgICAgICAgYnJhbmNoX25hbWVzOiBbXCJBaXJwb3J0XCJdLFxuICAgICAgfV0sXG4gICAgfSksXG4gICAge1xuICAgICAgem9uZXM6IFt7XG4gICAgICAgIGlkOiBcInpvbmUtMVwiLFxuICAgICAgICBuYW1lX2FyOiBcIlwiLFxuICAgICAgICBuYW1lX2VuOiBcIkFpcnBvcnRcIixcbiAgICAgICAgZGVsaXZlcnlfZmVlOiB1bmRlZmluZWQsXG4gICAgICAgIG1pbl9vcmRlcl9hbW91bnQ6IHVuZGVmaW5lZCxcbiAgICAgICAgZXN0aW1hdGVkX21pbnV0ZXM6IHVuZGVmaW5lZCxcbiAgICAgICAgZmVlX21ldGhvZDogdW5kZWZpbmVkLFxuICAgICAgICBmZWVfcGVyX2ttOiB1bmRlZmluZWQsXG4gICAgICAgIG1heF9kZWxpdmVyeV9mZWU6IHVuZGVmaW5lZCxcbiAgICAgICAgZnJlZV9kZWxpdmVyeV9vdmVyOiB1bmRlZmluZWQsXG4gICAgICAgIGlzX2FjdGl2ZTogZmFsc2UsXG4gICAgICAgIGNvdmVyYWdlX3R5cGU6IHVuZGVmaW5lZCxcbiAgICAgICAgcmFkaXVzX2ttOiB1bmRlZmluZWQsXG4gICAgICAgIGJyYW5jaF9pZHM6IFtcImJyYW5jaC0xXCJdLFxuICAgICAgICBicmFuY2hfbmFtZXM6IFtcIkFpcnBvcnRcIl0sXG4gICAgICB9XSxcbiAgICAgIHRvdGFsOiAxLFxuICAgICAgbGltaXQ6IDEsXG4gICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgYnJhbmNoX2lkOiBudWxsLFxuICAgIH0sXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYWRtaW4gY2FwYWJpbGl0eSBkaXNjb3ZlcnkgaW5jbHVkZXMgZGV0ZXJtaW5pc3RpYyBwcm9kdWN0IHNhbGVzIGFuYWx5c2lzXCIsICgpID0+IHtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnBlcm1pc3Npb24sIFwib3JkZXJzLnJlYWRcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnJpc2ssIFwicmVhZF9vbmx5XCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5ycGMsIFwiYWRtaW5fYXNzaXN0YW50X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LmFyZ3MoeyBsaW1pdDogNyB9KSwge1xuICAgIHBfZnJvbTogbnVsbCxcbiAgICBwX3VudGlsOiBudWxsLFxuICAgIHBfYnJhbmNoX2lkOiBudWxsLFxuICAgIHBfbGltaXQ6IDcsXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImN1c3RvbWVyIG1ldHJpY3MgdXNlIGJyYW5jaC1zY29wZWQgUlBDIGFuZCBleHBvc2UgY29tcGFyaXNvbiBjYXJkIGZpZWxkc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJnZXRfY3VzdG9tZXJfbWV0cmljc1wiKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBhc3NlcnRFcXVhbHMoW2NhcGFiaWxpdHkucGVybWlzc2lvbiwgY2FwYWJpbGl0eS5yaXNrLCBjYXBhYmlsaXR5LnJwY10sIFtcbiAgICBcImN1c3RvbWVycy5yZWFkXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX2Fzc2lzdGFudF9jdXN0b21lcl9tZXRyaWNzXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHsgYnJhbmNoX2lkOiBcImJyYW5jaC0xXCIgfSksIHtcbiAgICBwX2Zyb206IG51bGwsXG4gICAgcF91bnRpbDogbnVsbCxcbiAgICBwX2JyYW5jaF9pZDogXCJicmFuY2gtMVwiLFxuICB9KTtcbiAgY29uc3QgY2FsbCA9IGNyZWF0ZUNhbGxlclJwYyh7XG4gICAgcnBjOiBhc3luYyAobmFtZSwgYXJncykgPT4ge1xuICAgICAgYXNzZXJ0RXF1YWxzKG5hbWUsIFwiYWRtaW5fYXNzaXN0YW50X2N1c3RvbWVyX21ldHJpY3NcIik7XG4gICAgICBhc3NlcnRFcXVhbHMoYXJncy5wX2JyYW5jaF9pZCwgXCJicmFuY2gtMVwiKTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGRhdGE6IHtcbiAgICAgICAgICBhY3RpdmVfY3VzdG9tZXJzOiA4LFxuICAgICAgICAgIHJlcGVhdF9jdXN0b21lcnM6IDMsXG4gICAgICAgICAgb3JkZXJzOiAxNyxcbiAgICAgICAgICBjb21wYXJpc29uX2FjdGl2ZV9jdXN0b21lcnM6IDYsXG4gICAgICAgICAgc3BlbmRfYnlfY3VycmVuY3k6IFt7XG4gICAgICAgICAgICBjdXJyZW5jeV9jb2RlOiBcIlNBUlwiLFxuICAgICAgICAgICAgY3VycmVudF9zcGVuZDogNDI1LFxuICAgICAgICAgICAgY29tcGFyaXNvbl9zcGVuZDogMzEwLFxuICAgICAgICAgIH1dLFxuICAgICAgICAgIHByaXZhdGVfY3VzdG9tZXJfaWRzOiBbXCJvbWl0XCJdLFxuICAgICAgICB9LFxuICAgICAgICBlcnJvcjogbnVsbCxcbiAgICAgIH07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHNhZmVNZXRyaWNzID0gYXdhaXQgY2FsbChjYXBhYmlsaXR5LCB7XG4gICAgYnJhbmNoX2lkOiBcImJyYW5jaC0xXCIsXG4gIH0pIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBhc3NlcnRFcXVhbHMoc2FmZU1ldHJpY3MsIHtcbiAgICBhY3RpdmVfY3VzdG9tZXJzOiA4LFxuICAgIHJlcGVhdF9jdXN0b21lcnM6IDMsXG4gICAgb3JkZXJzOiAxNyxcbiAgICBjb21wYXJpc29uX2FjdGl2ZV9jdXN0b21lcnM6IDYsXG4gICAgc3BlbmRfYnlfY3VycmVuY3k6IFt7XG4gICAgICBjdXJyZW5jeV9jb2RlOiBcIlNBUlwiLFxuICAgICAgY3VycmVudF9zcGVuZDogNDI1LFxuICAgICAgY29tcGFyaXNvbl9zcGVuZDogMzEwLFxuICAgIH1dLFxuICB9KTtcbiAgY29uc3QgY2FyZCA9IGJ1aWxkQWdlbnRSZXN1bHRDYXJkKFwiZ2V0X2N1c3RvbWVyX21ldHJpY3NcIiwge1xuICAgIC4uLnNhZmVNZXRyaWNzLFxuICAgIHNlY3JldDogXCJvbWl0XCIsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FyZD8uZGF0YS5tZXRyaWNzLCB7XG4gICAgYWN0aXZlX2N1c3RvbWVyczogOCxcbiAgICByZXBlYXRfY3VzdG9tZXJzOiAzLFxuICAgIG9yZGVyczogMTcsXG4gICAgY29tcGFyaXNvbl9hY3RpdmVfY3VzdG9tZXJzOiA2LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGNhcmQ/LmRhdGEucm93cywgW3tcbiAgICBjdXJyZW5jeV9jb2RlOiBcIlNBUlwiLFxuICAgIGN1cnJlbnRfc3BlbmQ6IDQyNSxcbiAgICBjb21wYXJpc29uX3NwZW5kOiAzMTAsXG4gIH1dKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJsb3lhbHR5IG92ZXJ2aWV3IHVzZXMgdGhlIGV4aXN0aW5nIHBlcm1pc3Npb24tY2hlY2tlZCBhZ2dyZWdhdGUgUlBDXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcImdldF9sb3lhbHR5X292ZXJ2aWV3XCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwibG95YWx0eS5yZWFkXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX2xveWFsdHlfb3ZlcnZpZXdcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LmFyZ3Moe30pLCB7fSk7XG4gIGNvbnN0IGNhbGwgPSBjcmVhdGVDYWxsZXJScGMoe1xuICAgIHJwYzogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGRhdGE6IHtcbiAgICAgICAgbWV0cmljczoge1xuICAgICAgICAgIG1lbWJlcnM6IDEyMCxcbiAgICAgICAgICBwb2ludHNfb3V0c3RhbmRpbmc6IDkwMDAsXG4gICAgICAgICAgYWN0aXZlX3Jld2FyZHM6IDQsXG4gICAgICAgICAgdHJhbnNhY3Rpb25zOiA4MCxcbiAgICAgICAgICBwcml2YXRlX21lbWJlcnM6IFtcIm9taXRcIl0sXG4gICAgICAgIH0sXG4gICAgICAgIHJ1bGU6IHsgaXNfY3VycmVudDogdHJ1ZSwgc2VjcmV0OiBcIm9taXRcIiB9LFxuICAgICAgICBwcml2YXRlX2RhdGE6IFwib21pdFwiLFxuICAgICAgfSxcbiAgICAgIGVycm9yOiBudWxsLFxuICAgIH0pLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGF3YWl0IGNhbGwoY2FwYWJpbGl0eSwge30pLCB7XG4gICAgbWVtYmVyczogMTIwLFxuICAgIHBvaW50c19vdXRzdGFuZGluZzogOTAwMCxcbiAgICBhY3RpdmVfcmV3YXJkczogNCxcbiAgICB0cmFuc2FjdGlvbnM6IDgwLFxuICAgIHJ1bGVfYWN0aXZlOiB0cnVlLFxuICB9KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhYmFuZG9uZWQgY2FydCBtZXRyaWNzIHJldHVybiBhZ2dyZWdhdGUgY291bnRzIHdpdGhvdXQgY3VzdG9tZXIgZGF0YVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXG4gICAgXCJnZXRfYWJhbmRvbmVkX2NhcnRfbWV0cmljc1wiLFxuICApO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJwYywgY2FwYWJpbGl0eS5hcmdzKHt9KV0sIFtcbiAgICBcIm9yZGVycy5yZWFkXCIsXG4gICAgXCJhZG1pbl9hc3Npc3RhbnRfYWJhbmRvbmVkX2NhcnRfbWV0cmljc1wiLFxuICAgIHsgcF9taW5fYWdlX2hvdXJzOiAyNCB9LFxuICBdKTtcbiAgbGV0IGFyZ3M6IFJlY29yZDxzdHJpbmcsIHVua25vd24+IHwgdW5kZWZpbmVkO1xuICBjb25zdCBjYWxsID0gY3JlYXRlQ2FsbGVyUnBjKHtcbiAgICBycGM6IGFzeW5jIChfbmFtZSwgcmVjZWl2ZWQpID0+IHtcbiAgICAgIGFyZ3MgPSByZWNlaXZlZDtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGRhdGE6IHtcbiAgICAgICAgICBlbGlnaWJsZV9jYXJ0czogOSxcbiAgICAgICAgICBzdGFsZV9jYXJ0czogNCxcbiAgICAgICAgICBtaW5fYWdlX2hvdXJzOiA0OCxcbiAgICAgICAgICBicmFuY2hlczogW3tcbiAgICAgICAgICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgICAgICAgICAgZWxpZ2libGVfY2FydHM6IDksXG4gICAgICAgICAgICBzdGFsZV9jYXJ0czogNCxcbiAgICAgICAgICAgIGN1c3RvbWVyX2VtYWlsOiBcIm9taXRcIixcbiAgICAgICAgICB9XSxcbiAgICAgICAgICBjdXN0b21lcl9pZHM6IFtcIm9taXRcIl0sXG4gICAgICAgIH0sXG4gICAgICAgIGVycm9yOiBudWxsLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgY2FsbChjYXBhYmlsaXR5LCB7IG1pbl9hZ2VfaG91cnM6IDQ4IH0pIGFzIFJlY29yZDxcbiAgICBzdHJpbmcsXG4gICAgdW5rbm93blxuICA+O1xuICBhc3NlcnRFcXVhbHMoYXJncywgeyBwX21pbl9hZ2VfaG91cnM6IDQ4IH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7XG4gICAgZWxpZ2libGVfY2FydHM6IDksXG4gICAgc3RhbGVfY2FydHM6IDQsXG4gICAgbWluX2FnZV9ob3VyczogNDgsXG4gICAgYnJhbmNoZXM6IFt7IGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLCBlbGlnaWJsZV9jYXJ0czogOSwgc3RhbGVfY2FydHM6IDQgfV0sXG4gIH0pO1xuICBjb25zdCBjYXJkID0gYnVpbGRBZ2VudFJlc3VsdENhcmQoY2FwYWJpbGl0eS5uYW1lLCByZXN1bHQpO1xuICBhc3NlcnRFcXVhbHMoY2FyZD8uZGF0YS5tZXRyaWNzLCB7XG4gICAgZWxpZ2libGVfY2FydHM6IDksXG4gICAgc3RhbGVfY2FydHM6IDQsXG4gICAgbWluX2FnZV9ob3VyczogNDgsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FyZD8uZGF0YS5yb3dzLCBbe1xuICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgIGVsaWdpYmxlX2NhcnRzOiA5LFxuICAgIHN0YWxlX2NhcnRzOiA0LFxuICB9XSk7XG59KTtcblxuRGVuby50ZXN0KFwic3Vic2NyaXB0aW9uIG1ldHJpY3MgcmVxdWlyZSBtYW5hZ2VtZW50IHBlcm1pc3Npb24gYW5kIHN0cmlwIHJlY29yZCBmaWVsZHNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwiZ2V0X3N1YnNjcmlwdGlvbl9tZXRyaWNzXCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwic3Vic2NyaXB0aW9ucy5tYW5hZ2VcIixcbiAgICBcInJlYWRfb25seVwiLFxuICAgIFwiYWRtaW5fYXNzaXN0YW50X3N1YnNjcmlwdGlvbl9tZXRyaWNzXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHt9KSwge30pO1xuICBjb25zdCBjYWxsID0gY3JlYXRlQ2FsbGVyUnBjKHtcbiAgICBycGM6IGFzeW5jIChuYW1lLCBhcmdzKSA9PiB7XG4gICAgICBhc3NlcnRFcXVhbHMobmFtZSwgXCJhZG1pbl9hc3Npc3RhbnRfc3Vic2NyaXB0aW9uX21ldHJpY3NcIik7XG4gICAgICBhc3NlcnRFcXVhbHMoYXJncywge30pO1xuICAgICAgcmV0dXJuIHtcbiAgICAgICAgZGF0YToge1xuICAgICAgICAgIHRvdGFsOiA0MCxcbiAgICAgICAgICBhY3RpdmU6IDI0LFxuICAgICAgICAgIGV4cGlyaW5nXzMwX2RheXM6IDUsXG4gICAgICAgICAgdW51c2VkX2N1cHNfYWN0aXZlOiAxNjAsXG4gICAgICAgICAgY3VzdG9tZXJzOiBbeyBlbWFpbDogXCJvbWl0XCIgfV0sXG4gICAgICAgICAgcGF5bWVudF9yZWZlcmVuY2U6IFwib21pdFwiLFxuICAgICAgICB9LFxuICAgICAgICBlcnJvcjogbnVsbCxcbiAgICAgIH07XG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGNhbGwoY2FwYWJpbGl0eSwge30pIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7XG4gICAgdG90YWw6IDQwLFxuICAgIGFjdGl2ZTogMjQsXG4gICAgZXhwaXJpbmdfMzBfZGF5czogNSxcbiAgICB1bnVzZWRfY3Vwc19hY3RpdmU6IDE2MCxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBidWlsZEFnZW50UmVzdWx0Q2FyZChjYXBhYmlsaXR5Lm5hbWUsIHJlc3VsdCk/LmRhdGEubWV0cmljcyxcbiAgICByZXN1bHQsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiY291cG9uIGRyYWZ0IGNhcGFiaWxpdGllcyBib3VuZCBkaXJlY3RvcnkgZGF0YSBhbmQgcmVqZWN0IHVuc2FmZSBwcmV2aWV3c1wiLCAoKSA9PiB7XG4gIGNvbnN0IGxpc3QgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJsaXN0X2NvdXBvbnNfZm9yX2RyYWZ0XCIpO1xuICBjb25zdCBwcmVwYXJlID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwicHJlcGFyZV9jb3Vwb25fY3JlYXRpb25cIik7XG4gIGFzc2VydChsaXN0ICYmIHByZXBhcmUpO1xuICBhc3NlcnRFcXVhbHMoW2xpc3QucGVybWlzc2lvbiwgbGlzdC5yaXNrLCBsaXN0LnJwY10sIFtcbiAgICBcInNldHRpbmdzLndyaXRlXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX2NvdXBvbnNcIixcbiAgXSk7XG4gIGNvbnN0IG5vcm1hbGl6ZWQgPSBsaXN0Lm5vcm1hbGl6ZVJlc3VsdCEoXG4gICAgQXJyYXkuZnJvbSh7IGxlbmd0aDogMjAxIH0sIChfLCBpKSA9PiAoe1xuICAgICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCIsXG4gICAgICBjb2RlOiBgQ09ERSR7aX1gLFxuICAgICAgdGl0bGVfYXI6IFwi2LnZhtmI2KfZhlwiLFxuICAgICAgdGl0bGVfZW46IFwiVGl0bGVcIixcbiAgICAgIGlzX2FjdGl2ZTogZmFsc2UsXG4gICAgICByZWNpcGllbnRzOiBbXCJtdXN0IG5vdCByZWFjaCB0aGUgbW9kZWxcIl0sXG4gICAgfSkpLFxuICApIGFzIFJlY29yZDxzdHJpbmcsIHVua25vd24+O1xuICBhc3NlcnRFcXVhbHMobm9ybWFsaXplZC5jb21wbGV0ZSwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMobm9ybWFsaXplZC50cnVuY2F0ZWQsIHRydWUpO1xuICBhc3NlcnRFcXVhbHMoKG5vcm1hbGl6ZWQucm93cyBhcyB1bmtub3duW10pLmxlbmd0aCwgMjAwKTtcbiAgYXNzZXJ0RXF1YWxzKChub3JtYWxpemVkLnJvd3MgYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj5bXSlbMF0sIHtcbiAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICBjb2RlOiBcIkNPREUwXCIsXG4gICAgdGl0bGVfYXI6IFwi2LnZhtmI2KfZhlwiLFxuICAgIHRpdGxlX2VuOiBcIlRpdGxlXCIsXG4gICAgaXNfYWN0aXZlOiBmYWxzZSxcbiAgICB1c2FnZV9saW1pdDogbnVsbCxcbiAgICByZWRlbXB0aW9uc19jb3VudDogMCxcbiAgICBlbmRzX2F0OiBudWxsLFxuICB9KTtcblxuICBjb25zdCBpbnB1dCA9IHtcbiAgICBjb2RlOiBcIldFTENPTUUxMFwiLFxuICAgIHRpdGxlX2FyOiBcItiu2LXZhSDYqtix2K3Zitio2YpcIixcbiAgICB0aXRsZV9lbjogXCJXZWxjb21lIGRpc2NvdW50XCIsXG4gICAgZGlzY291bnRfdHlwZTogXCJwZXJjZW50YWdlXCIsXG4gICAgZGlzY291bnRfdmFsdWU6IDEwLFxuICB9O1xuICBjb25zdCBjb21wbGV0ZUVtcHR5ID0gbGlzdC5ub3JtYWxpemVSZXN1bHQhKFtdKSBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByZXBhcmUuYmVmb3JlRXhlY3V0ZT8uKGlucHV0LCB7XG4gICAgICBjb3Vwb25fZGlyZWN0b3J5OiBjb21wbGV0ZUVtcHR5LFxuICAgIH0pLFxuICAgIHVuZGVmaW5lZCxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByZXBhcmUuYmVmb3JlRXhlY3V0ZT8uKGlucHV0LCB7XG4gICAgICBjb3Vwb25fZGlyZWN0b3J5OiBsaXN0Lm5vcm1hbGl6ZVJlc3VsdCEoW3sgY29kZTogXCJ3ZWxjb21lMTBcIiB9XSksXG4gICAgfSksXG4gICAgXCJkdXBsaWNhdGVfY291cG9uX2NvZGVcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByZXBhcmUuYmVmb3JlRXhlY3V0ZT8uKHsgLi4uaW5wdXQsIGRpc2NvdW50X3ZhbHVlOiAxMDEgfSwge1xuICAgICAgY291cG9uX2RpcmVjdG9yeTogY29tcGxldGVFbXB0eSxcbiAgICB9KSxcbiAgICBcInBlcmNlbnRhZ2VfZGlzY291bnRfZXhjZWVkc18xMDBcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHByZXBhcmUuYmVmb3JlRXhlY3V0ZT8uKGlucHV0LCB7XG4gICAgICBjb3Vwb25fZGlyZWN0b3J5OiBub3JtYWxpemVkLFxuICAgIH0pLFxuICAgIFwiY291cG9uX2RpcmVjdG9yeV90cnVuY2F0ZWRfcmV2aWV3X21hbnVhbGx5XCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhwcmVwYXJlLmFyZ3MoaW5wdXQpLCB7XG4gICAgcF9jb3Vwb246IHtcbiAgICAgIGNvZGU6IFwiV0VMQ09NRTEwXCIsXG4gICAgICB0aXRsZV9hcjogXCLYrti12YUg2KrYsdit2YrYqNmKXCIsXG4gICAgICB0aXRsZV9lbjogXCJXZWxjb21lIGRpc2NvdW50XCIsXG4gICAgICBkZXNjcmlwdGlvbl9hcjogbnVsbCxcbiAgICAgIGRlc2NyaXB0aW9uX2VuOiBudWxsLFxuICAgICAgZGlzY291bnRfdHlwZTogXCJwZXJjZW50YWdlXCIsXG4gICAgICBkaXNjb3VudF92YWx1ZTogMTAsXG4gICAgICBtYXhfZGlzY291bnQ6IG51bGwsXG4gICAgICBtaW5fb3JkZXJfYW1vdW50OiAwLFxuICAgICAgYXBwbGllc190bzogXCJhbGxcIixcbiAgICAgIGNhdGVnb3J5X2lkczogW10sXG4gICAgICBwcm9kdWN0X2lkczogW10sXG4gICAgICB1c2FnZV9saW1pdDogbnVsbCxcbiAgICAgIHBlcl91c2VyX2xpbWl0OiAxLFxuICAgICAgc3RhcnRzX2F0OiBudWxsLFxuICAgICAgZW5kc19hdDogbnVsbCxcbiAgICAgIGlzX2FjdGl2ZTogZmFsc2UsXG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IHplcm9EaXNjb3VudCA9IHBhcnNlVG9vbEFyZ3VtZW50cyhcbiAgICBKU09OLnN0cmluZ2lmeSh7IC4uLmlucHV0LCBkaXNjb3VudF92YWx1ZTogMCB9KSxcbiAgICBwcmVwYXJlLm5hbWUsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwcmVwYXJlLmJlZm9yZUV4ZWN1dGU/Lih6ZXJvRGlzY291bnQsIHtcbiAgICAgIGNvdXBvbl9kaXJlY3Rvcnk6IGNvbXBsZXRlRW1wdHksXG4gICAgfSksXG4gICAgXCJpbnZhbGlkX2NvdXBvbl9kaXNjb3VudFwiLFxuICApO1xuICBjb25zdCBhY3RpdmF0aW9uID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFxuICAgIFwicHJlcGFyZV9jb3Vwb25fYWN0aXZhdGlvblwiLFxuICApO1xuICBhc3NlcnQoYWN0aXZhdGlvbik7XG4gIGNvbnN0IGNvdXBvbklkID0gXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIjtcbiAgY29uc3QgY291cG9uQ29udGV4dCA9IHtcbiAgICBjb3Vwb25fZGlyZWN0b3J5OiBsaXN0Lm5vcm1hbGl6ZVJlc3VsdCEoW3tcbiAgICAgIGlkOiBjb3Vwb25JZCxcbiAgICAgIGNvZGU6IFwiV0VMQ09NRTEwXCIsXG4gICAgICBpc19hY3RpdmU6IGZhbHNlLFxuICAgICAgdXNhZ2VfbGltaXQ6IDIwLFxuICAgICAgcmVkZW1wdGlvbnNfY291bnQ6IDQsXG4gICAgICBlbmRzX2F0OiBudWxsLFxuICAgIH1dKSxcbiAgfTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGFjdGl2YXRpb24uYmVmb3JlRXhlY3V0ZT8uKFxuICAgICAgeyBjb3Vwb25faWQ6IGNvdXBvbklkLCBhY3RpdmU6IHRydWUgfSxcbiAgICAgIGNvdXBvbkNvbnRleHQsXG4gICAgKSxcbiAgICB1bmRlZmluZWQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhhY3RpdmF0aW9uLmFyZ3MoeyBjb3Vwb25faWQ6IGNvdXBvbklkLCBhY3RpdmU6IHRydWUgfSksIHtcbiAgICBwX2NvdXBvbl9pZDogY291cG9uSWQsXG4gICAgcF9hY3RpdmU6IHRydWUsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgYWN0aXZhdGlvbi5iZWZvcmVFeGVjdXRlPy4oXG4gICAgICB7IGNvdXBvbl9pZDogY291cG9uSWQsIGFjdGl2ZTogZmFsc2UgfSxcbiAgICAgIGNvdXBvbkNvbnRleHQsXG4gICAgKSxcbiAgICBcImNvdXBvbl9hbHJlYWR5X2luX3JlcXVlc3RlZF9zdGF0ZVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgYWN0aXZhdGlvbi5iZWZvcmVFeGVjdXRlPy4oeyBjb3Vwb25faWQ6IGNvdXBvbklkLCBhY3RpdmU6IHRydWUgfSwge1xuICAgICAgY291cG9uX2RpcmVjdG9yeTogbGlzdC5ub3JtYWxpemVSZXN1bHQhKFt7XG4gICAgICAgIGlkOiBjb3Vwb25JZCxcbiAgICAgICAgY29kZTogXCJXRUxDT01FMTBcIixcbiAgICAgICAgaXNfYWN0aXZlOiBmYWxzZSxcbiAgICAgICAgdXNhZ2VfbGltaXQ6IDUsXG4gICAgICAgIHJlZGVtcHRpb25zX2NvdW50OiA1LFxuICAgICAgfV0pLFxuICAgIH0pLFxuICAgIFwiZXhoYXVzdGVkX2NvdXBvbl9jYW5ub3RfYmVfYWN0aXZhdGVkXCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwiYWdlbnQgcHJlcGFyZXMgb25seSBhIGR1cGxpY2F0ZS1jaGVja2VkIGluYWN0aXZlIGNvdXBvbiBkcmFmdFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhc2tzID0gMDtcbiAgY29uc3QgaW5wdXQgPSB7XG4gICAgY29kZTogXCJXRUxDT01FMTBcIixcbiAgICB0aXRsZV9hcjogXCLYrti12YUg2KrYsdit2YrYqNmKXCIsXG4gICAgdGl0bGVfZW46IFwiV2VsY29tZSBkaXNjb3VudFwiLFxuICAgIGRpc2NvdW50X3R5cGU6IFwicGVyY2VudGFnZVwiLFxuICAgIGRpc2NvdW50X3ZhbHVlOiAxMCxcbiAgfTtcbiAgbGV0IHByZXZpZXdBcmdzOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB8IHVuZGVmaW5lZDtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiQ3JlYXRlIGEgd2VsY29tZSBjb3Vwb25cIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+XG4gICAgICArK2Fza3MgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJsaXN0XCIsXG4gICAgICAgICAgICBuYW1lOiBcImxpc3RfY291cG9uc19mb3JfZHJhZnRcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogXCJ7fVwiLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDoge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwicHJldmlld1wiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX2NvdXBvbl9jcmVhdGlvblwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeShpbnB1dCksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGFyZ3MpID0+IHtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwibGlzdF9jb3Vwb25zX2Zvcl9kcmFmdFwiKSByZXR1cm4gW3sgY29kZTogXCJFWElTVElOR1wiIH1dO1xuICAgICAgcHJldmlld0FyZ3MgPSB0b29sLmFyZ3MoYXJncyk7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBwcmV2aWV3X2lkOiBcImNvdXBvbi1wcmV2aWV3XCIsXG4gICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMS0zMFQxMjowMDowMFpcIixcbiAgICAgIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwcmV2aWV3QXJncz8ucF9jb3Vwb24gJiZcbiAgICAgIChwcmV2aWV3QXJncy5wX2NvdXBvbiBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPikuaXNfYWN0aXZlLFxuICAgIGZhbHNlLFxuICApO1xuICBjb25zdCBwZW5kaW5nID0gcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb24gYXMgUmVjb3JkPHN0cmluZywgdW5rbm93bj47XG4gIGFzc2VydEVxdWFscyhcbiAgICAocGVuZGluZy5wcm9wb3NhbCBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPikub3BlcmF0aW9uLFxuICAgIFwicHJlcGFyZV9jb3Vwb25fY3JlYXRpb25cIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZSwgW1xuICAgIHsgdG9vbDogXCJsaXN0X2NvdXBvbnNfZm9yX2RyYWZ0XCIsIG9rOiB0cnVlIH0sXG4gICAgeyB0b29sOiBcInByZXBhcmVfY291cG9uX2NyZWF0aW9uXCIsIG9rOiB0cnVlIH0sXG4gIF0pO1xufSk7XG5cbkRlbm8udGVzdChcImR1cGxpY2F0ZSBjb3Vwb24gY29kZSBpcyBibG9ja2VkIGJlZm9yZSB0aGUgcHJldmlldyBSUENcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBwcmV2aWV3Q2FsbGVkID0gZmFsc2U7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNyZWF0ZSBhIHdlbGNvbWUgY291cG9uXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PiB7XG4gICAgICBhc2tzKys7XG4gICAgICBpZiAoYXNrcyA9PT0gMSkge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwibGlzdFwiLFxuICAgICAgICAgICAgbmFtZTogXCJsaXN0X2NvdXBvbnNfZm9yX2RyYWZ0XCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IFwie31cIixcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmIChhc2tzID09PSAyKSB7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJwcmV2aWV3XCIsXG4gICAgICAgICAgICBuYW1lOiBcInByZXBhcmVfY291cG9uX2NyZWF0aW9uXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICAgICAgY29kZTogXCJXRUxDT01FMTBcIixcbiAgICAgICAgICAgICAgdGl0bGVfYXI6IFwi2K7YtdmFINiq2LHYrdmK2KjZilwiLFxuICAgICAgICAgICAgICB0aXRsZV9lbjogXCJXZWxjb21lIGRpc2NvdW50XCIsXG4gICAgICAgICAgICAgIGRpc2NvdW50X3R5cGU6IFwicGVyY2VudGFnZVwiLFxuICAgICAgICAgICAgICBkaXNjb3VudF92YWx1ZTogMTAsXG4gICAgICAgICAgICB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIHJldHVybiB7IHRleHQ6IFwiVGhhdCBjb3Vwb24gY29kZSBhbHJlYWR5IGV4aXN0cy5cIiB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wpID0+IHtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwicHJlcGFyZV9jb3Vwb25fY3JlYXRpb25cIikgcHJldmlld0NhbGxlZCA9IHRydWU7XG4gICAgICByZXR1cm4gW3sgY29kZTogXCJXRUxDT01FMTBcIiB9XTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHByZXZpZXdDYWxsZWQsIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZSwgW1xuICAgIHsgdG9vbDogXCJsaXN0X2NvdXBvbnNfZm9yX2RyYWZ0XCIsIG9rOiB0cnVlIH0sXG4gICAgeyB0b29sOiBcInByZXBhcmVfY291cG9uX2NyZWF0aW9uXCIsIG9rOiBmYWxzZSB9LFxuICBdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJjb3Vwb24gYWN0aXZhdGlvbiBpcyBwcmV2aWV3ZWQgb25seSBmb3IgYW4gYXV0aG9yaXplZCBkaXJlY3RvcnkgcmVjb3JkXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgY291cG9uSWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBhY3RpdmF0aW9uQXJnczogUmVjb3JkPHN0cmluZywgdW5rbm93bj4gfCB1bmRlZmluZWQ7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkFjdGl2YXRlIFdFTENPTUUxMFwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT5cbiAgICAgICsrYXNrcyA9PT0gMVxuICAgICAgICA/IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcImxpc3RcIixcbiAgICAgICAgICAgIG5hbWU6IFwibGlzdF9jb3Vwb25zX2Zvcl9kcmFmdFwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJhY3RpdmF0ZVwiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX2NvdXBvbl9hY3RpdmF0aW9uXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgY291cG9uX2lkOiBjb3Vwb25JZCwgYWN0aXZlOiB0cnVlIH0pLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sLCBpbnB1dCkgPT4ge1xuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJsaXN0X2NvdXBvbnNfZm9yX2RyYWZ0XCIpIHtcbiAgICAgICAgcmV0dXJuIFt7XG4gICAgICAgICAgaWQ6IGNvdXBvbklkLFxuICAgICAgICAgIGNvZGU6IFwiV0VMQ09NRTEwXCIsXG4gICAgICAgICAgaXNfYWN0aXZlOiBmYWxzZSxcbiAgICAgICAgICB1c2FnZV9saW1pdDogMjUsXG4gICAgICAgICAgcmVkZW1wdGlvbnNfY291bnQ6IDMsXG4gICAgICAgIH1dO1xuICAgICAgfVxuICAgICAgYWN0aXZhdGlvbkFyZ3MgPSB0b29sLmFyZ3MoaW5wdXQpO1xuICAgICAgcmV0dXJuIHtcbiAgICAgICAgcHJldmlld19pZDogXCJhY3RpdmF0aW9uLXByZXZpZXdcIixcbiAgICAgICAgZXhwaXJlc19hdDogXCIyMDI2LTExLTMwVDEyOjAwOjAwWlwiLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGFjdGl2YXRpb25BcmdzLCB7IHBfY291cG9uX2lkOiBjb3Vwb25JZCwgcF9hY3RpdmU6IHRydWUgfSk7XG4gIGNvbnN0IHBlbmRpbmcgPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbiAgYXNzZXJ0RXF1YWxzKHBlbmRpbmcucHJvcG9zYWwsIHtcbiAgICBvcGVyYXRpb246IFwicHJlcGFyZV9jb3Vwb25fYWN0aXZhdGlvblwiLFxuICAgIGNvdXBvbl9pZDogY291cG9uSWQsXG4gICAgY29kZTogXCJXRUxDT01FMTBcIixcbiAgICBiZWZvcmVfYWN0aXZlOiBmYWxzZSxcbiAgICBhY3RpdmU6IHRydWUsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLCBbXG4gICAgeyB0b29sOiBcImxpc3RfY291cG9uc19mb3JfZHJhZnRcIiwgb2s6IHRydWUgfSxcbiAgICB7IHRvb2w6IFwicHJlcGFyZV9jb3Vwb25fYWN0aXZhdGlvblwiLCBvazogdHJ1ZSB9LFxuICBdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJtYXJrZXRpbmcgY2FtcGFpZ24gcmVwb3J0IGlzIGJvdW5kZWQgYW5kIGV4Y2x1ZGVzIGludGVybmFsIGlkZW50aWZpZXJzXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcbiAgICBcImdldF9tYXJrZXRpbmdfY2FtcGFpZ25fbWV0cmljc1wiLFxuICApO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwibWFya2V0aW5nLnJlYWRcIixcbiAgICBcInJlYWRfb25seVwiLFxuICAgIFwiYWRtaW5fYXNzaXN0YW50X21hcmtldGluZ19jYW1wYWlnbl9tZXRyaWNzXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHsgbGltaXQ6IDcgfSksIHsgcF9saW1pdDogNyB9KTtcbiAgbGV0IGFyZ3M6IFJlY29yZDxzdHJpbmcsIHVua25vd24+IHwgdW5kZWZpbmVkO1xuICBjb25zdCBjYWxsID0gY3JlYXRlQ2FsbGVyUnBjKHtcbiAgICBycGM6IGFzeW5jIChfbmFtZSwgcmVjZWl2ZWQpID0+IHtcbiAgICAgIGFyZ3MgPSByZWNlaXZlZDtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGRhdGE6IHtcbiAgICAgICAgICBjYW1wYWlnbnNfdG90YWw6IDEyLFxuICAgICAgICAgIGNvbXBsZXRlZDogNCxcbiAgICAgICAgICBzZW50X3RvdGFsOiA1NSxcbiAgICAgICAgICB1bmtub3duX2RlbGl2ZXJ5X3RvdGFsOiAyLFxuICAgICAgICAgIGNhbXBhaWduX2lkczogW1wib21pdFwiXSxcbiAgICAgICAgICBjYW1wYWlnbnM6IFt7XG4gICAgICAgICAgICBuYW1lOiBcIldlZWtlbmQgb2ZmZXJcIixcbiAgICAgICAgICAgIGNoYW5uZWw6IFwicHVzaFwiLFxuICAgICAgICAgICAgcHVycG9zZTogXCJvZmZlcnNcIixcbiAgICAgICAgICAgIHN0YXR1czogXCJjb21wbGV0ZWRcIixcbiAgICAgICAgICAgIHNlbnRfdG90YWw6IDU1LFxuICAgICAgICAgICAgdW5rbm93bl90b3RhbDogMixcbiAgICAgICAgICAgIHNlZ21lbnRfaWQ6IFwib21pdFwiLFxuICAgICAgICAgICAgY3JlYXRlZF9ieTogXCJvbWl0XCIsXG4gICAgICAgICAgICByZWNpcGllbnRzOiBbeyBlbWFpbDogXCJvbWl0XCIgfV0sXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgICAgIGVycm9yOiBudWxsLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgY2FsbChjYXBhYmlsaXR5LCB7IGxpbWl0OiA3IH0pIGFzIFJlY29yZDxcbiAgICBzdHJpbmcsXG4gICAgdW5rbm93blxuICA+O1xuICBhc3NlcnRFcXVhbHMoYXJncywgeyBwX2xpbWl0OiA3IH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7XG4gICAgY2FtcGFpZ25zX3RvdGFsOiAxMixcbiAgICBjb21wbGV0ZWQ6IDQsXG4gICAgc2VudF90b3RhbDogNTUsXG4gICAgdW5rbm93bl9kZWxpdmVyeV90b3RhbDogMixcbiAgICBjYW1wYWlnbnM6IFt7XG4gICAgICBuYW1lOiBcIldlZWtlbmQgb2ZmZXJcIixcbiAgICAgIGNoYW5uZWw6IFwicHVzaFwiLFxuICAgICAgcHVycG9zZTogXCJvZmZlcnNcIixcbiAgICAgIHN0YXR1czogXCJjb21wbGV0ZWRcIixcbiAgICAgIHNlbnRfdG90YWw6IDU1LFxuICAgICAgdW5rbm93bl90b3RhbDogMixcbiAgICB9XSxcbiAgfSk7XG4gIGNvbnN0IGNhcmQgPSBidWlsZEFnZW50UmVzdWx0Q2FyZChjYXBhYmlsaXR5Lm5hbWUsIHJlc3VsdCk7XG4gIGFzc2VydEVxdWFscyhjYXJkPy5kYXRhLm1ldHJpY3MsIHtcbiAgICBjYW1wYWlnbnNfdG90YWw6IDEyLFxuICAgIGNvbXBsZXRlZDogNCxcbiAgICBzZW50X3RvdGFsOiA1NSxcbiAgICB1bmtub3duX2RlbGl2ZXJ5X3RvdGFsOiAyLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGNhcmQ/LmRhdGEucm93cywgW3tcbiAgICBuYW1lOiBcIldlZWtlbmQgb2ZmZXJcIixcbiAgICBjaGFubmVsOiBcInB1c2hcIixcbiAgICBwdXJwb3NlOiBcIm9mZmVyc1wiLFxuICAgIHN0YXR1czogXCJjb21wbGV0ZWRcIixcbiAgICBzZW50X3RvdGFsOiA1NSxcbiAgICB1bmtub3duX3RvdGFsOiAyLFxuICB9XSk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvZHVjdCBzdG9jayBmb2xsb3ctdXAgdmFsaWRhdGVzIGEgcHJvZHVjdCBJRCBmcm9tIHRoZSBwcmlvciByZXBvcnRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IHN0b2NrID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwiZ2V0X3Byb2R1Y3Rfc3RvY2tcIik7XG4gIGFzc2VydChzdG9jayk7XG4gIGNvbnN0IHBhcnNlZCA9IHBhcnNlVG9vbEFyZ3VtZW50cyhcbiAgICBKU09OLnN0cmluZ2lmeSh7IHByb2R1Y3RfaWRzOiBbcHJvZHVjdElkXSwgYnJhbmNoX2lkOiBicmFuY2hJZCB9KSxcbiAgICBzdG9jay5uYW1lLFxuICApO1xuICBhc3NlcnRFcXVhbHMoc3RvY2suYXJncyhwYXJzZWQpLCB7XG4gICAgcF9wcm9kdWN0X2lkczogW3Byb2R1Y3RJZF0sXG4gICAgcF9icmFuY2hfaWQ6IGJyYW5jaElkLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHN0b2NrLmJlZm9yZUV4ZWN1dGU/LihwYXJzZWQsIHtcbiAgICAgIHByb2R1Y3RfcGVyZm9ybWFuY2U6IHsgcHJvZHVjdHM6IFt7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCB9XSB9LFxuICAgICAgbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzOiBbeyBpZDogYnJhbmNoSWQsIGlzX2FjdGl2ZTogdHJ1ZSB9XSxcbiAgICB9KSxcbiAgICB1bmRlZmluZWQsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBzdG9jay5iZWZvcmVFeGVjdXRlPy4oeyAuLi5wYXJzZWQsIHByb2R1Y3RfaWRzOiBbYnJhbmNoSWRdIH0sIHtcbiAgICAgIHByb2R1Y3RfcGVyZm9ybWFuY2U6IHsgcHJvZHVjdHM6IFt7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCB9XSB9LFxuICAgICAgbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzOiBbeyBpZDogYnJhbmNoSWQsIGlzX2FjdGl2ZTogdHJ1ZSB9XSxcbiAgICB9KSxcbiAgICBcInByb2R1Y3RzX211c3RfYmVfcmVzb2x2ZWRfZnJvbV9wZXJmb3JtYW5jZV9yZXBvcnRcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHN0b2NrLmJlZm9yZUV4ZWN1dGU/LihwYXJzZWQsIHtcbiAgICAgIHByb2R1Y3RfcGVyZm9ybWFuY2U6IHsgcHJvZHVjdHM6IFt7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCB9XSB9LFxuICAgICAgbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzOiBbe1xuICAgICAgICBpZDogXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICAgICAgaXNfYWN0aXZlOiB0cnVlLFxuICAgICAgfV0sXG4gICAgfSksXG4gICAgXCJicmFuY2hfbXVzdF9iZV9yZXNvbHZlZF9mcm9tX21hbmFnZWRfYnJhbmNoX2RpcmVjdG9yeVwiLFxuICApO1xuICBsZXQgdG9vTWFueVJlamVjdGVkID0gZmFsc2U7XG4gIHRyeSB7XG4gICAgcGFyc2VUb29sQXJndW1lbnRzKFxuICAgICAgSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICBwcm9kdWN0X2lkczogQXJyYXkuZnJvbSh7IGxlbmd0aDogMzEgfSwgKCkgPT4gcHJvZHVjdElkKSxcbiAgICAgICAgYnJhbmNoX2lkOiBicmFuY2hJZCxcbiAgICAgIH0pLFxuICAgICAgc3RvY2submFtZSxcbiAgICApO1xuICB9IGNhdGNoIHtcbiAgICB0b29NYW55UmVqZWN0ZWQgPSB0cnVlO1xuICB9XG4gIGFzc2VydCh0b29NYW55UmVqZWN0ZWQpO1xufSk7XG5cbkRlbm8udGVzdChcInZlcmlmaWVkIGVudGl0eSByZWZlcmVuY2VzIHJlc29sdmUgZXhhY3QgbmFtZXMgYW5kIHJlamVjdCB1bnZlcmlmaWVkIElEc1wiLCAoKSA9PiB7XG4gIGNvbnN0IHN0b2NrID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwiZ2V0X3Byb2R1Y3Rfc3RvY2tcIikhO1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IGNvbnRleHQgPSB7XG4gICAgcHJvZHVjdF9wZXJmb3JtYW5jZToge1xuICAgICAgcHJvZHVjdHM6IFt7XG4gICAgICAgIHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICAgICAgbmFtZV9hcjogXCLYo9mF2LHZitmD2KfZhtmIXCIsXG4gICAgICAgIG5hbWVfZW46IFwiQW1lcmljYW5vXCIsXG4gICAgICB9XSxcbiAgICB9LFxuICAgIG1hbmFnZWRfcHJvZHVjdF9icmFuY2hlczogW3tcbiAgICAgIGlkOiBicmFuY2hJZCxcbiAgICAgIG5hbWVfZW46IFwiQ2VudHJhbFwiLFxuICAgICAgaXNfYWN0aXZlOiB0cnVlLFxuICAgIH1dLFxuICB9O1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcmVzb2x2ZVZlcmlmaWVkRW50aXR5UmVmZXJlbmNlcyhzdG9jaywge1xuICAgICAgcHJvZHVjdF9pZHM6IFt7IGVudGl0eTogXCJwcm9kdWN0XCIsIG5hbWU6IFwiYW1lcmljYW5vXCIgfV0sXG4gICAgICBicmFuY2hfaWQ6IHsgZW50aXR5OiBcImJyYW5jaFwiLCBuYW1lOiBcIkNlbnRyYWxcIiB9LFxuICAgIH0sIGNvbnRleHQpLFxuICAgIHtcbiAgICAgIHByb2R1Y3RfaWRzOiBbcHJvZHVjdElkXSxcbiAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgfSxcbiAgKTtcbiAgbGV0IGludmVudGVkSWRSZWplY3RlZCA9IGZhbHNlO1xuICB0cnkge1xuICAgIHJlc29sdmVWZXJpZmllZEVudGl0eVJlZmVyZW5jZXMoc3RvY2ssIHtcbiAgICAgIHByb2R1Y3RfaWRzOiBbXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIl0sXG4gICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgIH0sIGNvbnRleHQpO1xuICB9IGNhdGNoIChlcnJvcikge1xuICAgIGludmVudGVkSWRSZWplY3RlZCA9IGVycm9yIGluc3RhbmNlb2YgRXJyb3IgJiZcbiAgICAgIGVycm9yLm1lc3NhZ2UgPT09IFwiZW50aXR5X3JlZmVyZW5jZV9ub3RfdmVyaWZpZWRcIjtcbiAgfVxuICBhc3NlcnQoaW52ZW50ZWRJZFJlamVjdGVkKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJkZXBlbmRlbnQgdG9vbHMgc3RheSBoaWRkZW4gdW50aWwgZWFjaCB2ZXJpZmllZCBjb250ZXh0IGV4aXN0c1wiLCAoKSA9PiB7XG4gIGNvbnN0IHN0b2NrID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwiZ2V0X3Byb2R1Y3Rfc3RvY2tcIikhO1xuICBjb25zdCBicmFuY2hEaXJlY3RvcnkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXG4gICAgXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICApITtcbiAgYXNzZXJ0KCFnZXRBdmFpbGFibGVBZ2VudFRvb2xzKFtzdG9jaywgYnJhbmNoRGlyZWN0b3J5XSwge30pLmluY2x1ZGVzKHN0b2NrKSk7XG4gIGFzc2VydChcbiAgICBnZXRBdmFpbGFibGVBZ2VudFRvb2xzKFtzdG9jaywgYnJhbmNoRGlyZWN0b3J5XSwge1xuICAgICAgcHJvZHVjdF9wZXJmb3JtYW5jZTogeyBwcm9kdWN0czogW10gfSxcbiAgICB9KS5pbmNsdWRlcyhicmFuY2hEaXJlY3RvcnkpLFxuICApO1xuICBhc3NlcnQoXG4gICAgZ2V0QXZhaWxhYmxlQWdlbnRUb29scyhbc3RvY2ssIGJyYW5jaERpcmVjdG9yeV0sIHtcbiAgICAgIHByb2R1Y3RfcGVyZm9ybWFuY2U6IHsgcHJvZHVjdHM6IFtdIH0sXG4gICAgICBtYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXM6IFtdLFxuICAgIH0pLmluY2x1ZGVzKHN0b2NrKSxcbiAgKTtcbiAgYXNzZXJ0KFxuICAgICFnZXRBdmFpbGFibGVBZ2VudFRvb2xzKFtzdG9jaywgYnJhbmNoRGlyZWN0b3J5XSwge1xuICAgICAgcHJvZHVjdF9wZXJmb3JtYW5jZTogeyBwcm9kdWN0czogW10gfSxcbiAgICAgIG1hbmFnZWRfcHJvZHVjdF9icmFuY2hlczogW10sXG4gICAgfSkuaW5jbHVkZXMoYnJhbmNoRGlyZWN0b3J5KSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZ2VudCBjYW4gdXNlIGEgcHJvZHVjdCBwZXJmb3JtYW5jZSByZXN1bHQgaW4gYSBkZXBlbmRlbnQgc3RvY2sgcmVhZFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHByb2R1Y3RJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IGJyYW5jaElkID0gXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIjtcbiAgY29uc3QgcmVwbGllcyA9IFtcbiAgICB7XG4gICAgICBjYWxsczogW1xuICAgICAgICB7XG4gICAgICAgICAgaWQ6IFwiY2FsbC0xXCIsXG4gICAgICAgICAgbmFtZTogXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLFxuICAgICAgICAgIGFyZ3VtZW50czogXCJ7fVwiLFxuICAgICAgICB9LFxuICAgICAgICB7XG4gICAgICAgICAgaWQ6IFwiY2FsbC1icmFuY2hlc1wiLFxuICAgICAgICAgIG5hbWU6IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICAgICAgICBhcmd1bWVudHM6IFwie31cIixcbiAgICAgICAgfSxcbiAgICAgIF0sXG4gICAgfSxcbiAgICB7XG4gICAgICBjYWxsczogW3tcbiAgICAgICAgaWQ6IFwiY2FsbC0yXCIsXG4gICAgICAgIG5hbWU6IFwiZ2V0X3Byb2R1Y3Rfc3RvY2tcIixcbiAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgcHJvZHVjdF9pZHM6IFtwcm9kdWN0SWRdLFxuICAgICAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICAgIH0pLFxuICAgICAgfV0sXG4gICAgfSxcbiAgICB7IHRleHQ6IFwiVGhlIHByb2R1Y3QgaW52ZW50b3J5IHJlYWQgaXMgY29tcGxldGUuXCIgfSxcbiAgXTtcbiAgY29uc3QgZXhlY3V0ZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkFuYWx5emUgYW5kIHJldmlldyBzdG9ja1wiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4gcmVwbGllcy5zaGlmdCgpID8/IHsgdGV4dDogXCJkb25lXCIgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCkgPT4ge1xuICAgICAgZXhlY3V0ZWQucHVzaCh0b29sLm5hbWUpO1xuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiKSB7XG4gICAgICAgIHJldHVybiB7IHByb2R1Y3RzOiBbeyBwcm9kdWN0X2lkOiBwcm9kdWN0SWQsIHVuaXRzX3NvbGQ6IDEgfV0gfTtcbiAgICAgIH1cbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIikge1xuICAgICAgICByZXR1cm4gW3sgaWQ6IGJyYW5jaElkLCBuYW1lX2VuOiBcIkNlbnRyYWxcIiwgaXNfYWN0aXZlOiB0cnVlIH1dO1xuICAgICAgfVxuICAgICAgcmV0dXJuIHtcbiAgICAgICAgYnJhbmNoOiB7IG5hbWVfZW46IFwiQ2VudHJhbFwiIH0sXG4gICAgICAgIHByb2R1Y3RzOiBbeyBuYW1lX2VuOiBcIkxhdHRlXCIsIHRyYWNrZWQ6IGZhbHNlIH1dLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGV4ZWN1dGVkLCBbXG4gICAgXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLFxuICAgIFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLCBbXG4gICAgeyB0b29sOiBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsIG9rOiB0cnVlIH0sXG4gICAgeyB0b29sOiBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsIG9rOiB0cnVlIH0sXG4gICAgeyB0b29sOiBcImdldF9wcm9kdWN0X3N0b2NrXCIsIG9rOiB0cnVlIH0sXG4gIF0pO1xufSk7XG5cbkRlbm8udGVzdChcInJlcGVhdGVkIHdyb25nIGFyZ3VtZW50IHR5cGVzIHN0b3Agd2l0aG91dCBhbiBSUENcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBleGVjdXRpb25zID0gMDtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiTGlzdCBicmFuY2hlcyBJIGNhbiBtYW5hZ2VcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+IHtcbiAgICAgIGFza3MrKztcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgIGlkOiBgaW52YWxpZC0ke2Fza3N9YCxcbiAgICAgICAgICBuYW1lOiBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsXG4gICAgICAgICAgYXJndW1lbnRzOiBcIm51bGxcIixcbiAgICAgICAgfV0sXG4gICAgICB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4ge1xuICAgICAgZXhlY3V0aW9ucysrO1xuICAgICAgcmV0dXJuIFtdO1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoYXNrcywgMik7XG4gIGFzc2VydEVxdWFscyhleGVjdXRpb25zLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJibG9ja2VkXCIpO1xuICBhc3NlcnQoXG4gICAgcmVzdWx0LnRyYWNlLnNvbWUoKGVudHJ5KSA9PlxuICAgICAgZW50cnkudG9vbCA9PT0gXCJyZXBlYXRlZF9pbnZhbGlkX3Rvb2xfc2VsZWN0aW9uXCJcbiAgICApLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImNvbWJpbmVkIHNhbGVzIGFuZCBpbnZlbnRvcnkgYWR2YW5jZXMgdG8gc3RvY2sgYWZ0ZXIgb25lIHZlcmlmaWVkIHNhbGVzIHJlYWRcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IGRlbGl2ZXJlZFRvb2xzOiBzdHJpbmdbXVtdID0gW107XG4gIGNvbnN0IHRvb2xDaG9pY2VzOiBBcnJheTxcImF1dG9cIiB8IFwicmVxdWlyZWRcIiB8IHVuZGVmaW5lZD4gPSBbXTtcbiAgY29uc3QgZXhlY3V0ZWRUb29sczogc3RyaW5nW10gPSBbXTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiQW5hbHl6ZSBwcm9kdWN0IHNhbGVzIGFuZCBpbnZlbnRvcnlcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jIChfbWVzc2FnZXMsIHRvb2xzLCBvcHRpb25zKSA9PiB7XG4gICAgICBkZWxpdmVyZWRUb29scy5wdXNoKHRvb2xzLm1hcCgodG9vbCkgPT4gdG9vbC5uYW1lKSk7XG4gICAgICB0b29sQ2hvaWNlcy5wdXNoKG9wdGlvbnM/LnRvb2xDaG9pY2UpO1xuICAgICAgaWYgKGRlbGl2ZXJlZFRvb2xzLmxlbmd0aCA9PT0gMSkge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwic2FsZXNcIixcbiAgICAgICAgICAgIG5hbWU6IFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoeyBsaW1pdDogNSB9KSxcbiAgICAgICAgICB9LCB7XG4gICAgICAgICAgICBpZDogXCJkdXBsaWNhdGUtc2FsZXNcIixcbiAgICAgICAgICAgIG5hbWU6IFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoeyBsaW1pdDogNSB9KSxcbiAgICAgICAgICB9LCB7XG4gICAgICAgICAgICBpZDogXCJicmFuY2hlc1wiLFxuICAgICAgICAgICAgbmFtZTogXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBpZiAoZGVsaXZlcmVkVG9vbHMubGVuZ3RoID09PSAyKSB7XG4gICAgICAgIHJldHVybiB7IHRleHQ6IFwiVGhlIHNhbGVzIHJlYWQgaXMgY29tcGxldGUuXCIgfTtcbiAgICAgIH1cbiAgICAgIGlmIChkZWxpdmVyZWRUb29scy5sZW5ndGggPT09IDMpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInN0b2NrXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICAgICAgcHJvZHVjdF9pZHM6IFtwcm9kdWN0SWRdLFxuICAgICAgICAgICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgICAgICAgICAgfSksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICByZXR1cm4geyB0ZXh0OiBcIlNhbGVzIGFuZCBpbnZlbnRvcnkgd2VyZSBib3RoIGNoZWNrZWQuXCIgfTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PiB7XG4gICAgICBleGVjdXRlZFRvb2xzLnB1c2godG9vbC5uYW1lKTtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIikge1xuICAgICAgICByZXR1cm4geyBwcm9kdWN0czogW3sgcHJvZHVjdF9pZDogcHJvZHVjdElkLCB1bml0c19zb2xkOiA0IH1dIH07XG4gICAgICB9XG4gICAgICBpZiAodG9vbC5uYW1lID09PSBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIpIHtcbiAgICAgICAgcmV0dXJuIFt7IGlkOiBicmFuY2hJZCwgbmFtZV9lbjogXCJDZW50cmFsXCIsIGlzX2FjdGl2ZTogdHJ1ZSB9XTtcbiAgICAgIH1cbiAgICAgIHJldHVybiB7XG4gICAgICAgIGJyYW5jaDogeyBpZDogYnJhbmNoSWQsIG5hbWVfZW46IFwiQ2VudHJhbFwiIH0sXG4gICAgICAgIHByb2R1Y3RzOiBbeyBwcm9kdWN0X2lkOiBwcm9kdWN0SWQsIHRyYWNrZWQ6IHRydWUsIHF1YW50aXR5OiA3IH1dLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJjb21wbGV0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2UubWFwKChlbnRyeSkgPT4gZW50cnkudG9vbCksIFtcbiAgICBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsXG4gICAgXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLFxuICAgIFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlWzFdLnJldXNlZCwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhleGVjdXRlZFRvb2xzLCBbXG4gICAgXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLFxuICAgIFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gIF0pO1xuICBhc3NlcnQoZGVsaXZlcmVkVG9vbHNbMl0uaW5jbHVkZXMoXCJnZXRfcHJvZHVjdF9zdG9ja1wiKSk7XG4gIC8vIEEgZGlmZmVyZW50IHBlcmZvcm1hbmNlIHdpbmRvdyByZW1haW5zIGEgbGVnaXRpbWF0ZSByZWFkOyBvbmx5IHRoZVxuICAvLyBjb21wbGV0ZWQsIHBhcmFtZXRlcmxlc3MgYnJhbmNoLWRpcmVjdG9yeSBvcGVyYXRpb24gc2hvdWxkIGJlIGhpZGRlbi5cbiAgYXNzZXJ0KGRlbGl2ZXJlZFRvb2xzWzJdLmluY2x1ZGVzKFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIikpO1xuICBhc3NlcnQoIWRlbGl2ZXJlZFRvb2xzWzJdLmluY2x1ZGVzKFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIikpO1xuICBhc3NlcnRFcXVhbHModG9vbENob2ljZXMsIFtcInJlcXVpcmVkXCIsIFwicmVxdWlyZWRcIiwgXCJyZXF1aXJlZFwiLCBcImF1dG9cIl0pO1xufSk7XG5cbkRlbm8udGVzdChcImNvbWJpbmVkIHBsYW5uaW5nIHJldXNlcyBvbmUgYnJhbmNoIGRpcmVjdG9yeSB0aGVuIHJlcXVpcmVzIGVhY2ggbWlzc2luZyBkb21haW5cIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IHRvb2xzQnlUdXJuOiBzdHJpbmdbXVtdID0gW107XG4gIGNvbnN0IGNob2ljZXM6IEFycmF5PFwiYXV0b1wiIHwgXCJyZXF1aXJlZFwiIHwgdW5kZWZpbmVkPiA9IFtdO1xuICBjb25zdCBleGVjdXRpb25zOiBzdHJpbmdbXSA9IFtdO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJBbmFseXplIHByb2R1Y3Qgc2FsZXMgYW5kIGludmVudG9yeVwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKF9tZXNzYWdlcywgdG9vbHMsIG9wdGlvbnMpID0+IHtcbiAgICAgIHRvb2xzQnlUdXJuLnB1c2godG9vbHMubWFwKCh0b29sKSA9PiB0b29sLm5hbWUpKTtcbiAgICAgIGNob2ljZXMucHVzaChvcHRpb25zPy50b29sQ2hvaWNlKTtcbiAgICAgIGlmICh0b29sc0J5VHVybi5sZW5ndGggPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW1xuICAgICAgICAgICAge1xuICAgICAgICAgICAgICBpZDogXCJicmFuY2hlc1wiLFxuICAgICAgICAgICAgICBuYW1lOiBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogXCJ7fVwiLFxuICAgICAgICAgICAgfSxcbiAgICAgICAgICAgIHtcbiAgICAgICAgICAgICAgaWQ6IFwiYnJhbmNoZXMtYWdhaW5cIixcbiAgICAgICAgICAgICAgbmFtZTogXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgICAgICAgICAgICBhcmd1bWVudHM6IFwie31cIixcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgXSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmICh0b29sc0J5VHVybi5sZW5ndGggPT09IDIpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInNhbGVzXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IFwie31cIixcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmICh0b29sc0J5VHVybi5sZW5ndGggPT09IDMpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInN0b2NrXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICAgICAgcHJvZHVjdF9pZHM6IFtwcm9kdWN0SWRdLFxuICAgICAgICAgICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgICAgICAgICAgfSksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICByZXR1cm4geyB0ZXh0OiBcIkJvdGggYXV0aG9yaXplZCBkb21haW5zIHdlcmUgcmVhZCBhbmQgY29ycmVsYXRlZC5cIiB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wpID0+IHtcbiAgICAgIGV4ZWN1dGlvbnMucHVzaCh0b29sLm5hbWUpO1xuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiKSB7XG4gICAgICAgIHJldHVybiBbeyBpZDogYnJhbmNoSWQsIG5hbWVfZW46IFwiQ2VudHJhbFwiLCBpc19hY3RpdmU6IHRydWUgfV07XG4gICAgICB9XG4gICAgICByZXR1cm4gdG9vbC5uYW1lID09PSBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCJcbiAgICAgICAgPyB7IHByb2R1Y3RzOiBbeyBwcm9kdWN0X2lkOiBwcm9kdWN0SWQsIHVuaXRzX3NvbGQ6IDQgfV0gfVxuICAgICAgICA6IHsgcHJvZHVjdHM6IFt7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCwgdHJhY2tlZDogdHJ1ZSwgcXVhbnRpdHk6IDcgfV0gfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJjb21wbGV0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhleGVjdXRpb25zLCBbXG4gICAgXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgIFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIixcbiAgICBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlWzFdLnJldXNlZCwgdHJ1ZSk7XG4gIGFzc2VydCghdG9vbHNCeVR1cm5bMV0uaW5jbHVkZXMoXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiKSk7XG4gIGFzc2VydEVxdWFscyhjaG9pY2VzLCBbXCJyZXF1aXJlZFwiLCBcInJlcXVpcmVkXCIsIFwicmVxdWlyZWRcIiwgXCJhdXRvXCJdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZ2VudCBzdG9wcyByZXBlYXRlZCBtYWxmb3JtZWQgcHJlcmVxdWlzaXRlIHNlbGVjdGlvbnMgYmVmb3JlIGFub3RoZXIgbW9kZWwgdHVyblwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhc2tzID0gMDtcbiAgY29uc3QgZXhlY3V0ZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkFuYWx5emUgQW1lcmljYW5vIHNhbGVzIGFuZCBpbnZlbnRvcnlcIixcbiAgfV0sIHtcbiAgICBtYXhJdGVyYXRpb25zOiA2LFxuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgaWYgKGFza3MgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInNhbGVzXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IFwie31cIixcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmIChhc2tzID09PSAyKSB7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJicmFuY2hlcy1vbmVcIixcbiAgICAgICAgICAgIG5hbWU6IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoeyBwcm9kdWN0X2lkOiBcImludmVudGVkLXJlZlwiIH0pLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgaWYgKGFza3MgPT09IDMpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcImJyYW5jaGVzLXR3b1wiLFxuICAgICAgICAgICAgbmFtZTogXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7IHByb2R1Y3RfaWQ6IDE3IH0pLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgdGhyb3cgbmV3IEVycm9yKFwibW9kZWxfdHVybl9hZnRlcl9ub19wcm9ncmVzc19saW1pdFwiKTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PiB7XG4gICAgICBleGVjdXRlZC5wdXNoKHRvb2wubmFtZSk7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBwcm9kdWN0czogW3tcbiAgICAgICAgICBwcm9kdWN0X2lkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiLFxuICAgICAgICAgIG5hbWVfZW46IFwiQW1lcmljYW5vXCIsXG4gICAgICAgICAgdW5pdHNfc29sZDogNCxcbiAgICAgICAgfV0sXG4gICAgICB9O1xuICAgIH0sXG4gIH0pO1xuXG4gIGFzc2VydEVxdWFscyhhc2tzLCAzKTtcbiAgYXNzZXJ0RXF1YWxzKGV4ZWN1dGVkLCBbXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiXSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc3RhdGUsIFwicGFydGlhbGx5X2NvbXBsZXRlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZS5zbGljZSgxLCAzKSwgW1xuICAgIHsgdG9vbDogXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLCBvazogZmFsc2UgfSxcbiAgICB7IHRvb2w6IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIiwgb2s6IGZhbHNlIH0sXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLnNsaWNlKC0xKSwgW1xuICAgIHsgdG9vbDogXCJub19leGVjdXRpb25fcHJvZ3Jlc3NcIiwgb2s6IGZhbHNlIH0sXG4gIF0pO1xufSk7XG5cbkRlbm8udGVzdChcIm9yZGVyLCBjdXN0b21lciBhbmQgY291cG9uIHJlYWRzIG1hcCB0byBzY29wZWQgYXNzaXN0YW50IFJQQ3NcIiwgKCkgPT4ge1xuICBjb25zdCBieU5hbWUgPSBuZXcgTWFwKEFETUlOX0FHRU5UX1RPT0xTLm1hcCgodG9vbCkgPT4gW3Rvb2wubmFtZSwgdG9vbF0pKTtcbiAgY29uc3Qgb3JkZXJzID0gYnlOYW1lLmdldChcInNlYXJjaF9vcmRlcnNcIikhO1xuICBjb25zdCBjdXN0b21lcnMgPSBieU5hbWUuZ2V0KFwic2VhcmNoX2N1c3RvbWVyc1wiKSE7XG4gIGNvbnN0IGN1c3RvbWVyT3JkZXJzID0gYnlOYW1lLmdldChcImdldF9jdXN0b21lcl9vcmRlcnNcIikhO1xuICBjb25zdCBjb3Vwb25zID0gYnlOYW1lLmdldChcImdldF9jb3Vwb25fcmVwb3J0XCIpITtcbiAgY29uc3Qgb3JkZXJBY3Rpb24gPSBieU5hbWUuZ2V0KFwicHJlcGFyZV9vcmRlcl9hY3Rpb25cIikhO1xuICBhc3NlcnRFcXVhbHMoW29yZGVycy5wZXJtaXNzaW9uLCBvcmRlcnMucnBjXSwgW1xuICAgIFwib3JkZXJzLnJlYWRcIixcbiAgICBcImFkbWluX2Fzc2lzdGFudF9vcmRlcl9zZWFyY2hcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhvcmRlcnMuYXJncyh7IHF1ZXJ5OiBcIkEtMTAwXCIsIGxpbWl0OiA1IH0pLCB7XG4gICAgcF9zZWFyY2g6IFwiQS0xMDBcIixcbiAgICBwX2xpbWl0OiA1LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKG9yZGVyQWN0aW9uLnBlcm1pc3Npb24sIFwib3JkZXJzLnJlYWRcIik7XG4gIGFzc2VydEVxdWFscyhvcmRlckFjdGlvbi5ycGMsIFwiYWRtaW5fYXNzaXN0YW50X29yZGVyX2FjdGlvbl9wcmV2aWV3XCIpO1xuICBhc3NlcnRFcXVhbHMob3JkZXJBY3Rpb24ucmVxdWlyZXNDb250ZXh0LCBcIm9yZGVyX3NlYXJjaFwiKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIG9yZGVyQWN0aW9uLmFyZ3Moe1xuICAgICAgb3JkZXJfbnVtYmVyOiBcIkEtMTAwXCIsXG4gICAgICBhY3Rpb246IFwic3RhdHVzXCIsXG4gICAgICB0YXJnZXRfc3RhdHVzOiBcInJlYWR5XCIsXG4gICAgfSksXG4gICAge1xuICAgICAgcF9vcmRlcl9udW1iZXI6IFwiQS0xMDBcIixcbiAgICAgIHBfYWN0aW9uOiBcInN0YXR1c1wiLFxuICAgICAgcF90YXJnZXRfc3RhdHVzOiBcInJlYWR5XCIsXG4gICAgICBwX3JlYXNvbjogbnVsbCxcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMoW2N1c3RvbWVycy5wZXJtaXNzaW9uLCBjdXN0b21lcnMucnBjXSwgW1xuICAgIFwiY3VzdG9tZXJzLnJlYWRcIixcbiAgICBcImFkbWluX2Fzc2lzdGFudF9jdXN0b21lcl9kaXJlY3RvcnlcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhjdXN0b21lcnMuYXJncyh7IHF1ZXJ5OiBcIkFobWVkXCIgfSksIHtcbiAgICBwX3NlYXJjaDogXCJBaG1lZFwiLFxuICAgIHBfbGltaXQ6IDIwLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGN1c3RvbWVyT3JkZXJzLmFyZ3MoeyBjdXN0b21lcl9pZDogXCJjdXN0b21lci1pZFwiIH0pLCB7XG4gICAgcF9jdXN0b21lcl9pZDogXCJjdXN0b21lci1pZFwiLFxuICAgIHBfbGltaXQ6IDUsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY3VzdG9tZXJPcmRlcnMucmVxdWlyZXNDb250ZXh0LCBcImN1c3RvbWVyX3NlYXJjaFwiKTtcbiAgYXNzZXJ0RXF1YWxzKFtjb3Vwb25zLnBlcm1pc3Npb24sIGNvdXBvbnMucnBjXSwgW1xuICAgIFwiY291cG9ucy5yZWFkXCIsXG4gICAgXCJhZG1pbl9hc3Npc3RhbnRfY291cG9uX3JlcG9ydFwiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKGNvdXBvbnMuYXJncyh7fSksIHsgcF9saW1pdDogMTAwIH0pO1xufSk7XG5cbkRlbm8udGVzdChcIm9yZGVyIHN0YXR1cyBwcmV2aWV3IGlzIGJvdW5kIHRvIGEgc2VhcmNoZWQgb3JkZXIgYW5kIGV4cGxpY2l0IGFwcHJvdmFsXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza3MgPSAwO1xuICBjb25zdCBjYWxsZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIk1vdmUgQS0xMDAgdG8gcmVhZHlcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+XG4gICAgICArK2Fza3MgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJzXCIsXG4gICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9vcmRlcnNcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCJBLTEwMFwifScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJwXCIsXG4gICAgICAgICAgICBuYW1lOiBcInByZXBhcmVfb3JkZXJfYWN0aW9uXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6XG4gICAgICAgICAgICAgICd7XCJvcmRlcl9udW1iZXJcIjpcIkEtMTAwXCIsXCJhY3Rpb25cIjpcInN0YXR1c1wiLFwidGFyZ2V0X3N0YXR1c1wiOlwicmVhZHlcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PiB7XG4gICAgICBjYWxsZWQucHVzaCh0b29sLm5hbWUpO1xuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJzZWFyY2hfb3JkZXJzXCIpIHtcbiAgICAgICAgcmV0dXJuIHsgdHJ1bmNhdGVkOiBmYWxzZSwgcm93czogW3sgb3JkZXJfbnVtYmVyOiBcIkEtMTAwXCIgfV0gfTtcbiAgICAgIH1cbiAgICAgIHJldHVybiB7XG4gICAgICAgIGFwcHJvdmFsX3Rva2VuOiBcImFcIi5yZXBlYXQoNjQpLFxuICAgICAgICBleHBpcmVzX2F0OiBcIjIwMjYtMTEtMzBUMTI6MDA6MDBaXCIsXG4gICAgICAgIG9yZGVyX251bWJlcjogXCJBLTEwMFwiLFxuICAgICAgICBvbGRfc3RhdHVzOiBcInByZXBhcmluZ1wiLFxuICAgICAgICBuZXdfc3RhdHVzOiBcInJlYWR5XCIsXG4gICAgICB9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FsbGVkLCBbXCJzZWFyY2hfb3JkZXJzXCIsIFwicHJlcGFyZV9vcmRlcl9hY3Rpb25cIl0pO1xuICBjb25zdCBjb25maXJtYXRpb24gPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCBhbnk+O1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLm9wZXJhdGlvbiwgXCJwcmVwYXJlX29yZGVyX2FjdGlvblwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5hcHByb3ZhbF90b2tlbiwgXCJhXCIucmVwZWF0KDY0KSk7XG59KTtcblxuRGVuby50ZXN0KFwiY3VzdG9tZXIgb3JkZXIgaGlzdG9yeSByZXF1aXJlcyBhbiBJRCByZXR1cm5lZCBieSBzY29wZWQgc2VhcmNoXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza3MgPSAwO1xuICBjb25zdCBjdXN0b21lcklkID0gXCIxMjNlNDU2Ny1lODliLTEyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIjtcbiAgY29uc3QgY2FsbGVkOiBzdHJpbmdbXSA9IFtdO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJGaW5kIEFobWVkJ3MgcmVjZW50IG9yZGVyc1wiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT5cbiAgICAgICsrYXNrcyA9PT0gMVxuICAgICAgICA/IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInNcIixcbiAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2N1c3RvbWVyc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiAne1wicXVlcnlcIjpcIkFobWVkXCJ9JyxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IGFza3MgPT09IDJcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJvXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9jdXN0b21lcl9vcmRlcnNcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogYHtcImN1c3RvbWVyX2lkXCI6XCIke2N1c3RvbWVySWR9XCJ9YCxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IHsgdGV4dDogXCJGb3VuZCByZWNlbnQgb3JkZXJzLlwiIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGlucHV0KSA9PiB7XG4gICAgICBjYWxsZWQucHVzaCh0b29sLm5hbWUpO1xuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJzZWFyY2hfY3VzdG9tZXJzXCIpIHtcbiAgICAgICAgcmV0dXJuIHsgcm93czogW3sgaWQ6IGN1c3RvbWVySWQsIGZ1bGxfbmFtZTogXCJBaG1lZFwiIH1dIH07XG4gICAgICB9XG4gICAgICBhc3NlcnRFcXVhbHMoaW5wdXQuY3VzdG9tZXJfaWQsIGN1c3RvbWVySWQpO1xuICAgICAgcmV0dXJuIFt7IGlkOiBcIm9yZGVyLTFcIiB9XTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxlZCwgW1wic2VhcmNoX2N1c3RvbWVyc1wiLCBcImdldF9jdXN0b21lcl9vcmRlcnNcIl0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLCBbXG4gICAgeyB0b29sOiBcInNlYXJjaF9jdXN0b21lcnNcIiwgb2s6IHRydWUgfSxcbiAgICB7IHRvb2w6IFwiZ2V0X2N1c3RvbWVyX29yZGVyc1wiLCBvazogdHJ1ZSB9LFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJjb21wbGV0ZWRcIik7XG59KTtcblxuRGVuby50ZXN0KFwiYWdlbnQgY29udGludWF0aW9uIGNvbnRleHQgcmVzb2x2ZXMgYSBjdXN0b21lciBmb2xsb3ctdXBcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBjdXN0b21lcklkID0gXCIxMjNlNDU2Ny1lODliLTEyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIjtcbiAgbGV0IGFza3MgPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJTaG93IGhlciByZWNlbnQgb3JkZXJzXCIsXG4gIH1dLCB7XG4gICAgaW5pdGlhbENvbnRleHQ6IHtcbiAgICAgIGN1c3RvbWVyX3NlYXJjaDogeyByb3dzOiBbeyBpZDogY3VzdG9tZXJJZCwgZnVsbF9uYW1lOiBcIk1vbmFcIiB9XSB9LFxuICAgIH0sXG4gICAgYXNrOiBhc3luYyAoKSA9PlxuICAgICAgKythc2tzID09PSAxXG4gICAgICAgID8ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwiZm9sbG93LXVwXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9jdXN0b21lcl9vcmRlcnNcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoeyBjdXN0b21lcl9pZDogY3VzdG9tZXJJZCB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IHsgdGV4dDogXCJSZWNlbnQgb3JkZXJzIGxvYWRlZC5cIiB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PiB7XG4gICAgICBhc3NlcnRFcXVhbHModG9vbC5uYW1lLCBcImdldF9jdXN0b21lcl9vcmRlcnNcIik7XG4gICAgICBhc3NlcnRFcXVhbHModG9vbC5hcmdzLCB7XG4gICAgICAgIHBfY3VzdG9tZXJfaWQ6IGN1c3RvbWVySWQsXG4gICAgICAgIHBfbGltaXQ6IDUsXG4gICAgICB9KTtcbiAgICAgIHJldHVybiB7IHJvd3M6IFtdIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuY29udGludWF0aW9uQ29udGV4dCwge1xuICAgIGN1c3RvbWVyX3NlYXJjaDogeyByb3dzOiBbeyBpZDogY3VzdG9tZXJJZCwgZnVsbF9uYW1lOiBcIk1vbmFcIiB9XSB9LFxuICB9KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm92aWRlciBzZWxlY3Rpb24gbmV2ZXIgZmFsbHMgYmFjayB3aGVuIGFkbWluIGNvbmZpZyBuYW1lcyBhbm90aGVyIHByb3ZpZGVyXCIsICgpID0+IHtcbiAgY29uc3QgcHJvdmlkZXJzID0gW3sgbmFtZTogXCJvcGVucm91dGVyXCIgfSwgeyBuYW1lOiBcImdlbWluaVwiIH1dO1xuICBhc3NlcnRFcXVhbHMoc2VsZWN0T3BlblJvdXRlclByb3ZpZGVyKHByb3ZpZGVycywgXCJnZW1pbmlcIiksIG51bGwpO1xuICBhc3NlcnRFcXVhbHMoc2VsZWN0T3BlblJvdXRlclByb3ZpZGVyKHByb3ZpZGVycywgXCJvcGVucm91dGVyXCIpLCBwcm92aWRlcnNbMF0pO1xuICBhc3NlcnRFcXVhbHMoc2VsZWN0T3BlblJvdXRlclByb3ZpZGVyKHByb3ZpZGVycywgbnVsbCksIG51bGwpO1xufSk7XG5cbkRlbm8udGVzdChcInN0cnVjdHVyZWQgcmVzdWx0IGNhcmRzIGtlZXAgb25seSBkaXNwbGF5LXNhZmUgYWdncmVnYXRlIGZpZWxkc1wiLCAoKSA9PiB7XG4gIGNvbnN0IGNhcmQgPSBidWlsZEFnZW50UmVzdWx0Q2FyZChcImdldF9vcmRlcl9tZXRyaWNzXCIsIHtcbiAgICBvcmRlcnM6IDEyLFxuICAgIHNlY3JldDogXCJvbWl0XCIsXG4gICAgYnJhbmNoX2NvbXBhcmlzb246IFt7XG4gICAgICBicmFuY2hfbmFtZV9hcjogXCLYrNiv2KlcIixcbiAgICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgICAgY3VycmVuY3lfY29kZTogXCJTQVJcIixcbiAgICAgIG9yZGVyczogMTIsXG4gICAgICBvcmRlcl90b3RhbDogMjQwLFxuICAgICAgdXNlcl9pZDogXCJvbWl0XCIsXG4gICAgfV0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FyZCwge1xuICAgIHRvb2w6IFwiZ2V0X29yZGVyX21ldHJpY3NcIixcbiAgICBjb21wb25lbnQ6IFwicmVjb3Jkc1wiLFxuICAgIGRhdGE6IHtcbiAgICAgIG1ldHJpY3M6IHsgb3JkZXJzOiAxMiB9LFxuICAgICAgcm93czogW3tcbiAgICAgICAgYnJhbmNoX25hbWVfYXI6IFwi2KzYr9ipXCIsXG4gICAgICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgICAgICBjdXJyZW5jeV9jb2RlOiBcIlNBUlwiLFxuICAgICAgICBvcmRlcnM6IDEyLFxuICAgICAgICBvcmRlcl90b3RhbDogMjQwLFxuICAgICAgfV0sXG4gICAgfSxcbiAgfSk7XG4gIGNvbnN0IGN1c3RvbWVyQ2FyZCA9IGJ1aWxkQWdlbnRSZXN1bHRDYXJkKFwic2VhcmNoX2N1c3RvbWVyc1wiLCB7XG4gICAgcm93czogW3sgaWQ6IFwicHJpdmF0ZS1pZFwiLCBmdWxsX25hbWU6IFwiQWhtZWRcIiwgb3JkZXJzX2NvdW50OiAyIH1dLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGN1c3RvbWVyQ2FyZD8uZGF0YS5yb3dzLCBbXG4gICAgeyBmdWxsX25hbWU6IFwiQWhtZWRcIiwgb3JkZXJzX2NvdW50OiAyIH0sXG4gIF0pO1xuICBjb25zdCBwZXJmb3JtYW5jZUNhcmQgPSBidWlsZEFnZW50UmVzdWx0Q2FyZChcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsIHtcbiAgICBmcm9tOiBcIjIwMjYtMDEtMDFUMDA6MDA6MDBaXCIsXG4gICAgdW50aWw6IFwiMjAyNi0wMi0wMVQwMDowMDowMFpcIixcbiAgICBwcm9kdWN0czogW3tcbiAgICAgIG5hbWVfYXI6IFwi2YLZh9mI2KlcIixcbiAgICAgIHVuaXRzX3NvbGQ6IDQsXG4gICAgICBsaW5lX3NhbGVzOiA4MCxcbiAgICAgIGN1c3RvbWVyX2lkOiBcIm9taXRcIixcbiAgICB9XSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhwZXJmb3JtYW5jZUNhcmQ/LmRhdGEucHJvZHVjdHMsIFtcbiAgICB7IG5hbWVfYXI6IFwi2YLZh9mI2KlcIiwgdW5pdHNfc29sZDogNCwgbGluZV9zYWxlczogODAgfSxcbiAgXSk7XG59KTtcblxuRGVuby50ZXN0KFwiT3BlblJvdXRlciBHZW1pbmkgYWxpYXNlcyBhcmUgY2Fub25pY2FsaXplZCB0byB0aGUgcmVnaXN0ZXJlZCBtb2RlbCBzbHVnXCIsICgpID0+IHtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIGNhbm9uaWNhbGl6ZU9wZW5Sb3V0ZXJNb2RlbChcImdlbWluaS0zLjgtZmxhc2hcIiksXG4gICAgXCJnb29nbGUvZ2VtaW5pLTMuOC1mbGFzaFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2Fub25pY2FsaXplT3BlblJvdXRlck1vZGVsKFwiZ29vZ2xlL2dlbWluaS0zLjgtZmxhc2hcIiksXG4gICAgXCJnb29nbGUvZ2VtaW5pLTMuOC1mbGFzaFwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgY2Fub25pY2FsaXplT3BlblJvdXRlck1vZGVsKFwib3BlbmFpL2dwdC00by1taW5pXCIpLFxuICAgIFwib3BlbmFpL2dwdC00by1taW5pXCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwidG9vbCBhcmd1bWVudCB2YWxpZGF0aW9uIHJlamVjdHMgbWFsZm9ybWVkIGFuZCBvdmVybG9uZyB3aW5kb3dzXCIsICgpID0+IHtcbiAgbGV0IGJhZEpzb24gPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVRvb2xBcmd1bWVudHMoXCJub3QtanNvblwiKTtcbiAgfSBjYXRjaCB7XG4gICAgYmFkSnNvbiA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KGJhZEpzb24pO1xuICBsZXQgZXh0cmEgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVRvb2xBcmd1bWVudHMoJ3tcInNxbFwiOlwic2VsZWN0IDFcIn0nKTtcbiAgfSBjYXRjaCB7XG4gICAgZXh0cmEgPSB0cnVlO1xuICB9XG4gIGFzc2VydChleHRyYSk7XG4gIGxldCB3aW5kb3cgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVRvb2xBcmd1bWVudHMoXG4gICAgICAne1wiZnJvbVwiOlwiMjAyNS0wMS0wMVQwMDowMDowMFpcIixcInVudGlsXCI6XCIyMDI2LTA0LTAxVDAwOjAwOjAwWlwifScsXG4gICAgKTtcbiAgfSBjYXRjaCB7XG4gICAgd2luZG93ID0gdHJ1ZTtcbiAgfVxuICBhc3NlcnQod2luZG93KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ0b29sIGFyZ3VtZW50IHZhbGlkYXRpb24gaXMgc3BlY2lmaWMgdG8gdGhlIHNlbGVjdGVkIGNhcGFiaWxpdHlcIiwgKCkgPT4ge1xuICBsZXQgdW5leHBlY3RlZCA9IGZhbHNlO1xuICB0cnkge1xuICAgIHBhcnNlVG9vbEFyZ3VtZW50cyhcbiAgICAgICd7XCJxdWVyeVwiOlwibGF0dGVcIixcImJhc2VfcHJpY2VcIjoyMn0nLFxuICAgICAgXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgICk7XG4gIH0gY2F0Y2gge1xuICAgIHVuZXhwZWN0ZWQgPSB0cnVlO1xuICB9XG4gIGFzc2VydCh1bmV4cGVjdGVkKTtcbiAgbGV0IG1pc3NpbmcgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVRvb2xBcmd1bWVudHMoXCJ7fVwiLCBcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiKTtcbiAgfSBjYXRjaCB7XG4gICAgbWlzc2luZyA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KG1pc3NpbmcpO1xufSk7XG5cbkRlbm8udGVzdChcIm51bGxhYmxlIGRlbGl2ZXJ5LXpvbmUgZmllbGRzIHZhbGlkYXRlIHRoZWlyIG5vbi1udWxsIHR5cGVzXCIsICgpID0+IHtcbiAgY29uc3QgdmFsaWQgPSBwYXJzZVRvb2xBcmd1bWVudHMoXG4gICAgSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgem9uZV9pZDogXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIixcbiAgICAgIGJyYW5jaF9pZDogXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDJcIixcbiAgICAgIGNoYW5nZXM6IHsgZXN0aW1hdGVkX21pbnV0ZXM6IG51bGwsIGRlc2NyaXB0aW9uOiBudWxsIH0sXG4gICAgfSksXG4gICAgXCJwcmVwYXJlX2RlbGl2ZXJ5X3pvbmVfdXBkYXRlXCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyh2YWxpZC5jaGFuZ2VzLCB7IGVzdGltYXRlZF9taW51dGVzOiBudWxsLCBkZXNjcmlwdGlvbjogbnVsbCB9KTtcbiAgbGV0IGludmFsaWQgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVRvb2xBcmd1bWVudHMoXG4gICAgICBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgIHpvbmVfaWQ6IFwiMzIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAxXCIsXG4gICAgICAgIGJyYW5jaF9pZDogXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDJcIixcbiAgICAgICAgY2hhbmdlczogeyBlc3RpbWF0ZWRfbWludXRlczogXCJzb29uXCIgfSxcbiAgICAgIH0pLFxuICAgICAgXCJwcmVwYXJlX2RlbGl2ZXJ5X3pvbmVfdXBkYXRlXCIsXG4gICAgKTtcbiAgfSBjYXRjaCB7XG4gICAgaW52YWxpZCA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KGludmFsaWQpO1xufSk7XG5cbkRlbm8udGVzdChcIm9yZGVyIGFjdGlvbiBhcmd1bWVudHMgcmVxdWlyZSBhIGNhbmNlbGxhdGlvbiByZWFzb24gb3IgdGFyZ2V0IHN0YXR1c1wiLCAoKSA9PiB7XG4gIGNvbnN0IHRvb2wgPSBBRE1JTl9BR0VOVF9UT09MUy5maW5kKChpdGVtKSA9PlxuICAgIGl0ZW0ubmFtZSA9PT0gXCJwcmVwYXJlX29yZGVyX2FjdGlvblwiXG4gICkhO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgdG9vbC5iZWZvcmVFeGVjdXRlPy4oe1xuICAgICAgb3JkZXJfbnVtYmVyOiBcIkEtMTAwXCIsXG4gICAgICBhY3Rpb246IFwic3RhdHVzXCIsXG4gICAgfSwge1xuICAgICAgb3JkZXJfc2VhcmNoOiB7IHJvd3M6IFt7IG9yZGVyX251bWJlcjogXCJBLTEwMFwiIH1dIH0sXG4gICAgfSksXG4gICAgXCJ0YXJnZXRfc3RhdHVzX3JlcXVpcmVkXCIsXG4gICk7XG4gIGFzc2VydEVxdWFscyhcbiAgICB0b29sLmJlZm9yZUV4ZWN1dGU/Lih7XG4gICAgICBvcmRlcl9udW1iZXI6IFwiQS0xMDBcIixcbiAgICAgIGFjdGlvbjogXCJjYW5jZWxcIixcbiAgICB9LCB7XG4gICAgICBvcmRlcl9zZWFyY2g6IHsgcm93czogW3sgb3JkZXJfbnVtYmVyOiBcIkEtMTAwXCIgfV0gfSxcbiAgICB9KSxcbiAgICBcImNhbmNlbGxhdGlvbl9yZWFzb25fcmVxdWlyZWRcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHRvb2wuYmVmb3JlRXhlY3V0ZT8uKHtcbiAgICAgIG9yZGVyX251bWJlcjogXCJBLTEwMVwiLFxuICAgICAgYWN0aW9uOiBcInN0YXR1c1wiLFxuICAgICAgdGFyZ2V0X3N0YXR1czogXCJyZWFkeVwiLFxuICAgIH0sIHtcbiAgICAgIG9yZGVyX3NlYXJjaDogeyByb3dzOiBbeyBvcmRlcl9udW1iZXI6IFwiQS0xMDBcIiB9XSB9LFxuICAgIH0pLFxuICAgIFwib3JkZXJfbXVzdF9iZV9yZXNvbHZlZF9mcm9tX2F1dGhvcml6ZWRfc2VhcmNoXCIsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvZHVjdCB1cGRhdGUgYWNjZXB0cyBvbmx5IGEgbm9uZW1wdHksIHZhbGlkYXRlZCBmaWVsZCBwYXRjaFwiLCAoKSA9PiB7XG4gIGNvbnN0IHZhbGlkID0gcGFyc2VUb29sQXJndW1lbnRzKFxuICAgICd7XCJwcm9kdWN0X2lkXCI6XCIxMjNlNDU2Ny1lODliLTEyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcImNoYW5nZXNcIjp7XCJiYXNlX3ByaWNlXCI6MTgsXCJpc19hY3RpdmVcIjpmYWxzZX19JyxcbiAgICBcInByZXBhcmVfcHJvZHVjdF91cGRhdGVcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKHZhbGlkLmNoYW5nZXMsIHsgYmFzZV9wcmljZTogMTgsIGlzX2FjdGl2ZTogZmFsc2UgfSk7XG4gIGxldCBlbXB0eVBhdGNoUmVqZWN0ZWQgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVRvb2xBcmd1bWVudHMoXG4gICAgICAne1wicHJvZHVjdF9pZFwiOlwiMTIzZTQ1NjctZTg5Yi0xMmQzLWE0NTYtNDI2NjE0MTc0MDAwXCIsXCJjaGFuZ2VzXCI6e319JyxcbiAgICAgIFwicHJlcGFyZV9wcm9kdWN0X3VwZGF0ZVwiLFxuICAgICk7XG4gIH0gY2F0Y2gge1xuICAgIGVtcHR5UGF0Y2hSZWplY3RlZCA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KGVtcHR5UGF0Y2hSZWplY3RlZCk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvdmlkZXIgcmVzcG9uc2UgcGFyc2VyIHZhbGlkYXRlcyB0b29sIGNhbGxzIGFuZCB1c2FnZVwiLCAoKSA9PiB7XG4gIGNvbnN0IHBhcnNlZCA9IHBhcnNlT3BlbkFpVG9vbFJlcGx5KHtcbiAgICBjaG9pY2VzOiBbe1xuICAgICAgbWVzc2FnZToge1xuICAgICAgICBjb250ZW50OiBudWxsLFxuICAgICAgICB0b29sX2NhbGxzOiBbe1xuICAgICAgICAgIGlkOiBcImNhbGxfMVwiLFxuICAgICAgICAgIGZ1bmN0aW9uOiB7IG5hbWU6IFwiZ2V0X29yZGVyX21ldHJpY3NcIiwgYXJndW1lbnRzOiBcInt9XCIgfSxcbiAgICAgICAgfV0sXG4gICAgICB9LFxuICAgIH1dLFxuICAgIHVzYWdlOiB7IHByb21wdF90b2tlbnM6IDEwLCBjb21wbGV0aW9uX3Rva2VuczogNCwgdG90YWxfdG9rZW5zOiAxNCB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZC5jYWxscz8uWzBdLCB7XG4gICAgaWQ6IFwiY2FsbF8xXCIsXG4gICAgbmFtZTogXCJnZXRfb3JkZXJfbWV0cmljc1wiLFxuICAgIGFyZ3VtZW50czogXCJ7fVwiLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHBhcnNlZC51c2FnZSwge1xuICAgIHByb21wdFRva2VuczogMTAsXG4gICAgY29tcGxldGlvblRva2VuczogNCxcbiAgICB0b3RhbFRva2VuczogMTQsXG4gIH0pO1xuICBsZXQgbWFsZm9ybWVkID0gZmFsc2U7XG4gIHRyeSB7XG4gICAgcGFyc2VPcGVuQWlUb29sUmVwbHkoe1xuICAgICAgY2hvaWNlczogW3sgbWVzc2FnZTogeyB0b29sX2NhbGxzOiBbeyBpZDogXCJcIiwgZnVuY3Rpb246IHt9IH1dIH0gfV0sXG4gICAgfSk7XG4gIH0gY2F0Y2gge1xuICAgIG1hbGZvcm1lZCA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KG1hbGZvcm1lZCk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBwYXJzZU9wZW5BaVRvb2xSZXBseSh7XG4gICAgICBjaG9pY2VzOiBbeyBtZXNzYWdlOiB7IGNvbnRlbnQ6IFt7IHR5cGU6IFwidGV4dFwiLCB0ZXh0OiBcImhlbGxvXCIgfV0gfSB9XSxcbiAgICB9KS50ZXh0LFxuICAgIFwiaGVsbG9cIixcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJzdHJ1Y3R1cmVkIHJlY292ZXJ5IHBsYW4gaXMgc3RyaWN0IGFuZCBsaW1pdGVkIHRvIHN1cHBsaWVkIHNjaGVtYXNcIiwgKCkgPT4ge1xuICBjb25zdCBzZWFyY2ggPSBBRE1JTl9BR0VOVF9UT09MUy5maW5kKCh0b29sKSA9PlxuICAgIHRvb2wubmFtZSA9PT0gXCJzZWFyY2hfY2F0YWxvZ1wiXG4gICkhO1xuICBjb25zdCBjYWxscyA9IHBhcnNlU3RydWN0dXJlZFRvb2xQbGFuKFxuICAgICd7XCJ2ZXJzaW9uXCI6MSxcImNhbGxzXCI6W3tcInRvb2xcIjpcInNlYXJjaF9jYXRhbG9nXCIsXCJhcmd1bWVudHNcIjp7XCJxdWVyeVwiOlwi2YTYp9iq2YrZh1wifX1dfScsXG4gICAgW3NlYXJjaF0sXG4gICAgMixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzWzBdLm5hbWUsIFwic2VhcmNoX2NhdGFsb2dcIik7XG4gIGxldCByZWplY3RlZCA9IGZhbHNlO1xuICB0cnkge1xuICAgIHBhcnNlU3RydWN0dXJlZFRvb2xQbGFuKFxuICAgICAgJ3tcInZlcnNpb25cIjoxLFwiY2FsbHNcIjpbe1widG9vbFwiOlwicHJlcGFyZV9wcm9kdWN0X2NyZWF0aW9uXCIsXCJhcmd1bWVudHNcIjp7XCJuYW1lX2FyXCI6XCJ4XCJ9fV19JyxcbiAgICAgIFtzZWFyY2hdLFxuICAgICAgMixcbiAgICApO1xuICB9IGNhdGNoIHtcbiAgICByZWplY3RlZCA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KHJlamVjdGVkKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJzdHJ1Y3R1cmVkIHBsYW5zIHZhbGlkYXRlIHRhc2sgZGVwZW5kZW5jaWVzIGFuZCByZXF1aXJlZCBldmlkZW5jZVwiLCAoKSA9PiB7XG4gIGNvbnN0IHRvb2xzID0gW1xuICAgIEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIpISxcbiAgICBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiKSEsXG4gICAgQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwiZ2V0X3Byb2R1Y3Rfc3RvY2tcIikhLFxuICBdO1xuICBjb25zdCBjYWxscyA9IHBhcnNlU3RydWN0dXJlZFRvb2xQbGFuKFxuICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgIHZlcnNpb246IDIsXG4gICAgICBvYmplY3RpdmU6IFwiQ29ycmVsYXRlIHByb2R1Y3Qgc2FsZXMgd2l0aCBjdXJyZW50IHN0b2NrXCIsXG4gICAgICByZXF1aXJlZEV2aWRlbmNlOiBbXCJwcm9kdWN0X3N0b2NrXCJdLFxuICAgICAgdGFza3M6IFtcbiAgICAgICAge1xuICAgICAgICAgIGlkOiBcInN0b2NrXCIsXG4gICAgICAgICAgdG9vbDogXCJnZXRfcHJvZHVjdF9zdG9ja1wiLFxuICAgICAgICAgIGFyZ3VtZW50czoge1xuICAgICAgICAgICAgcHJvZHVjdF9pZHM6IFt7IGVudGl0eTogXCJwcm9kdWN0XCIsIG5hbWU6IFwiQW1lcmljYW5vXCIgfV0sXG4gICAgICAgICAgICBicmFuY2hfaWQ6IHsgZW50aXR5OiBcImJyYW5jaFwiLCBuYW1lOiBcIkNlbnRyYWxcIiB9LFxuICAgICAgICAgIH0sXG4gICAgICAgICAgZGVwZW5kc09uOiBbXCJzYWxlc1wiLCBcImJyYW5jaGVzXCJdLFxuICAgICAgICAgIHJlcXVpcmVzRXZpZGVuY2U6IFtcInByb2R1Y3RfcGVyZm9ybWFuY2VcIiwgXCJtYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIl0sXG4gICAgICAgIH0sXG4gICAgICAgIHsgaWQ6IFwic2FsZXNcIiwgdG9vbDogXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLCBhcmd1bWVudHM6IHt9IH0sXG4gICAgICAgIHtcbiAgICAgICAgICBpZDogXCJicmFuY2hlc1wiLFxuICAgICAgICAgIHRvb2w6IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICAgICAgICBhcmd1bWVudHM6IHt9LFxuICAgICAgICB9LFxuICAgICAgXSxcbiAgICB9KSxcbiAgICB0b29scyxcbiAgICAzLFxuICApO1xuICBhc3NlcnRFcXVhbHMoY2FsbHMubWFwKChjYWxsKSA9PiBjYWxsLmlkKSwgW1xuICAgIFwicGxhbl9zYWxlc1wiLFxuICAgIFwicGxhbl9icmFuY2hlc1wiLFxuICAgIFwicGxhbl9zdG9ja1wiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzWzJdLmRlcGVuZHNPbiwgW1wicGxhbl9zYWxlc1wiLCBcInBsYW5fYnJhbmNoZXNcIl0pO1xuICBhc3NlcnRFcXVhbHMoY2FsbHNbMl0ucGxhblJlcXVpcmVkRXZpZGVuY2UsIFtcInByb2R1Y3Rfc3RvY2tcIl0pO1xuICBsZXQgbWlzc2luZ0V2aWRlbmNlUmVqZWN0ZWQgPSBmYWxzZTtcbiAgdHJ5IHtcbiAgICBwYXJzZVN0cnVjdHVyZWRUb29sUGxhbihcbiAgICAgIEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgdmVyc2lvbjogMixcbiAgICAgICAgb2JqZWN0aXZlOiBcIkJhZCBwbGFuXCIsXG4gICAgICAgIHRhc2tzOiBbe1xuICAgICAgICAgIGlkOiBcInN0b2NrXCIsXG4gICAgICAgICAgdG9vbDogXCJnZXRfcHJvZHVjdF9zdG9ja1wiLFxuICAgICAgICAgIGFyZ3VtZW50czoge1xuICAgICAgICAgICAgcHJvZHVjdF9pZHM6IFt7IGVudGl0eTogXCJwcm9kdWN0XCIsIG5hbWU6IFwiQW1lcmljYW5vXCIgfV0sXG4gICAgICAgICAgICBicmFuY2hfaWQ6IHsgZW50aXR5OiBcImJyYW5jaFwiLCBuYW1lOiBcIkNlbnRyYWxcIiB9LFxuICAgICAgICAgIH0sXG4gICAgICAgICAgcmVxdWlyZXNFdmlkZW5jZTogW1widW5rbm93bl9ldmlkZW5jZVwiXSxcbiAgICAgICAgfV0sXG4gICAgICB9KSxcbiAgICAgIHRvb2xzLFxuICAgICAgMyxcbiAgICApO1xuICB9IGNhdGNoIHtcbiAgICBtaXNzaW5nRXZpZGVuY2VSZWplY3RlZCA9IHRydWU7XG4gIH1cbiAgYXNzZXJ0KG1pc3NpbmdFdmlkZW5jZVJlamVjdGVkKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJzdHJ1Y3R1cmVkIHBsYW4gc2NoZWR1bGVyIHdhaXRzIGZvciB2ZXJpZmllZCBldmlkZW5jZSBkZXBlbmRlbmNpZXNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IGV4ZWN1dGVkOiBzdHJpbmdbXSA9IFtdO1xuICBjb25zdCBwbGFuID0ge1xuICAgIHZlcnNpb246IDIsXG4gICAgb2JqZWN0aXZlOiBcIkFuYWx5emUgcHJvZHVjdCBzYWxlcyBhbmQgaW52ZW50b3J5XCIsXG4gICAgcmVxdWlyZWRFdmlkZW5jZTogW1wicHJvZHVjdF9zdG9ja1wiXSxcbiAgICB0YXNrczogW1xuICAgICAge1xuICAgICAgICBpZDogXCJzdG9ja1wiLFxuICAgICAgICB0b29sOiBcImdldF9wcm9kdWN0X3N0b2NrXCIsXG4gICAgICAgIGFyZ3VtZW50czoge1xuICAgICAgICAgIHByb2R1Y3RfaWRzOiBbeyBlbnRpdHk6IFwicHJvZHVjdFwiLCBuYW1lOiBcIkFtZXJpY2Fub1wiIH1dLFxuICAgICAgICAgIGJyYW5jaF9pZDogeyBlbnRpdHk6IFwiYnJhbmNoXCIsIG5hbWU6IFwiQ2VudHJhbFwiIH0sXG4gICAgICAgIH0sXG4gICAgICAgIGRlcGVuZHNPbjogW1wic2FsZXNcIiwgXCJicmFuY2hlc1wiXSxcbiAgICAgICAgcmVxdWlyZXNFdmlkZW5jZTogW1wicHJvZHVjdF9wZXJmb3JtYW5jZVwiLCBcIm1hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiXSxcbiAgICAgIH0sXG4gICAgICB7IGlkOiBcInNhbGVzXCIsIHRvb2w6IFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIiwgYXJndW1lbnRzOiB7fSB9LFxuICAgICAgeyBpZDogXCJicmFuY2hlc1wiLCB0b29sOiBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsIGFyZ3VtZW50czoge30gfSxcbiAgICBdLFxuICB9O1xuICBsZXQgbW9kZWxUdXJucyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkFuYWx5emUgcHJvZHVjdCBzYWxlcyBhbmQgaW52ZW50b3J5XCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PiB7XG4gICAgICBtb2RlbFR1cm5zKys7XG4gICAgICBpZiAobW9kZWxUdXJucyA9PT0gMSkgdGhyb3cgbmV3IEVycm9yKFwiaW52YWxpZF9wcm92aWRlcl9yZXNwb25zZVwiKTtcbiAgICAgIHJldHVybiB7IHRleHQ6IFwiU2FsZXMgYW5kIHN0b2NrIGV2aWRlbmNlIGFyZSB2ZXJpZmllZC5cIiB9O1xuICAgIH0sXG4gICAgYXNrU3RydWN0dXJlZFBsYW46IGFzeW5jICgpID0+ICh7IHRleHQ6IEpTT04uc3RyaW5naWZ5KHBsYW4pIH0pLFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PiB7XG4gICAgICBleGVjdXRlZC5wdXNoKHRvb2wubmFtZSk7XG4gICAgICBpZiAodG9vbC5uYW1lID09PSBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIpIHtcbiAgICAgICAgcmV0dXJuIHsgcHJvZHVjdHM6IFt7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCwgbmFtZV9lbjogXCJBbWVyaWNhbm9cIiB9XSB9O1xuICAgICAgfVxuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiKSB7XG4gICAgICAgIHJldHVybiBbeyBpZDogYnJhbmNoSWQsIG5hbWVfZW46IFwiQ2VudHJhbFwiLCBpc19hY3RpdmU6IHRydWUgfV07XG4gICAgICB9XG4gICAgICByZXR1cm4ge1xuICAgICAgICBicmFuY2g6IHsgaWQ6IGJyYW5jaElkIH0sXG4gICAgICAgIHByb2R1Y3RzOiBbeyBwcm9kdWN0X2lkOiBwcm9kdWN0SWQgfV0sXG4gICAgICB9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoZXhlY3V0ZWQuc2xpY2UoMCwgMikuc29ydCgpLCBbXG4gICAgXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLFxuICAgIFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhleGVjdXRlZFsyXSwgXCJnZXRfcHJvZHVjdF9zdG9ja1wiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJjb21wbGV0ZWRcIik7XG4gIGFzc2VydChyZXN1bHQucGxhbm5pbmdTb3VyY2VzLmluY2x1ZGVzKFwic3RydWN0dXJlZF9tb2RlbFwiKSk7XG59KTtcblxuRGVuby50ZXN0KFwibWFsZm9ybWVkIG5hdGl2ZSB0b29sIHJlc3BvbnNlIHJlY292ZXJzIG9ubHkgdGhyb3VnaCB2YWxpZGF0ZWQgc3RydWN0dXJlZCBwbGFuXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGV4ZWN1dGVkID0gXCJcIjtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwi2KfYqNit2Ksg2LnZhiDZhNin2KrZitmHXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PiB7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJpbnZhbGlkX3Byb3ZpZGVyX3Jlc3BvbnNlXCIpO1xuICAgIH0sXG4gICAgYXNrU3RydWN0dXJlZFBsYW46IGFzeW5jICgpID0+ICh7XG4gICAgICB0ZXh0OlxuICAgICAgICAne1widmVyc2lvblwiOjEsXCJjYWxsc1wiOlt7XCJ0b29sXCI6XCJzZWFyY2hfY2F0YWxvZ1wiLFwiYXJndW1lbnRzXCI6e1wicXVlcnlcIjpcItmE2KfYqtmK2YdcIn19XX0nLFxuICAgIH0pLFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PiB7XG4gICAgICBleGVjdXRlZCA9IHRvb2wubmFtZTtcbiAgICAgIHJldHVybiB7IHByb2R1Y3RzOiBbXSwgY2F0ZWdvcmllczogW10gfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGV4ZWN1dGVkLCBcInNlYXJjaF9jYXRhbG9nXCIpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlWzBdLCB7IHRvb2w6IFwic2VhcmNoX2NhdGFsb2dcIiwgb2s6IHRydWUgfSk7XG59KTtcblxuRGVuby50ZXN0KFwiZXhwbGljaXQgcHJvZHVjdCBwcmV2aWV3IHJlY292ZXJ5IHJlc29sdmVzIGNhdGVnb3J5IGZyb20gdmVyaWZpZWQgY2F0YWxvZyBkYXRhXCIsICgpID0+IHtcbiAgY29uc3QgdG9vbHMgPSBBRE1JTl9BR0VOVF9UT09MUy5maWx0ZXIoKHRvb2wpID0+XG4gICAgW1wic2VhcmNoX2NhdGFsb2dcIiwgXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIl0uaW5jbHVkZXModG9vbC5uYW1lKVxuICApO1xuICBjb25zdCBtZXNzYWdlcyA9IFt7XG4gICAgcm9sZTogXCJ1c2VyXCIgYXMgY29uc3QsXG4gICAgY29udGVudDpcbiAgICAgICfYrNmH2LIg2YXYudin2YrZhtipINmB2YLYtyDZhNil2YbYtNin2KEg2YXZhtiq2Kwg2KfYrtiq2KjYp9ixINio2KfYs9mFIFwiQUlfVEVTVF9PTkxZXzEyM1wiINmI2KfZhNin2LPZhSDYp9mE2LnYsdio2YogXCLYp9iu2KrYqNin2LEg2KfZhNmI2YPZitmEIDEyM1wi2Iwg2KjYs9i52LEgMSDYsdmK2KfZhNiMINi22YXZhiDZgdim2KkgXCLYp9iu2KrYqNin2LEg2YXYsdit2YTZiiAxLjMgKNi62YrYsSDZhti02LcpXCIuJyxcbiAgfV07XG4gIGNvbnN0IHNlYXJjaCA9IGJ1aWxkRXhwbGljaXRQcm9kdWN0Q3JlYXRpb25QbGFuKG1lc3NhZ2VzLCB0b29scywge30pO1xuICBhc3NlcnRFcXVhbHMoc2VhcmNoPy5bMF0ubmFtZSwgXCJzZWFyY2hfY2F0YWxvZ1wiKTtcbiAgY29uc3QgcHJldmlldyA9IGJ1aWxkRXhwbGljaXRQcm9kdWN0Q3JlYXRpb25QbGFuKG1lc3NhZ2VzLCB0b29scywge1xuICAgIGNhdGFsb2dfc2VhcmNoOiB7XG4gICAgICBwcm9kdWN0czogW10sXG4gICAgICBjYXRlZ29yaWVzOiBbe1xuICAgICAgICBpZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICAgICAgbmFtZV9hcjogXCLYp9iu2KrYqNin2LEg2YXYsdit2YTZiiAxLjMgKNi62YrYsSDZhti02LcpXCIsXG4gICAgICAgIG5hbWVfZW46IFwiUEhBU0UgMS4zIFRFU1QgT05MWSAtIElOQUNUSVZFXCIsXG4gICAgICB9XSxcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHByZXZpZXc/LlswXS5uYW1lLCBcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIEpTT04ucGFyc2UocHJldmlldyFbMF0uYXJndW1lbnRzKS5jYXRlZ29yeV9pZCxcbiAgICBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImRldGVybWluaXN0aWMgQXJhYmljIGNhdGFsb2cgc2VhcmNoIGV4dHJhY3RzIG9ubHkgdGhlIHJlcXVlc3RlZCBzZWFyY2ggdGVybVwiLCAoKSA9PiB7XG4gIGNvbnN0IHNlYXJjaCA9IEFETUlOX0FHRU5UX1RPT0xTLmZpbHRlcigodG9vbCkgPT5cbiAgICB0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGFsb2dcIlxuICApO1xuICBjb25zdCByZXN1bHQgPSBidWlsZEV4cGxpY2l0Q2F0YWxvZ1NlYXJjaFBsYW4oW1xuICAgIHtcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDogXCLYqtit2YLZgiDZhdmGINi52K/ZhSDZiNis2YjYryDYp9mE2YXZhtiq2KwgQUlfVEVTVF9DQU5DRUxfT05MWV8xMjMg2YHZiiDYp9mE2YPYqtin2YTZiNisXCIsXG4gICAgfSxcbiAgXSwgc2VhcmNoKTtcbiAgYXNzZXJ0RXF1YWxzKEpTT04ucGFyc2UocmVzdWx0IVswXS5hcmd1bWVudHMpLCB7XG4gICAgcXVlcnk6IFwiQUlfVEVTVF9DQU5DRUxfT05MWV8xMjNcIixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBidWlsZEV4cGxpY2l0Q2F0YWxvZ1NlYXJjaFBsYW4oW1xuICAgICAgeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJoZWxwIG1lIHRoaW5rIGFib3V0IHByb2R1Y3RzXCIgfSxcbiAgICBdLCBzZWFyY2gpLFxuICAgIG51bGwsXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwicmF0ZSBsaW1pdCBpcyBub3QgcmV0cmllZCB0aHJvdWdoIHRoZSBzdHJ1Y3R1cmVkIHJlY292ZXJ5IHBhdGhcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgZmFsbGJhY2tzID0gMDtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChcbiAgICBbeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCJTaG93IHNhbGVzXCIgfV0sXG4gICAge1xuICAgICAgYXNrOiBhc3luYyAoKSA9PiB7XG4gICAgICAgIHRocm93IG5ldyBFcnJvcihcInByb3ZpZGVyX2h0dHBfNDI5XCIpO1xuICAgICAgfSxcbiAgICAgIGFza1N0cnVjdHVyZWRQbGFuOiBhc3luYyAoKSA9PiB7XG4gICAgICAgIGZhbGxiYWNrcysrO1xuICAgICAgICByZXR1cm4geyB0ZXh0OiBcInt9XCIgfTtcbiAgICAgIH0sXG4gICAgICBleGVjdXRlOiBhc3luYyAoKSA9PiBudWxsLFxuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhmYWxsYmFja3MsIDApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnN0YXRlLCBcImJsb2NrZWRcIik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2VbMF0sIHsgdG9vbDogXCJwcm92aWRlcl9yYXRlX2xpbWl0ZWRcIiwgb2s6IGZhbHNlIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImV4cGxpY2l0IHByb2R1Y3QgcHJldmlldyBjYW4gcmVjb3ZlciBkZXRlcm1pbmlzdGljYWxseSBhZnRlciByYXRlIGxpbWl0XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgdG9vbHMgPSBBRE1JTl9BR0VOVF9UT09MUy5maWx0ZXIoKHRvb2wpID0+XG4gICAgW1wic2VhcmNoX2NhdGFsb2dcIiwgXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIl0uaW5jbHVkZXModG9vbC5uYW1lKVxuICApO1xuICBjb25zdCBtZXNzYWdlcyA9IFt7XG4gICAgcm9sZTogXCJ1c2VyXCIgYXMgY29uc3QsXG4gICAgY29udGVudDpcbiAgICAgICfYrNmH2LIg2YXYudin2YrZhtipINmB2YLYtyDZhNil2YbYtNin2KEg2YXZhtiq2Kwg2KfYrtiq2KjYp9ixINio2KfYs9mFIFwiQUlfVEVTVF9PTkxZXzEyM1wiINmI2KfZhNin2LPZhSDYp9mE2LnYsdio2YogXCLYp9iu2KrYqNin2LEg2KfZhNmI2YPZitmEIDEyM1wi2Iwg2KjYs9i52LEgMSDYsdmK2KfZhNiMINi22YXZhiDZgdim2KkgXCLYp9iu2KrYqNin2LEg2YXYsdit2YTZiiAxLjMgKNi62YrYsSDZhti02LcpXCIuJyxcbiAgfV07XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQobWVzc2FnZXMsIHtcbiAgICBhc2s6IGFzeW5jICgpID0+IHtcbiAgICAgIHRocm93IG5ldyBFcnJvcihcInByb3ZpZGVyX2h0dHBfNDI5XCIpO1xuICAgIH0sXG4gICAgZGV0ZXJtaW5pc3RpY1BsYW46IChoaXN0b3J5LCBvZmZlcmVkLCBjb250ZXh0KSA9PlxuICAgICAgYnVpbGRFeHBsaWNpdFByb2R1Y3RDcmVhdGlvblBsYW4oaGlzdG9yeSwgb2ZmZXJlZCwgY29udGV4dCksXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wpID0+XG4gICAgICB0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGFsb2dcIlxuICAgICAgICA/IHtcbiAgICAgICAgICB0b3RhbDogMCxcbiAgICAgICAgICBwcm9kdWN0czogW10sXG4gICAgICAgICAgY2F0ZWdvcmllczogW3tcbiAgICAgICAgICAgIGlkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiLFxuICAgICAgICAgICAgbmFtZV9hcjogXCLYp9iu2KrYqNin2LEg2YXYsdit2YTZiiAxLjMgKNi62YrYsSDZhti02LcpXCIsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7IHByZXZpZXdfaWQ6IFwicHJldmlldy1vbmx5XCIgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiAhPT0gdW5kZWZpbmVkLCB0cnVlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZS5tYXAoKGVudHJ5KSA9PiBlbnRyeS50b29sKSwgW1xuICAgIFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICBcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiLFxuICBdKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJSUEMgZXhlY3V0aW9uIHVzZXMgb25seSB0aGUgcmVnaXN0ZXJlZCBwcm9jZWR1cmUgYW5kIG1hcHBlZCBhcmd1bWVudHNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgbmFtZSA9IFwiXCI7XG4gIGxldCBhcmdzOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiA9IHt9O1xuICBjb25zdCBjYWxsID0gY3JlYXRlQ2FsbGVyUnBjKHtcbiAgICBycGM6IGFzeW5jIChycGNOYW1lLCBycGNBcmdzKSA9PiB7XG4gICAgICBuYW1lID0gcnBjTmFtZTtcbiAgICAgIGFyZ3MgPSBycGNBcmdzO1xuICAgICAgcmV0dXJuIHsgZGF0YTogeyBvcmRlcnM6IDQgfSwgZXJyb3I6IG51bGwgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgdG9vbCA9IEFETUlOX0FHRU5UX1RPT0xTLmZpbmQoKGl0ZW0pID0+XG4gICAgaXRlbS5uYW1lID09PSBcImdldF9vcmRlcl9tZXRyaWNzXCJcbiAgKSE7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGNhbGwodG9vbCwgeyBmcm9tOiBcIjIwMjYtMDEtMDFUMDA6MDA6MDBaXCIgfSk7XG4gIGFzc2VydEVxdWFscyhuYW1lLCBcImFkbWluX2Fzc2lzdGFudF9vcmRlcl9tZXRyaWNzXCIpO1xuICBhc3NlcnRFcXVhbHMoYXJncywge1xuICAgIHBfZnJvbTogXCIyMDI2LTAxLTAxVDAwOjAwOjAwWlwiLFxuICAgIHBfdW50aWw6IG51bGwsXG4gICAgcF9icmFuY2hfaWQ6IG51bGwsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7IG9yZGVyczogNCB9KTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm9kdWN0IG9wdGlvbiBSUEMgcHJvamVjdHMgb25seSBib3VuZGVkIHJldmlld2VkIGZpZWxkc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJnZXRfcHJvZHVjdF9vcHRpb25zXCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGxldCBycGNOYW1lID0gXCJcIjtcbiAgbGV0IHJwY0FyZ3M6IFJlY29yZDxzdHJpbmcsIHVua25vd24+ID0ge307XG4gIGNvbnN0IGNhbGwgPSBjcmVhdGVDYWxsZXJScGMoe1xuICAgIHJwYzogYXN5bmMgKG5hbWUsIGFyZ3MpID0+IHtcbiAgICAgIHJwY05hbWUgPSBuYW1lO1xuICAgICAgcnBjQXJncyA9IGFyZ3M7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBkYXRhOiB7XG4gICAgICAgICAgcHJvZHVjdDoge1xuICAgICAgICAgICAgaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDMxXCIsXG4gICAgICAgICAgICBuYW1lX2VuOiBcIkljZWQgbGF0dGVcIixcbiAgICAgICAgICAgIGJhc2VfcHJpY2U6IDIwLFxuICAgICAgICAgICAgc3VwcGxpZXJfY29zdDogOSxcbiAgICAgICAgICB9LFxuICAgICAgICAgIGdyb3VwX2NvdW50OiAxLFxuICAgICAgICAgIHZhbHVlX2NvdW50OiAxLFxuICAgICAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICAgICAgZ3JvdXBzOiBbe1xuICAgICAgICAgICAgaWQ6IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDMyXCIsXG4gICAgICAgICAgICBuYW1lX2VuOiBcIlNpemVcIixcbiAgICAgICAgICAgIHNlbGVjdGlvbl90eXBlOiBcInNpbmdsZVwiLFxuICAgICAgICAgICAgaXNfcmVxdWlyZWQ6IGZhbHNlLFxuICAgICAgICAgICAgdmFsdWVzOiBbe1xuICAgICAgICAgICAgICBpZDogXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMzNcIixcbiAgICAgICAgICAgICAgbmFtZV9lbjogXCJMYXJnZVwiLFxuICAgICAgICAgICAgICBwcmljZV9kZWx0YTogMyxcbiAgICAgICAgICAgICAgaXNfcHJpY2Vfb3ZlcnJpZGU6IHRydWUsXG4gICAgICAgICAgICAgIGlzX2RlZmF1bHQ6IHRydWUsXG4gICAgICAgICAgICAgIGludGVybmFsX25vdGU6IFwib21pdFwiLFxuICAgICAgICAgICAgfV0sXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgICAgIGVycm9yOiBudWxsLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgY2FsbChjYXBhYmlsaXR5LCB7XG4gICAgcHJvZHVjdF9pZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMzFcIixcbiAgfSkgYXMgUmVjb3JkPHN0cmluZywgYW55PjtcbiAgYXNzZXJ0RXF1YWxzKHJwY05hbWUsIFwiYWRtaW5fYXNzaXN0YW50X3Byb2R1Y3Rfb3B0aW9uc1wiKTtcbiAgYXNzZXJ0RXF1YWxzKHJwY0FyZ3MsIHtcbiAgICBwX3Byb2R1Y3RfaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDMxXCIsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnByb2R1Y3Quc3VwcGxpZXJfY29zdCwgdW5kZWZpbmVkKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5ncm91cHNbMF0udmFsdWVzWzBdLmludGVybmFsX25vdGUsIHVuZGVmaW5lZCk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuZ3JvdXBzWzBdLnZhbHVlc1swXS5wcmljZV9kZWx0YSwgMyk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuZ3JvdXBzWzBdLnZhbHVlc1swXS5pc19wcmljZV9vdmVycmlkZSwgdHJ1ZSk7XG59KTtcblxuRGVuby50ZXN0KFwiY2F0YWxvZyBhbmQgYnJhbmNoIHRvb2wgb3V0cHV0cyBleHBvc2Ugb25seSByZXZpZXdlZCBmaWVsZHNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCBjYWxsID0gY3JlYXRlQ2FsbGVyUnBjKHtcbiAgICBycGM6IGFzeW5jIChuYW1lKSA9PlxuICAgICAgbmFtZSA9PT0gXCJhZG1pbl9jYXRhbG9nX3NuYXBzaG90XCJcbiAgICAgICAgPyB7XG4gICAgICAgICAgZGF0YToge1xuICAgICAgICAgICAgcHJvZHVjdHM6IFt7XG4gICAgICAgICAgICAgIGlkOiBcInBcIixcbiAgICAgICAgICAgICAgbmFtZV9hcjogXCLZhNin2KrZitmHXCIsXG4gICAgICAgICAgICAgIGJhc2VfcHJpY2U6IDIyLFxuICAgICAgICAgICAgICBzZWNyZXQ6IFwib21pdFwiLFxuICAgICAgICAgICAgfV0sXG4gICAgICAgICAgICBjYXRlZ29yaWVzOiBbeyBpZDogXCJjXCIsIG5hbWVfYXI6IFwi2YLZh9mI2KlcIiwgc2VjcmV0OiBcIm9taXRcIiB9XSxcbiAgICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgICAgcHJpdmF0ZTogXCJvbWl0XCIsXG4gICAgICAgICAgfSxcbiAgICAgICAgICBlcnJvcjogbnVsbCxcbiAgICAgICAgfVxuICAgICAgICA6IHtcbiAgICAgICAgICBkYXRhOiB7XG4gICAgICAgICAgICBicmFuY2hlczogW3tcbiAgICAgICAgICAgICAgaWQ6IFwiYlwiLFxuICAgICAgICAgICAgICBjb2RlOiBcIkpFRFwiLFxuICAgICAgICAgICAgICBuYW1lX2FyOiBcItis2K/YqVwiLFxuICAgICAgICAgICAgICBvcGVuc19hdDogXCIwODowMFwiLFxuICAgICAgICAgICAgICBjbG9zZXNfYXQ6IFwiMjI6MDBcIixcbiAgICAgICAgICAgICAgcGhvbmU6IFwib21pdFwiLFxuICAgICAgICAgICAgfV0sXG4gICAgICAgICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgICAgICAgbWV0cmljczogeyB0b3RhbDogMSwgYWN0aXZlOiAxLCBwcml2YXRlOiBcIm9taXRcIiB9LFxuICAgICAgICAgICAgcHJpdmF0ZTogXCJvbWl0XCIsXG4gICAgICAgICAgfSxcbiAgICAgICAgICBlcnJvcjogbnVsbCxcbiAgICAgICAgfSxcbiAgfSk7XG4gIGNvbnN0IGNhdGFsb2cgPSBhd2FpdCBjYWxsKFxuICAgIEFETUlOX0FHRU5UX1RPT0xTLmZpbmQoKHRvb2wpID0+IHRvb2wubmFtZSA9PT0gXCJzZWFyY2hfY2F0YWxvZ1wiKSEsXG4gICAgeyBxdWVyeTogXCLZhNin2KrZitmHXCIgfSxcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKGNhdGFsb2csIHtcbiAgICBicmFuY2hfaWQ6IG51bGwsXG4gICAgdG90YWw6IDEsXG4gICAgcHJvZHVjdHM6IFt7IGlkOiBcInBcIiwgbmFtZV9hcjogXCLZhNin2KrZitmHXCIsIGJhc2VfcHJpY2U6IDIyIH1dLFxuICAgIGNhdGVnb3JpZXM6IFt7IGlkOiBcImNcIiwgbmFtZV9hcjogXCLZgtmH2YjYqVwiIH1dLFxuICB9KTtcbiAgY29uc3QgYnJhbmNoZXMgPSBhd2FpdCBjYWxsKFxuICAgIEFETUlOX0FHRU5UX1RPT0xTLmZpbmQoKHRvb2wpID0+IHRvb2wubmFtZSA9PT0gXCJsaXN0X2F1dGhvcml6ZWRfYnJhbmNoZXNcIikhLFxuICAgIHt9LFxuICApO1xuICBjb25zdCBicmFuY2hUb29sID0gQURNSU5fQUdFTlRfVE9PTFMuZmluZCgodG9vbCkgPT5cbiAgICB0b29sLm5hbWUgPT09IFwibGlzdF9hdXRob3JpemVkX2JyYW5jaGVzXCJcbiAgKSE7XG4gIGFzc2VydEVxdWFscyhbYnJhbmNoVG9vbC5wZXJtaXNzaW9uLCBicmFuY2hUb29sLnJwY10sIFtcbiAgICBcInNldHRpbmdzLndyaXRlXCIsXG4gICAgXCJhZG1pbl9hc3Npc3RhbnRfbWFuYWdlZF9icmFuY2hlc1wiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKGJyYW5jaGVzLCB7XG4gICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICBtZXRyaWNzOiB7IHRvdGFsOiAxLCBhY3RpdmU6IDEgfSxcbiAgICBicmFuY2hlczogW3tcbiAgICAgIGlkOiBcImJcIixcbiAgICAgIGNvZGU6IFwiSkVEXCIsXG4gICAgICBuYW1lX2FyOiBcItis2K/YqVwiLFxuICAgICAgb3BlbnNfYXQ6IFwiMDg6MDBcIixcbiAgICAgIGNsb3Nlc19hdDogXCIyMjowMFwiLFxuICAgIH1dLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGJ1aWxkQWdlbnRSZXN1bHRDYXJkKGJyYW5jaFRvb2wubmFtZSwgYnJhbmNoZXMpPy5kYXRhLCB7XG4gICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICBtZXRyaWNzOiB7IHRvdGFsOiAxLCBhY3RpdmU6IDEgfSxcbiAgICByb3dzOiBbe1xuICAgICAgY29kZTogXCJKRURcIixcbiAgICAgIG5hbWVfYXI6IFwi2KzYr9ipXCIsXG4gICAgICBvcGVuc19hdDogXCIwODowMFwiLFxuICAgICAgY2xvc2VzX2F0OiBcIjIyOjAwXCIsXG4gICAgfV0sXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcIm9yZGVyIHNlYXJjaCByZXNwb25zZSBpcyBwcm9qZWN0ZWQgYmVmb3JlIHJlYWNoaW5nIHRoZSBtb2RlbFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGNhbGwgPSBjcmVhdGVDYWxsZXJScGMoe1xuICAgIHJwYzogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGRhdGE6IHtcbiAgICAgICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICAgICAgcmF3X3NlY3JldDogXCJvbWl0XCIsXG4gICAgICAgIHJvd3M6IFt7XG4gICAgICAgICAgb3JkZXJfbnVtYmVyOiBcIkEtMTAwXCIsXG4gICAgICAgICAgc3RhdHVzOiBcInJlYWR5XCIsXG4gICAgICAgICAgY3VzdG9tZXJfbmFtZTogXCJBaG1lZFwiLFxuICAgICAgICAgIGl0ZW1zOiBbeyBwcm9kdWN0X25hbWVfZW46IFwiTGF0dGVcIiwgcXVhbnRpdHk6IDEgfV0sXG4gICAgICAgICAgY2FuY2VsbGF0aW9uX25vdGU6IFwib21pdFwiLFxuICAgICAgICB9XSxcbiAgICAgIH0sXG4gICAgICBlcnJvcjogbnVsbCxcbiAgICB9KSxcbiAgfSk7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IGNhbGwoXG4gICAgQURNSU5fQUdFTlRfVE9PTFMuZmluZCgoaXRlbSkgPT4gaXRlbS5uYW1lID09PSBcInNlYXJjaF9vcmRlcnNcIikhLFxuICAgIHsgcXVlcnk6IFwiQS0xMDBcIiB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LCB7XG4gICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICByb3dzOiBbe1xuICAgICAgb3JkZXJfbnVtYmVyOiBcIkEtMTAwXCIsXG4gICAgICBzdGF0dXM6IFwicmVhZHlcIixcbiAgICAgIGN1c3RvbWVyX25hbWU6IFwiQWhtZWRcIixcbiAgICAgIGl0ZW1zOiBbeyBwcm9kdWN0X25hbWVfZW46IFwiTGF0dGVcIiwgcXVhbnRpdHk6IDEgfV0sXG4gICAgfV0sXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImludmVudG9yeSB0b29scyB1c2Ugc2NvcGVkIFJQQ3MgYW5kIG9taXQgdW5yZXZpZXdlZCBub3Rlc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGJ5TmFtZSA9IG5ldyBNYXAoQURNSU5fQUdFTlRfVE9PTFMubWFwKCh0b29sKSA9PiBbdG9vbC5uYW1lLCB0b29sXSkpO1xuICBjb25zdCBtZXRyaWNzID0gYnlOYW1lLmdldChcImdldF9pbnZlbnRvcnlfbWV0cmljc1wiKSE7XG4gIGNvbnN0IGRpcmVjdG9yeSA9IGJ5TmFtZS5nZXQoXCJzZWFyY2hfaW52ZW50b3J5X21hdGVyaWFsc1wiKSE7XG4gIGFzc2VydEVxdWFscyhbbWV0cmljcy5wZXJtaXNzaW9uLCBtZXRyaWNzLnJwY10sIFtcbiAgICBcImludmVudG9yeS5yZWFkXCIsXG4gICAgXCJhZG1pbl9pbnZlbnRvcnlfbWV0cmljc1wiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKG1ldHJpY3MuYXJncyh7fSksIHsgcF9icmFuY2hfaWQ6IG51bGwgfSk7XG4gIGFzc2VydEVxdWFscyhbZGlyZWN0b3J5LnBlcm1pc3Npb24sIGRpcmVjdG9yeS5ycGNdLCBbXG4gICAgXCJpbnZlbnRvcnkucmVhZFwiLFxuICAgIFwiYWRtaW5faW52ZW50b3J5X2RpcmVjdG9yeVwiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKGRpcmVjdG9yeS5hcmdzKHsgcXVlcnk6IFwibWlsa1wiLCBzdGF0dXM6IFwibG93XCIgfSksIHtcbiAgICBwX3NlYXJjaDogXCJtaWxrXCIsXG4gICAgcF9jYXRlZ29yeTogbnVsbCxcbiAgICBwX3N0YXR1czogXCJsb3dcIixcbiAgICBwX2JyYW5jaF9pZDogbnVsbCxcbiAgICBwX2xpbWl0OiAyMCxcbiAgICBwX29mZnNldDogMCxcbiAgfSk7XG5cbiAgY29uc3QgY2FsbCA9IGNyZWF0ZUNhbGxlclJwYyh7XG4gICAgcnBjOiBhc3luYyAoKSA9PiAoe1xuICAgICAgZGF0YToge1xuICAgICAgICB0b3RhbDogMSxcbiAgICAgICAgc2VjcmV0OiBcIm9taXRcIixcbiAgICAgICAgcm93czogW3tcbiAgICAgICAgICBpZDogXCJtYXRlcmlhbC0xXCIsXG4gICAgICAgICAgbmFtZV9lbjogXCJXaG9sZSBtaWxrXCIsXG4gICAgICAgICAgcXVhbnRpdHlfb25faGFuZDogMixcbiAgICAgICAgICBzdGF0dXM6IFwibG93XCIsXG4gICAgICAgICAgbm90ZXM6IFwicHJpdmF0ZSBvcGVyYXRpb25hbCBub3RlXCIsXG4gICAgICAgIH1dLFxuICAgICAgfSxcbiAgICAgIGVycm9yOiBudWxsLFxuICAgIH0pLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGF3YWl0IGNhbGwoZGlyZWN0b3J5LCB7IHF1ZXJ5OiBcIm1pbGtcIiB9KSwge1xuICAgIHRvdGFsOiAxLFxuICAgIHJvd3M6IFt7XG4gICAgICBpZDogXCJtYXRlcmlhbC0xXCIsXG4gICAgICBuYW1lX2VuOiBcIldob2xlIG1pbGtcIixcbiAgICAgIHF1YW50aXR5X29uX2hhbmQ6IDIsXG4gICAgICBzdGF0dXM6IFwibG93XCIsXG4gICAgfV0sXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImtpdGNoZW4gYW5kIHJldmlldyBtZXRyaWNzIHJldXNlIHNjb3BlZCBhZG1pbiBSUENzIGFuZCBwcm9qZWN0IGFnZ3JlZ2F0ZXMgb25seVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGtpdGNoZW4gPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJnZXRfa2l0Y2hlbl9tZXRyaWNzXCIpITtcbiAgY29uc3QgcmV2aWV3cyA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcImdldF9yZXZpZXdfbWV0cmljc1wiKSE7XG4gIGFzc2VydEVxdWFscyhba2l0Y2hlbi5wZXJtaXNzaW9uLCBraXRjaGVuLnJpc2ssIGtpdGNoZW4ucnBjXSwgW1xuICAgIFwia2l0Y2hlbi5yZWFkXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX2tpdGNoZW5fbWV0cmljc1wiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKFtyZXZpZXdzLnBlcm1pc3Npb24sIHJldmlld3MucmlzaywgcmV2aWV3cy5ycGNdLCBbXG4gICAgXCJyZXZpZXdzLm1vZGVyYXRlXCIsXG4gICAgXCJyZWFkX29ubHlcIixcbiAgICBcImFkbWluX3Jldmlld19tZXRyaWNzXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoa2l0Y2hlbi5hcmdzKHt9KSwgeyBwX2JyYW5jaF9pZDogbnVsbCB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJldmlld3MuYXJncyh7fSksIHt9KTtcbiAgY29uc3QgYnJhbmNoSWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiO1xuICBhc3NlcnRFcXVhbHMoa2l0Y2hlbi5hcmdzKHsgYnJhbmNoX2lkOiBicmFuY2hJZCB9KSwge1xuICAgIHBfYnJhbmNoX2lkOiBicmFuY2hJZCxcbiAgfSk7XG4gIGNvbnN0IGNhbGxzOiBBcnJheTxbc3RyaW5nLCBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPl0+ID0gW107XG4gIGNvbnN0IGNhbGwgPSBjcmVhdGVDYWxsZXJScGMoe1xuICAgIHJwYzogYXN5bmMgKG5hbWUsIGFyZ3MpID0+IHtcbiAgICAgIGNhbGxzLnB1c2goW25hbWUsIGFyZ3NdKTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGRhdGE6IG5hbWUgPT09IFwiYWRtaW5fa2l0Y2hlbl9tZXRyaWNzXCJcbiAgICAgICAgICA/IHtcbiAgICAgICAgICAgIHF1ZXVlZDogMyxcbiAgICAgICAgICAgIGxhdGU6IDEsXG4gICAgICAgICAgICBhdmdfcHJlcF9taW51dGVzOiA4LjUsXG4gICAgICAgICAgICB0aWNrZXRfaWRzOiBbXCJzZWNyZXRcIl0sXG4gICAgICAgICAgfVxuICAgICAgICAgIDoge1xuICAgICAgICAgICAgdG90YWw6IDIwLFxuICAgICAgICAgICAgYXZlcmFnZV9yYXRpbmc6IDQuMixcbiAgICAgICAgICAgIGRpc3RyaWJ1dGlvbjogeyBcIjFcIjogMSwgXCIyXCI6IDIsIFwiM1wiOiAzLCBcIjRcIjogNCwgXCI1XCI6IDEwIH0sXG4gICAgICAgICAgICByZXZpZXdfdGV4dDogXCJwcml2YXRlXCIsXG4gICAgICAgICAgfSxcbiAgICAgICAgZXJyb3I6IG51bGwsXG4gICAgICB9O1xuICAgIH0sXG4gIH0pO1xuICBjb25zdCBraXRjaGVuUmVzdWx0ID0gYXdhaXQgY2FsbChraXRjaGVuLCB7IGJyYW5jaF9pZDogYnJhbmNoSWQgfSk7XG4gIGFzc2VydEVxdWFscyhraXRjaGVuUmVzdWx0LCB7IHF1ZXVlZDogMywgbGF0ZTogMSwgYXZnX3ByZXBfbWludXRlczogOC41IH0pO1xuICBjb25zdCByZXZpZXdSZXN1bHQgPSBhd2FpdCBjYWxsKHJldmlld3MsIHt9KTtcbiAgYXNzZXJ0RXF1YWxzKHJldmlld1Jlc3VsdCwge1xuICAgIHRvdGFsOiAyMCxcbiAgICBhdmVyYWdlX3JhdGluZzogNC4yLFxuICAgIGRpc3RyaWJ1dGlvbjogeyBcIjFcIjogMSwgXCIyXCI6IDIsIFwiM1wiOiAzLCBcIjRcIjogNCwgXCI1XCI6IDEwIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FsbHMsIFtcbiAgICBbXCJhZG1pbl9raXRjaGVuX21ldHJpY3NcIiwgeyBwX2JyYW5jaF9pZDogYnJhbmNoSWQgfV0sXG4gICAgW1wiYWRtaW5fcmV2aWV3X21ldHJpY3NcIiwge31dLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKGJ1aWxkQWdlbnRSZXN1bHRDYXJkKFwiZ2V0X3Jldmlld19tZXRyaWNzXCIsIHJldmlld1Jlc3VsdCk/LmRhdGEsIHtcbiAgICBtZXRyaWNzOiB7XG4gICAgICB0b3RhbDogMjAsXG4gICAgICBhdmVyYWdlX3JhdGluZzogNC4yLFxuICAgICAgcmF0aW5nXzE6IDEsXG4gICAgICByYXRpbmdfMjogMixcbiAgICAgIHJhdGluZ18zOiAzLFxuICAgICAgcmF0aW5nXzQ6IDQsXG4gICAgICByYXRpbmdfNTogMTAsXG4gICAgfSxcbiAgICByb3dzOiBbXSxcbiAgfSk7XG59KTtcblxuRGVuby50ZXN0KFwia2l0Y2hlbiBicmFuY2ggbG9va3VwIGJpbmRzIGEgbGF0ZXIgYnJhbmNoIG1ldHJpY3MgY2FsbFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IGRpcmVjdG9yeSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcImxpc3Rfa2l0Y2hlbl9icmFuY2hlc1wiKSE7XG4gIGNvbnN0IG1ldHJpY3MgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJnZXRfa2l0Y2hlbl9tZXRyaWNzXCIpITtcbiAgYXNzZXJ0RXF1YWxzKFtkaXJlY3RvcnkucGVybWlzc2lvbiwgZGlyZWN0b3J5LnJwY10sIFtcbiAgICBcImtpdGNoZW4ucmVhZFwiLFxuICAgIFwiYWRtaW5fa2l0Y2hlbl9maWx0ZXJzXCIsXG4gIF0pO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCI7XG4gIGNvbnN0IG5vcm1hbGl6ZWQgPSBkaXJlY3Rvcnkubm9ybWFsaXplUmVzdWx0ISh7XG4gICAgYnJhbmNoZXM6IFt7XG4gICAgICBpZDogYnJhbmNoSWQsXG4gICAgICBjb2RlOiBcIkpFRFwiLFxuICAgICAgbmFtZV9lbjogXCJKZWRkYWhcIixcbiAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICAgIGludGVybmFsX25vdGU6IFwicHJpdmF0ZVwiLFxuICAgIH1dLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKG5vcm1hbGl6ZWQsIHtcbiAgICBjb21wbGV0ZTogdHJ1ZSxcbiAgICBicmFuY2hlczogW3tcbiAgICAgIGlkOiBicmFuY2hJZCxcbiAgICAgIGNvZGU6IFwiSkVEXCIsXG4gICAgICBuYW1lX2FyOiBcIlwiLFxuICAgICAgbmFtZV9lbjogXCJKZWRkYWhcIixcbiAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICB9XSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBtZXRyaWNzLmJlZm9yZUV4ZWN1dGU/Lih7IGJyYW5jaF9pZDogYnJhbmNoSWQgfSwge30pLFxuICAgIFwiYnJhbmNoX25vdF9pbl9raXRjaGVuX2RpcmVjdG9yeVwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgbWV0cmljcy5iZWZvcmVFeGVjdXRlPy4oeyBicmFuY2hfaWQ6IGJyYW5jaElkIH0sIHtcbiAgICAgIGtpdGNoZW5fYnJhbmNoZXM6IG5vcm1hbGl6ZWQsXG4gICAgfSksXG4gICAgdW5kZWZpbmVkLFxuICApO1xuICBsZXQgdHVybiA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIlNob3cgdGhlIEplZGRhaCBraXRjaGVuIHF1ZXVlXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PiB7XG4gICAgICB0dXJuKys7XG4gICAgICByZXR1cm4gdHVybiA9PT0gMVxuICAgICAgICA/IHsgY2FsbHM6IFt7IGlkOiBcImxvb2t1cFwiLCBuYW1lOiBkaXJlY3RvcnkubmFtZSwgYXJndW1lbnRzOiBcInt9XCIgfV0gfVxuICAgICAgICA6IHR1cm4gPT09IDJcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJtZXRyaWNzXCIsXG4gICAgICAgICAgICBuYW1lOiBtZXRyaWNzLm5hbWUsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgYnJhbmNoX2lkOiBicmFuY2hJZCB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IHsgdGV4dDogXCJKZWRkYWggaGFzIDIgcXVldWVkIHRpY2tldHMuXCIgfTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGNyZWF0ZUNhbGxlclJwYyh7XG4gICAgICBycGM6IGFzeW5jIChuYW1lKSA9PiAoe1xuICAgICAgICBkYXRhOiBuYW1lID09PSBkaXJlY3RvcnkucnBjXG4gICAgICAgICAgPyB7XG4gICAgICAgICAgICBicmFuY2hlczogW3tcbiAgICAgICAgICAgICAgaWQ6IGJyYW5jaElkLFxuICAgICAgICAgICAgICBuYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgICAgICAgICAgICBpbnRlcm5hbF9ub3RlOiBcInByaXZhdGVcIixcbiAgICAgICAgICAgIH1dLFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IHsgcXVldWVkOiAyLCBjdXN0b21lcl9pZHM6IFtcInByaXZhdGVcIl0gfSxcbiAgICAgICAgZXJyb3I6IG51bGwsXG4gICAgICB9KSxcbiAgICB9KSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc3RhdGUsIFwiY29tcGxldGVkXCIpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLCBbXG4gICAgeyB0b29sOiBkaXJlY3RvcnkubmFtZSwgb2s6IHRydWUgfSxcbiAgICB7IHRvb2w6IG1ldHJpY3MubmFtZSwgb2s6IHRydWUgfSxcbiAgXSk7XG4gIGFzc2VydCghSlNPTi5zdHJpbmdpZnkocmVzdWx0LnJlc3VsdENhcmRzKS5pbmNsdWRlcyhcInByaXZhdGVcIikpO1xufSk7XG5cbkRlbm8udGVzdChcImtpdGNoZW4gYm9hcmQgcmV0dXJucyBib3VuZGVkIG9wZXJhdGlvbmFsIHJvd3Mgd2l0aG91dCBjdXN0b21lciBvciB0aWNrZXQgZGV0YWlsc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHRvb2wgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJnZXRfa2l0Y2hlbl9ib2FyZFwiKSE7XG4gIGNvbnN0IGJyYW5jaElkID0gXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIjtcbiAgYXNzZXJ0RXF1YWxzKFt0b29sLnBlcm1pc3Npb24sIHRvb2wucmlzaywgdG9vbC5ycGNdLCBbXG4gICAgXCJraXRjaGVuLnJlYWRcIixcbiAgICBcInJlYWRfb25seVwiLFxuICAgIFwiYWRtaW5fa2l0Y2hlbl9ib2FyZFwiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKHRvb2wuYXJncyh7IGJyYW5jaF9pZDogYnJhbmNoSWQsIGxpbWl0OiA1IH0pLCB7XG4gICAgcF9icmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgIHBfc2VhcmNoOiBudWxsLFxuICAgIHBfbGltaXQ6IDUsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgdG9vbC5iZWZvcmVFeGVjdXRlPy4oeyBicmFuY2hfaWQ6IGJyYW5jaElkIH0sIHt9KSxcbiAgICBcImJyYW5jaF9ub3RfaW5fa2l0Y2hlbl9kaXJlY3RvcnlcIixcbiAgKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHRvb2wuYmVmb3JlRXhlY3V0ZT8uKHsgYnJhbmNoX2lkOiBicmFuY2hJZCB9LCB7XG4gICAgICBraXRjaGVuX2JyYW5jaGVzOiB7IGJyYW5jaGVzOiBbeyBpZDogYnJhbmNoSWQgfV0gfSxcbiAgICB9KSxcbiAgICB1bmRlZmluZWQsXG4gICk7XG4gIGNvbnN0IGNhbGwgPSBjcmVhdGVDYWxsZXJScGMoe1xuICAgIHJwYzogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGRhdGE6IHtcbiAgICAgICAgdG90YWw6IDIsXG4gICAgICAgIHJvd3M6IFt7XG4gICAgICAgICAgaWQ6IFwicHJpdmF0ZS10aWNrZXRcIixcbiAgICAgICAgICBvcmRlcl9pZDogXCJwcml2YXRlLW9yZGVyXCIsXG4gICAgICAgICAgb3JkZXJfbnVtYmVyOiBcIkstMTAwXCIsXG4gICAgICAgICAgc3RhdHVzOiBcInF1ZXVlZFwiLFxuICAgICAgICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgICAgICAgIGl0ZW1fY291bnQ6IDIsXG4gICAgICAgICAgcmVhZHlfY291bnQ6IDAsXG4gICAgICAgICAgY3VzdG9tZXJfbmFtZTogXCJwcml2YXRlLWN1c3RvbWVyXCIsXG4gICAgICAgICAgY3VzdG9tZXJfbm90ZTogXCJwcml2YXRlLW5vdGVcIixcbiAgICAgICAgICBpdGVtczogW3sgbm90ZTogXCJwcml2YXRlLWl0ZW1cIiB9XSxcbiAgICAgICAgfV0sXG4gICAgICB9LFxuICAgICAgZXJyb3I6IG51bGwsXG4gICAgfSksXG4gIH0pO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBjYWxsKHRvb2wsIHsgbGltaXQ6IDUgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQsIHtcbiAgICB0b3RhbDogMixcbiAgICB0cnVuY2F0ZWQ6IHRydWUsXG4gICAgcm93czogW3tcbiAgICAgIG9yZGVyX251bWJlcjogXCJLLTEwMFwiLFxuICAgICAgc3RhdHVzOiBcInF1ZXVlZFwiLFxuICAgICAgYnJhbmNoX25hbWVfZW46IFwiSmVkZGFoXCIsXG4gICAgICBpdGVtX2NvdW50OiAyLFxuICAgICAgcmVhZHlfY291bnQ6IDAsXG4gICAgfV0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoYnVpbGRBZ2VudFJlc3VsdENhcmQodG9vbC5uYW1lLCByZXN1bHQpPy5kYXRhLCByZXN1bHQpO1xuICBhc3NlcnQoIUpTT04uc3RyaW5naWZ5KHJlc3VsdCkuaW5jbHVkZXMoXCJwcml2YXRlXCIpKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJraXRjaGVuIHRpY2tldCBzdGF0dXMgaXMgcHJldmlld2VkIGFzIGEgY29uZmlybWF0aW9uLWdhdGVkIGJ1c2luZXNzIGFjdGlvblwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHRvb2wgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJwcmVwYXJlX2tpdGNoZW5fdGlja2V0X3N0YXR1c1wiKSE7XG4gIGFzc2VydEVxdWFscyhbdG9vbC5wZXJtaXNzaW9uLCB0b29sLnJpc2ssIHRvb2wucnBjXSwgW1xuICAgIFwia2l0Y2hlbi5tYW5hZ2VcIixcbiAgICBcIndyaXRlX3ByZXZpZXdcIixcbiAgICBcImFkbWluX2Fzc2lzdGFudF9wcmVwYXJlX2tpdGNoZW5fdGlja2V0X3N0YXR1c1wiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHRvb2wuYXJncyh7IG9yZGVyX251bWJlcjogXCJLLTEwMFwiLCB0YXJnZXRfc3RhdHVzOiBcInByZXBhcmluZ1wiIH0pLFxuICAgIHtcbiAgICAgIHBfb3JkZXJfbnVtYmVyOiBcIkstMTAwXCIsXG4gICAgICBwX3RhcmdldF9zdGF0dXM6IFwicHJlcGFyaW5nXCIsXG4gICAgfSxcbiAgKTtcbiAgY29uc3QgcHJldmlldyA9IHtcbiAgICBwcmV2aWV3X2lkOiBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMVwiLFxuICAgIG9yZGVyX251bWJlcjogXCJLLTEwMFwiLFxuICAgIGJyYW5jaF9uYW1lX2VuOiBcIkplZGRhaFwiLFxuICAgIGJlZm9yZTogeyB0aWNrZXRfc3RhdHVzOiBcInF1ZXVlZFwiLCBvcmRlcl9zdGF0dXM6IFwicGVuZGluZ1wiIH0sXG4gICAgdGFyZ2V0X3N0YXR1czogXCJwcmVwYXJpbmdcIixcbiAgICBleHBlY3RlZF9vcmRlcl9zdGF0dXM6IFwicHJlcGFyaW5nXCIsXG4gIH07XG4gIGFzc2VydEVxdWFscyhcbiAgICB0b29sLm1ha2VDb25maXJtYXRpb24/LihcbiAgICAgIHByZXZpZXcsXG4gICAgICB7XG4gICAgICAgIG9yZGVyX251bWJlcjogXCIgSy0xMDAgXCIsXG4gICAgICAgIHRhcmdldF9zdGF0dXM6IFwicHJlcGFyaW5nXCIsXG4gICAgICB9LFxuICAgICAge30sXG4gICAgICB7fSxcbiAgICApLFxuICAgIHtcbiAgICAgIC4uLnByZXZpZXcsXG4gICAgICBwcm9wb3NhbDoge1xuICAgICAgICBvcGVyYXRpb246IFwicHJlcGFyZV9raXRjaGVuX3RpY2tldF9zdGF0dXNcIixcbiAgICAgICAgb3JkZXJfbnVtYmVyOiBcIkstMTAwXCIsXG4gICAgICAgIHRhcmdldF9zdGF0dXM6IFwicHJlcGFyaW5nXCIsXG4gICAgICB9LFxuICAgIH0sXG4gICk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvZHVjdCByZXZpZXcgcGVyZm9ybWFuY2Ugb21pdHMgdGV4dCBhbmQgcmV2aWV3ZXIgaWRlbnRpdHlcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCB0b29sID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFxuICAgIFwiZ2V0X3Byb2R1Y3RfcmV2aWV3X3BlcmZvcm1hbmNlXCIsXG4gICkhO1xuICBhc3NlcnRFcXVhbHMoW3Rvb2wucGVybWlzc2lvbiwgdG9vbC5yaXNrLCB0b29sLnJwY10sIFtcbiAgICBcInJldmlld3MubW9kZXJhdGVcIixcbiAgICBcInJlYWRfb25seVwiLFxuICAgIFwiYWRtaW5fYXNzaXN0YW50X3Byb2R1Y3RfcmV2aWV3X3BlcmZvcm1hbmNlXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHModG9vbC5hcmdzKHsgcXVlcnk6IFwibGF0dGVcIiB9KSwge1xuICAgIHBfc2VhcmNoOiBcImxhdHRlXCIsXG4gICAgcF9saW1pdDogMTAsXG4gIH0pO1xuICBjb25zdCBjYWxsID0gY3JlYXRlQ2FsbGVyUnBjKHtcbiAgICBycGM6IGFzeW5jICgpID0+ICh7XG4gICAgICBkYXRhOiB7XG4gICAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICAgIHByb2R1Y3RzOiBbe1xuICAgICAgICAgIHByb2R1Y3RfaWQ6IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDAwXCIsXG4gICAgICAgICAgbmFtZV9lbjogXCJMYXR0ZVwiLFxuICAgICAgICAgIHJldmlld19jb3VudDogMTIsXG4gICAgICAgICAgbG93X3JhdGluZ3M6IDIsXG4gICAgICAgICAgYXZlcmFnZV9yYXRpbmc6IDQuMSxcbiAgICAgICAgICByZXZpZXdlcl9lbWFpbDogXCJwcml2YXRlQGV4YW1wbGUudGVzdFwiLFxuICAgICAgICAgIGJvZHlfZW46IFwicHJpdmF0ZSByZXZpZXcgdGV4dFwiLFxuICAgICAgICB9XSxcbiAgICAgICAgY3VzdG9tZXJfaWRzOiBbXCJwcml2YXRlXCJdLFxuICAgICAgfSxcbiAgICAgIGVycm9yOiBudWxsLFxuICAgIH0pLFxuICB9KTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgY2FsbCh0b29sLCB7IHF1ZXJ5OiBcImxhdHRlXCIgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQsIHtcbiAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgIHByb2R1Y3RzOiBbe1xuICAgICAgcHJvZHVjdF9pZDogXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICAgIG5hbWVfZW46IFwiTGF0dGVcIixcbiAgICAgIHJldmlld19jb3VudDogMTIsXG4gICAgICBhdmVyYWdlX3JhdGluZzogNC4xLFxuICAgICAgbG93X3JhdGluZ3M6IDIsXG4gICAgfV0sXG4gIH0pO1xuICBjb25zdCBjYXJkID0gYnVpbGRBZ2VudFJlc3VsdENhcmQodG9vbC5uYW1lLCByZXN1bHQpO1xuICBhc3NlcnRFcXVhbHMoY2FyZD8uZGF0YSwge1xuICAgIG1ldHJpY3M6IHsgdHJ1bmNhdGVkOiBmYWxzZSB9LFxuICAgIHJvd3M6IFt7XG4gICAgICBuYW1lX2VuOiBcIkxhdHRlXCIsXG4gICAgICByZXZpZXdfY291bnQ6IDEyLFxuICAgICAgYXZlcmFnZV9yYXRpbmc6IDQuMSxcbiAgICAgIGxvd19yYXRpbmdzOiAyLFxuICAgIH1dLFxuICB9KTtcbiAgYXNzZXJ0KCFKU09OLnN0cmluZ2lmeShyZXN1bHQpLmluY2x1ZGVzKFwicHJpdmF0ZVwiKSk7XG59KTtcblxuRGVuby50ZXN0KFwicHJvdmlkZXIgZmFpbHVyZSBhZnRlciBhIHJlYWQgcHJlc2VydmVzIGl0cyByZXN1bHQgYXMgcGFydGlhbCB3b3JrXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IHJlcGxpZXMgPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJTdW1tYXJpemUgb3JkZXJzIGFuZCB0aGVuIGV4cGxhaW4gdGhlbVwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgcmVwbGllcysrO1xuICAgICAgaWYgKHJlcGxpZXMgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3sgaWQ6IFwicmVhZC0xXCIsIG5hbWU6IFwiZ2V0X29yZGVyX21ldHJpY3NcIiwgYXJndW1lbnRzOiBcInt9XCIgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJ1cHN0cmVhbSBzZWNyZXQgZXJyb3JcIik7XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiAoeyBvcmRlcnM6IDcgfSksXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnN0YXRlLCBcInBhcnRpYWxseV9jb21wbGV0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2UsIFtcbiAgICB7IHRvb2w6IFwiZ2V0X29yZGVyX21ldHJpY3NcIiwgb2s6IHRydWUgfSxcbiAgICB7IHRvb2w6IFwicHJvdmlkZXJfdW5hdmFpbGFibGVcIiwgb2s6IGZhbHNlIH0sXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlc3VsdENhcmRzWzBdLmRhdGEubWV0cmljcywgeyBvcmRlcnM6IDcgfSk7XG4gIGFzc2VydCghSlNPTi5zdHJpbmdpZnkocmVzdWx0KS5pbmNsdWRlcyhcInVwc3RyZWFtIHNlY3JldFwiKSk7XG59KTtcblxuRGVuby50ZXN0KFwiY2F0YWxvZyB0b29sIGNvbnRleHQgaXMgY29tcGFjdCB3aGlsZSB0aGUgdmVyaWZpZWQgY2FyZCByZW1haW5zIGludGFjdFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhc2tzID0gMDtcbiAgbGV0IGNvbXBhY3RSZXBseSA9IFwiXCI7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkZpbmQgQW1lcmljYW5vIGluIHRoZSBwcm9kdWN0IGNhdGFsb2dcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT4ge1xuICAgICAgaWYgKCsrYXNrcyA9PT0gMSkge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwiY2F0YWxvZy0xXCIsXG4gICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgcXVlcnk6IFwiQW1lcmljYW5vXCIgfSksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBjb21wYWN0UmVwbHkgPSBtZXNzYWdlcy5maW5kKChtZXNzYWdlKSA9PlxuICAgICAgICBtZXNzYWdlLnJvbGUgPT09IFwidG9vbFwiXG4gICAgICApPy5jb250ZW50ID8/IFwiXCI7XG4gICAgICByZXR1cm4geyB0ZXh0OiBcIkkgZm91bmQgdGhlIG1hdGNoaW5nIHByb2R1Y3QuXCIgfTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICgpID0+ICh7XG4gICAgICB0b3RhbDogMSxcbiAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICBwcm9kdWN0czogW3tcbiAgICAgICAgcHJvZHVjdF9pZDogXCJwcm9kdWN0LTEyM1wiLFxuICAgICAgICBuYW1lX2VuOiBcIkFtZXJpY2Fub1wiLFxuICAgICAgICBiYXNlX3ByaWNlOiAxMixcbiAgICAgICAgY2F0ZWdvcnlfbmFtZV9lbjogXCJDb2ZmZWVcIixcbiAgICAgICAgZGVzY3JpcHRpb25fZW46XG4gICAgICAgICAgXCJwcml2YXRlIGxvbmcgZGVzY3JpcHRpb24gdGhhdCBzaG91bGQgbm90IGVudGVyIHJlYXNvbmluZyBjb250ZXh0XCIsXG4gICAgICB9XSxcbiAgICB9KSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc3RhdGUsIFwiY29tcGxldGVkXCIpO1xuICBhc3NlcnQoY29tcGFjdFJlcGx5LmluY2x1ZGVzKFwicHJvZHVjdC0xMjNcIikpO1xuICBhc3NlcnQoY29tcGFjdFJlcGx5LmluY2x1ZGVzKFwiQW1lcmljYW5vXCIpKTtcbiAgYXNzZXJ0KCFjb21wYWN0UmVwbHkuaW5jbHVkZXMoXCJwcml2YXRlIGxvbmcgZGVzY3JpcHRpb25cIikpO1xuICBjb25zdCBjYXJkRGF0YSA9IHJlc3VsdC5yZXN1bHRDYXJkc1swXS5kYXRhIGFzIHtcbiAgICBwcm9kdWN0czogQXJyYXk8UmVjb3JkPHN0cmluZywgdW5rbm93bj4+O1xuICB9O1xuICBhc3NlcnRFcXVhbHMoY2FyZERhdGEucHJvZHVjdHNbMF0ubmFtZV9lbiwgXCJBbWVyaWNhbm9cIik7XG59KTtcblxuRGVuby50ZXN0KFwidHJ1bmNhdGVkIHByb3ZpZGVyIGZpbmFsIGFuc3dlciBjYW5ub3QgY2xhaW0gY29tcGxldGVkIHdvcmtcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIlN1bW1hcml6ZSBvcmRlcnNcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+IHtcbiAgICAgIGlmICgrK2Fza3MgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3sgaWQ6IFwicmVhZC0xXCIsIG5hbWU6IFwiZ2V0X29yZGVyX21ldHJpY3NcIiwgYXJndW1lbnRzOiBcInt9XCIgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJwcm92aWRlcl9vdXRwdXRfdHJ1bmNhdGVkXCIpO1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4gKHsgb3JkZXJzOiA3IH0pLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJwYXJ0aWFsbHlfY29tcGxldGVkXCIpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLCBbXG4gICAgeyB0b29sOiBcImdldF9vcmRlcl9tZXRyaWNzXCIsIG9rOiB0cnVlIH0sXG4gICAgeyB0b29sOiBcInByb3ZpZGVyX291dHB1dF90cnVuY2F0ZWRcIiwgb2s6IGZhbHNlIH0sXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlc3VsdENhcmRzWzBdLmRhdGEubWV0cmljcywgeyBvcmRlcnM6IDcgfSk7XG4gIGFzc2VydChyZXN1bHQudGV4dC5zdGFydHNXaXRoKFwiT25seSBwYXJ0IG9mIHRoZSByZXF1ZXN0IGNvbXBsZXRlZC5cIikpO1xufSk7XG5cbkRlbm8udGVzdChcImFnZW50IHJldXNlcyBkdXBsaWNhdGUgcmVhZCByZXN1bHRzIGFuZCBleHBvc2VzIGJvdW5kZWQgZXhlY3V0aW9uIHByb2dyZXNzXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza3MgPSAwO1xuICBsZXQgZXhlY3V0aW9ucyA9IDA7XG4gIGxldCBwcm9ncmVzc1Zpc2libGUgPSBmYWxzZTtcbiAgY29uc3QgcmVwZWF0ZWQgPSB7XG4gICAgaWQ6IFwiY2F0YWxvZy1hXCIsXG4gICAgbmFtZTogXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoeyBxdWVyeTogXCJBbWVyaWNhbm9cIiB9KSxcbiAgfTtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiRmluZCBBbWVyaWNhbm8gaW4gdGhlIGNhdGFsb2dcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgaWYgKGFza3MgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHsgY2FsbHM6IFtyZXBlYXRlZCwgeyAuLi5yZXBlYXRlZCwgaWQ6IFwiY2F0YWxvZy1iXCIgfV0gfTtcbiAgICAgIH1cbiAgICAgIGlmIChhc2tzID09PSAyKSB7XG4gICAgICAgIHByb2dyZXNzVmlzaWJsZSA9IG1lc3NhZ2VzLnNvbWUoKG1lc3NhZ2UpID0+XG4gICAgICAgICAgbWVzc2FnZS5yb2xlID09PSBcInN5c3RlbVwiICYmXG4gICAgICAgICAgbWVzc2FnZS5jb250ZW50LmluY2x1ZGVzKFwidmVyaWZpZWQgcmVhZCB0b29sczogc2VhcmNoX2NhdGFsb2dcIikgJiZcbiAgICAgICAgICBtZXNzYWdlLmNvbnRlbnQuaW5jbHVkZXMoXG4gICAgICAgICAgICBcIkRvIG5vdCByZXBlYXQgYSByZWFkIHdpdGggdGhlIHNhbWUgYXJndW1lbnRzXCIsXG4gICAgICAgICAgKVxuICAgICAgICApO1xuICAgICAgICByZXR1cm4geyBjYWxsczogW3sgLi4ucmVwZWF0ZWQsIGlkOiBcImNhdGFsb2ctY1wiIH1dIH07XG4gICAgICB9XG4gICAgICByZXR1cm4geyB0ZXh0OiBcIkkgZm91bmQgdGhlIGF1dGhvcml6ZWQgY2F0YWxvZyByZXN1bHQuXCIgfTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICgpID0+IHtcbiAgICAgIGV4ZWN1dGlvbnMrKztcbiAgICAgIHJldHVybiB7XG4gICAgICAgIHRvdGFsOiAxLFxuICAgICAgICBwcm9kdWN0czogW3sgaWQ6IFwicHJvZHVjdC0xXCIsIG5hbWVfZW46IFwiQW1lcmljYW5vXCIsIGJhc2VfcHJpY2U6IDEyIH1dLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJjb21wbGV0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhleGVjdXRpb25zLCAxKTtcbiAgYXNzZXJ0RXF1YWxzKHByb2dyZXNzVmlzaWJsZSwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVzdWx0Q2FyZHMubGVuZ3RoLCAxKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZSwgW1xuICAgIHsgdG9vbDogXCJzZWFyY2hfY2F0YWxvZ1wiLCBvazogdHJ1ZSB9LFxuICAgIHsgdG9vbDogXCJzZWFyY2hfY2F0YWxvZ1wiLCBvazogdHJ1ZSwgcmV1c2VkOiB0cnVlIH0sXG4gICAgeyB0b29sOiBcInNlYXJjaF9jYXRhbG9nXCIsIG9rOiB0cnVlLCByZXVzZWQ6IHRydWUgfSxcbiAgXSk7XG59KTtcblxuRGVuby50ZXN0KFwiZm9sbG93LXVwIGluZmVyZW5jZSBjb21wYWN0cyB2ZXJpZmllZCBwZXJmb3JtYW5jZSBldmlkZW5jZVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBmb2xsb3d1cFByb21wdCA9IFwiXCI7XG4gIGxldCBhc2tzID0gMDtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiU3VtbWFyaXplIHByb2R1Y3Qgc2FsZXNcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgaWYgKGFza3MgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInBlcmZvcm1hbmNlXCIsXG4gICAgICAgICAgICBuYW1lOiBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHsgbGltaXQ6IDEwMCB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGZvbGxvd3VwUHJvbXB0ID0gSlNPTi5zdHJpbmdpZnkobWVzc2FnZXMpO1xuICAgICAgcmV0dXJuIHsgdGV4dDogXCJUaGUgdmVyaWZpZWQgcmVwb3J0IGlzIHJlYWR5LlwiIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiAoe1xuICAgICAgcHJvZHVjdHM6IEFycmF5LmZyb20oeyBsZW5ndGg6IDEwMCB9LCAoXywgaW5kZXgpID0+ICh7XG4gICAgICAgIHByb2R1Y3RfaWQ6IGAxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni0ke1xuICAgICAgICAgIFN0cmluZyhpbmRleCkucGFkU3RhcnQoMTIsIFwiMFwiKVxuICAgICAgICB9YCxcbiAgICAgICAgbmFtZV9lbjogYFByb2R1Y3QgJHtpbmRleH1gLFxuICAgICAgICB1bml0c19zb2xkOiBpbmRleCxcbiAgICAgICAgcHJpdmF0ZV9ub3RlOiBcIlBSSVZBVEVfUkFXX1JFU1VMVF9TSE9VTERfTk9UX1JFQUNIX01PREVMXCIsXG4gICAgICB9KSksXG4gICAgfSksXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnN0YXRlLCBcImNvbXBsZXRlZFwiKTtcbiAgYXNzZXJ0KGZvbGxvd3VwUHJvbXB0Lmxlbmd0aCA+IDApO1xuICBhc3NlcnQoZm9sbG93dXBQcm9tcHQubGVuZ3RoIDwgMjBfMDAwKTtcbiAgYXNzZXJ0KCFmb2xsb3d1cFByb21wdC5pbmNsdWRlcyhcIlBSSVZBVEVfUkFXX1JFU1VMVF9TSE9VTERfTk9UX1JFQUNIX01PREVMXCIpKTtcbiAgYXNzZXJ0KGZvbGxvd3VwUHJvbXB0LmluY2x1ZGVzKFwiUHJvZHVjdCAwXCIpKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJjb21iaW5lZCBzYWxlcyBhbmQgaW52ZW50b3J5IGNhbm5vdCBjb21wbGV0ZSB3aXRob3V0IGJvdGggcmVhZCBkb21haW5zXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza3MgPSAwO1xuICBsZXQgcmVxdWlyZWRBZnRlclByZW1hdHVyZUFuc3dlciA9IGZhbHNlO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJBbmFseXplIEFtZXJpY2FubyBzYWxlcyBhbmQgY3VycmVudCBpbnZlbnRvcnlcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jIChfbWVzc2FnZXMsIF90b29scywgb3B0aW9ucykgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgaWYgKGFza3MgPT09IDIpIHtcbiAgICAgICAgcmVxdWlyZWRBZnRlclByZW1hdHVyZUFuc3dlciA9IG9wdGlvbnM/LnRvb2xDaG9pY2UgPT09IFwicmVxdWlyZWRcIjtcbiAgICAgIH1cbiAgICAgIHJldHVybiBhc2tzID09PSAxXG4gICAgICAgID8ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwic2FsZXNcIixcbiAgICAgICAgICAgIG5hbWU6IFwiZ2V0X3Byb2R1Y3RfcGVyZm9ybWFuY2VcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogXCJ7fVwiLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDogeyB0ZXh0OiBcIlNhbGVzIGFuZCBpbnZlbnRvcnkgYXJlIGJvdGggY29uZmlybWVkLlwiIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiAoe1xuICAgICAgcHJvZHVjdHM6IFt7IG5hbWVfZW46IFwiQW1lcmljYW5vXCIsIHVuaXRzX3NvbGQ6IDMgfV0sXG4gICAgfSksXG4gICAgbWF4SXRlcmF0aW9uczogMixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc3RhdGUsIFwicGFydGlhbGx5X2NvbXBsZXRlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZS5hdCgtMSksIHtcbiAgICB0b29sOiBcInJlcXVpcmVkX2V2aWRlbmNlX21pc3NpbmdcIixcbiAgICBvazogZmFsc2UsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVxdWlyZWRBZnRlclByZW1hdHVyZUFuc3dlciwgdHJ1ZSk7XG4gIGFzc2VydChyZXN1bHQudGV4dC5zdGFydHNXaXRoKFwiT25seSBwYXJ0IG9mIHRoZSByZXF1ZXN0IGNvbXBsZXRlZC5cIikpO1xufSk7XG5cbkRlbm8udGVzdChcInBsYW5uaW5nIGxpbWl0IGtlZXBzIHN1Y2Nlc3NmdWwgcmVhZHMgYW5kIHJlZnVzZXMgY29tcGxldGlvbiBjbGFpbXNcIiwgYXN5bmMgKCkgPT4ge1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJBbmFseXplIGJvdGggZG9tYWluc1wiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4gKHtcbiAgICAgIGNhbGxzOiBbeyBpZDogXCJyZWFkLTFcIiwgbmFtZTogXCJnZXRfb3JkZXJfbWV0cmljc1wiLCBhcmd1bWVudHM6IFwie31cIiB9XSxcbiAgICB9KSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiAoeyBvcmRlcnM6IDMgfSksXG4gICAgbWF4SXRlcmF0aW9uczogMSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc3RhdGUsIFwicGFydGlhbGx5X2NvbXBsZXRlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZS5hdCgtMSksIHtcbiAgICB0b29sOiBcImFnZW50X2l0ZXJhdGlvbl9saW1pdFwiLFxuICAgIG9rOiBmYWxzZSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQucmVzdWx0Q2FyZHNbMF0uZGF0YS5tZXRyaWNzLCB7IG9yZGVyczogMyB9KTtcbiAgYXNzZXJ0KHJlc3VsdC50ZXh0LnN0YXJ0c1dpdGgoXCJPbmx5IHBhcnQgb2YgdGhlIHJlcXVlc3QgY29tcGxldGVkLlwiKSk7XG59KTtcblxuRGVuby50ZXN0KFwidG9vbCBjYWxsIGxpbWl0IHByZXZlbnRzIHRoZSBleGNlc3MgYmF0Y2ggZnJvbSBleGVjdXRpbmdcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgZXhlY3V0aW9ucyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkdldCBvcmRlciBhbmQgcGF5bWVudCBtZXRyaWNzXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PiAoe1xuICAgICAgY2FsbHM6IFtcbiAgICAgICAgeyBpZDogXCJyZWFkLTFcIiwgbmFtZTogXCJnZXRfb3JkZXJfbWV0cmljc1wiLCBhcmd1bWVudHM6IFwie31cIiB9LFxuICAgICAgICB7IGlkOiBcInJlYWQtMlwiLCBuYW1lOiBcImdldF9wYXltZW50X21ldHJpY3NcIiwgYXJndW1lbnRzOiBcInt9XCIgfSxcbiAgICAgIF0sXG4gICAgfSksXG4gICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4ge1xuICAgICAgZXhlY3V0aW9ucysrO1xuICAgICAgcmV0dXJuIHt9O1xuICAgIH0sXG4gICAgbWF4VG9vbENhbGxzOiAxLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGV4ZWN1dGlvbnMsIDApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnN0YXRlLCBcImJsb2NrZWRcIik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2UsIFt7IHRvb2w6IFwidG9vbF9jYWxsX2xpbWl0XCIsIG9rOiBmYWxzZSB9XSk7XG59KTtcblxuRGVuby50ZXN0KFwibW9kZWwtc2VsZWN0ZWQgd3JpdGUgc2NoZW1hcyBrZWVwIHJlYWRzIGFuZCByZXBsYW4gYW4gb21pdHRlZCB3cml0ZVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHNob3duVG9vbHM6IHN0cmluZ1tdW10gPSBbXTtcbiAgbGV0IGV4ZWN1dGVkID0gZmFsc2U7XG4gIGxldCByZXBvcnRlZFVzYWdlID0gZmFsc2U7XG4gIGxldCB0dXJucyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIlVwZGF0ZSBwcm9kdWN0IGRldGFpbHNcIixcbiAgfV0sIHtcbiAgICBzZWxlY3RXcml0ZVRvb2xzOiBhc3luYyAoKSA9PiAoe1xuICAgICAgbmFtZXM6IFtdLFxuICAgICAgdXNhZ2U6IHsgdG90YWxUb2tlbnM6IDUgfSxcbiAgICB9KSxcbiAgICBvblVzYWdlOiBhc3luYyAodXNhZ2UpID0+IHtcbiAgICAgIGlmICgodXNhZ2UgYXMgeyB0b3RhbFRva2Vucz86IG51bWJlciB9KT8udG90YWxUb2tlbnMgPT09IDUpIHtcbiAgICAgICAgcmVwb3J0ZWRVc2FnZSA9IHRydWU7XG4gICAgICB9XG4gICAgfSxcbiAgICBhc2s6IGFzeW5jIChfbWVzc2FnZXMsIHRvb2xzKSA9PiB7XG4gICAgICBzaG93blRvb2xzLnB1c2godG9vbHMubWFwKCh0b29sKSA9PiB0b29sLm5hbWUpKTtcbiAgICAgIHR1cm5zKys7XG4gICAgICByZXR1cm4gdHVybnMgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJoaWRkZW4td3JpdGVcIixcbiAgICAgICAgICAgIG5hbWU6IFwicHJlcGFyZV9wcm9kdWN0X3VwZGF0ZVwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7IHRleHQ6IFwiVGhlIHdyaXRlIHdhcyBub3QgYXZhaWxhYmxlLlwiIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiB7XG4gICAgICBleGVjdXRlZCA9IHRydWU7XG4gICAgICByZXR1cm4ge307XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydChzaG93blRvb2xzWzBdLmluY2x1ZGVzKFwic2VhcmNoX2NhdGFsb2dcIikpO1xuICBhc3NlcnQoIXNob3duVG9vbHNbMF0uaW5jbHVkZXMoXCJwcmVwYXJlX3Byb2R1Y3RfdXBkYXRlXCIpKTtcbiAgYXNzZXJ0KHNob3duVG9vbHNbMV0uaW5jbHVkZXMoXCJzZWFyY2hfY2F0YWxvZ1wiKSk7XG4gIGFzc2VydCghc2hvd25Ub29sc1sxXS5pbmNsdWRlcyhcInByZXBhcmVfcHJvZHVjdF91cGRhdGVcIikpO1xuICBhc3NlcnRFcXVhbHMoZXhlY3V0ZWQsIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlcG9ydGVkVXNhZ2UsIHRydWUpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnN0YXRlLCBcImJsb2NrZWRcIik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2VbMF0sIHtcbiAgICB0b29sOiBcInByZXBhcmVfcHJvZHVjdF91cGRhdGVcIixcbiAgICBvazogZmFsc2UsXG4gIH0pO1xufSk7XG5cbkRlbm8udGVzdChcImludmFsaWQgd3JpdGUgc2VsZWN0aW9uIHN0YXlzIHdpdGhpbiByZXZpZXdlZCBhdmFpbGFibGUgZGVwZW5kZW5jaWVzXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IHNob3duVG9vbHM6IHN0cmluZ1tdID0gW107XG4gIGF3YWl0IHJ1bkFkbWluQWdlbnQoW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiUHJlcGFyZSBhIHByb2R1Y3RcIiB9XSwge1xuICAgIHNlbGVjdFdyaXRlVG9vbHM6IGFzeW5jICgpID0+ICh7IG5hbWVzOiBbXCJydW5fc3FsXCJdIH0pLFxuICAgIGFzazogYXN5bmMgKF9tZXNzYWdlcywgdG9vbHMpID0+IHtcbiAgICAgIHNob3duVG9vbHMgPSB0b29scy5tYXAoKHRvb2wpID0+IHRvb2wubmFtZSk7XG4gICAgICByZXR1cm4geyB0ZXh0OiBcIlJlYWR5XCIgfTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICgpID0+IG51bGwsXG4gIH0pO1xuICBhc3NlcnQoc2hvd25Ub29scy5pbmNsdWRlcyhcInNlYXJjaF9jYXRhbG9nXCIpKTtcbiAgYXNzZXJ0KCFzaG93blRvb2xzLmluY2x1ZGVzKFwicHJlcGFyZV9wcm9kdWN0X2NyZWF0aW9uXCIpKTtcbiAgYXNzZXJ0KCFzaG93blRvb2xzLmluY2x1ZGVzKFwicnVuX3NxbFwiKSk7XG59KTtcblxuRGVuby50ZXN0KFwidmFsaWQgZGlzY292ZXJ5IGV4cG9zZXMgb25seSBzZWxlY3RlZCB3cml0ZS1wcmV2aWV3IHNjaGVtYXNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgc2hvd25Ub29sczogQWdlbnRUb29sW10gPSBbXTtcbiAgbGV0IHR1cm4gPSAwO1xuICBhd2FpdCBydW5BZG1pbkFnZW50KFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcIlByZXBhcmUgb25lIHByb2R1Y3RcIiB9XSwge1xuICAgIHNlbGVjdFdyaXRlVG9vbHM6IGFzeW5jICgpID0+ICh7IG5hbWVzOiBbXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIl0gfSksXG4gICAgYXNrOiBhc3luYyAoX21lc3NhZ2VzLCB0b29scykgPT4ge1xuICAgICAgc2hvd25Ub29scyA9IHRvb2xzO1xuICAgICAgdHVybisrO1xuICAgICAgaWYgKHR1cm4gPT09IDEpIHtcbiAgICAgICAgYXNzZXJ0KCF0b29scy5zb21lKCh0b29sKSA9PiB0b29sLm5hbWUgPT09IFwicHJlcGFyZV9wcm9kdWN0X2NyZWF0aW9uXCIpKTtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcImNhdGFsb2ctZm9yLXByZXZpZXdcIixcbiAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCJ0ZXN0IHByb2R1Y3RcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgcmV0dXJuIHsgdGV4dDogXCJOZWVkIHRoZSBwcm9kdWN0IGRldGFpbHMuXCIgfTtcbiAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sKSA9PlxuICAgICAgdG9vbC5uYW1lID09PSBcInNlYXJjaF9jYXRhbG9nXCJcbiAgICAgICAgPyB7IHRvdGFsOiAwLCBwcm9kdWN0czogW10sIGNhdGVnb3JpZXM6IFtdIH1cbiAgICAgICAgOiBudWxsLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHNob3duVG9vbHMuZmlsdGVyKCh0b29sKSA9PiB0b29sLnJpc2sgPT09IFwid3JpdGVfcHJldmlld1wiKS5tYXAoKHRvb2wpID0+XG4gICAgICB0b29sLm5hbWVcbiAgICApLFxuICAgIFtcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiXSxcbiAgKTtcbiAgYXNzZXJ0KHNob3duVG9vbHMuc29tZSgodG9vbCkgPT4gdG9vbC5uYW1lID09PSBcInNlYXJjaF9jYXRhbG9nXCIpKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm9kdWN0IHVwZGF0ZSBwcmV2aWV3IG1lcmdlcyBvbmx5IHJlcXVlc3RlZCBjaGFuZ2VzIGludG8gdGhlIHNlYXJjaGVkIHJlY29yZFwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHRvb2wgPSBBRE1JTl9BR0VOVF9UT09MUy5maW5kKChpdGVtKSA9PlxuICAgIGl0ZW0ubmFtZSA9PT0gXCJwcmVwYXJlX3Byb2R1Y3RfdXBkYXRlXCJcbiAgKSE7XG4gIGxldCBjYWxsZWRScGMgPSBcIlwiO1xuICBsZXQgY2FsbGVkQXJnczogUmVjb3JkPHN0cmluZywgdW5rbm93bj4gPSB7fTtcbiAgY29uc3QgY2FsbCA9IGNyZWF0ZUNhbGxlclJwYyh7XG4gICAgcnBjOiBhc3luYyAobmFtZSwgYXJncykgPT4ge1xuICAgICAgY2FsbGVkUnBjID0gbmFtZTtcbiAgICAgIGNhbGxlZEFyZ3MgPSBhcmdzO1xuICAgICAgcmV0dXJuIHtcbiAgICAgICAgZGF0YTogeyBwcmV2aWV3X2lkOiBcInByZXZpZXdcIiwgZXhwaXJlc19hdDogXCIyMDI2LTExLTMwVDEyOjAwOjAwWlwiIH0sXG4gICAgICAgIGVycm9yOiBudWxsLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXdhaXQgY2FsbCh0b29sLCB7XG4gICAgcHJvZHVjdF9pZDogXCIxMjNlNDU2Ny1lODliLTEyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICBjaGFuZ2VzOiB7IGJhc2VfcHJpY2U6IDE4IH0sXG4gICAgX19jdXJyZW50X3Byb2R1Y3Q6IHtcbiAgICAgIGlkOiBcIjEyM2U0NTY3LWU4OWItMTJkMy1hNDU2LTQyNjYxNDE3NDAwMFwiLFxuICAgICAgbmFtZV9hcjogXCLZhNin2KrZitmHXCIsXG4gICAgICBuYW1lX2VuOiBcIkxhdHRlXCIsXG4gICAgICBiYXNlX3ByaWNlOiAyMixcbiAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICAgIGNhdGVnb3J5X2lkOiBudWxsLFxuICAgICAgZGVzY3JpcHRpb25fYXI6IG51bGwsXG4gICAgICBkZXNjcmlwdGlvbl9lbjogbnVsbCxcbiAgICAgIHNrdTogXCJMQVRURVwiLFxuICAgICAgc2x1ZzogXCJsYXR0ZVwiLFxuICAgICAgY29tcGFyZV9hdF9wcmljZTogbnVsbCxcbiAgICAgIGltYWdlX3VybDogbnVsbCxcbiAgICAgIGlzX2ZlYXR1cmVkOiBmYWxzZSxcbiAgICAgIHByZXBfbWludXRlczogbnVsbCxcbiAgICAgIGRpc2NvdW50X3BlcmNlbnRhZ2U6IG51bGwsXG4gICAgICBkaXNjb3VudF9zdGFydHNfYXQ6IG51bGwsXG4gICAgICBkaXNjb3VudF9lbmRzX2F0OiBudWxsLFxuICAgICAgY2Fsb3JpZXM6IG51bGwsXG4gICAgICBhbGxlcmdlbnM6IFtdLFxuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY2FsbGVkUnBjLCBcImFkbWluX2Fzc2lzdGFudF9wcmVwYXJlX3Byb2R1Y3RcIik7XG4gIGNvbnN0IHBheWxvYWQgPSBjYWxsZWRBcmdzLnBfcGF5bG9hZCBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPjtcbiAgYXNzZXJ0RXF1YWxzKHBheWxvYWQuYmFzZV9wcmljZSwgMTgpO1xuICBhc3NlcnRFcXVhbHMocGF5bG9hZC5uYW1lX2FyLCBcItmE2KfYqtmK2YdcIik7XG4gIGFzc2VydEVxdWFscyhwYXlsb2FkLm5hbWVfZW4sIFwiTGF0dGVcIik7XG4gIGFzc2VydEVxdWFscyhwYXlsb2FkLmlzX2FjdGl2ZSwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhwYXlsb2FkLmlkLCB1bmRlZmluZWQpO1xufSk7XG5cbkRlbm8udGVzdChcImFnZW50IGV4ZWN1dGVzIGEgcmVnaXN0ZXJlZCB0b29sLCBmZWVkcyByZXN1bHQgYmFjaywgdGhlbiBhbnN3ZXJzXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3QgbWVzc2FnZXM6IGFueVtdID0gW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNvbXBhcmUgb3JkZXJzIHRoaXMgbW9udGhcIixcbiAgfV07XG4gIGxldCBjYWxscyA9IDA7XG4gIGxldCBleGVjdXRlZCA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQobWVzc2FnZXMsIHtcbiAgICBhc2s6IGFzeW5jICgpID0+XG4gICAgICArK2NhbGxzID09PSAxXG4gICAgICAgID8ge1xuICAgICAgICAgIGNhbGxzOiBbeyBpZDogXCJjYWxsLTFcIiwgbmFtZTogXCJnZXRfb3JkZXJfbWV0cmljc1wiLCBhcmd1bWVudHM6IFwie31cIiB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IHsgdGV4dDogXCJUaGUgcmVwb3J0IHNob3dzIDEyIG9yZGVycy5cIiB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICgpID0+IHtcbiAgICAgIGV4ZWN1dGVkKys7XG4gICAgICByZXR1cm4geyBvcmRlcnM6IDEyIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhleGVjdXRlZCwgMSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuaXRlcmF0aW9ucywgMik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2UsIFt7IHRvb2w6IFwiZ2V0X29yZGVyX21ldHJpY3NcIiwgb2s6IHRydWUgfV0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlc3VsdENhcmRzLCBbe1xuICAgIHRvb2w6IFwiZ2V0X29yZGVyX21ldHJpY3NcIixcbiAgICBjb21wb25lbnQ6IFwibWV0cmljc1wiLFxuICAgIGRhdGE6IHsgbWV0cmljczogeyBvcmRlcnM6IDEyIH0sIHJvd3M6IFtdIH0sXG4gIH1dKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50ZXh0LCBcIlRoZSByZXBvcnQgc2hvd3MgMTIgb3JkZXJzLlwiKTtcbiAgYXNzZXJ0KFxuICAgIG1lc3NhZ2VzLnNvbWUoKG1lc3NhZ2UpID0+XG4gICAgICBtZXNzYWdlLnJvbGUgPT09IFwidG9vbFwiICYmIG1lc3NhZ2UuY29udGVudC5pbmNsdWRlcygnXCJvcmRlcnNcIjoxMicpXG4gICAgKSxcbiAgKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZ2VudCByZXBvcnRzIG1lYXN1cmVkIGxhdGVuY3kgZm9yIGVhY2ggc3VjY2Vzc2Z1bCBtb2RlbCByZXBseVwiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHNhbXBsZXM6IG51bWJlcltdID0gW107XG4gIGF3YWl0IHJ1bkFkbWluQWdlbnQoW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiU3VtbWFyaXplXCIgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+ICh7IHRleHQ6IFwiUmVhZHlcIiwgdXNhZ2U6IHsgdG90YWxUb2tlbnM6IDMgfSB9KSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiB7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJObyB0b29sIHdhcyByZXF1ZXN0ZWRcIik7XG4gICAgfSxcbiAgICBvblVzYWdlOiBhc3luYyAoX3VzYWdlLCBsYXRlbmN5TXMpID0+IHtcbiAgICAgIHNhbXBsZXMucHVzaChsYXRlbmN5TXMpO1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoc2FtcGxlcy5sZW5ndGgsIDEpO1xuICBhc3NlcnQoTnVtYmVyLmlzSW50ZWdlcihzYW1wbGVzWzBdKSAmJiBzYW1wbGVzWzBdID49IDApO1xufSk7XG5cbkRlbm8udGVzdChcImFnZW50IGNvbXBsZXRlcyB3aGVuIHVzYWdlIHRlbGVtZXRyeSBmYWlsc1wiLCBhc3luYyAoKSA9PiB7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiU3VtbWFyaXplXCIgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+ICh7IHRleHQ6IFwiUmVhZHlcIiB9KSxcbiAgICBleGVjdXRlOiBhc3luYyAoKSA9PiB7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJObyB0b29sIHdhcyByZXF1ZXN0ZWRcIik7XG4gICAgfSxcbiAgICBvblVzYWdlOiBhc3luYyAoKSA9PiB7XG4gICAgICB0aHJvdyBuZXcgRXJyb3IoXCJUZWxlbWV0cnkgdW5hdmFpbGFibGVcIik7XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudGV4dCwgXCJSZWFkeVwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJmYWlsZWQgdG9vbHMgY2Fubm90IGJlIGRlc2NyaWJlZCBhcyBjb21wbGV0ZWQgYnkgZmluYWwgbW9kZWwgcHJvc2VcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNvbXBhcmUgb3JkZXJzIGFuZCBub3RpZmljYXRpb25zXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PlxuICAgICAgKythc2tzID09PSAxXG4gICAgICAgID8ge1xuICAgICAgICAgIGNhbGxzOiBbXG4gICAgICAgICAgICB7IGlkOiBcIm9yZGVyc1wiLCBuYW1lOiBcImdldF9vcmRlcl9tZXRyaWNzXCIsIGFyZ3VtZW50czogXCJ7fVwiIH0sXG4gICAgICAgICAgICB7XG4gICAgICAgICAgICAgIGlkOiBcIm5vdGlmaWNhdGlvbnNcIixcbiAgICAgICAgICAgICAgbmFtZTogXCJnZXRfbm90aWZpY2F0aW9uX21ldHJpY3NcIixcbiAgICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgICB9LFxuICAgICAgICAgIF0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7IHRleHQ6IFwiRXZlcnl0aGluZyBzdWNjZWVkZWQsIGluY2x1ZGluZyBub3RpZmljYXRpb25zLlwiIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wpID0+IHtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwiZ2V0X25vdGlmaWNhdGlvbl9tZXRyaWNzXCIpIHtcbiAgICAgICAgdGhyb3cgbmV3IEVycm9yKFwiYnVzaW5lc3NfdG9vbF9mYWlsZWRcIik7XG4gICAgICB9XG4gICAgICByZXR1cm4geyBvcmRlcnM6IDEyIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQuc3RhdGUsIFwicGFydGlhbGx5X2NvbXBsZXRlZFwiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZSwgW1xuICAgIHsgdG9vbDogXCJnZXRfb3JkZXJfbWV0cmljc1wiLCBvazogdHJ1ZSB9LFxuICAgIHsgdG9vbDogXCJnZXRfbm90aWZpY2F0aW9uX21ldHJpY3NcIiwgb2s6IGZhbHNlIH0sXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoXG4gICAgcmVzdWx0LnRleHQsXG4gICAgXCJPbmx5IHBhcnQgb2YgdGhlIHJlcXVlc3QgY29tcGxldGVkLiBSZXZpZXcgdGhlIHN1Y2Nlc3NmdWwgcmVzdWx0cyBhbmQgZmFpbGVkIHN0ZXBzIGJlbG93IGJlZm9yZSBjb250aW51aW5nLlwiLFxuICApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnJlc3VsdENhcmRzLmxlbmd0aCwgMSk7XG59KTtcblxuRGVuby50ZXN0KFwiQXJhYmljIGZhaWxlZCB0YXNrIGdldHMgYSBkZXRlcm1pbmlzdGljIGJsb2NrZWQgYW5zd2VyXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza3MgPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCLYrdmE2YQg2KfZhNi32YTYqNin2KpcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+XG4gICAgICArK2Fza3MgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7IGlkOiBcIm9yZGVyc1wiLCBuYW1lOiBcImdldF9vcmRlcl9tZXRyaWNzXCIsIGFyZ3VtZW50czogXCJ7fVwiIH1dLFxuICAgICAgICB9XG4gICAgICAgIDogeyB0ZXh0OiBcItiq2YUg2KfZhNiq2K3ZhNmK2YQg2KjZhtis2KfYrS5cIiB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICgpID0+IHtcbiAgICAgIHRocm93IG5ldyBFcnJvcihcImJ1c2luZXNzX3Rvb2xfZmFpbGVkXCIpO1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnN0YXRlLCBcImJsb2NrZWRcIik7XG4gIGFzc2VydEVxdWFscyhcbiAgICByZXN1bHQudGV4dCxcbiAgICBcItiq2LnYsNixINil2YPZhdin2YQg2KfZhNi32YTYqC4g2LHYp9is2Lkg2KfZhNiu2LfZiNin2Kog2KfZhNiq2Yog2YHYtNmE2Kog2KPYr9mG2KfZhyDYq9mFINij2LnYryDYp9mE2YXYrdin2YjZhNipLlwiLFxuICApO1xufSk7XG5cbkRlbm8udGVzdChcImFnZW50IHJlcXVpcmVzIGNhdGFsb2cgZHVwbGljYXRlIHNlYXJjaCBiZWZvcmUgcHJvZHVjdCBwcmV2aWV3XCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGV4ZWN1dGVkID0gZmFsc2U7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNyZWF0ZSBhIHByb2R1Y3RcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT5cbiAgICAgIG1lc3NhZ2VzLnNvbWUoKG1lc3NhZ2UpID0+IG1lc3NhZ2Uucm9sZSA9PT0gXCJ0b29sXCIpXG4gICAgICAgID8geyB0ZXh0OiBcIkEgY2F0YWxvZyBzZWFyY2ggaXMgcmVxdWlyZWQgZmlyc3QuXCIgfVxuICAgICAgICA6IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInAxXCIsXG4gICAgICAgICAgICBuYW1lOiBcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiAne1wibmFtZV9hclwiOlwi2KLZitizINiz2KjYp9mG2LQg2YTYp9iq2YrZh1wiLFwiYmFzZV9wcmljZVwiOjIyfScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4ge1xuICAgICAgZXhlY3V0ZWQgPSB0cnVlO1xuICAgICAgcmV0dXJuIHsgcHJldmlld19pZDogXCJzZWNyZXRcIiB9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoZXhlY3V0ZWQsIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZSwgW3sgdG9vbDogXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIiwgb2s6IGZhbHNlIH1dKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJtb2RlbCBjYW4gc2VhcmNoLCB0aGVuIHByZXBhcmUgYSBwcm9kdWN0IHByZXZpZXcgYW5kIHN0b3AgcGVuZGluZyBjb25maXJtYXRpb25cIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBycGNDYWxscyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkFkZCBpY2VkIGxhdHRlIGZvciAyMlwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT5cbiAgICAgICsrYXNrcyA9PT0gMVxuICAgICAgICA/IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInMxXCIsXG4gICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJxdWVyeVwiOlwi2KLZitizINmE2KfYqtmK2YdcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDoge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwicDFcIixcbiAgICAgICAgICAgIG5hbWU6IFwicHJlcGFyZV9wcm9kdWN0X2NyZWF0aW9uXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJuYW1lX2FyXCI6XCLYotmK2LMg2YTYp9iq2YrZh1wiLFwiYmFzZV9wcmljZVwiOjIyfScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wpID0+IHtcbiAgICAgIHJwY0NhbGxzKys7XG4gICAgICByZXR1cm4gdG9vbC5yaXNrID09PSBcIndyaXRlX3ByZXZpZXdcIlxuICAgICAgICA/IHsgcHJldmlld19pZDogXCJvcGFxdWUtcHJldmlld1wiLCBleHBpcmVzX2F0OiBcIjIwMjYtMTEtMzBUMTI6MDA6MDBaXCIgfVxuICAgICAgICA6IHsgcHJvZHVjdHM6IFtdLCBjYXRlZ29yaWVzOiBbXSB9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoYXNrcywgMik7XG4gIGFzc2VydEVxdWFscyhycGNDYWxscywgMik7XG4gIGFzc2VydEVxdWFscyhyZXN1bHQudHJhY2UubWFwKChlbnRyeSkgPT4gZW50cnkudG9vbCksIFtcbiAgICBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIixcbiAgXSk7XG4gIGFzc2VydChyZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiAhPT0gdW5kZWZpbmVkKTtcbiAgY29uc3QgY29uZmlybWF0aW9uID0gcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb24gYXMgUmVjb3JkPHN0cmluZywgYW55PjtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcmV2aWV3X2lkLCBcIm9wYXF1ZS1wcmV2aWV3XCIpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLm5hbWVfYXIsIFwi2KLZitizINmE2KfYqtmK2YdcIik7XG59KTtcblxuRGVuby50ZXN0KFwiY2FtcGFpZ24gZHJhZnQgdXNlcyBhIGNvbmZpcm1hdGlvbiBwcmV2aWV3IHdpdGhvdXQgYXVkaWVuY2UgdGFyZ2V0aW5nXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGNhcHR1cmVkOiB7IHJwYzogc3RyaW5nOyBhcmdzOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB9IHwgdW5kZWZpbmVkO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJQcmVwYXJlIGEgYmlsaW5ndWFsIGNhbXBhaWduIGRyYWZ0XCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PiAoe1xuICAgICAgY2FsbHM6IFt7XG4gICAgICAgIGlkOiBcImNhbXBhaWduLTFcIixcbiAgICAgICAgbmFtZTogXCJwcmVwYXJlX2NhbXBhaWduX2RyYWZ0XCIsXG4gICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgIG5hbWU6IFwiIFdlZWtlbmQgb2ZmZXIgXCIsXG4gICAgICAgICAgY2hhbm5lbDogXCJwdXNoXCIsXG4gICAgICAgICAgcHVycG9zZTogXCJwcm9tb3Rpb25zXCIsXG4gICAgICAgICAgdGl0bGVfYXI6IFwi2LnYsdi2INmG2YfYp9mK2Kkg2KfZhNij2LPYqNmI2LlcIixcbiAgICAgICAgICB0aXRsZV9lbjogXCJXZWVrZW5kIG9mZmVyXCIsXG4gICAgICAgICAgYm9keV9hcjogXCLYrti12YUg2K7Yp9i1XCIsXG4gICAgICAgICAgYm9keV9lbjogXCJBIHNwZWNpYWwgb2ZmZXJcIixcbiAgICAgICAgfSksXG4gICAgICB9XSxcbiAgICB9KSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCwgYXJncykgPT4ge1xuICAgICAgY2FwdHVyZWQgPSB7IHJwYzogdG9vbC5ycGMsIGFyZ3MgfTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIHByZXZpZXdfaWQ6IFwiY2FtcGFpZ24tcHJldmlld1wiLFxuICAgICAgICBleHBpcmVzX2F0OiBcIjIwMjYtMTEtMzBUMTI6MDA6MDBaXCIsXG4gICAgICB9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLCBbeyB0b29sOiBcInByZXBhcmVfY2FtcGFpZ25fZHJhZnRcIiwgb2s6IHRydWUgfV0pO1xuICBhc3NlcnQoY2FwdHVyZWQpO1xuICBhc3NlcnRFcXVhbHMoY2FwdHVyZWQucnBjLCBcImFkbWluX2Fzc2lzdGFudF9wcmVwYXJlX2NhbXBhaWduX2RyYWZ0XCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwdHVyZWQuYXJncywge1xuICAgIG5hbWU6IFwiIFdlZWtlbmQgb2ZmZXIgXCIsXG4gICAgY2hhbm5lbDogXCJwdXNoXCIsXG4gICAgcHVycG9zZTogXCJwcm9tb3Rpb25zXCIsXG4gICAgdGl0bGVfYXI6IFwi2LnYsdi2INmG2YfYp9mK2Kkg2KfZhNij2LPYqNmI2LlcIixcbiAgICB0aXRsZV9lbjogXCJXZWVrZW5kIG9mZmVyXCIsXG4gICAgYm9keV9hcjogXCLYrti12YUg2K7Yp9i1XCIsXG4gICAgYm9keV9lbjogXCJBIHNwZWNpYWwgb2ZmZXJcIixcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXCJwcmVwYXJlX2NhbXBhaWduX2RyYWZ0XCIpPy5hcmdzKFxuICAgICAgY2FwdHVyZWQuYXJncyxcbiAgICApLFxuICAgIHtcbiAgICAgIHBfY2FtcGFpZ246IHtcbiAgICAgICAgbmFtZTogXCJXZWVrZW5kIG9mZmVyXCIsXG4gICAgICAgIGNoYW5uZWw6IFwicHVzaFwiLFxuICAgICAgICBwdXJwb3NlOiBcInByb21vdGlvbnNcIixcbiAgICAgICAgdGl0bGVfYXI6IFwi2LnYsdi2INmG2YfYp9mK2Kkg2KfZhNij2LPYqNmI2LlcIixcbiAgICAgICAgdGl0bGVfZW46IFwiV2Vla2VuZCBvZmZlclwiLFxuICAgICAgICBib2R5X2FyOiBcItiu2LXZhSDYrtin2LVcIixcbiAgICAgICAgYm9keV9lbjogXCJBIHNwZWNpYWwgb2ZmZXJcIixcbiAgICAgIH0sXG4gICAgfSxcbiAgKTtcbiAgY29uc3QgY29uZmlybWF0aW9uID0gcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb24gYXMgUmVjb3JkPHN0cmluZywgYW55PjtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcm9wb3NhbC5hdWRpZW5jZV9zY29wZSwgXCJub3Rfc2VsZWN0ZWRcIik7XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24ucHJvcG9zYWwuc3RhdHVzX2FmdGVyX3NhdmUsIFwiZHJhZnRcIik7XG59KTtcblxuRGVuby50ZXN0KFwiYnJhbmNoIGRpc2NvdW50IHByZXZpZXcgcmVxdWlyZXMgc2VhcmNoZWQgcHJvZHVjdCBhbmQgbWFuYWdlZCBicmFuY2hcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrQ291bnQgPSAwO1xuICBjb25zdCBjYWxsczogQXJyYXk8eyBuYW1lOiBzdHJpbmc7IGFyZ3M6IFJlY29yZDxzdHJpbmcsIHVua25vd24+IH0+ID0gW107XG4gIGNvbnN0IHByb2R1Y3RJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDExXCI7XG4gIGNvbnN0IGJyYW5jaElkID0gXCIyMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMTJcIjtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiU2V0IGljZWQgbGF0dGUgdG8gYSAxNSBwZXJjZW50IGRpc2NvdW50IGF0IE5vcnRoIGJyYW5jaFwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT5cbiAgICAgICsrYXNrQ291bnQgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFtcbiAgICAgICAgICAgIHtcbiAgICAgICAgICAgICAgaWQ6IFwiY2F0YWxvZ1wiLFxuICAgICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCJpY2VkIGxhdHRlXCJ9JyxcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgICB7XG4gICAgICAgICAgICAgIGlkOiBcImJyYW5jaGVzXCIsXG4gICAgICAgICAgICAgIG5hbWU6IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgICB9LFxuICAgICAgICAgIF0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJkaXNjb3VudFwiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX2JyYW5jaF9kaXNjb3VudFwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgICAgIHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICAgICAgICAgICAgYnJhbmNoX2lkOiBicmFuY2hJZCxcbiAgICAgICAgICAgICAgZGlzY291bnRfcGVyY2VudGFnZTogMTUsXG4gICAgICAgICAgICAgIHVzZV9nZW5lcmFsX2Rpc2NvdW50OiBmYWxzZSxcbiAgICAgICAgICAgIH0pLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9LFxuICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sLCBhcmdzKSA9PiB7XG4gICAgICBjYWxscy5wdXNoKHsgbmFtZTogdG9vbC5uYW1lLCBhcmdzIH0pO1xuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJzZWFyY2hfY2F0YWxvZ1wiKSB7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgdG90YWw6IDEsXG4gICAgICAgICAgcHJvZHVjdHM6IFt7XG4gICAgICAgICAgICBpZDogcHJvZHVjdElkLFxuICAgICAgICAgICAgbmFtZV9hcjogXCLZhNin2KrZitmHINmF2KvZhNisXCIsXG4gICAgICAgICAgICBuYW1lX2VuOiBcIkljZWQgbGF0dGVcIixcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIikge1xuICAgICAgICByZXR1cm4gW3tcbiAgICAgICAgICBpZDogYnJhbmNoSWQsXG4gICAgICAgICAgY29kZTogXCJOT1JUSFwiLFxuICAgICAgICAgIG5hbWVfYXI6IFwi2KfZhNi02YXYp9mEXCIsXG4gICAgICAgICAgbmFtZV9lbjogXCJOb3J0aFwiLFxuICAgICAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICAgICAgfV07XG4gICAgICB9XG4gICAgICByZXR1cm4ge1xuICAgICAgICBwcmV2aWV3X2lkOiBcImJyYW5jaC1kaXNjb3VudC1wcmV2aWV3XCIsXG4gICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMS0zMFQxMjowMDowMFpcIixcbiAgICAgICAgYmVmb3JlOiB7IGV4aXN0czogZmFsc2UgfSxcbiAgICAgIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhhc2tDb3VudCwgMik7XG4gIGFzc2VydEVxdWFscyhjYWxscy5tYXAoKGNhbGwpID0+IGNhbGwubmFtZSksIFtcbiAgICBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgIFwicHJlcGFyZV9icmFuY2hfZGlzY291bnRcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhjYWxsc1syXS5hcmdzLCB7XG4gICAgcHJvZHVjdF9pZDogcHJvZHVjdElkLFxuICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgZGlzY291bnRfcGVyY2VudGFnZTogMTUsXG4gICAgdXNlX2dlbmVyYWxfZGlzY291bnQ6IGZhbHNlLFxuICB9KTtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcInByZXBhcmVfYnJhbmNoX2Rpc2NvdW50XCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnBlcm1pc3Npb24sIFwiY2F0YWxvZy5wcm9kdWN0LndyaXRlXCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5yaXNrLCBcIndyaXRlX3ByZXZpZXdcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LmFyZ3MoY2FsbHNbMl0uYXJncyksIHtcbiAgICBwX3Byb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICBwX2JyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgcF9kaXNjb3VudF9wZXJjZW50YWdlOiAxNSxcbiAgICBwX2Rpc2NvdW50X3N0YXJ0c19hdDogbnVsbCxcbiAgICBwX2Rpc2NvdW50X2VuZHNfYXQ6IG51bGwsXG4gICAgcF91c2VfZ2VuZXJhbF9kaXNjb3VudDogZmFsc2UsXG4gICAgcF9jbGVhcl9kaXNjb3VudF9zdGFydHNfYXQ6IGZhbHNlLFxuICAgIHBfY2xlYXJfZGlzY291bnRfZW5kc19hdDogZmFsc2UsXG4gIH0pO1xuICBjb25zdCBjb25maXJtYXRpb24gPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCBhbnk+O1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmJyYW5jaF9uYW1lX2VuLCBcIk5vcnRoXCIpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLnByb2R1Y3RfbmFtZSwgXCLZhNin2KrZitmHINmF2KvZhNisXCIpO1xufSk7XG5cbkRlbm8udGVzdChcImJyYW5jaCBhdmFpbGFiaWxpdHkgcHJldmlldyBpcyBleGFjdC1wcm9kdWN0IGFuZCBtYW5hZ2VkLWJyYW5jaCBib3VuZFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhc2tDb3VudCA9IDA7XG4gIGNvbnN0IGNhbGxzOiBzdHJpbmdbXSA9IFtdO1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDA2MVwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDYyXCI7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkRpc2FibGUgaWNlZCBsYXR0ZSBhdCBOb3J0aFwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT5cbiAgICAgICsrYXNrQ291bnQgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFtcbiAgICAgICAgICAgIHtcbiAgICAgICAgICAgICAgaWQ6IFwiY2F0YWxvZ1wiLFxuICAgICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCJpY2VkIGxhdHRlXCJ9JyxcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgICB7XG4gICAgICAgICAgICAgIGlkOiBcImJyYW5jaGVzXCIsXG4gICAgICAgICAgICAgIG5hbWU6IFwibGlzdF9tYW5hZ2VkX3Byb2R1Y3RfYnJhbmNoZXNcIixcbiAgICAgICAgICAgICAgYXJndW1lbnRzOiBcInt9XCIsXG4gICAgICAgICAgICB9LFxuICAgICAgICAgIF0sXG4gICAgICAgIH1cbiAgICAgICAgOiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJhdmFpbGFiaWxpdHlcIixcbiAgICAgICAgICAgIG5hbWU6IFwicHJlcGFyZV9icmFuY2hfYXZhaWxhYmlsaXR5XCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6IEpTT04uc3RyaW5naWZ5KHtcbiAgICAgICAgICAgICAgcHJvZHVjdF9pZDogcHJvZHVjdElkLFxuICAgICAgICAgICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgICAgICAgICAgICBpc19hdmFpbGFibGU6IGZhbHNlLFxuICAgICAgICAgICAgfSksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGFyZ3MpID0+IHtcbiAgICAgIGNhbGxzLnB1c2godG9vbC5uYW1lKTtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGFsb2dcIikge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgIHByb2R1Y3RzOiBbe1xuICAgICAgICAgICAgaWQ6IHByb2R1Y3RJZCxcbiAgICAgICAgICAgIG5hbWVfYXI6IFwi2YTYp9iq2YrZhyDZhdir2YTYrFwiLFxuICAgICAgICAgICAgbmFtZV9lbjogXCJJY2VkIGxhdHRlXCIsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBpZiAodG9vbC5uYW1lID09PSBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIpIHtcbiAgICAgICAgcmV0dXJuIFt7XG4gICAgICAgICAgaWQ6IGJyYW5jaElkLFxuICAgICAgICAgIG5hbWVfYXI6IFwi2KfZhNi02YXYp9mEXCIsXG4gICAgICAgICAgbmFtZV9lbjogXCJOb3J0aFwiLFxuICAgICAgICAgIGlzX2FjdGl2ZTogdHJ1ZSxcbiAgICAgICAgfV07XG4gICAgICB9XG4gICAgICBhc3NlcnRFcXVhbHMoYXJncywge1xuICAgICAgICBwcm9kdWN0X2lkOiBwcm9kdWN0SWQsXG4gICAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICAgIGlzX2F2YWlsYWJsZTogZmFsc2UsXG4gICAgICB9KTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIHByZXZpZXdfaWQ6IFwiYXZhaWxhYmlsaXR5LXByZXZpZXdcIixcbiAgICAgICAgZXhwaXJlc19hdDogXCIyMDI2LTExLTMwVDEyOjAwOjAwWlwiLFxuICAgICAgICBiZWZvcmU6IHsgZXhpc3RzOiB0cnVlLCBpc19hdmFpbGFibGU6IHRydWUgfSxcbiAgICAgIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydEVxdWFscyhjYWxscywgW1xuICAgIFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsXG4gICAgXCJwcmVwYXJlX2JyYW5jaF9hdmFpbGFiaWxpdHlcIixcbiAgXSk7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXG4gICAgXCJwcmVwYXJlX2JyYW5jaF9hdmFpbGFiaWxpdHlcIixcbiAgKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBcImNhdGFsb2cucHJvZHVjdC53cml0ZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNhcGFiaWxpdHkucmlzaywgXCJ3cml0ZV9wcmV2aWV3XCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5ycGMsIFwiYWRtaW5fYXNzaXN0YW50X3ByZXBhcmVfYnJhbmNoX2F2YWlsYWJpbGl0eVwiKTtcbiAgY29uc3QgY29uZmlybWF0aW9uID0gcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb24gYXMgUmVjb3JkPHN0cmluZywgYW55PjtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcm9wb3NhbC5pc19hdmFpbGFibGUsIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcm9wb3NhbC5zY29wZSwgXCJ0aGlzIGJyYW5jaCBvbmx5XCIpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmJyYW5jaF9uYW1lX2VuLCBcIk5vcnRoXCIpO1xufSk7XG5cbkRlbm8udGVzdChcImJyYW5jaCBwcm9kdWN0IHByaWNlIHByZXZpZXcgc3VwcG9ydHMgYSBvbmUtYnJhbmNoIG92ZXJyaWRlXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza0NvdW50ID0gMDtcbiAgY29uc3QgY2FsbHM6IEFycmF5PHsgbmFtZTogc3RyaW5nOyBhcmdzOiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB9PiA9IFtdO1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDA3MVwiO1xuICBjb25zdCBicmFuY2hJZCA9IFwiMjIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDcyXCI7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIlNldCBpY2VkIGxhdHRlIHRvIDE4IGF0IE5vcnRoXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PlxuICAgICAgKythc2tDb3VudCA9PT0gMVxuICAgICAgICA/IHtcbiAgICAgICAgICBjYWxsczogW1xuICAgICAgICAgICAge1xuICAgICAgICAgICAgICBpZDogXCJjYXRhbG9nXCIsXG4gICAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICAgICAgICAgICAgYXJndW1lbnRzOiAne1wicXVlcnlcIjpcImljZWQgbGF0dGVcIn0nLFxuICAgICAgICAgICAgfSxcbiAgICAgICAgICAgIHtcbiAgICAgICAgICAgICAgaWQ6IFwiYnJhbmNoZXNcIixcbiAgICAgICAgICAgICAgbmFtZTogXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgICAgICAgICAgICBhcmd1bWVudHM6IFwie31cIixcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgXSxcbiAgICAgICAgfVxuICAgICAgICA6IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInByaWNlXCIsXG4gICAgICAgICAgICBuYW1lOiBcInByZXBhcmVfYnJhbmNoX3Byb2R1Y3RfcHJpY2VcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgICAgICBwcm9kdWN0X2lkOiBwcm9kdWN0SWQsXG4gICAgICAgICAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICAgICAgICAgIHByaWNlX292ZXJyaWRlOiAxOCxcbiAgICAgICAgICAgICAgY2xlYXJfb3ZlcnJpZGU6IGZhbHNlLFxuICAgICAgICAgICAgfSksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGFyZ3MpID0+IHtcbiAgICAgIGNhbGxzLnB1c2goeyBuYW1lOiB0b29sLm5hbWUsIGFyZ3MgfSk7XG4gICAgICBpZiAodG9vbC5uYW1lID09PSBcInNlYXJjaF9jYXRhbG9nXCIpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICB0b3RhbDogMSxcbiAgICAgICAgICBwcm9kdWN0czogW3tcbiAgICAgICAgICAgIGlkOiBwcm9kdWN0SWQsXG4gICAgICAgICAgICBuYW1lX2FyOiBcItmE2KfYqtmK2Ycg2YXYq9mE2KxcIixcbiAgICAgICAgICAgIG5hbWVfZW46IFwiSWNlZCBsYXR0ZVwiLFxuICAgICAgICAgICAgaXNfYWN0aXZlOiB0cnVlLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiKSB7XG4gICAgICAgIHJldHVybiBbe1xuICAgICAgICAgIGlkOiBicmFuY2hJZCxcbiAgICAgICAgICBuYW1lX2FyOiBcItin2YTYtNmF2KfZhFwiLFxuICAgICAgICAgIG5hbWVfZW46IFwiTm9ydGhcIixcbiAgICAgICAgICBpc19hY3RpdmU6IHRydWUsXG4gICAgICAgIH1dO1xuICAgICAgfVxuICAgICAgcmV0dXJuIHtcbiAgICAgICAgcHJldmlld19pZDogXCJwcmljZS1wcmV2aWV3XCIsXG4gICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMS0zMFQxMjowMDowMFpcIixcbiAgICAgICAgYmVmb3JlOiB7IGV4aXN0czogdHJ1ZSwgcHJpY2Vfb3ZlcnJpZGU6IDE2IH0sXG4gICAgICAgIGJhc2VfcHJpY2U6IDIwLFxuICAgICAgICBlZmZlY3RpdmVfcHJpY2U6IDE4LFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGNhbGxzLm1hcCgoY2FsbCkgPT4gY2FsbC5uYW1lKSwgW1xuICAgIFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsXG4gICAgXCJwcmVwYXJlX2JyYW5jaF9wcm9kdWN0X3ByaWNlXCIsXG4gIF0pO1xuICBhc3NlcnRFcXVhbHMoY2FsbHNbMl0uYXJncywge1xuICAgIHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgIHByaWNlX292ZXJyaWRlOiAxOCxcbiAgICBjbGVhcl9vdmVycmlkZTogZmFsc2UsXG4gIH0pO1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFxuICAgIFwicHJlcGFyZV9icmFuY2hfcHJvZHVjdF9wcmljZVwiLFxuICApO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnBlcm1pc3Npb24sIFwiY2F0YWxvZy5wcm9kdWN0LndyaXRlXCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5yaXNrLCBcIndyaXRlX3ByZXZpZXdcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnJwYywgXCJhZG1pbl9hc3Npc3RhbnRfcHJlcGFyZV9icmFuY2hfcHJpY2VcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LmFyZ3MoY2FsbHNbMl0uYXJncyksIHtcbiAgICBwX3Byb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICBwX2JyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgcF9wcmljZV9vdmVycmlkZTogMTgsXG4gICAgcF9jbGVhcl9vdmVycmlkZTogZmFsc2UsXG4gIH0pO1xuICBjb25zdCBjb25maXJtYXRpb24gPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCBhbnk+O1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLnByaWNlX292ZXJyaWRlLCAxOCk7XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24ucHJvcG9zYWwuc2NvcGUsIFwidGhpcyBicmFuY2ggb25seVwiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJwcm9kdWN0IG1vZGlmaWVyIGxvb2t1cCBpcyBzZWFyY2gtYm91bmQgYW5kIHJldHVybnMgc3RydWN0dXJlZCBkZXRhaWxzXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza0NvdW50ID0gMDtcbiAgbGV0IG9wdGlvbkV4ZWN1dGlvbnMgPSAwO1xuICBjb25zdCBwcm9kdWN0SWQgPSBcIjEyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAyMVwiO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJTaG93IHRoZSBvcHRpb25zIGZvciBpY2VkIGxhdHRlXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PlxuICAgICAgKythc2tDb3VudCA9PT0gMVxuICAgICAgICA/IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcImNhdGFsb2ctb3B0aW9uc1wiLFxuICAgICAgICAgICAgbmFtZTogXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiAne1wicXVlcnlcIjpcImljZWQgbGF0dGVcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDogYXNrQ291bnQgPT09IDJcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJwcm9kdWN0LW9wdGlvbnNcIixcbiAgICAgICAgICAgIG5hbWU6IFwiZ2V0X3Byb2R1Y3Rfb3B0aW9uc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IHsgdGV4dDogXCJUaGUgcHJvZHVjdCBoYXMgb25lIHNpemUgb3B0aW9uLlwiIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wpID0+IHtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGFsb2dcIikge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgIHByb2R1Y3RzOiBbeyBpZDogcHJvZHVjdElkLCBuYW1lX2VuOiBcIkljZWQgbGF0dGVcIiB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIG9wdGlvbkV4ZWN1dGlvbnMrKztcbiAgICAgIHJldHVybiB7XG4gICAgICAgIHByb2R1Y3Q6IHtcbiAgICAgICAgICBpZDogcHJvZHVjdElkLFxuICAgICAgICAgIG5hbWVfZW46IFwiSWNlZCBsYXR0ZVwiLFxuICAgICAgICAgIGJhc2VfcHJpY2U6IDIwLFxuICAgICAgICAgIHN1cHBsaWVyX2Nvc3Q6IDIsXG4gICAgICAgIH0sXG4gICAgICAgIGdyb3VwX2NvdW50OiAxLFxuICAgICAgICB2YWx1ZV9jb3VudDogMSxcbiAgICAgICAgZ3JvdXBzOiBbe1xuICAgICAgICAgIGlkOiBcIjIyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAyMlwiLFxuICAgICAgICAgIG5hbWVfZW46IFwiU2l6ZVwiLFxuICAgICAgICAgIHNlbGVjdGlvbl90eXBlOiBcInNpbmdsZVwiLFxuICAgICAgICAgIG1pbl9zZWxlY3Q6IDAsXG4gICAgICAgICAgbWF4X3NlbGVjdDogMSxcbiAgICAgICAgICBpc19yZXF1aXJlZDogZmFsc2UsXG4gICAgICAgICAgdmFsdWVzOiBbe1xuICAgICAgICAgICAgaWQ6IFwiMzIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDIzXCIsXG4gICAgICAgICAgICBuYW1lX2VuOiBcIkxhcmdlXCIsXG4gICAgICAgICAgICBwcmljZV9kZWx0YTogMyxcbiAgICAgICAgICAgIGlzX2RlZmF1bHQ6IHRydWUsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH1dLFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGFza0NvdW50LCAzKTtcbiAgYXNzZXJ0RXF1YWxzKG9wdGlvbkV4ZWN1dGlvbnMsIDEpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLm1hcCgoZW50cnkpID0+IGVudHJ5LnRvb2wpLCBbXG4gICAgXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgIFwiZ2V0X3Byb2R1Y3Rfb3B0aW9uc1wiLFxuICBdKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5yZXN1bHRDYXJkc1sxXS5jb21wb25lbnQsIFwicmVjb3Jkc1wiKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5yZXN1bHRDYXJkc1sxXS5kYXRhLnJvd3MsIFt7XG4gICAgb3B0aW9uX2dyb3VwX2FyOiB1bmRlZmluZWQsXG4gICAgb3B0aW9uX2dyb3VwX2VuOiBcIlNpemVcIixcbiAgICBzZWxlY3Rpb25fdHlwZTogXCJzaW5nbGVcIixcbiAgICBpc19yZXF1aXJlZDogZmFsc2UsXG4gICAgbmFtZV9hcjogdW5kZWZpbmVkLFxuICAgIG5hbWVfZW46IFwiTGFyZ2VcIixcbiAgICBwcmljZV9kZWx0YTogMyxcbiAgICBpc19kZWZhdWx0OiB0cnVlLFxuICB9XSk7XG4gIGNvbnN0IGNvbnRpbnVlZCA9IHJlc3VsdC5jb250aW51YXRpb25Db250ZXh0IGFzIFJlY29yZDxzdHJpbmcsIGFueT47XG4gIGFzc2VydEVxdWFscyhjb250aW51ZWQucHJvZHVjdF9vcHRpb25zLnByb2R1Y3QubmFtZV9lbiwgXCJJY2VkIGxhdHRlXCIpO1xuICBhc3NlcnRFcXVhbHMoY29udGludWVkLnByb2R1Y3Rfb3B0aW9ucy5ncm91cHNbMF0udmFsdWVzWzBdLnByaWNlX2RlbHRhLCAzKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJvcHRpb24gcHJpY2Ugb3ZlcnJpZGUgcmVxdWlyZXMgdGhlIGV4YWN0IHByb2R1Y3Qgb3B0aW9uIGFuZCBwcmV2aWV3cyBzY29wZWQgZXhlY3V0aW9uXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza0NvdW50ID0gMDtcbiAgY29uc3QgZXhlY3V0ZWQ6IHN0cmluZ1tdID0gW107XG4gIGNvbnN0IHByb2R1Y3RJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDQxXCI7XG4gIGNvbnN0IGdyb3VwSWQgPSBcIjIyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDA0MlwiO1xuICBjb25zdCB2YWx1ZUlkID0gXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwNDNcIjtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiU2V0IHRoZSBsYXJnZSBzaXplIHByaWNlIGRpZmZlcmVuY2UgZm9yIGljZWQgbGF0dGUgdG8gNlwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXNrQ291bnQrKztcbiAgICAgIGlmIChhc2tDb3VudCA9PT0gMSkge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwiY2F0YWxvZy1mb3Itb3B0aW9uLXByaWNlXCIsXG4gICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJxdWVyeVwiOlwiaWNlZCBsYXR0ZVwifScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBpZiAoYXNrQ291bnQgPT09IDIpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInJlYWQtb3B0aW9ucy1mb3ItcHJpY2VcIixcbiAgICAgICAgICAgIG5hbWU6IFwiZ2V0X3Byb2R1Y3Rfb3B0aW9uc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7IHByb2R1Y3RfaWQ6IHByb2R1Y3RJZCB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIHJldHVybiB7XG4gICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgIGlkOiBcInByZXZpZXctb3B0aW9uLXByaWNlXCIsXG4gICAgICAgICAgbmFtZTogXCJwcmVwYXJlX29wdGlvbl9wcmljZV9vdmVycmlkZVwiLFxuICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgICAgcHJvZHVjdF9pZDogcHJvZHVjdElkLFxuICAgICAgICAgICAgdmFsdWVfaWQ6IHZhbHVlSWQsXG4gICAgICAgICAgICBwcmljZV9kZWx0YTogNixcbiAgICAgICAgICB9KSxcbiAgICAgICAgfV0sXG4gICAgICB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGFyZ3MpID0+IHtcbiAgICAgIGV4ZWN1dGVkLnB1c2godG9vbC5uYW1lKTtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGFsb2dcIikge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgIHByb2R1Y3RzOiBbeyBpZDogcHJvZHVjdElkLCBuYW1lX2VuOiBcIkljZWQgbGF0dGVcIiB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwiZ2V0X3Byb2R1Y3Rfb3B0aW9uc1wiKSB7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgcHJvZHVjdDogeyBpZDogcHJvZHVjdElkLCBuYW1lX2VuOiBcIkljZWQgbGF0dGVcIiB9LFxuICAgICAgICAgIGdyb3VwczogW3tcbiAgICAgICAgICAgIGlkOiBncm91cElkLFxuICAgICAgICAgICAgbmFtZV9lbjogXCJTaXplXCIsXG4gICAgICAgICAgICB2YWx1ZXM6IFt7XG4gICAgICAgICAgICAgIGlkOiB2YWx1ZUlkLFxuICAgICAgICAgICAgICBuYW1lX2VuOiBcIkxhcmdlXCIsXG4gICAgICAgICAgICAgIHByaWNlX2RlbHRhOiA0LFxuICAgICAgICAgICAgICBpc19wcmljZV9vdmVycmlkZTogZmFsc2UsXG4gICAgICAgICAgICB9XSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgICBncm91cF9jb3VudDogMSxcbiAgICAgICAgICB2YWx1ZV9jb3VudDogMSxcbiAgICAgICAgICB0cnVuY2F0ZWQ6IGZhbHNlLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgYXNzZXJ0RXF1YWxzKGFyZ3MsIHtcbiAgICAgICAgcHJvZHVjdF9pZDogcHJvZHVjdElkLFxuICAgICAgICB2YWx1ZV9pZDogdmFsdWVJZCxcbiAgICAgICAgcHJpY2VfZGVsdGE6IDYsXG4gICAgICB9KTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIHByZXZpZXdfaWQ6IFwib3B0aW9uLXByaWNlLXByZXZpZXdcIixcbiAgICAgICAgZXhwaXJlc19hdDogXCIyMDI2LTExLTMwVDEyOjAwOjAwWlwiLFxuICAgICAgICBiZWZvcmU6IHtcbiAgICAgICAgICByZXNvbHZlZF9kZWx0YTogNCxcbiAgICAgICAgICBkZWZhdWx0X2RlbHRhOiA0LFxuICAgICAgICAgIG92ZXJyaWRlX2V4aXN0czogZmFsc2UsXG4gICAgICAgIH0sXG4gICAgICAgIHByb2R1Y3RfbmFtZV9lbjogXCJJY2VkIGxhdHRlXCIsXG4gICAgICAgIHZhbHVlX25hbWVfZW46IFwiTGFyZ2VcIixcbiAgICAgICAgZ3JvdXBfbmFtZV9lbjogXCJTaXplXCIsXG4gICAgICAgIHByaWNlX2RlbHRhOiA2LFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGFza0NvdW50LCAzKTtcbiAgYXNzZXJ0RXF1YWxzKGV4ZWN1dGVkLCBbXG4gICAgXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgIFwiZ2V0X3Byb2R1Y3Rfb3B0aW9uc1wiLFxuICAgIFwicHJlcGFyZV9vcHRpb25fcHJpY2Vfb3ZlcnJpZGVcIixcbiAgXSk7XG4gIGNvbnN0IGNhcGFiaWxpdHkgPSBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQoXG4gICAgXCJwcmVwYXJlX29wdGlvbl9wcmljZV9vdmVycmlkZVwiLFxuICApO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhbY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBjYXBhYmlsaXR5LnJpc2ssIGNhcGFiaWxpdHkucnBjXSwgW1xuICAgIFwiY2F0YWxvZy5wcm9kdWN0LndyaXRlXCIsXG4gICAgXCJ3cml0ZV9wcmV2aWV3XCIsXG4gICAgXCJhZG1pbl9hc3Npc3RhbnRfcHJlcGFyZV9vcHRpb25fcHJpY2Vfb3ZlcnJpZGVcIixcbiAgXSk7XG4gIGFzc2VydEVxdWFscyhcbiAgICBjYXBhYmlsaXR5LmFyZ3Moe1xuICAgICAgcHJvZHVjdF9pZDogcHJvZHVjdElkLFxuICAgICAgdmFsdWVfaWQ6IHZhbHVlSWQsXG4gICAgICBwcmljZV9kZWx0YTogNixcbiAgICB9KSxcbiAgICB7XG4gICAgICBwX3Byb2R1Y3RfaWQ6IHByb2R1Y3RJZCxcbiAgICAgIHBfdmFsdWVfaWQ6IHZhbHVlSWQsXG4gICAgICBwX3ByaWNlX2RlbHRhOiA2LFxuICAgIH0sXG4gICk7XG4gIGNvbnN0IGNvbmZpcm1hdGlvbiA9IHJlc3VsdC5wZW5kaW5nQ29uZmlybWF0aW9uIGFzIFJlY29yZDxzdHJpbmcsIGFueT47XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24ucHJvcG9zYWwuc2NvcGUsIFwidGhpcyBwcm9kdWN0IG9ubHlcIik7XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24ucHJvcG9zYWwudmFsdWVfbmFtZV9lbiwgXCJMYXJnZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5iZWZvcmUucmVzb2x2ZWRfZGVsdGEsIDQpO1xufSk7XG5cbkRlbm8udGVzdChcImFnZW50IGRvZXMgbm90IHByZXBhcmUgYW4gZXhhY3QgZHVwbGljYXRlIHByb2R1Y3RcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBwcmV2aWV3RXhlY3V0aW9ucyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNyZWF0ZSBMYXR0ZVwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgaWYgKGFza3MgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInNcIixcbiAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCLZhNin2KrZitmHXCJ9JyxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfTtcbiAgICAgIH1cbiAgICAgIGlmIChhc2tzID09PSAyKSB7XG4gICAgICAgIHJldHVybiB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJwXCIsXG4gICAgICAgICAgICBuYW1lOiBcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiAne1wibmFtZV9hclwiOlwi2YTYp9iq2YrZh1wiLFwiYmFzZV9wcmljZVwiOjIyfScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICByZXR1cm4ge1xuICAgICAgICB0ZXh0OiBcIkEgbWF0Y2hpbmcgcHJvZHVjdCBhbHJlYWR5IGV4aXN0czsgbm8gcHJldmlldyB3YXMgY3JlYXRlZC5cIixcbiAgICAgIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCkgPT4ge1xuICAgICAgaWYgKHRvb2wucmlzayA9PT0gXCJ3cml0ZV9wcmV2aWV3XCIpIHByZXZpZXdFeGVjdXRpb25zKys7XG4gICAgICByZXR1cm4gdG9vbC5uYW1lID09PSBcInNlYXJjaF9jYXRhbG9nXCJcbiAgICAgICAgPyB7IHByb2R1Y3RzOiBbeyBpZDogXCJleGlzdGluZ1wiLCBuYW1lX2FyOiBcItmE2KfYqtmK2YdcIiB9XSwgY2F0ZWdvcmllczogW10gfVxuICAgICAgICA6IHsgcHJldmlld19pZDogXCJzaG91bGQtbm90LWV4aXN0XCIgfTtcbiAgICB9LFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHByZXZpZXdFeGVjdXRpb25zLCAwKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZS5hdCgtMSk/Lm9rLCBmYWxzZSk7XG59KTtcblxuRGVuby50ZXN0KFwiYWdlbnQgYmxvY2tzIHByb2R1Y3QgY3JlYXRpb24gd2hlbiBkdXBsaWNhdGUgc2VhcmNoIGlzIGluY29tcGxldGVcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBwcmV2aWV3RXhlY3V0aW9ucyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNyZWF0ZSBhIG5ldyBkcmlua1wiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgaWYgKGFza3MgPT09IDEpIHtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInNcIixcbiAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCJkcmlua1wifScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBpZiAoYXNrcyA9PT0gMikge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwicFwiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX3Byb2R1Y3RfY3JlYXRpb25cIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcIm5hbWVfYXJcIjpcItmF2LTYsdmI2Kgg2KzYr9mK2K9cIixcImJhc2VfcHJpY2VcIjoxMn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgICAgfVxuICAgICAgcmV0dXJuIHsgdGV4dDogXCJOYXJyb3cgdGhlIHNlYXJjaCBiZWZvcmUgSSBjYW4gc2FmZWx5IGNyZWF0ZSB0aGlzLlwiIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCkgPT4ge1xuICAgICAgaWYgKHRvb2wucmlzayA9PT0gXCJ3cml0ZV9wcmV2aWV3XCIpIHByZXZpZXdFeGVjdXRpb25zKys7XG4gICAgICByZXR1cm4gdG9vbC5uYW1lID09PSBcInNlYXJjaF9jYXRhbG9nXCJcbiAgICAgICAgPyB7IHByb2R1Y3RzOiBbeyBpZDogXCJvbmVcIiB9XSwgY2F0ZWdvcmllczogW10sIHRvdGFsOiAyIH1cbiAgICAgICAgOiB7IHByZXZpZXdfaWQ6IFwibXVzdC1ub3QtZXhpc3RcIiB9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMocHJldmlld0V4ZWN1dGlvbnMsIDApO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLmF0KC0xKT8ub2ssIGZhbHNlKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJhZ2VudCByZXNvbHZlcyBhIHNlYXJjaGVkIHByb2R1Y3QgYW5kIHByZXBhcmVzIG9ubHkgdGhlIHJlcXVlc3RlZCB1cGRhdGVcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgYXNrcyA9IDA7XG4gIGNvbnN0IGNhcHR1cmVkOiB7IHVwZGF0ZUlucHV0OiBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPiB8IG51bGwgfSA9IHtcbiAgICB1cGRhdGVJbnB1dDogbnVsbCxcbiAgfTtcbiAgY29uc3QgY3VycmVudCA9IHtcbiAgICBpZDogXCIxMjNlNDU2Ny1lODliLTEyZDMtYTQ1Ni00MjY2MTQxNzQwMDBcIixcbiAgICBuYW1lX2FyOiBcItmE2KfYqtmK2YdcIixcbiAgICBuYW1lX2VuOiBcIkxhdHRlXCIsXG4gICAgYmFzZV9wcmljZTogMjIsXG4gICAgaXNfYWN0aXZlOiB0cnVlLFxuICAgIGNhdGVnb3J5X2lkOiBudWxsLFxuICAgIGNhdGVnb3J5X25hbWVfYXI6IFwi2YLZh9mI2KlcIixcbiAgICBkZXNjcmlwdGlvbl9hcjogbnVsbCxcbiAgICBkZXNjcmlwdGlvbl9lbjogbnVsbCxcbiAgICBza3U6IFwiTEFUVEVcIixcbiAgICBzbHVnOiBcImxhdHRlXCIsXG4gICAgY29tcGFyZV9hdF9wcmljZTogbnVsbCxcbiAgICBpbWFnZV91cmw6IG51bGwsXG4gICAgaXNfZmVhdHVyZWQ6IGZhbHNlLFxuICAgIHByZXBfbWludXRlczogbnVsbCxcbiAgICBkaXNjb3VudF9wZXJjZW50YWdlOiBudWxsLFxuICAgIGRpc2NvdW50X3N0YXJ0c19hdDogbnVsbCxcbiAgICBkaXNjb3VudF9lbmRzX2F0OiBudWxsLFxuICAgIGNhbG9yaWVzOiBudWxsLFxuICAgIGFsbGVyZ2VuczogW10sXG4gIH07XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkNoYW5nZSBsYXR0ZSB0byAxOFwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgcmV0dXJuIGFza3MgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJzXCIsXG4gICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJxdWVyeVwiOlwiTGF0dGVcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDoge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwidVwiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX3Byb2R1Y3RfdXBkYXRlXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6XG4gICAgICAgICAgICAgIGB7XCJwcm9kdWN0X2lkXCI6XCIke2N1cnJlbnQuaWR9XCIsXCJjaGFuZ2VzXCI6e1wiYmFzZV9wcmljZVwiOjE4fX1gLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGlucHV0KSA9PiB7XG4gICAgICBpZiAodG9vbC5uYW1lID09PSBcInNlYXJjaF9jYXRhbG9nXCIpIHtcbiAgICAgICAgcmV0dXJuIHsgcHJvZHVjdHM6IFtjdXJyZW50XSwgY2F0ZWdvcmllczogW10gfTtcbiAgICAgIH1cbiAgICAgIGNhcHR1cmVkLnVwZGF0ZUlucHV0ID0gaW5wdXQ7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBwcmV2aWV3X2lkOiBcInVwZGF0ZS1wcmV2aWV3XCIsXG4gICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMS0zMFQxMjowMDowMFpcIixcbiAgICAgIH07XG4gICAgfSxcbiAgfSk7XG4gIGFzc2VydChyZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiAhPT0gdW5kZWZpbmVkKTtcbiAgYXNzZXJ0KGNhcHR1cmVkLnVwZGF0ZUlucHV0ICE9PSBudWxsKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIChjYXB0dXJlZC51cGRhdGVJbnB1dC5fX2N1cnJlbnRfcHJvZHVjdCBhcyBSZWNvcmQ8c3RyaW5nLCB1bmtub3duPikuaWQsXG4gICAgY3VycmVudC5pZCxcbiAgKTtcbiAgY29uc3QgY29uZmlybWF0aW9uID0gcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb24gYXMgUmVjb3JkPHN0cmluZywgYW55PjtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcm9wb3NhbC5jaGFuZ2VzLCB7IGJhc2VfcHJpY2U6IDE4IH0pO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmJlZm9yZS5iYXNlX3ByaWNlLCAyMik7XG4gIGFzc2VydEVxdWFscyhjb25maXJtYXRpb24ucHJvcG9zYWwuYmVmb3JlX2NhdGVnb3J5X25hbWUsIFwi2YLZh9mI2KlcIik7XG59KTtcblxuRGVuby50ZXN0KFwicmVnaXN0cnkgY2FuIHByZXBhcmUgYSBkdXBsaWNhdGUtY2hlY2tlZCBjYXRlZ29yeSBjcmVhdGlvbiBwcmV2aWV3XCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGFza3MgPSAwO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJDcmVhdGUgYSBjb2xkIGRyaW5rcyBjYXRlZ29yeVwiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXNrcysrO1xuICAgICAgcmV0dXJuIGFza3MgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICBpZDogXCJzXCIsXG4gICAgICAgICAgICBuYW1lOiBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJxdWVyeVwiOlwiQ29sZCBkcmlua3NcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDoge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwiY1wiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX2NhdGVnb3J5X2NyZWF0aW9uXCIsXG4gICAgICAgICAgICBhcmd1bWVudHM6ICd7XCJuYW1lX2FyXCI6XCLZhdi02LHZiNio2KfYqiDYqNin2LHYr9ipXCIsXCJuYW1lX2VuXCI6XCJDb2xkIGRyaW5rc1wifScsXG4gICAgICAgICAgfV0sXG4gICAgICAgIH07XG4gICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCkgPT5cbiAgICAgIHRvb2wubmFtZSA9PT0gXCJzZWFyY2hfY2F0YWxvZ1wiID8geyBwcm9kdWN0czogW10sIGNhdGVnb3JpZXM6IFtdIH0gOiB7XG4gICAgICAgIHByZXZpZXdfaWQ6IFwiY2F0ZWdvcnktcHJldmlld1wiLFxuICAgICAgICBleHBpcmVzX2F0OiBcIjIwMjYtMTEtMzBUMTI6MDA6MDBaXCIsXG4gICAgICB9LFxuICB9KTtcbiAgYXNzZXJ0KHJlc3VsdC5wZW5kaW5nQ29uZmlybWF0aW9uICE9PSB1bmRlZmluZWQpO1xuICBjb25zdCBjb25maXJtYXRpb24gPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCBhbnk+O1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLm9wZXJhdGlvbiwgXCJwcmVwYXJlX2NhdGVnb3J5X2NyZWF0aW9uXCIpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmRlc2NyaXB0aW9uX2FyLCBudWxsKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJjYXRlZ29yeSB1cGRhdGUga2VlcHMgdW5yZXF1ZXN0ZWQgZmllbGRzIGFuZCByZXF1aXJlcyBhbiBleGFjdCBzZWFyY2hlZCBjYXRlZ29yeVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhc2tzID0gMDtcbiAgbGV0IHByZXBhcmVkSW5wdXQ6IFJlY29yZDxzdHJpbmcsIHVua25vd24+IHwgdW5kZWZpbmVkO1xuICBjb25zdCBjYXRlZ29yeUlkID0gXCIxMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwODFcIjtcbiAgY29uc3QgcmVzdWx0ID0gYXdhaXQgcnVuQWRtaW5BZ2VudChbe1xuICAgIHJvbGU6IFwidXNlclwiLFxuICAgIGNvbnRlbnQ6IFwiUmVuYW1lIGhvdCBkcmlua3MgY2F0ZWdvcnkgaW4gQXJhYmljXCIsXG4gIH1dLCB7XG4gICAgYXNrOiBhc3luYyAoKSA9PlxuICAgICAgKythc2tzID09PSAxXG4gICAgICAgID8ge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwic1wiLFxuICAgICAgICAgICAgbmFtZTogXCJzZWFyY2hfY2F0ZWdvcmllc1wiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiAne1wicXVlcnlcIjpcIkhvdCBkcmlua3NcIn0nLFxuICAgICAgICAgIH1dLFxuICAgICAgICB9XG4gICAgICAgIDoge1xuICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgaWQ6IFwidVwiLFxuICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX2NhdGVnb3J5X3VwZGF0ZVwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgICAgIGNhdGVnb3J5X2lkOiBjYXRlZ29yeUlkLFxuICAgICAgICAgICAgICBjaGFuZ2VzOiB7IG5hbWVfYXI6IFwi2YXYtNix2YjYqNin2Kog2LPYp9iu2YbYqVwiIH0sXG4gICAgICAgICAgICB9KSxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCwgaW5wdXQpID0+IHtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGVnb3JpZXNcIikge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhdGVnb3JpZXM6IFt7XG4gICAgICAgICAgICBpZDogY2F0ZWdvcnlJZCxcbiAgICAgICAgICAgIG5hbWVfYXI6IFwi2YXYtNix2YjYqNin2Kog2K3Yp9ix2KlcIixcbiAgICAgICAgICAgIG5hbWVfZW46IFwiSG90IGRyaW5rc1wiLFxuICAgICAgICAgICAgZGVzY3JpcHRpb25fYXI6IFwi2YjYtdmBXCIsXG4gICAgICAgICAgICBkZXNjcmlwdGlvbl9lbjogXCJEZXNjcmlwdGlvblwiLFxuICAgICAgICAgICAgaXNfYWN0aXZlOiB0cnVlLFxuICAgICAgICAgIH1dLFxuICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBwcmVwYXJlZElucHV0ID0gaW5wdXQ7XG4gICAgICByZXR1cm4ge1xuICAgICAgICBwcmV2aWV3X2lkOiBcImNhdGVnb3J5LXVwZGF0ZS1wcmV2aWV3XCIsXG4gICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMS0zMFQxMjowMDowMFpcIixcbiAgICAgICAgb2xkX3ZhbHVlczoge1xuICAgICAgICAgIGlkOiBjYXRlZ29yeUlkLFxuICAgICAgICAgIG5hbWVfYXI6IFwi2YXYtNix2YjYqNin2Kog2K3Yp9ix2KlcIixcbiAgICAgICAgICBuYW1lX2VuOiBcIkhvdCBkcmlua3NcIixcbiAgICAgICAgICBkZXNjcmlwdGlvbl9hcjogXCLZiNi12YFcIixcbiAgICAgICAgICBkZXNjcmlwdGlvbl9lbjogXCJEZXNjcmlwdGlvblwiLFxuICAgICAgICB9LFxuICAgICAgfTtcbiAgICB9LFxuICB9KTtcbiAgY29uc3QgY2FwYWJpbGl0eSA9IEFETUlOX0NBUEFCSUxJVFlfUkVHSVNUUlkuZmluZChcInByZXBhcmVfY2F0ZWdvcnlfdXBkYXRlXCIpO1xuICBhc3NlcnQoY2FwYWJpbGl0eSk7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnBlcm1pc3Npb24sIFwiY2F0YWxvZy5jYXRlZ29yeS53cml0ZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNhcGFiaWxpdHkucmlzaywgXCJ3cml0ZV9wcmV2aWV3XCIpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5hcmdzKHByZXBhcmVkSW5wdXQhKSwge1xuICAgIHBfY2F0ZWdvcnlfaWQ6IGNhdGVnb3J5SWQsXG4gICAgcF9wYXlsb2FkOiB7XG4gICAgICBuYW1lX2FyOiBcItmF2LTYsdmI2KjYp9iqINiz2KfYrtmG2KlcIixcbiAgICAgIG5hbWVfZW46IFwiSG90IGRyaW5rc1wiLFxuICAgICAgZGVzY3JpcHRpb25fYXI6IFwi2YjYtdmBXCIsXG4gICAgICBkZXNjcmlwdGlvbl9lbjogXCJEZXNjcmlwdGlvblwiLFxuICAgIH0sXG4gIH0pO1xuICBjb25zdCBjb25maXJtYXRpb24gPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCBhbnk+O1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmV4cGVjdGVkX2ZpZWxkcywge1xuICAgIG5hbWVfYXI6IFwi2YXYtNix2YjYqNin2Kog2LPYp9iu2YbYqVwiLFxuICAgIG5hbWVfZW46IFwiSG90IGRyaW5rc1wiLFxuICAgIGRlc2NyaXB0aW9uX2FyOiBcItmI2LXZgVwiLFxuICAgIGRlc2NyaXB0aW9uX2VuOiBcIkRlc2NyaXB0aW9uXCIsXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmNoYW5nZXMsIHsgbmFtZV9hcjogXCLZhdi02LHZiNio2KfYqiDYs9in2K7ZhtipXCIgfSk7XG59KTtcblxuRGVuby50ZXN0KFwiY2F0ZWdvcnkgc3RhdGUgcHJldmlldyBpcyBib3VuZCB0byBhbiBleGFjdCBzZWFyY2hlZCBjYXRlZ29yeVwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhc2tzID0gMDtcbiAgY29uc3QgY2F0ZWdvcnlJZCA9IFwiMTIzZTQ1NjctZTg5Yi00MmQzLWE0NTYtNDI2NjE0MTc0MDgyXCI7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3tcbiAgICByb2xlOiBcInVzZXJcIixcbiAgICBjb250ZW50OiBcIkRlYWN0aXZhdGUgaG90IGRyaW5rc1wiLFxuICB9XSwge1xuICAgIGFzazogYXN5bmMgKCkgPT5cbiAgICAgICsrYXNrcyA9PT0gMVxuICAgICAgICA/IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcInNcIixcbiAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2NhdGVnb3JpZXNcIixcbiAgICAgICAgICAgIGFyZ3VtZW50czogJ3tcInF1ZXJ5XCI6XCJIb3QgZHJpbmtzXCJ9JyxcbiAgICAgICAgICB9XSxcbiAgICAgICAgfVxuICAgICAgICA6IHtcbiAgICAgICAgICBjYWxsczogW3tcbiAgICAgICAgICAgIGlkOiBcImFcIixcbiAgICAgICAgICAgIG5hbWU6IFwicHJlcGFyZV9jYXRlZ29yeV9zdGF0ZVwiLFxuICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7XG4gICAgICAgICAgICAgIGNhdGVnb3J5X2lkOiBjYXRlZ29yeUlkLFxuICAgICAgICAgICAgICBpc19hY3RpdmU6IGZhbHNlLFxuICAgICAgICAgICAgfSksXG4gICAgICAgICAgfV0sXG4gICAgICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKHRvb2wsIGFyZ3MpID0+IHtcbiAgICAgIGlmICh0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGVnb3JpZXNcIikge1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhdGVnb3JpZXM6IFt7XG4gICAgICAgICAgICBpZDogY2F0ZWdvcnlJZCxcbiAgICAgICAgICAgIG5hbWVfYXI6IFwi2YXYtNix2YjYqNin2Kog2LPYp9iu2YbYqVwiLFxuICAgICAgICAgICAgbmFtZV9lbjogXCJIb3QgZHJpbmtzXCIsXG4gICAgICAgICAgICBkZXNjcmlwdGlvbl9hcjogbnVsbCxcbiAgICAgICAgICAgIGRlc2NyaXB0aW9uX2VuOiBudWxsLFxuICAgICAgICAgICAgaXNfYWN0aXZlOiB0cnVlLFxuICAgICAgICAgIH1dLFxuICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgIHRydW5jYXRlZDogZmFsc2UsXG4gICAgICAgIH07XG4gICAgICB9XG4gICAgICBhc3NlcnRFcXVhbHMoYXJncywgeyBjYXRlZ29yeV9pZDogY2F0ZWdvcnlJZCwgaXNfYWN0aXZlOiBmYWxzZSB9KTtcbiAgICAgIHJldHVybiB7XG4gICAgICAgIHByZXZpZXdfaWQ6IFwiY2F0ZWdvcnktc3RhdGUtcHJldmlld1wiLFxuICAgICAgICBleHBpcmVzX2F0OiBcIjIwMjYtMTEtMzBUMTI6MDA6MDBaXCIsXG4gICAgICAgIGJlZm9yZV9pc19hY3RpdmU6IHRydWUsXG4gICAgICB9O1xuICAgIH0sXG4gIH0pO1xuICBjb25zdCBjYXBhYmlsaXR5ID0gQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKFwicHJlcGFyZV9jYXRlZ29yeV9zdGF0ZVwiKTtcbiAgYXNzZXJ0KGNhcGFiaWxpdHkpO1xuICBhc3NlcnRFcXVhbHMoY2FwYWJpbGl0eS5wZXJtaXNzaW9uLCBcImNhdGFsb2cuY2F0ZWdvcnkud3JpdGVcIik7XG4gIGFzc2VydEVxdWFscyhjYXBhYmlsaXR5LnJpc2ssIFwid3JpdGVfcHJldmlld1wiKTtcbiAgYXNzZXJ0RXF1YWxzKGNhcGFiaWxpdHkuYXJncyh7IGNhdGVnb3J5X2lkOiBjYXRlZ29yeUlkLCBpc19hY3RpdmU6IGZhbHNlIH0pLCB7XG4gICAgcF9jYXRlZ29yeV9pZDogY2F0ZWdvcnlJZCxcbiAgICBwX2lzX2FjdGl2ZTogZmFsc2UsXG4gIH0pO1xuICBjb25zdCBjb25maXJtYXRpb24gPSByZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbiBhcyBSZWNvcmQ8c3RyaW5nLCBhbnk+O1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmJlZm9yZV9pc19hY3RpdmUsIHRydWUpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmlzX2FjdGl2ZSwgZmFsc2UpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLm5hbWVfZW4sIFwiSG90IGRyaW5rc1wiKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJkZWxpdmVyeS16b25lIHdyaXRlIGZvbGxvd3MgYSBzZWFyY2hlZCB6b25lIGludG8gY29uZmlybWF0aW9uXCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgem9uZUlkID0gXCIzMjNlNDU2Ny1lODliLTQyZDMtYTQ1Ni00MjY2MTQxNzQwMDFcIjtcbiAgY29uc3QgYnJhbmNoSWQgPSBcIjMyM2U0NTY3LWU4OWItNDJkMy1hNDU2LTQyNjYxNDE3NDAwMlwiO1xuICBsZXQgYXNrcyA9IDA7XG4gIGxldCBleGVjdXRpb25zID0gMDtcbiAgbGV0IG9ic2VydmVkVG9vbFJlcGx5OiB1bmtub3duO1xuICBjb25zdCByZXN1bHQgPSBhd2FpdCBydW5BZG1pbkFnZW50KFxuICAgIFt7IHJvbGU6IFwidXNlclwiLCBjb250ZW50OiBcIlNldCBBaXJwb3J0IG1pbmltdW0gb3JkZXIgdG8gMjVcIiB9XSxcbiAgICB7XG4gICAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT4ge1xuICAgICAgICBhc2tzKys7XG4gICAgICAgIGlmIChhc2tzID09PSA0KSB7XG4gICAgICAgICAgY29uc3QgbGFzdFRvb2wgPSBtZXNzYWdlcy5maWx0ZXIoKG1lc3NhZ2UpID0+IG1lc3NhZ2Uucm9sZSA9PT0gXCJ0b29sXCIpXG4gICAgICAgICAgICAuYXQoLTEpO1xuICAgICAgICAgIG9ic2VydmVkVG9vbFJlcGx5ID0gbGFzdFRvb2w/LmNvbnRlbnQ7XG4gICAgICAgIH1cbiAgICAgICAgcmV0dXJuIGFza3MgPT09IDFcbiAgICAgICAgICA/IHtcbiAgICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgICBpZDogXCJicmFuY2gtZGlyZWN0b3J5XCIsXG4gICAgICAgICAgICAgIG5hbWU6IFwibGlzdF9tYW5hZ2VkX3NldHRpbmdzX2JyYW5jaGVzXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogXCJ7fVwiLFxuICAgICAgICAgICAgfV0sXG4gICAgICAgICAgfVxuICAgICAgICAgIDogYXNrcyA9PT0gMlxuICAgICAgICAgID8ge1xuICAgICAgICAgICAgY2FsbHM6IFt7XG4gICAgICAgICAgICAgIGlkOiBcInpvbmUtc2VhcmNoXCIsXG4gICAgICAgICAgICAgIG5hbWU6IFwic2VhcmNoX2RlbGl2ZXJ5X3pvbmVzXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgICAgICAgIHF1ZXJ5OiBcIkFpcnBvcnRcIixcbiAgICAgICAgICAgICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgICAgICAgICAgICB9KSxcbiAgICAgICAgICAgIH1dLFxuICAgICAgICAgIH1cbiAgICAgICAgICA6IGFza3MgPT09IDNcbiAgICAgICAgICA/IHtcbiAgICAgICAgICAgIGNhbGxzOiBbe1xuICAgICAgICAgICAgICBpZDogXCJ6b25lLXByZXZpZXdcIixcbiAgICAgICAgICAgICAgbmFtZTogXCJwcmVwYXJlX2RlbGl2ZXJ5X3pvbmVfdXBkYXRlXCIsXG4gICAgICAgICAgICAgIGFyZ3VtZW50czogSlNPTi5zdHJpbmdpZnkoe1xuICAgICAgICAgICAgICAgIHpvbmVfaWQ6IHpvbmVJZCxcbiAgICAgICAgICAgICAgICBicmFuY2hfaWQ6IGJyYW5jaElkLFxuICAgICAgICAgICAgICAgIGNoYW5nZXM6IHsgbWluX29yZGVyX2Ftb3VudDogMjUgfSxcbiAgICAgICAgICAgICAgfSksXG4gICAgICAgICAgICB9XSxcbiAgICAgICAgICB9XG4gICAgICAgICAgOiB7IHRleHQ6IFwiUHJldmlldyByZWFkeS5cIiB9O1xuICAgICAgfSxcbiAgICAgIGV4ZWN1dGU6IGFzeW5jICh0b29sLCBhcmdzKSA9PiB7XG4gICAgICAgIGV4ZWN1dGlvbnMrKztcbiAgICAgICAgaWYgKHRvb2wubmFtZSA9PT0gXCJsaXN0X21hbmFnZWRfc2V0dGluZ3NfYnJhbmNoZXNcIikge1xuICAgICAgICAgIHJldHVybiB7XG4gICAgICAgICAgICB0b3RhbDogMSxcbiAgICAgICAgICAgIGNvbXBsZXRlOiB0cnVlLFxuICAgICAgICAgICAgYnJhbmNoZXM6IFt7XG4gICAgICAgICAgICAgIGlkOiBicmFuY2hJZCxcbiAgICAgICAgICAgICAgbmFtZV9lbjogXCJBaXJwb3J0IGJyYW5jaFwiLFxuICAgICAgICAgICAgICBpc19hY3RpdmU6IHRydWUsXG4gICAgICAgICAgICB9XSxcbiAgICAgICAgICB9O1xuICAgICAgICB9XG4gICAgICAgIGlmICh0b29sLm5hbWUgPT09IFwic2VhcmNoX2RlbGl2ZXJ5X3pvbmVzXCIpIHtcbiAgICAgICAgICByZXR1cm4ge1xuICAgICAgICAgICAgem9uZXM6IFt7XG4gICAgICAgICAgICAgIGlkOiB6b25lSWQsXG4gICAgICAgICAgICAgIG5hbWVfYXI6IFwi2KfZhNmF2LfYp9ixXCIsXG4gICAgICAgICAgICAgIG5hbWVfZW46IFwiQWlycG9ydFwiLFxuICAgICAgICAgICAgICBicmFuY2hfaWRzOiBbYnJhbmNoSWRdLFxuICAgICAgICAgICAgICBicmFuY2hfbmFtZXM6IFtcIkFpcnBvcnQgYnJhbmNoXCJdLFxuICAgICAgICAgICAgICBkZWxpdmVyeV9mZWU6IDgsXG4gICAgICAgICAgICAgIG1pbl9vcmRlcl9hbW91bnQ6IDE1LFxuICAgICAgICAgICAgICBpc19hY3RpdmU6IHRydWUsXG4gICAgICAgICAgICB9XSxcbiAgICAgICAgICAgIHRvdGFsOiAxLFxuICAgICAgICAgICAgbGltaXQ6IDMwLFxuICAgICAgICAgICAgdHJ1bmNhdGVkOiBmYWxzZSxcbiAgICAgICAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICAgICAgfTtcbiAgICAgICAgfVxuICAgICAgICBhc3NlcnRFcXVhbHModG9vbC5uYW1lLCBcInByZXBhcmVfZGVsaXZlcnlfem9uZV91cGRhdGVcIik7XG4gICAgICAgIGFzc2VydEVxdWFscyhhcmdzLCB7XG4gICAgICAgICAgem9uZV9pZDogem9uZUlkLFxuICAgICAgICAgIGJyYW5jaF9pZDogYnJhbmNoSWQsXG4gICAgICAgICAgY2hhbmdlczogeyBtaW5fb3JkZXJfYW1vdW50OiAyNSB9LFxuICAgICAgICB9KTtcbiAgICAgICAgcmV0dXJuIHtcbiAgICAgICAgICBwcmV2aWV3X2lkOiBcImRlbGl2ZXJ5LXpvbmUtcHJldmlld1wiLFxuICAgICAgICAgIGV4cGlyZXNfYXQ6IFwiMjAyNi0xMS0zMFQxMjowMDowMFpcIixcbiAgICAgICAgICBiZWZvcmU6IHsgbWluX29yZGVyX2Ftb3VudDogMTUgfSxcbiAgICAgICAgICBhZnRlcjogeyBtaW5fb3JkZXJfYW1vdW50OiAyNSB9LFxuICAgICAgICAgIHByb3Bvc2FsOiB7XG4gICAgICAgICAgICBvcGVyYXRpb246IFwicHJlcGFyZV9kZWxpdmVyeV96b25lX3VwZGF0ZVwiLFxuICAgICAgICAgICAgY2hhbmdlczogeyBtaW5fb3JkZXJfYW1vdW50OiAyNSB9LFxuICAgICAgICAgICAgbmFtZV9hcjogXCLYp9mE2YXYt9in2LFcIixcbiAgICAgICAgICAgIG5hbWVfZW46IFwiQWlycG9ydFwiLFxuICAgICAgICAgIH0sXG4gICAgICAgIH07XG4gICAgICB9LFxuICAgIH0sXG4gICk7XG4gIGlmIChleGVjdXRpb25zICE9PSAzKSB7XG4gICAgdGhyb3cgbmV3IEVycm9yKEpTT04uc3RyaW5naWZ5KHtcbiAgICAgIGV4ZWN1dGlvbnMsXG4gICAgICBhc2tzLFxuICAgICAgc3RhdGU6IHJlc3VsdC5zdGF0ZSxcbiAgICAgIHRyYWNlOiByZXN1bHQudHJhY2UsXG4gICAgICB0ZXh0OiByZXN1bHQudGV4dCxcbiAgICB9KSk7XG4gIH1cbiAgaWYgKCFyZXN1bHQucGVuZGluZ0NvbmZpcm1hdGlvbikge1xuICAgIHRocm93IG5ldyBFcnJvcihKU09OLnN0cmluZ2lmeSh7XG4gICAgICBzdGF0ZTogcmVzdWx0LnN0YXRlLFxuICAgICAgdHJhY2U6IHJlc3VsdC50cmFjZSxcbiAgICAgIHRleHQ6IHJlc3VsdC50ZXh0LFxuICAgICAgaXRlcmF0aW9uczogcmVzdWx0Lml0ZXJhdGlvbnMsXG4gICAgICBvYnNlcnZlZFRvb2xSZXBseSxcbiAgICB9KSk7XG4gIH1cbiAgY29uc3QgY29uZmlybWF0aW9uID0gcmVzdWx0LnBlbmRpbmdDb25maXJtYXRpb24gYXMgUmVjb3JkPHN0cmluZywgYW55PjtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcm9wb3NhbC5vcGVyYXRpb24sIFwicHJlcGFyZV9kZWxpdmVyeV96b25lX3VwZGF0ZVwiKTtcbiAgYXNzZXJ0RXF1YWxzKGNvbmZpcm1hdGlvbi5wcm9wb3NhbC56b25lX2lkLCB6b25lSWQpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmJyYW5jaF9pZCwgYnJhbmNoSWQpO1xuICBhc3NlcnRFcXVhbHMoY29uZmlybWF0aW9uLnByb3Bvc2FsLmNoYW5nZXMsIHsgbWluX29yZGVyX2Ftb3VudDogMjUgfSk7XG59KTtcblxuRGVuby50ZXN0KFwiaW5kZXBlbmRlbnQgcmVnaXN0ZXJlZCByZWFkIGNhbGxzIGV4ZWN1dGUgY29uY3VycmVudGx5XCIsIGFzeW5jICgpID0+IHtcbiAgY29uc3Qgc3RhcnRlZDogc3RyaW5nW10gPSBbXTtcbiAgbGV0IGFjdGl2ZSA9IDA7XG4gIGxldCBtYXhpbXVtQWN0aXZlID0gMDtcbiAgbGV0IGFza3MgPSAwO1xuICBhd2FpdCBydW5BZG1pbkFnZW50KFt7XG4gICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgY29udGVudDogXCJDb21wYXJlIG9yZGVyIGFuZCBwYXltZW50IG1ldHJpY3NcIixcbiAgfV0sIHtcbiAgICBhc2s6IGFzeW5jICgpID0+XG4gICAgICArK2Fza3MgPT09IDFcbiAgICAgICAgPyB7XG4gICAgICAgICAgY2FsbHM6IFtcbiAgICAgICAgICAgIHsgaWQ6IFwibzFcIiwgbmFtZTogXCJnZXRfb3JkZXJfbWV0cmljc1wiLCBhcmd1bWVudHM6IFwie31cIiB9LFxuICAgICAgICAgICAgeyBpZDogXCJwMVwiLCBuYW1lOiBcImdldF9wYXltZW50X21ldHJpY3NcIiwgYXJndW1lbnRzOiBcInt9XCIgfSxcbiAgICAgICAgICBdLFxuICAgICAgICB9XG4gICAgICAgIDogeyB0ZXh0OiBcIkRvbmUuXCIgfSxcbiAgICBleGVjdXRlOiBhc3luYyAodG9vbCkgPT4ge1xuICAgICAgc3RhcnRlZC5wdXNoKHRvb2wubmFtZSk7XG4gICAgICBhY3RpdmUrKztcbiAgICAgIG1heGltdW1BY3RpdmUgPSBNYXRoLm1heChtYXhpbXVtQWN0aXZlLCBhY3RpdmUpO1xuICAgICAgYXdhaXQgbmV3IFByb21pc2UoKHJlc29sdmUpID0+IHNldFRpbWVvdXQocmVzb2x2ZSwgMTApKTtcbiAgICAgIGFjdGl2ZS0tO1xuICAgICAgcmV0dXJuIHt9O1xuICAgIH0sXG4gIH0pO1xuICBhc3NlcnRFcXVhbHMobmV3IFNldChzdGFydGVkKS5zaXplLCAyKTtcbiAgYXNzZXJ0KG1heGltdW1BY3RpdmUgPiAxKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJ1bmtub3duIHRvb2wgbmFtZXMgbmV2ZXIgcmVhY2ggdGhlIGV4ZWN1dG9yXCIsIGFzeW5jICgpID0+IHtcbiAgbGV0IGV4ZWN1dGVkID0gZmFsc2U7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoXG4gICAgW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiZG8gYW55dGhpbmdcIiB9XSxcbiAgICB7XG4gICAgICBhc2s6IGFzeW5jIChtZXNzYWdlcykgPT5cbiAgICAgICAgbWVzc2FnZXMuc29tZSgobWVzc2FnZSkgPT4gbWVzc2FnZS5yb2xlID09PSBcInRvb2xcIilcbiAgICAgICAgICA/IHsgdGV4dDogXCJUaGF0IGNhcGFiaWxpdHkgaXMgbm90IGF2YWlsYWJsZS5cIiB9XG4gICAgICAgICAgOiB7IGNhbGxzOiBbeyBpZDogXCJ4XCIsIG5hbWU6IFwicnVuX3NxbFwiLCBhcmd1bWVudHM6IFwie31cIiB9XSB9LFxuICAgICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4ge1xuICAgICAgICBleGVjdXRlZCA9IHRydWU7XG4gICAgICAgIHJldHVybiBudWxsO1xuICAgICAgfSxcbiAgICB9LFxuICApO1xuICBhc3NlcnRFcXVhbHMoZXhlY3V0ZWQsIGZhbHNlKTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC50cmFjZVswXS5vaywgZmFsc2UpO1xufSk7XG5cbkRlbm8udGVzdChcImFnZW50IHN0b3BzIGF0IHRoZSBjb25maWd1cmVkIGV4ZWN1dGlvbiBib3VuZFwiLCBhc3luYyAoKSA9PiB7XG4gIGxldCBhdHRlbXB0cyA9IDA7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwicmVwb3J0XCIgfV0sIHtcbiAgICBtYXhJdGVyYXRpb25zOiAxLFxuICAgIGFzazogYXN5bmMgKCkgPT4ge1xuICAgICAgYXR0ZW1wdHMrKztcbiAgICAgIHJldHVybiB7XG4gICAgICAgIGNhbGxzOiBbeyBpZDogXCJ4XCIsIG5hbWU6IFwiZ2V0X29yZGVyX21ldHJpY3NcIiwgYXJndW1lbnRzOiBcInt9XCIgfV0sXG4gICAgICB9O1xuICAgIH0sXG4gICAgZXhlY3V0ZTogYXN5bmMgKCkgPT4gKHsgb3JkZXJzOiAxIH0pLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKHJlc3VsdC5zdGF0ZSwgXCJwYXJ0aWFsbHlfY29tcGxldGVkXCIpO1xuICBhc3NlcnRFcXVhbHMocmVzdWx0LnRyYWNlLmF0KC0xKSwge1xuICAgIHRvb2w6IFwiYWdlbnRfaXRlcmF0aW9uX2xpbWl0XCIsXG4gICAgb2s6IGZhbHNlLFxuICB9KTtcbiAgYXNzZXJ0RXF1YWxzKGF0dGVtcHRzLCAxKTtcbn0pO1xuXG5EZW5vLnRlc3QoXCJyZWFkLW9ubHkgZGlhZ25vc3RpY3MgbmV2ZXIgZXhwb3NlIHdyaXRlLXByZXZpZXcgdG9vbHNcIiwgYXN5bmMgKCkgPT4ge1xuICBsZXQgb2ZmZXJlZDogQWdlbnRUb29sW10gPSBbXTtcbiAgbGV0IGV4ZWN1dGVkOiBzdHJpbmcgfCB1bmRlZmluZWQ7XG4gIGNvbnN0IHJlc3VsdCA9IGF3YWl0IHJ1bkFkbWluQWdlbnQoXG4gICAgW3sgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiQ3JlYXRlIGEgcHJvZHVjdCBuYW1lZCBUZXN0XCIgfV0sXG4gICAge1xuICAgICAgcmVhZE9ubHlEaWFnbm9zdGljOiB0cnVlLFxuICAgICAgbWF4SXRlcmF0aW9uczogMSxcbiAgICAgIGFzazogYXN5bmMgKF9tZXNzYWdlcywgdG9vbHMpID0+IHtcbiAgICAgICAgb2ZmZXJlZCA9IHRvb2xzO1xuICAgICAgICBjb25zdCBzZWFyY2ggPSB0b29scy5maW5kKCh0b29sKSA9PiB0b29sLm5hbWUgPT09IFwic2VhcmNoX2NhdGFsb2dcIik7XG4gICAgICAgIGlmICghc2VhcmNoKSB0aHJvdyBuZXcgRXJyb3IoXCJzZWFyY2hfY2F0YWxvZ19taXNzaW5nXCIpO1xuICAgICAgICByZXR1cm4ge1xuICAgICAgICAgIGNhbGxzOiBbXG4gICAgICAgICAgICB7XG4gICAgICAgICAgICAgIGlkOiBcImRpYWdub3N0aWMtcmVhZFwiLFxuICAgICAgICAgICAgICBuYW1lOiBzZWFyY2gubmFtZSxcbiAgICAgICAgICAgICAgYXJndW1lbnRzOiBKU09OLnN0cmluZ2lmeSh7IHF1ZXJ5OiBcIlRlc3RcIiB9KSxcbiAgICAgICAgICAgIH0sXG4gICAgICAgICAgXSxcbiAgICAgICAgfTtcbiAgICAgIH0sXG4gICAgICBleGVjdXRlOiBhc3luYyAodG9vbCkgPT4ge1xuICAgICAgICBleGVjdXRlZCA9IHRvb2wubmFtZTtcbiAgICAgICAgcmV0dXJuIHsgcHJvZHVjdHM6IFtdIH07XG4gICAgICB9LFxuICAgIH0sXG4gICk7XG4gIGFzc2VydEVxdWFscyhvZmZlcmVkLmxlbmd0aCA+IDAsIHRydWUpO1xuICBhc3NlcnRFcXVhbHMob2ZmZXJlZC5ldmVyeSgodG9vbCkgPT4gdG9vbC5yaXNrID09PSBcInJlYWRfb25seVwiKSwgdHJ1ZSk7XG4gIGFzc2VydEVxdWFscyhleGVjdXRlZCwgXCJzZWFyY2hfY2F0YWxvZ1wiKTtcbiAgYXNzZXJ0RXF1YWxzKFxuICAgIHJlc3VsdC50cmFjZS5zb21lKChzdGVwKSA9PiBzdGVwLnRvb2wuaW5jbHVkZXMoXCJwcmVwYXJlX1wiKSksXG4gICAgZmFsc2UsXG4gICk7XG59KTtcbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSxTQUNFLGlCQUFpQixFQUNqQix5QkFBeUIsRUFFekIsb0JBQW9CLEVBQ3BCLDhCQUE4QixFQUM5QixnQ0FBZ0MsRUFDaEMsMkJBQTJCLEVBQzNCLGVBQWUsRUFDZiw0QkFBNEIsRUFDNUIsc0JBQXNCLEVBQ3RCLG9CQUFvQixFQUNwQix1QkFBdUIsRUFDdkIsa0JBQWtCLEVBQ2xCLG9CQUFvQixFQUNwQixrQkFBa0IsRUFDbEIsK0JBQStCLEVBQy9CLCtCQUErQixFQUMvQixhQUFhLEVBQ2IsZ0NBQWdDLEVBQ2hDLHdCQUF3QixRQUNuQixtQkFBbUI7QUFDMUIsU0FBUywyQkFBMkIsUUFBUSwwQkFBMEI7QUFDdEUsU0FDRSxpQ0FBaUMsRUFDakMsOEJBQThCLEVBQzlCLCtCQUErQixRQUMxQix3Q0FBd0M7QUFFL0MsS0FBSyxJQUFJLENBQUMsaUVBQWlFO0VBQ3pFLGFBQ0UsZ0NBQWdDLE9BQU8sRUFDdkM7RUFFRixLQUNFLE1BQU0sVUFBVTtJQUNkO0lBQ0E7SUFDQTtJQUNBO0lBQ0E7SUFDQTtJQUNBO0lBQ0E7SUFDQTtHQUNELENBQ0Q7SUFDQSxhQUFhLCtCQUErQixDQUFDLE9BQU8sQ0FBQyxNQUFNLEdBQUcsR0FBRztFQUNuRTtFQUNBLGFBQ0UsS0FBSyxTQUFTLENBQUMsaUNBQWlDLFFBQVEsQ0FBQyxNQUN6RDtBQUVKO0FBRUEsS0FBSyxJQUFJLENBQUMsZ0ZBQWdGO0VBQ3hGLE1BQU0sV0FBVztFQUNqQixNQUFNLFdBQXFCLEVBQUU7RUFDN0IsTUFBTSxlQUF5QixFQUFFO0VBQ2pDLElBQUksT0FBTztFQUNYLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FDRTtJQUNKO0dBQUUsRUFBRTtJQUNGO0lBQ0Esb0JBQW9CO0lBQ3BCLGVBQWU7SUFDZixjQUFjO0lBQ2QsS0FBSyxPQUFPLFdBQVc7TUFDckI7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLE1BQU0sU0FBUyxhQUFhLElBQUksQ0FBQyxDQUFDLE9BQ2hDLEtBQUssSUFBSSxLQUFLO1FBRWhCLElBQUksQ0FBQyxRQUFRLE1BQU0sSUFBSSxNQUFNO1FBQzdCLFNBQVMsSUFBSSxDQUFDLE9BQU8sSUFBSTtRQUN6QixPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLE1BQU0sT0FBTyxJQUFJO2NBQ2pCLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQUUsT0FBTztjQUFnQjtZQUNyRDtXQUFFO1FBQ0o7TUFDRjtNQUNBLElBQUksU0FBUyxHQUFHO1FBQ2QsTUFBTSxVQUFVO1FBQ2hCLE1BQU0sUUFBUTtVQUNaO1lBQ0UsTUFBTTtZQUNOLFdBQVc7Y0FBRSxZQUFZO2NBQVMsUUFBUTtZQUFVO1VBQ3REO1VBQ0E7WUFDRSxNQUFNO1lBQ04sV0FBVztjQUFFLFlBQVk7WUFBUTtVQUNuQztTQUNELENBQUMsTUFBTSxDQUFDLENBQUMsRUFBRSxJQUFJLEVBQUUsR0FBSyxhQUFhLElBQUksQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLEtBQUs7UUFDakUsU0FBUyxJQUFJLElBQUksTUFBTSxHQUFHLENBQUMsQ0FBQyxFQUFFLElBQUksRUFBRSxHQUFLO1FBQ3pDLE9BQU87VUFDTCxPQUFPLE1BQU0sR0FBRyxDQUFDLENBQUMsRUFBRSxJQUFJLEVBQUUsV0FBVyxJQUFJLEVBQUUsR0FBSyxDQUFDO2NBQy9DLElBQUksQ0FBQyxNQUFNLEVBQUUsTUFBTTtjQUNuQjtjQUNBLFdBQVcsS0FBSyxTQUFTLENBQUM7WUFDNUIsQ0FBQztRQUNIO01BQ0Y7TUFDQSxPQUFPO1FBQ0wsTUFDRTtNQUNKO0lBQ0Y7SUFDQSxTQUFTLE9BQU8sTUFBTTtNQUNwQixNQUFNLE9BQU8sTUFBTSwrQkFBK0IsTUFBTTtNQUN4RCxJQUNFLFFBQVEsT0FBTyxTQUFTLFlBQ3hCLE9BQU8sQUFBQyxLQUFpQyxPQUFPLEtBQUssVUFDckQ7UUFDQSxhQUFhLElBQUksQ0FBQyxBQUFDLEtBQWlDLE9BQU87TUFDN0Q7TUFDQSxPQUFPO0lBQ1Q7RUFDRjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsYUFBYSxVQUFVO0lBQ3JCO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxPQUFPLEtBQUssQ0FBQyxHQUFHLENBQUMsQ0FBQyxRQUFVLE1BQU0sRUFBRSxHQUFHO0lBQUM7SUFBTTtJQUFNO0dBQUs7RUFDdEUsYUFBYSxNQUFNO0VBQ25CLGFBQWEsT0FBTyxJQUFJLENBQUMsUUFBUSxDQUFDLGFBQWE7RUFDL0MsYUFBYSxhQUFhLE1BQU0sRUFBRTtFQUNsQyxhQUNFLGFBQWEsS0FBSyxDQUFDLENBQUMsT0FBUyxTQUFTLGtDQUN0QztBQUVKO0FBRUEsS0FBSyxJQUFJLENBQUMsMEVBQTBFO0VBQ2xGLE1BQU0sVUFBVTtFQUNoQixNQUFNLGNBQWM7SUFDbEIsWUFBWTtJQUNaLFVBQVU7TUFDUixNQUFNO01BQ04sT0FBTztNQUNQLE9BQU87TUFDUCxTQUFTO0lBQ1g7SUFDQSxTQUFTO01BQUUsYUFBYTtJQUFzQjtJQUM5QyxPQUFPO0lBQ1AsTUFBTTtFQUNSO0VBQ0EsTUFBTSxrQkFBa0IscUJBQXFCLGFBQWEsU0FBUztJQUNqRSxtQkFBbUI7RUFDckI7RUFDQSxNQUFNLFdBQVcsZ0JBQWdCLFVBQVU7RUFDM0MsSUFBSSxhQUFhLFlBQVksVUFBVSxJQUFJLENBQUMsVUFBVSxJQUFJLENBQUMsV0FBVztJQUNwRSxNQUFNLElBQUksTUFBTTtFQUNsQjtFQUNBLE1BQU0sV0FBVyxnQkFBZ0IsUUFBUTtFQUN6QyxJQUNFLFNBQVMsSUFBSSxLQUFLLGdCQUFnQixTQUFTLEtBQUssS0FBSyxnQkFDckQsU0FBUyxLQUFLLEtBQUssZ0JBQWdCLFNBQVMsT0FBTyxLQUFLLGdCQUN4RCxnQkFBZ0IsT0FBTyxLQUFLLGdCQUM1QixnQkFBZ0IsS0FBSyxLQUFLLFNBQzFCLGdCQUFnQixJQUFJLEtBQUssY0FDekIsTUFBTSxJQUFJLE1BQU07RUFDbEIsTUFBTSxXQUFXLGdDQUNmO0lBQUUsWUFBWTtFQUFTLEdBQ3ZCO0VBRUYsSUFBSSxTQUFTLFVBQVUsS0FBSyxZQUFZLFVBQVUsRUFBRTtJQUNsRCxNQUFNLElBQUksTUFBTTtFQUNsQjtBQUNGO0FBRUEsS0FBSyxJQUFJLENBQUMsbUVBQW1FO0VBQzNFLE1BQU0sVUFBVTtFQUNoQixNQUFNLFlBQVkscUJBQ2hCLDJJQUNBO0VBRUYsSUFDRSxVQUFVLFFBQVEsQ0FBQywyQ0FDbkIsVUFBVSxRQUFRLENBQUMscUJBQXFCLFVBQVUsUUFBUSxDQUFDLGNBQzNELFVBQVUsUUFBUSxDQUFDLG1CQUNuQixVQUFVLFFBQVEsQ0FBQyxtQkFDbkIsTUFBTSxJQUFJLE1BQU07RUFDbEIsSUFBSSxRQUFRLGNBQWMsQ0FBQyxJQUFJLEtBQUssR0FBRztJQUNyQyxNQUFNLElBQUksTUFBTTtFQUNsQjtFQUNBLElBQUksV0FBVztFQUNmLElBQUk7SUFDRixnQ0FDRTtNQUFFLFlBQVk7SUFBdUMsR0FDckQ7RUFFSixFQUFFLE9BQU8sT0FBTztJQUNkLFdBQVcsaUJBQWlCLFNBQzFCLE1BQU0sT0FBTyxLQUFLO0VBQ3RCO0VBQ0EsSUFBSSxDQUFDLFVBQVUsTUFBTSxJQUFJLE1BQU07QUFDakM7QUFFQSxLQUFLLElBQUksQ0FBQyxtRUFBbUU7RUFDM0UsTUFBTSxZQUFZO0VBQ2xCLElBQUksa0JBQWtCO0VBQ3RCLE1BQU0sY0FBYztJQUFDO01BQ25CLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsZ0JBQWdCO01BQ2QsaUJBQWlCO1FBQ2YsTUFBTTtVQUFDO1lBQ0wsSUFBSTtZQUNKLFdBQVc7VUFDYjtTQUFFO01BQ0o7SUFDRjtJQUNBLEtBQUssT0FBTztNQUNWLGtCQUFrQixLQUFLLFNBQVMsQ0FBQztNQUNqQyxPQUFPO1FBQUUsTUFBTTtNQUF1QztJQUN4RDtJQUNBLFNBQVM7TUFDUCxNQUFNLElBQUksTUFBTTtJQUNsQjtFQUNGO0VBQ0EsSUFDRSxnQkFBZ0IsUUFBUSxDQUFDLGNBQ3pCLGdCQUFnQixRQUFRLENBQUMsbUJBQ3pCLENBQUMsMkVBQ0UsSUFBSSxDQUFDLGtCQUNSO0lBQ0EsTUFBTSxJQUFJLE1BQU07RUFDbEI7QUFDRjtBQUVBLEtBQUssSUFBSSxDQUFDLGtGQUFrRjtFQUMxRixNQUFNLFNBQVMsNEJBQ2IsQ0FBQyxHQUNEO0VBRUYsT0FBTyxPQUFPLFFBQVEsQ0FBQztFQUN2QixPQUFPLE9BQU8sUUFBUSxDQUFDO0VBQ3ZCLE9BQ0UsT0FBTyxRQUFRLENBQ2I7QUFHTjtBQUVBLEtBQUssSUFBSSxDQUFDLCtFQUErRTtFQUN2RixNQUFNLFdBQVcsbUJBQ2Y7T0FBSSwwQkFBMEIsR0FBRztHQUFHLEVBQ3BDLHVEQUNBLEdBQUcsQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLEVBQUUsSUFBSTtFQUMvQixhQUFhLFVBQVU7SUFDckI7SUFDQTtJQUNBO0dBQ0Q7QUFDSDtBQUVBLEtBQUssSUFBSSxDQUFDLCtEQUErRDtFQUN2RSxNQUFNLFVBQVUsaUNBQWlDO0lBQy9DLGlCQUFpQjtNQUNmLE1BQU07UUFBQztVQUNMLElBQUk7VUFDSixXQUFXO1VBQ1gsT0FBTztRQUNUO09BQUU7SUFDSjtJQUNBLHFCQUFxQjtNQUNuQixVQUFVO1FBQUM7VUFDVCxZQUFZO1VBQ1osU0FBUztVQUNULE1BQU07UUFDUjtPQUFFO0lBQ0o7SUFDQSxnQkFBZ0I7TUFDZCxPQUFPO01BQ1AsVUFBVTtRQUFDO1VBQ1QsSUFBSTtVQUNKLFNBQVM7VUFDVCxZQUFZO1FBQ2Q7T0FBRTtJQUNKO0lBQ0EsMEJBQTBCO01BQUM7UUFDekIsSUFBSTtRQUNKLE1BQU07UUFDTixTQUFTO1FBQ1QsV0FBVztRQUNYLFlBQVk7TUFDZDtLQUFFO0lBQ0Ysa0JBQWtCO01BQ2hCLE9BQU87TUFDUCxXQUFXO01BQ1gsU0FBUztRQUFDO1VBQ1IsSUFBSTtVQUNKLFVBQVU7VUFDVixVQUFVO1VBQ1YsY0FBYztVQUNkLFdBQVc7UUFDYjtPQUFFO0lBQ0o7SUFDQSxzQkFBc0I7TUFDcEIsT0FBTztNQUNQLFdBQVc7TUFDWCxPQUFPO1FBQUM7VUFDTixJQUFJO1VBQ0osU0FBUztVQUNULFNBQVM7VUFDVCxZQUFZO1lBQUM7V0FBdUM7VUFDcEQsU0FBUztZQUFFLFFBQVE7VUFBSztRQUMxQjtPQUFFO0lBQ0o7RUFDRjtFQUNBLGFBQWEsU0FBUztJQUNwQixpQkFBaUI7TUFDZixNQUFNO1FBQUM7VUFBRSxJQUFJO1VBQXdDLFdBQVc7UUFBTztPQUFFO0lBQzNFO0lBQ0EscUJBQXFCO01BQ25CLFVBQVU7UUFBQztVQUNULFlBQVk7VUFDWixTQUFTO1FBQ1g7T0FBRTtJQUNKO0lBQ0EsZ0JBQWdCO01BQ2QsT0FBTztNQUNQLFVBQVU7UUFBQztVQUNULElBQUk7VUFDSixTQUFTO1FBQ1g7T0FBRTtJQUNKO0lBQ0Esc0JBQXNCO01BQ3BCLE9BQU87UUFBQztVQUNOLElBQUk7VUFDSixTQUFTO1VBQ1QsU0FBUztVQUNULFlBQVk7WUFBQztXQUF1QztRQUN0RDtPQUFFO01BQ0YsT0FBTztNQUNQLFdBQVc7SUFDYjtJQUNBLGtCQUFrQjtNQUNoQixTQUFTO1FBQUM7VUFDUixJQUFJO1VBQ0osVUFBVTtVQUNWLFVBQVU7VUFDVixjQUFjO1FBQ2hCO09BQUU7TUFDRixPQUFPO01BQ1AsV0FBVztNQUNYLFVBQVU7SUFDWjtJQUNBLDBCQUEwQjtNQUFDO1FBQ3pCLElBQUk7UUFDSixNQUFNO1FBQ04sU0FBUztRQUNULFdBQVc7TUFDYjtLQUFFO0VBQ0o7RUFDQSxhQUNFLGlDQUFpQztJQUFFLFdBQVc7TUFBRSxNQUFNLEVBQUU7SUFBQztFQUFFLElBQzNEO0VBRUYsYUFDRSxpQ0FBaUM7SUFDL0IsY0FBYztNQUFFLE1BQU0sTUFBTSxJQUFJLElBQUksQ0FBQztRQUFFLGNBQWM7TUFBSTtJQUFHO0VBQzlELElBQ0E7RUFFRixNQUFNLGtCQUFrQixpQ0FBaUM7SUFDdkQsaUJBQWlCO01BQ2YsT0FBTztNQUNQLFdBQVc7TUFDWCxZQUFZO1FBQUM7VUFDWCxJQUFJO1VBQ0osU0FBUztVQUNULFNBQVM7VUFDVCxnQkFBZ0I7VUFDaEIsZ0JBQWdCO1VBQ2hCLFdBQVc7VUFDWCxnQkFBZ0I7UUFDbEI7T0FBRTtJQUNKO0VBQ0Y7RUFDQSxPQUFPO0VBQ1AsYUFBYSxnQkFBZ0IsZUFBZSxFQUFFO0lBQzVDLFlBQVk7TUFBQztRQUNYLElBQUk7UUFDSixTQUFTO1FBQ1QsU0FBUztRQUNULGdCQUFnQjtRQUNoQixnQkFBZ0I7UUFDaEIsV0FBVztNQUNiO0tBQUU7SUFDRixPQUFPO0lBQ1AsV0FBVztFQUNiO0FBQ0Y7QUFFQSxTQUFTLE9BQU8sS0FBYztFQUM1QixJQUFJLENBQUMsT0FBTyxNQUFNLElBQUksTUFBTTtBQUM5QjtBQUNBLFNBQVMsYUFBYSxNQUFlLEVBQUUsUUFBaUI7RUFDdEQsSUFBSSxLQUFLLFNBQVMsQ0FBQyxZQUFZLEtBQUssU0FBUyxDQUFDLFdBQVc7SUFDdkQsTUFBTSxJQUFJLE1BQ1IsQ0FBQyxrQkFBa0IsRUFBRSxLQUFLLFNBQVMsQ0FBQyxRQUFRLElBQUksRUFDOUMsS0FBSyxTQUFTLENBQUMsV0FDZjtFQUVOO0FBQ0Y7QUFFQSxLQUFLLElBQUksQ0FBQyw4RUFBOEU7RUFDdEYsYUFBYSxrQkFBa0IsTUFBTSxFQUFFO0VBQ3ZDLE9BQ0Usa0JBQWtCLE1BQU0sQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLEtBQUssYUFBYSxNQUFNLEtBQUs7RUFFM0UsYUFDRSxrQkFBa0IsTUFBTSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSyxpQkFBaUIsTUFBTSxFQUN4RTtFQUVGLE9BQ0Usa0JBQWtCLE1BQU0sQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLEtBQUssaUJBQWlCLEtBQUssQ0FBQyxDQUN0RSxPQUNHLEtBQUssR0FBRyxDQUFDLFFBQVEsQ0FBQyxjQUFjLEtBQUssR0FBRyxDQUFDLFFBQVEsQ0FBQztBQUUzRDtBQUVBLEtBQUssSUFBSSxDQUFDLHVFQUF1RTtFQUMvRSxNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FBQztFQUNsRCxPQUFPO0VBQ1AsYUFBYTtJQUFDLFdBQVcsVUFBVTtJQUFFLFdBQVcsSUFBSTtJQUFFLFdBQVcsR0FBRztHQUFDLEVBQUU7SUFDckU7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUNFLFdBQVcsSUFBSSxDQUFDO0lBQUUsT0FBTztJQUFXLE9BQU87SUFBSSxjQUFjO0VBQU0sSUFDbkU7SUFDRSxVQUFVO0lBQ1YsU0FBUztJQUNULGdCQUFnQjtFQUNsQjtFQUVGLE1BQU0sU0FBUyxXQUFXLGVBQWUsR0FBRztJQUMxQyxPQUFPO0lBQ1AsV0FBVztJQUNYLFNBQVM7TUFBQztRQUNSLElBQUk7UUFDSixVQUFVO1FBQ1YsVUFBVTtRQUNWLGtCQUFrQjtRQUNsQixjQUFjO1FBQ2Qsc0JBQXNCO1FBQ3RCLFdBQVc7UUFDWCxvQkFBb0I7VUFBQztTQUFrQjtNQUN6QztLQUFFO0VBQ0o7RUFDQSxNQUFNLE1BQU0sQUFBQyxPQUFPLE9BQU8sQUFBbUMsQ0FBQyxFQUFFO0VBQ2pFLGFBQWEsSUFBSSxRQUFRLEVBQUU7RUFDM0IsYUFBYSxlQUFlLEtBQUs7RUFDakMsYUFBYSx3QkFBd0IsS0FBSztFQUMxQyxhQUNFLHFCQUFxQixrQkFBa0IsU0FBUyxXQUNoRDtBQUVKO0FBRUEsS0FBSyxJQUFJLENBQUMsc0VBQXNFO0VBQzlFLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUFDO0VBQ2xELE9BQU87RUFDUCxhQUFhLFdBQVcsVUFBVSxFQUFFO0VBQ3BDLGFBQWEsV0FBVyxxQkFBcUIsSUFBSSxFQUFFLEVBQUUsRUFBRTtBQUN6RDtBQUVBLEtBQUssSUFBSSxDQUFDLDhFQUE4RTtFQUN0RixNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FDL0M7RUFFRixPQUFPO0VBQ1AsTUFBTSxXQUFXO0VBQ2pCLGFBQWEsV0FBVyxVQUFVLEVBQUU7RUFDcEMsYUFBYSxXQUFXLElBQUksQ0FBQztJQUFFLFdBQVc7RUFBUyxJQUFJO0lBQ3JELGFBQWE7RUFDZjtFQUNBLGFBQ0UsV0FBVyxhQUFhLEdBQUc7SUFBRSxXQUFXO0VBQVMsR0FBRztJQUNsRCwyQkFBMkI7TUFDekIsVUFBVTtNQUNWLFVBQVU7UUFBQztVQUFFLElBQUk7UUFBUztPQUFFO0lBQzlCO0VBQ0YsSUFDQTtFQUVGLGFBQ0UsV0FBVyxhQUFhLEdBQUc7SUFBRSxXQUFXO0VBQVMsR0FBRztJQUNsRCwyQkFBMkI7TUFDekIsVUFBVTtNQUNWLFVBQVU7UUFBQztVQUFFLElBQUk7UUFBUztPQUFFO0lBQzlCO0VBQ0YsSUFDQTtFQUVGLGFBQ0UsV0FBVyxhQUFhLEdBQUc7SUFBRSxXQUFXO0VBQVMsR0FBRztJQUNsRCwyQkFBMkI7TUFBRSxVQUFVO01BQU0sVUFBVSxFQUFFO0lBQUM7RUFDNUQsSUFDQTtFQUVGLE1BQU0sWUFBWSxXQUFXLGVBQWUsR0FBRztJQUM3QyxXQUFXO0lBQ1gsZ0JBQWdCO0lBQ2hCLFdBQVc7SUFDWCxlQUFlO0lBQ2Ysa0JBQWtCO0lBQ2xCLFNBQVM7TUFBQztRQUFFLFNBQVM7UUFBRyxVQUFVO1FBQVMsSUFBSTtNQUFpQjtLQUFFO0lBQ2xFLFlBQVk7TUFBQztRQUFFLE1BQU07UUFBYyxRQUFRO1FBQU0sSUFBSTtNQUFvQjtLQUFFO0VBQzdFO0VBQ0EsTUFBTSxPQUFPLHFCQUFxQiw4QkFBOEI7RUFDaEUsYUFBYSxNQUFNLFdBQVc7RUFDOUIsYUFBYSxLQUFLLFNBQVMsQ0FBQyxNQUFNLFFBQVEsQ0FBQyxtQkFBbUI7RUFDOUQsYUFBYSxLQUFLLFNBQVMsQ0FBQyxNQUFNLFFBQVEsQ0FBQyxzQkFBc0I7QUFDbkU7QUFFQSxLQUFLLElBQUksQ0FBQyw2RUFBNkU7RUFDckYsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLE1BQU0sV0FBVztFQUNqQixNQUFNLFVBQVU7SUFDZCxrQkFBa0I7TUFDaEIsT0FBTztNQUNQLFdBQVc7TUFDWCxVQUFVO01BQ1YsU0FBUztRQUFDO1VBQ1IsSUFBSTtVQUNKLFVBQVU7VUFDVixVQUFVO1VBQ1YsY0FBYztRQUNoQjtPQUFFO0lBQ0o7RUFDRjtFQUNBLGFBQ0UsV0FBVyxhQUFhLEdBQUc7SUFDekIsV0FBVztJQUNYLGNBQWM7RUFDaEIsR0FBRyxVQUNIO0VBRUYsYUFDRSxXQUFXLGFBQWEsR0FBRztJQUN6QixXQUFXO0lBQ1gsY0FBYztFQUNoQixHQUFHLFVBQ0g7RUFFRixhQUNFLFdBQVcsYUFBYSxHQUFHO0lBQ3pCLFdBQVc7SUFDWCxjQUFjO0VBQ2hCLEdBQUcsVUFDSDtFQUVGLE1BQU0sZUFBZSxXQUFXLGdCQUFnQixHQUM5QztJQUNFLFlBQVk7SUFDWixZQUFZO0VBQ2QsR0FDQTtJQUFFLFdBQVc7SUFBVSxjQUFjO0VBQUssR0FDMUMsQ0FBQyxHQUNEO0VBRUYsYUFBYSxjQUFjLFVBQVU7SUFDbkMsV0FBVztJQUNYLFdBQVc7SUFDWCxVQUFVO0lBQ1YsVUFBVTtJQUNWLHFCQUFxQjtJQUNyQixjQUFjO0VBQ2hCO0FBQ0Y7QUFFQSxLQUFLLElBQUksQ0FBQyx5RUFBeUU7RUFDakYsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLGFBQWE7SUFBQyxXQUFXLFVBQVU7SUFBRSxXQUFXLElBQUk7SUFBRSxXQUFXLEdBQUc7R0FBQyxFQUFFO0lBQ3JFO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxXQUFXLElBQUksQ0FBQztJQUFFLE9BQU87SUFBUyxPQUFPO0VBQUcsSUFBSTtJQUMzRCxVQUFVO0lBQ1YsU0FBUztFQUNYO0VBQ0EsTUFBTSxTQUFTLFdBQVcsZUFBZSxHQUFHO0lBQzFDLE9BQU87SUFDUCxXQUFXO0lBQ1gsVUFBVTtJQUNWLFVBQVU7TUFBQztRQUNULElBQUk7UUFDSixNQUFNO1FBQ04sYUFBYTtRQUNiLGNBQWM7UUFDZCxpQkFBaUI7UUFDakIsWUFBWTtVQUFFLFlBQVk7WUFBQztjQUFFLE9BQU87WUFBVTtXQUFFO1FBQUM7TUFDbkQ7S0FBRTtFQUNKO0VBQ0EsTUFBTSxVQUFVLEFBQUMsT0FBTyxRQUFRLEFBQW1DLENBQUMsRUFBRTtFQUN0RSxhQUFhLFFBQVEsSUFBSSxFQUFFO0VBQzNCLGFBQWEsZ0JBQWdCLFNBQVM7RUFDdEMsYUFBYSxxQkFBcUIsU0FBUztFQUMzQyxhQUNFLHFCQUFxQiw0QkFBNEIsU0FBUyxXQUMxRDtBQUVKO0FBRUEsS0FBSyxJQUFJLENBQUMsbUVBQW1FO0VBQzNFLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUMvQztFQUVGLE9BQU87RUFDUCxhQUFhLFdBQVcsVUFBVSxFQUFFO0VBQ3BDLGFBQWEsV0FBVyxxQkFBcUIsRUFBRTtJQUFDO0dBQTBCO0VBQzFFLE1BQU0sWUFBWTtFQUNsQixNQUFNLFVBQVU7SUFDZCw0QkFBNEI7TUFDMUIsT0FBTztNQUNQLFdBQVc7TUFDWCxVQUFVO01BQ1YsVUFBVTtRQUFDO1VBQUUsSUFBSTtVQUFXLE1BQU07UUFBa0I7T0FBRTtJQUN4RDtFQUNGO0VBQ0EsTUFBTSxRQUFRO0lBQ1osTUFBTTtJQUNOLFNBQVM7SUFDVCxTQUFTO0lBQ1QsVUFBVTtJQUNWLFVBQVU7SUFDVixTQUFTO0lBQ1QsU0FBUztJQUNULFlBQVk7RUFDZDtFQUNBLGFBQWEsV0FBVyxhQUFhLEdBQUcsT0FBTyxVQUFVO0VBQ3pELGFBQ0UsV0FBVyxhQUFhLEdBQUc7SUFDekIsR0FBRyxLQUFLO0lBQ1IsWUFBWTtFQUNkLEdBQUcsVUFDSDtFQUVGLGFBQWEsV0FBVyxJQUFJLENBQUMsT0FBTyxZQUFZLEVBQUU7RUFDbEQsTUFBTSxlQUFlLFdBQVcsZ0JBQWdCLEdBQzlDO0lBQ0UsWUFBWTtJQUNaLFlBQVk7SUFDWixjQUFjO0VBQ2hCLEdBQ0EsT0FDQSxDQUFDLEdBQ0Q7RUFFRixhQUFhLGNBQWMsVUFBVTtJQUNuQyxXQUFXO0lBQ1gsR0FBRyxLQUFLO0lBQ1IsY0FBYztJQUNkLGdCQUFnQjtJQUNoQixtQkFBbUI7RUFDckI7QUFDRjtBQUVBLEtBQUssSUFBSSxDQUFDLG9FQUFvRTtFQUM1RSxNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FDL0M7RUFFRixPQUFPO0VBQ1AsYUFBYTtJQUFDLFdBQVcsVUFBVTtJQUFFLFdBQVcsSUFBSTtJQUFFLFdBQVcsR0FBRztHQUFDLEVBQUU7SUFDckU7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUNFLFdBQVcsSUFBSSxDQUFDO0lBQ2QsTUFBTTtJQUNOLE9BQU87SUFDUCxXQUFXO0VBQ2IsSUFDQTtJQUNFLFFBQVE7SUFDUixTQUFTO0lBQ1QsYUFBYTtFQUNmO0VBRUYsTUFBTSxTQUFTLFdBQVcsZUFBZSxHQUFHO0lBQzFDLE1BQU07SUFDTixPQUFPO0lBQ1AsUUFBUTtNQUNOLFlBQVk7TUFDWixZQUFZO01BQ1osdUJBQXVCO01BQ3ZCLDJCQUEyQjtRQUFDO09BQVM7SUFDdkM7SUFDQSxtQkFBbUI7TUFBRSxpQkFBaUI7TUFBRyxjQUFjO0lBQUU7SUFDekQsK0JBQStCO0lBQy9CLGdDQUFnQztJQUNoQyxTQUFTO01BQUUsa0JBQWtCO01BQUksZUFBZTtJQUFFO0lBQ2xELFdBQVc7TUFBRSxtQkFBbUI7TUFBSyxTQUFTO0lBQUc7SUFDakQsNEJBQTRCO01BQUM7UUFBRSxVQUFVO01BQVM7S0FBRTtFQUN0RDtFQUNBLGFBQWEsT0FBTyxVQUFVLEVBQUU7RUFDaEMsYUFBYSxPQUFPLDhCQUE4QixFQUFFO0VBQ3BELGFBQWEsT0FBTyxpQkFBaUIsRUFBRTtFQUN2QyxhQUFhLGdDQUFnQyxRQUFRO0VBQ3JELGFBQWEsK0JBQStCLFFBQVE7RUFDcEQsTUFBTSxPQUFPLHFCQUFxQixnQ0FBZ0M7RUFDbEUsYUFBYSxNQUFNLFdBQVc7QUFDaEM7QUFFQSxLQUFLLElBQUksQ0FBQyx1RUFBdUU7RUFDL0UsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLGFBQWE7SUFBQyxXQUFXLFVBQVU7SUFBRSxXQUFXLElBQUk7SUFBRSxXQUFXLEdBQUc7R0FBQyxFQUFFO0lBQ3JFO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxXQUFXLElBQUksQ0FBQyxDQUFDLElBQUksQ0FBQztFQUNuQyxNQUFNLFNBQVMsV0FBVyxlQUFlLEdBQUc7SUFDMUMsT0FBTztJQUNQLFFBQVE7SUFDUixTQUFTO01BQUUsT0FBTztNQUFHLFFBQVE7SUFBRTtJQUMvQixNQUFNO01BQUUsTUFBTTtNQUFJLFFBQVE7SUFBRztJQUM3QixtQkFBbUI7SUFDbkIsYUFBYTtJQUNiLG1CQUFtQjtFQUNyQjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsYUFBYSxPQUFPLE1BQU0sRUFBRTtFQUM1QixhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLGFBQWEsT0FBTyxNQUFNLEVBQUU7RUFDNUIsYUFBYSxPQUFPLGFBQWEsRUFBRTtFQUNuQyxhQUFhLE9BQU8sZUFBZSxFQUFFO0VBQ3JDLGFBQWEsT0FBTyxpQkFBaUIsRUFBRTtFQUN2QyxhQUFhLGlCQUFpQixRQUFRO0VBQ3RDLGFBQWEsdUJBQXVCLFFBQVE7RUFDNUMsYUFBYSxxQkFBcUIsNEJBQTRCLFNBQVM7SUFDckUsTUFBTTtJQUNOLFdBQVc7SUFDWCxNQUFNO01BQ0osU0FBUztNQUNULE1BQU0sRUFBRTtJQUNWO0VBQ0Y7QUFDRjtBQUVBLEtBQUssSUFBSSxDQUFDLCtEQUErRDtFQUN2RSxNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FDL0M7RUFFRixPQUFPO0VBQ1AsYUFBYTtJQUFDLFdBQVcsVUFBVTtJQUFFLFdBQVcsSUFBSTtJQUFFLFdBQVcsR0FBRztHQUFDLEVBQUU7SUFDckU7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxNQUFNLFNBQVM7RUFDZixNQUFNLFdBQVc7RUFDakIsTUFBTSxVQUFVO0lBQ2Qsc0JBQXNCO01BQ3BCLE9BQU87TUFDUCxXQUFXO01BQ1gsT0FBTztRQUFDO1VBQUUsSUFBSTtVQUFRLFlBQVk7WUFBQztXQUFTO1FBQUM7T0FBRTtJQUNqRDtFQUNGO0VBQ0EsYUFDRSxXQUFXLGFBQWEsR0FBRztJQUN6QixTQUFTO0lBQ1QsV0FBVztJQUNYLFNBQVM7TUFBRSxjQUFjO0lBQUc7RUFDOUIsR0FBRyxVQUNIO0VBRUYsYUFDRSxXQUFXLGFBQWEsR0FBRztJQUN6QixTQUFTO0lBQ1QsV0FBVztJQUNYLFNBQVM7TUFBRSxjQUFjO0lBQUc7RUFDOUIsR0FBRyxVQUNIO0VBRUYsYUFDRSxXQUFXLElBQUksQ0FBQztJQUNkLFNBQVM7SUFDVCxXQUFXO0lBQ1gsU0FBUztNQUFFLGNBQWM7SUFBRztFQUM5QixJQUNBO0lBQ0UsV0FBVztJQUNYLGFBQWE7SUFDYixXQUFXO01BQUUsY0FBYztJQUFHO0VBQ2hDO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQyw0REFBNEQ7RUFDcEUsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLGFBQWE7SUFBQyxXQUFXLFVBQVU7SUFBRSxXQUFXLElBQUk7SUFBRSxXQUFXLEdBQUc7R0FBQyxFQUFFO0lBQ3JFO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxXQUFXLElBQUksQ0FBQztJQUFFLE9BQU87SUFBVyxXQUFXO0VBQVcsSUFBSTtJQUN6RSxVQUFVO0lBQ1YsYUFBYTtJQUNiLFNBQVM7RUFDWDtFQUNBLGFBQ0UsV0FBVyxlQUFlLEdBQUc7SUFDM0IsT0FBTztJQUNQLFdBQVc7SUFDWCxPQUFPO01BQUM7UUFDTixJQUFJO1FBQ0osU0FBUztRQUNULFNBQVM7VUFBRSxRQUFRO1FBQUs7UUFDeEIsaUJBQWlCO1FBQ2pCLFlBQVk7VUFBQztTQUFXO1FBQ3hCLGNBQWM7VUFBQztTQUFVO01BQzNCO0tBQUU7RUFDSixJQUNBO0lBQ0UsT0FBTztNQUFDO1FBQ04sSUFBSTtRQUNKLFNBQVM7UUFDVCxTQUFTO1FBQ1QsY0FBYztRQUNkLGtCQUFrQjtRQUNsQixtQkFBbUI7UUFDbkIsWUFBWTtRQUNaLFlBQVk7UUFDWixrQkFBa0I7UUFDbEIsb0JBQW9CO1FBQ3BCLFdBQVc7UUFDWCxlQUFlO1FBQ2YsV0FBVztRQUNYLFlBQVk7VUFBQztTQUFXO1FBQ3hCLGNBQWM7VUFBQztTQUFVO01BQzNCO0tBQUU7SUFDRixPQUFPO0lBQ1AsT0FBTztJQUNQLFdBQVc7SUFDWCxXQUFXO0VBQ2I7QUFFSjtBQUVBLEtBQUssSUFBSSxDQUFDLDRFQUE0RTtFQUNwRixNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FBQztFQUNsRCxPQUFPO0VBQ1AsYUFBYSxXQUFXLFVBQVUsRUFBRTtFQUNwQyxhQUFhLFdBQVcsSUFBSSxFQUFFO0VBQzlCLGFBQWEsV0FBVyxHQUFHLEVBQUU7RUFDN0IsYUFBYSxXQUFXLElBQUksQ0FBQztJQUFFLE9BQU87RUFBRSxJQUFJO0lBQzFDLFFBQVE7SUFDUixTQUFTO0lBQ1QsYUFBYTtJQUNiLFNBQVM7RUFDWDtBQUNGO0FBRUEsS0FBSyxJQUFJLENBQUMsNEVBQTRFO0VBQ3BGLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUFDO0VBQ2xELE9BQU87RUFDUCxhQUFhO0lBQUMsV0FBVyxVQUFVO0lBQUUsV0FBVyxJQUFJO0lBQUUsV0FBVyxHQUFHO0dBQUMsRUFBRTtJQUNyRTtJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWEsV0FBVyxJQUFJLENBQUM7SUFBRSxXQUFXO0VBQVcsSUFBSTtJQUN2RCxRQUFRO0lBQ1IsU0FBUztJQUNULGFBQWE7RUFDZjtFQUNBLE1BQU0sT0FBTyxnQkFBZ0I7SUFDM0IsS0FBSyxPQUFPLE1BQU07TUFDaEIsYUFBYSxNQUFNO01BQ25CLGFBQWEsS0FBSyxXQUFXLEVBQUU7TUFDL0IsT0FBTztRQUNMLE1BQU07VUFDSixrQkFBa0I7VUFDbEIsa0JBQWtCO1VBQ2xCLFFBQVE7VUFDUiw2QkFBNkI7VUFDN0IsbUJBQW1CO1lBQUM7Y0FDbEIsZUFBZTtjQUNmLGVBQWU7Y0FDZixrQkFBa0I7WUFDcEI7V0FBRTtVQUNGLHNCQUFzQjtZQUFDO1dBQU87UUFDaEM7UUFDQSxPQUFPO01BQ1Q7SUFDRjtFQUNGO0VBQ0EsTUFBTSxjQUFjLE1BQU0sS0FBSyxZQUFZO0lBQ3pDLFdBQVc7RUFDYjtFQUNBLGFBQWEsYUFBYTtJQUN4QixrQkFBa0I7SUFDbEIsa0JBQWtCO0lBQ2xCLFFBQVE7SUFDUiw2QkFBNkI7SUFDN0IsbUJBQW1CO01BQUM7UUFDbEIsZUFBZTtRQUNmLGVBQWU7UUFDZixrQkFBa0I7TUFDcEI7S0FBRTtFQUNKO0VBQ0EsTUFBTSxPQUFPLHFCQUFxQix3QkFBd0I7SUFDeEQsR0FBRyxXQUFXO0lBQ2QsUUFBUTtFQUNWO0VBQ0EsYUFBYSxNQUFNLEtBQUssU0FBUztJQUMvQixrQkFBa0I7SUFDbEIsa0JBQWtCO0lBQ2xCLFFBQVE7SUFDUiw2QkFBNkI7RUFDL0I7RUFDQSxhQUFhLE1BQU0sS0FBSyxNQUFNO0lBQUM7TUFDN0IsZUFBZTtNQUNmLGVBQWU7TUFDZixrQkFBa0I7SUFDcEI7R0FBRTtBQUNKO0FBRUEsS0FBSyxJQUFJLENBQUMsdUVBQXVFO0VBQy9FLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUFDO0VBQ2xELE9BQU87RUFDUCxhQUFhO0lBQUMsV0FBVyxVQUFVO0lBQUUsV0FBVyxJQUFJO0lBQUUsV0FBVyxHQUFHO0dBQUMsRUFBRTtJQUNyRTtJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWEsV0FBVyxJQUFJLENBQUMsQ0FBQyxJQUFJLENBQUM7RUFDbkMsTUFBTSxPQUFPLGdCQUFnQjtJQUMzQixLQUFLLFVBQVksQ0FBQztRQUNoQixNQUFNO1VBQ0osU0FBUztZQUNQLFNBQVM7WUFDVCxvQkFBb0I7WUFDcEIsZ0JBQWdCO1lBQ2hCLGNBQWM7WUFDZCxpQkFBaUI7Y0FBQzthQUFPO1VBQzNCO1VBQ0EsTUFBTTtZQUFFLFlBQVk7WUFBTSxRQUFRO1VBQU87VUFDekMsY0FBYztRQUNoQjtRQUNBLE9BQU87TUFDVCxDQUFDO0VBQ0g7RUFDQSxhQUFhLE1BQU0sS0FBSyxZQUFZLENBQUMsSUFBSTtJQUN2QyxTQUFTO0lBQ1Qsb0JBQW9CO0lBQ3BCLGdCQUFnQjtJQUNoQixjQUFjO0lBQ2QsYUFBYTtFQUNmO0FBQ0Y7QUFFQSxLQUFLLElBQUksQ0FBQyx3RUFBd0U7RUFDaEYsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQy9DO0VBRUYsT0FBTztFQUNQLGFBQWE7SUFBQyxXQUFXLFVBQVU7SUFBRSxXQUFXLEdBQUc7SUFBRSxXQUFXLElBQUksQ0FBQyxDQUFDO0dBQUcsRUFBRTtJQUN6RTtJQUNBO0lBQ0E7TUFBRSxpQkFBaUI7SUFBRztHQUN2QjtFQUNELElBQUk7RUFDSixNQUFNLE9BQU8sZ0JBQWdCO0lBQzNCLEtBQUssT0FBTyxPQUFPO01BQ2pCLE9BQU87TUFDUCxPQUFPO1FBQ0wsTUFBTTtVQUNKLGdCQUFnQjtVQUNoQixhQUFhO1VBQ2IsZUFBZTtVQUNmLFVBQVU7WUFBQztjQUNULGdCQUFnQjtjQUNoQixnQkFBZ0I7Y0FDaEIsYUFBYTtjQUNiLGdCQUFnQjtZQUNsQjtXQUFFO1VBQ0YsY0FBYztZQUFDO1dBQU87UUFDeEI7UUFDQSxPQUFPO01BQ1Q7SUFDRjtFQUNGO0VBQ0EsTUFBTSxTQUFTLE1BQU0sS0FBSyxZQUFZO0lBQUUsZUFBZTtFQUFHO0VBSTFELGFBQWEsTUFBTTtJQUFFLGlCQUFpQjtFQUFHO0VBQ3pDLGFBQWEsUUFBUTtJQUNuQixnQkFBZ0I7SUFDaEIsYUFBYTtJQUNiLGVBQWU7SUFDZixVQUFVO01BQUM7UUFBRSxnQkFBZ0I7UUFBVSxnQkFBZ0I7UUFBRyxhQUFhO01BQUU7S0FBRTtFQUM3RTtFQUNBLE1BQU0sT0FBTyxxQkFBcUIsV0FBVyxJQUFJLEVBQUU7RUFDbkQsYUFBYSxNQUFNLEtBQUssU0FBUztJQUMvQixnQkFBZ0I7SUFDaEIsYUFBYTtJQUNiLGVBQWU7RUFDakI7RUFDQSxhQUFhLE1BQU0sS0FBSyxNQUFNO0lBQUM7TUFDN0IsZ0JBQWdCO01BQ2hCLGdCQUFnQjtNQUNoQixhQUFhO0lBQ2Y7R0FBRTtBQUNKO0FBRUEsS0FBSyxJQUFJLENBQUMsOEVBQThFO0VBQ3RGLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUFDO0VBQ2xELE9BQU87RUFDUCxhQUFhO0lBQUMsV0FBVyxVQUFVO0lBQUUsV0FBVyxJQUFJO0lBQUUsV0FBVyxHQUFHO0dBQUMsRUFBRTtJQUNyRTtJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWEsV0FBVyxJQUFJLENBQUMsQ0FBQyxJQUFJLENBQUM7RUFDbkMsTUFBTSxPQUFPLGdCQUFnQjtJQUMzQixLQUFLLE9BQU8sTUFBTTtNQUNoQixhQUFhLE1BQU07TUFDbkIsYUFBYSxNQUFNLENBQUM7TUFDcEIsT0FBTztRQUNMLE1BQU07VUFDSixPQUFPO1VBQ1AsUUFBUTtVQUNSLGtCQUFrQjtVQUNsQixvQkFBb0I7VUFDcEIsV0FBVztZQUFDO2NBQUUsT0FBTztZQUFPO1dBQUU7VUFDOUIsbUJBQW1CO1FBQ3JCO1FBQ0EsT0FBTztNQUNUO0lBQ0Y7RUFDRjtFQUNBLE1BQU0sU0FBUyxNQUFNLEtBQUssWUFBWSxDQUFDO0VBQ3ZDLGFBQWEsUUFBUTtJQUNuQixPQUFPO0lBQ1AsUUFBUTtJQUNSLGtCQUFrQjtJQUNsQixvQkFBb0I7RUFDdEI7RUFDQSxhQUNFLHFCQUFxQixXQUFXLElBQUksRUFBRSxTQUFTLEtBQUssU0FDcEQ7QUFFSjtBQUVBLEtBQUssSUFBSSxDQUFDLDZFQUE2RTtFQUNyRixNQUFNLE9BQU8sMEJBQTBCLElBQUksQ0FBQztFQUM1QyxNQUFNLFVBQVUsMEJBQTBCLElBQUksQ0FBQztFQUMvQyxPQUFPLFFBQVE7RUFDZixhQUFhO0lBQUMsS0FBSyxVQUFVO0lBQUUsS0FBSyxJQUFJO0lBQUUsS0FBSyxHQUFHO0dBQUMsRUFBRTtJQUNuRDtJQUNBO0lBQ0E7R0FDRDtFQUNELE1BQU0sYUFBYSxLQUFLLGVBQWUsQ0FDckMsTUFBTSxJQUFJLENBQUM7SUFBRSxRQUFRO0VBQUksR0FBRyxDQUFDLEdBQUcsSUFBTSxDQUFDO01BQ3JDLElBQUk7TUFDSixNQUFNLENBQUMsSUFBSSxFQUFFLEdBQUc7TUFDaEIsVUFBVTtNQUNWLFVBQVU7TUFDVixXQUFXO01BQ1gsWUFBWTtRQUFDO09BQTJCO0lBQzFDLENBQUM7RUFFSCxhQUFhLFdBQVcsUUFBUSxFQUFFO0VBQ2xDLGFBQWEsV0FBVyxTQUFTLEVBQUU7RUFDbkMsYUFBYSxBQUFDLFdBQVcsSUFBSSxDQUFlLE1BQU0sRUFBRTtFQUNwRCxhQUFhLEFBQUMsV0FBVyxJQUFJLEFBQThCLENBQUMsRUFBRSxFQUFFO0lBQzlELElBQUk7SUFDSixNQUFNO0lBQ04sVUFBVTtJQUNWLFVBQVU7SUFDVixXQUFXO0lBQ1gsYUFBYTtJQUNiLG1CQUFtQjtJQUNuQixTQUFTO0VBQ1g7RUFFQSxNQUFNLFFBQVE7SUFDWixNQUFNO0lBQ04sVUFBVTtJQUNWLFVBQVU7SUFDVixlQUFlO0lBQ2YsZ0JBQWdCO0VBQ2xCO0VBQ0EsTUFBTSxnQkFBZ0IsS0FBSyxlQUFlLENBQUUsRUFBRTtFQUM5QyxhQUNFLFFBQVEsYUFBYSxHQUFHLE9BQU87SUFDN0Isa0JBQWtCO0VBQ3BCLElBQ0E7RUFFRixhQUNFLFFBQVEsYUFBYSxHQUFHLE9BQU87SUFDN0Isa0JBQWtCLEtBQUssZUFBZSxDQUFFO01BQUM7UUFBRSxNQUFNO01BQVk7S0FBRTtFQUNqRSxJQUNBO0VBRUYsYUFDRSxRQUFRLGFBQWEsR0FBRztJQUFFLEdBQUcsS0FBSztJQUFFLGdCQUFnQjtFQUFJLEdBQUc7SUFDekQsa0JBQWtCO0VBQ3BCLElBQ0E7RUFFRixhQUNFLFFBQVEsYUFBYSxHQUFHLE9BQU87SUFDN0Isa0JBQWtCO0VBQ3BCLElBQ0E7RUFFRixhQUFhLFFBQVEsSUFBSSxDQUFDLFFBQVE7SUFDaEMsVUFBVTtNQUNSLE1BQU07TUFDTixVQUFVO01BQ1YsVUFBVTtNQUNWLGdCQUFnQjtNQUNoQixnQkFBZ0I7TUFDaEIsZUFBZTtNQUNmLGdCQUFnQjtNQUNoQixjQUFjO01BQ2Qsa0JBQWtCO01BQ2xCLFlBQVk7TUFDWixjQUFjLEVBQUU7TUFDaEIsYUFBYSxFQUFFO01BQ2YsYUFBYTtNQUNiLGdCQUFnQjtNQUNoQixXQUFXO01BQ1gsU0FBUztNQUNULFdBQVc7SUFDYjtFQUNGO0VBQ0EsTUFBTSxlQUFlLG1CQUNuQixLQUFLLFNBQVMsQ0FBQztJQUFFLEdBQUcsS0FBSztJQUFFLGdCQUFnQjtFQUFFLElBQzdDLFFBQVEsSUFBSTtFQUVkLGFBQ0UsUUFBUSxhQUFhLEdBQUcsY0FBYztJQUNwQyxrQkFBa0I7RUFDcEIsSUFDQTtFQUVGLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUMvQztFQUVGLE9BQU87RUFDUCxNQUFNLFdBQVc7RUFDakIsTUFBTSxnQkFBZ0I7SUFDcEIsa0JBQWtCLEtBQUssZUFBZSxDQUFFO01BQUM7UUFDdkMsSUFBSTtRQUNKLE1BQU07UUFDTixXQUFXO1FBQ1gsYUFBYTtRQUNiLG1CQUFtQjtRQUNuQixTQUFTO01BQ1g7S0FBRTtFQUNKO0VBQ0EsYUFDRSxXQUFXLGFBQWEsR0FDdEI7SUFBRSxXQUFXO0lBQVUsUUFBUTtFQUFLLEdBQ3BDLGdCQUVGO0VBRUYsYUFBYSxXQUFXLElBQUksQ0FBQztJQUFFLFdBQVc7SUFBVSxRQUFRO0VBQUssSUFBSTtJQUNuRSxhQUFhO0lBQ2IsVUFBVTtFQUNaO0VBQ0EsYUFDRSxXQUFXLGFBQWEsR0FDdEI7SUFBRSxXQUFXO0lBQVUsUUFBUTtFQUFNLEdBQ3JDLGdCQUVGO0VBRUYsYUFDRSxXQUFXLGFBQWEsR0FBRztJQUFFLFdBQVc7SUFBVSxRQUFRO0VBQUssR0FBRztJQUNoRSxrQkFBa0IsS0FBSyxlQUFlLENBQUU7TUFBQztRQUN2QyxJQUFJO1FBQ0osTUFBTTtRQUNOLFdBQVc7UUFDWCxhQUFhO1FBQ2IsbUJBQW1CO01BQ3JCO0tBQUU7RUFDSixJQUNBO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQyxpRUFBaUU7RUFDekUsSUFBSSxPQUFPO0VBQ1gsTUFBTSxRQUFRO0lBQ1osTUFBTTtJQUNOLFVBQVU7SUFDVixVQUFVO0lBQ1YsZUFBZTtJQUNmLGdCQUFnQjtFQUNsQjtFQUNBLElBQUk7RUFDSixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixLQUFLLFVBQ0gsRUFBRSxTQUFTLElBQ1A7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUFFO01BQ0osSUFDRTtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztVQUM1QjtTQUFFO01BQ0o7SUFDSixTQUFTLE9BQU8sTUFBTTtNQUNwQixJQUFJLEtBQUssSUFBSSxLQUFLLDBCQUEwQixPQUFPO1FBQUM7VUFBRSxNQUFNO1FBQVc7T0FBRTtNQUN6RSxjQUFjLEtBQUssSUFBSSxDQUFDO01BQ3hCLE9BQU87UUFDTCxZQUFZO1FBQ1osWUFBWTtNQUNkO0lBQ0Y7RUFDRjtFQUNBLGFBQ0UsYUFBYSxZQUNYLEFBQUMsWUFBWSxRQUFRLENBQTZCLFNBQVMsRUFDN0Q7RUFFRixNQUFNLFVBQVUsT0FBTyxtQkFBbUI7RUFDMUMsYUFDRSxBQUFDLFFBQVEsUUFBUSxDQUE2QixTQUFTLEVBQ3ZEO0VBRUYsYUFBYSxPQUFPLEtBQUssRUFBRTtJQUN6QjtNQUFFLE1BQU07TUFBMEIsSUFBSTtJQUFLO0lBQzNDO01BQUUsTUFBTTtNQUEyQixJQUFJO0lBQUs7R0FDN0M7QUFDSDtBQUVBLEtBQUssSUFBSSxDQUFDLDJEQUEyRDtFQUNuRSxJQUFJLE9BQU87RUFDWCxJQUFJLGdCQUFnQjtFQUNwQixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixLQUFLO01BQ0g7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVc7WUFDYjtXQUFFO1FBQ0o7TUFDRjtNQUNBLElBQUksU0FBUyxHQUFHO1FBQ2QsT0FBTztVQUNMLE9BQU87WUFBQztjQUNOLElBQUk7Y0FDSixNQUFNO2NBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztnQkFDeEIsTUFBTTtnQkFDTixVQUFVO2dCQUNWLFVBQVU7Z0JBQ1YsZUFBZTtnQkFDZixnQkFBZ0I7Y0FDbEI7WUFDRjtXQUFFO1FBQ0o7TUFDRjtNQUNBLE9BQU87UUFBRSxNQUFNO01BQW1DO0lBQ3BEO0lBQ0EsU0FBUyxPQUFPO01BQ2QsSUFBSSxLQUFLLElBQUksS0FBSywyQkFBMkIsZ0JBQWdCO01BQzdELE9BQU87UUFBQztVQUFFLE1BQU07UUFBWTtPQUFFO0lBQ2hDO0VBQ0Y7RUFDQSxhQUFhLGVBQWU7RUFDNUIsYUFBYSxPQUFPLEtBQUssRUFBRTtJQUN6QjtNQUFFLE1BQU07TUFBMEIsSUFBSTtJQUFLO0lBQzNDO01BQUUsTUFBTTtNQUEyQixJQUFJO0lBQU07R0FDOUM7QUFDSDtBQUVBLEtBQUssSUFBSSxDQUFDLDBFQUEwRTtFQUNsRixNQUFNLFdBQVc7RUFDakIsSUFBSSxPQUFPO0VBQ1gsSUFBSTtFQUNKLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFDSCxFQUFFLFNBQVMsSUFDUDtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSixJQUNFO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXLEtBQUssU0FBUyxDQUFDO2NBQUUsV0FBVztjQUFVLFFBQVE7WUFBSztVQUNoRTtTQUFFO01BQ0o7SUFDSixTQUFTLE9BQU8sTUFBTTtNQUNwQixJQUFJLEtBQUssSUFBSSxLQUFLLDBCQUEwQjtRQUMxQyxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7WUFDWCxhQUFhO1lBQ2IsbUJBQW1CO1VBQ3JCO1NBQUU7TUFDSjtNQUNBLGlCQUFpQixLQUFLLElBQUksQ0FBQztNQUMzQixPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7TUFDZDtJQUNGO0VBQ0Y7RUFDQSxhQUFhLGdCQUFnQjtJQUFFLGFBQWE7SUFBVSxVQUFVO0VBQUs7RUFDckUsTUFBTSxVQUFVLE9BQU8sbUJBQW1CO0VBQzFDLGFBQWEsUUFBUSxRQUFRLEVBQUU7SUFDN0IsV0FBVztJQUNYLFdBQVc7SUFDWCxNQUFNO0lBQ04sZUFBZTtJQUNmLFFBQVE7RUFDVjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7SUFDekI7TUFBRSxNQUFNO01BQTBCLElBQUk7SUFBSztJQUMzQztNQUFFLE1BQU07TUFBNkIsSUFBSTtJQUFLO0dBQy9DO0FBQ0g7QUFFQSxLQUFLLElBQUksQ0FBQywwRUFBMEU7RUFDbEYsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQy9DO0VBRUYsT0FBTztFQUNQLGFBQWE7SUFBQyxXQUFXLFVBQVU7SUFBRSxXQUFXLElBQUk7SUFBRSxXQUFXLEdBQUc7R0FBQyxFQUFFO0lBQ3JFO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxXQUFXLElBQUksQ0FBQztJQUFFLE9BQU87RUFBRSxJQUFJO0lBQUUsU0FBUztFQUFFO0VBQ3pELElBQUk7RUFDSixNQUFNLE9BQU8sZ0JBQWdCO0lBQzNCLEtBQUssT0FBTyxPQUFPO01BQ2pCLE9BQU87TUFDUCxPQUFPO1FBQ0wsTUFBTTtVQUNKLGlCQUFpQjtVQUNqQixXQUFXO1VBQ1gsWUFBWTtVQUNaLHdCQUF3QjtVQUN4QixjQUFjO1lBQUM7V0FBTztVQUN0QixXQUFXO1lBQUM7Y0FDVixNQUFNO2NBQ04sU0FBUztjQUNULFNBQVM7Y0FDVCxRQUFRO2NBQ1IsWUFBWTtjQUNaLGVBQWU7Y0FDZixZQUFZO2NBQ1osWUFBWTtjQUNaLFlBQVk7Z0JBQUM7a0JBQUUsT0FBTztnQkFBTztlQUFFO1lBQ2pDO1dBQUU7UUFDSjtRQUNBLE9BQU87TUFDVDtJQUNGO0VBQ0Y7RUFDQSxNQUFNLFNBQVMsTUFBTSxLQUFLLFlBQVk7SUFBRSxPQUFPO0VBQUU7RUFJakQsYUFBYSxNQUFNO0lBQUUsU0FBUztFQUFFO0VBQ2hDLGFBQWEsUUFBUTtJQUNuQixpQkFBaUI7SUFDakIsV0FBVztJQUNYLFlBQVk7SUFDWix3QkFBd0I7SUFDeEIsV0FBVztNQUFDO1FBQ1YsTUFBTTtRQUNOLFNBQVM7UUFDVCxTQUFTO1FBQ1QsUUFBUTtRQUNSLFlBQVk7UUFDWixlQUFlO01BQ2pCO0tBQUU7RUFDSjtFQUNBLE1BQU0sT0FBTyxxQkFBcUIsV0FBVyxJQUFJLEVBQUU7RUFDbkQsYUFBYSxNQUFNLEtBQUssU0FBUztJQUMvQixpQkFBaUI7SUFDakIsV0FBVztJQUNYLFlBQVk7SUFDWix3QkFBd0I7RUFDMUI7RUFDQSxhQUFhLE1BQU0sS0FBSyxNQUFNO0lBQUM7TUFDN0IsTUFBTTtNQUNOLFNBQVM7TUFDVCxTQUFTO01BQ1QsUUFBUTtNQUNSLFlBQVk7TUFDWixlQUFlO0lBQ2pCO0dBQUU7QUFDSjtBQUVBLEtBQUssSUFBSSxDQUFDLHdFQUF3RTtFQUNoRixNQUFNLFlBQVk7RUFDbEIsTUFBTSxXQUFXO0VBQ2pCLE1BQU0sUUFBUSwwQkFBMEIsSUFBSSxDQUFDO0VBQzdDLE9BQU87RUFDUCxNQUFNLFNBQVMsbUJBQ2IsS0FBSyxTQUFTLENBQUM7SUFBRSxhQUFhO01BQUM7S0FBVTtJQUFFLFdBQVc7RUFBUyxJQUMvRCxNQUFNLElBQUk7RUFFWixhQUFhLE1BQU0sSUFBSSxDQUFDLFNBQVM7SUFDL0IsZUFBZTtNQUFDO0tBQVU7SUFDMUIsYUFBYTtFQUNmO0VBQ0EsYUFDRSxNQUFNLGFBQWEsR0FBRyxRQUFRO0lBQzVCLHFCQUFxQjtNQUFFLFVBQVU7UUFBQztVQUFFLFlBQVk7UUFBVTtPQUFFO0lBQUM7SUFDN0QsMEJBQTBCO01BQUM7UUFBRSxJQUFJO1FBQVUsV0FBVztNQUFLO0tBQUU7RUFDL0QsSUFDQTtFQUVGLGFBQ0UsTUFBTSxhQUFhLEdBQUc7SUFBRSxHQUFHLE1BQU07SUFBRSxhQUFhO01BQUM7S0FBUztFQUFDLEdBQUc7SUFDNUQscUJBQXFCO01BQUUsVUFBVTtRQUFDO1VBQUUsWUFBWTtRQUFVO09BQUU7SUFBQztJQUM3RCwwQkFBMEI7TUFBQztRQUFFLElBQUk7UUFBVSxXQUFXO01BQUs7S0FBRTtFQUMvRCxJQUNBO0VBRUYsYUFDRSxNQUFNLGFBQWEsR0FBRyxRQUFRO0lBQzVCLHFCQUFxQjtNQUFFLFVBQVU7UUFBQztVQUFFLFlBQVk7UUFBVTtPQUFFO0lBQUM7SUFDN0QsMEJBQTBCO01BQUM7UUFDekIsSUFBSTtRQUNKLFdBQVc7TUFDYjtLQUFFO0VBQ0osSUFDQTtFQUVGLElBQUksa0JBQWtCO0VBQ3RCLElBQUk7SUFDRixtQkFDRSxLQUFLLFNBQVMsQ0FBQztNQUNiLGFBQWEsTUFBTSxJQUFJLENBQUM7UUFBRSxRQUFRO01BQUcsR0FBRyxJQUFNO01BQzlDLFdBQVc7SUFDYixJQUNBLE1BQU0sSUFBSTtFQUVkLEVBQUUsT0FBTTtJQUNOLGtCQUFrQjtFQUNwQjtFQUNBLE9BQU87QUFDVDtBQUVBLEtBQUssSUFBSSxDQUFDLDRFQUE0RTtFQUNwRixNQUFNLFFBQVEsMEJBQTBCLElBQUksQ0FBQztFQUM3QyxNQUFNLFlBQVk7RUFDbEIsTUFBTSxXQUFXO0VBQ2pCLE1BQU0sVUFBVTtJQUNkLHFCQUFxQjtNQUNuQixVQUFVO1FBQUM7VUFDVCxZQUFZO1VBQ1osU0FBUztVQUNULFNBQVM7UUFDWDtPQUFFO0lBQ0o7SUFDQSwwQkFBMEI7TUFBQztRQUN6QixJQUFJO1FBQ0osU0FBUztRQUNULFdBQVc7TUFDYjtLQUFFO0VBQ0o7RUFDQSxhQUNFLGdDQUFnQyxPQUFPO0lBQ3JDLGFBQWE7TUFBQztRQUFFLFFBQVE7UUFBVyxNQUFNO01BQVk7S0FBRTtJQUN2RCxXQUFXO01BQUUsUUFBUTtNQUFVLE1BQU07SUFBVTtFQUNqRCxHQUFHLFVBQ0g7SUFDRSxhQUFhO01BQUM7S0FBVTtJQUN4QixXQUFXO0VBQ2I7RUFFRixJQUFJLHFCQUFxQjtFQUN6QixJQUFJO0lBQ0YsZ0NBQWdDLE9BQU87TUFDckMsYUFBYTtRQUFDO09BQXVDO01BQ3JELFdBQVc7SUFDYixHQUFHO0VBQ0wsRUFBRSxPQUFPLE9BQU87SUFDZCxxQkFBcUIsaUJBQWlCLFNBQ3BDLE1BQU0sT0FBTyxLQUFLO0VBQ3RCO0VBQ0EsT0FBTztBQUNUO0FBRUEsS0FBSyxJQUFJLENBQUMsa0VBQWtFO0VBQzFFLE1BQU0sUUFBUSwwQkFBMEIsSUFBSSxDQUFDO0VBQzdDLE1BQU0sa0JBQWtCLDBCQUEwQixJQUFJLENBQ3BEO0VBRUYsT0FBTyxDQUFDLHVCQUF1QjtJQUFDO0lBQU87R0FBZ0IsRUFBRSxDQUFDLEdBQUcsUUFBUSxDQUFDO0VBQ3RFLE9BQ0UsdUJBQXVCO0lBQUM7SUFBTztHQUFnQixFQUFFO0lBQy9DLHFCQUFxQjtNQUFFLFVBQVUsRUFBRTtJQUFDO0VBQ3RDLEdBQUcsUUFBUSxDQUFDO0VBRWQsT0FDRSx1QkFBdUI7SUFBQztJQUFPO0dBQWdCLEVBQUU7SUFDL0MscUJBQXFCO01BQUUsVUFBVSxFQUFFO0lBQUM7SUFDcEMsMEJBQTBCLEVBQUU7RUFDOUIsR0FBRyxRQUFRLENBQUM7RUFFZCxPQUNFLENBQUMsdUJBQXVCO0lBQUM7SUFBTztHQUFnQixFQUFFO0lBQ2hELHFCQUFxQjtNQUFFLFVBQVUsRUFBRTtJQUFDO0lBQ3BDLDBCQUEwQixFQUFFO0VBQzlCLEdBQUcsUUFBUSxDQUFDO0FBRWhCO0FBRUEsS0FBSyxJQUFJLENBQUMsd0VBQXdFO0VBQ2hGLE1BQU0sWUFBWTtFQUNsQixNQUFNLFdBQVc7RUFDakIsTUFBTSxVQUFVO0lBQ2Q7TUFDRSxPQUFPO1FBQ0w7VUFDRSxJQUFJO1VBQ0osTUFBTTtVQUNOLFdBQVc7UUFDYjtRQUNBO1VBQ0UsSUFBSTtVQUNKLE1BQU07VUFDTixXQUFXO1FBQ2I7T0FDRDtJQUNIO0lBQ0E7TUFDRSxPQUFPO1FBQUM7VUFDTixJQUFJO1VBQ0osTUFBTTtVQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7WUFDeEIsYUFBYTtjQUFDO2FBQVU7WUFDeEIsV0FBVztVQUNiO1FBQ0Y7T0FBRTtJQUNKO0lBQ0E7TUFBRSxNQUFNO0lBQTBDO0dBQ25EO0VBQ0QsTUFBTSxXQUFxQixFQUFFO0VBQzdCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFBWSxRQUFRLEtBQUssTUFBTTtRQUFFLE1BQU07TUFBTztJQUNuRCxTQUFTLE9BQU87TUFDZCxTQUFTLElBQUksQ0FBQyxLQUFLLElBQUk7TUFDdkIsSUFBSSxLQUFLLElBQUksS0FBSywyQkFBMkI7UUFDM0MsT0FBTztVQUFFLFVBQVU7WUFBQztjQUFFLFlBQVk7Y0FBVyxZQUFZO1lBQUU7V0FBRTtRQUFDO01BQ2hFO01BQ0EsSUFBSSxLQUFLLElBQUksS0FBSyxpQ0FBaUM7UUFDakQsT0FBTztVQUFDO1lBQUUsSUFBSTtZQUFVLFNBQVM7WUFBVyxXQUFXO1VBQUs7U0FBRTtNQUNoRTtNQUNBLE9BQU87UUFDTCxRQUFRO1VBQUUsU0FBUztRQUFVO1FBQzdCLFVBQVU7VUFBQztZQUFFLFNBQVM7WUFBUyxTQUFTO1VBQU07U0FBRTtNQUNsRDtJQUNGO0VBQ0Y7RUFDQSxhQUFhLFVBQVU7SUFDckI7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUFhLE9BQU8sS0FBSyxFQUFFO0lBQ3pCO01BQUUsTUFBTTtNQUEyQixJQUFJO0lBQUs7SUFDNUM7TUFBRSxNQUFNO01BQWlDLElBQUk7SUFBSztJQUNsRDtNQUFFLE1BQU07TUFBcUIsSUFBSTtJQUFLO0dBQ3ZDO0FBQ0g7QUFFQSxLQUFLLElBQUksQ0FBQyxxREFBcUQ7RUFDN0QsSUFBSSxPQUFPO0VBQ1gsSUFBSSxhQUFhO0VBQ2pCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUs7TUFDSDtNQUNBLE9BQU87UUFDTCxPQUFPO1VBQUM7WUFDTixJQUFJLENBQUMsUUFBUSxFQUFFLE1BQU07WUFDckIsTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUFFO01BQ0o7SUFDRjtJQUNBLFNBQVM7TUFDUDtNQUNBLE9BQU8sRUFBRTtJQUNYO0VBQ0Y7RUFDQSxhQUFhLE1BQU07RUFDbkIsYUFBYSxZQUFZO0VBQ3pCLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsT0FDRSxPQUFPLEtBQUssQ0FBQyxJQUFJLENBQUMsQ0FBQyxRQUNqQixNQUFNLElBQUksS0FBSztBQUdyQjtBQUVBLEtBQUssSUFBSSxDQUFDLGdGQUFnRjtFQUN4RixNQUFNLFlBQVk7RUFDbEIsTUFBTSxXQUFXO0VBQ2pCLE1BQU0saUJBQTZCLEVBQUU7RUFDckMsTUFBTSxjQUFzRCxFQUFFO0VBQzlELE1BQU0sZ0JBQTBCLEVBQUU7RUFDbEMsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxPQUFPLFdBQVcsT0FBTztNQUM1QixlQUFlLElBQUksQ0FBQyxNQUFNLEdBQUcsQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJO01BQ2pELFlBQVksSUFBSSxDQUFDLFNBQVM7TUFDMUIsSUFBSSxlQUFlLE1BQU0sS0FBSyxHQUFHO1FBQy9CLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQUUsT0FBTztjQUFFO1lBQ3ZDO1lBQUc7Y0FDRCxJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQUUsT0FBTztjQUFFO1lBQ3ZDO1lBQUc7Y0FDRCxJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVc7WUFDYjtXQUFFO1FBQ0o7TUFDRjtNQUNBLElBQUksZUFBZSxNQUFNLEtBQUssR0FBRztRQUMvQixPQUFPO1VBQUUsTUFBTTtRQUE4QjtNQUMvQztNQUNBLElBQUksZUFBZSxNQUFNLEtBQUssR0FBRztRQUMvQixPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLE1BQU07Y0FDTixXQUFXLEtBQUssU0FBUyxDQUFDO2dCQUN4QixhQUFhO2tCQUFDO2lCQUFVO2dCQUN4QixXQUFXO2NBQ2I7WUFDRjtXQUFFO1FBQ0o7TUFDRjtNQUNBLE9BQU87UUFBRSxNQUFNO01BQXlDO0lBQzFEO0lBQ0EsU0FBUyxPQUFPO01BQ2QsY0FBYyxJQUFJLENBQUMsS0FBSyxJQUFJO01BQzVCLElBQUksS0FBSyxJQUFJLEtBQUssMkJBQTJCO1FBQzNDLE9BQU87VUFBRSxVQUFVO1lBQUM7Y0FBRSxZQUFZO2NBQVcsWUFBWTtZQUFFO1dBQUU7UUFBQztNQUNoRTtNQUNBLElBQUksS0FBSyxJQUFJLEtBQUssaUNBQWlDO1FBQ2pELE9BQU87VUFBQztZQUFFLElBQUk7WUFBVSxTQUFTO1lBQVcsV0FBVztVQUFLO1NBQUU7TUFDaEU7TUFDQSxPQUFPO1FBQ0wsUUFBUTtVQUFFLElBQUk7VUFBVSxTQUFTO1FBQVU7UUFDM0MsVUFBVTtVQUFDO1lBQUUsWUFBWTtZQUFXLFNBQVM7WUFBTSxVQUFVO1VBQUU7U0FBRTtNQUNuRTtJQUNGO0VBQ0Y7RUFDQSxhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLGFBQWEsT0FBTyxLQUFLLENBQUMsR0FBRyxDQUFDLENBQUMsUUFBVSxNQUFNLElBQUksR0FBRztJQUNwRDtJQUNBO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxPQUFPLEtBQUssQ0FBQyxFQUFFLENBQUMsTUFBTSxFQUFFO0VBQ3JDLGFBQWEsZUFBZTtJQUMxQjtJQUNBO0lBQ0E7R0FDRDtFQUNELE9BQU8sY0FBYyxDQUFDLEVBQUUsQ0FBQyxRQUFRLENBQUM7RUFDbEMscUVBQXFFO0VBQ3JFLHdFQUF3RTtFQUN4RSxPQUFPLGNBQWMsQ0FBQyxFQUFFLENBQUMsUUFBUSxDQUFDO0VBQ2xDLE9BQU8sQ0FBQyxjQUFjLENBQUMsRUFBRSxDQUFDLFFBQVEsQ0FBQztFQUNuQyxhQUFhLGFBQWE7SUFBQztJQUFZO0lBQVk7SUFBWTtHQUFPO0FBQ3hFO0FBRUEsS0FBSyxJQUFJLENBQUMsbUZBQW1GO0VBQzNGLE1BQU0sWUFBWTtFQUNsQixNQUFNLFdBQVc7RUFDakIsTUFBTSxjQUEwQixFQUFFO0VBQ2xDLE1BQU0sVUFBa0QsRUFBRTtFQUMxRCxNQUFNLGFBQXVCLEVBQUU7RUFDL0IsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxPQUFPLFdBQVcsT0FBTztNQUM1QixZQUFZLElBQUksQ0FBQyxNQUFNLEdBQUcsQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJO01BQzlDLFFBQVEsSUFBSSxDQUFDLFNBQVM7TUFDdEIsSUFBSSxZQUFZLE1BQU0sS0FBSyxHQUFHO1FBQzVCLE9BQU87VUFDTCxPQUFPO1lBQ0w7Y0FDRSxJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVc7WUFDYjtZQUNBO2NBQ0UsSUFBSTtjQUNKLE1BQU07Y0FDTixXQUFXO1lBQ2I7V0FDRDtRQUNIO01BQ0Y7TUFDQSxJQUFJLFlBQVksTUFBTSxLQUFLLEdBQUc7UUFDNUIsT0FBTztVQUNMLE9BQU87WUFBQztjQUNOLElBQUk7Y0FDSixNQUFNO2NBQ04sV0FBVztZQUNiO1dBQUU7UUFDSjtNQUNGO01BQ0EsSUFBSSxZQUFZLE1BQU0sS0FBSyxHQUFHO1FBQzVCLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQ3hCLGFBQWE7a0JBQUM7aUJBQVU7Z0JBQ3hCLFdBQVc7Y0FDYjtZQUNGO1dBQUU7UUFDSjtNQUNGO01BQ0EsT0FBTztRQUFFLE1BQU07TUFBb0Q7SUFDckU7SUFDQSxTQUFTLE9BQU87TUFDZCxXQUFXLElBQUksQ0FBQyxLQUFLLElBQUk7TUFDekIsSUFBSSxLQUFLLElBQUksS0FBSyxpQ0FBaUM7UUFDakQsT0FBTztVQUFDO1lBQUUsSUFBSTtZQUFVLFNBQVM7WUFBVyxXQUFXO1VBQUs7U0FBRTtNQUNoRTtNQUNBLE9BQU8sS0FBSyxJQUFJLEtBQUssNEJBQ2pCO1FBQUUsVUFBVTtVQUFDO1lBQUUsWUFBWTtZQUFXLFlBQVk7VUFBRTtTQUFFO01BQUMsSUFDdkQ7UUFBRSxVQUFVO1VBQUM7WUFBRSxZQUFZO1lBQVcsU0FBUztZQUFNLFVBQVU7VUFBRTtTQUFFO01BQUM7SUFDMUU7RUFDRjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsYUFBYSxZQUFZO0lBQ3ZCO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxPQUFPLEtBQUssQ0FBQyxFQUFFLENBQUMsTUFBTSxFQUFFO0VBQ3JDLE9BQU8sQ0FBQyxXQUFXLENBQUMsRUFBRSxDQUFDLFFBQVEsQ0FBQztFQUNoQyxhQUFhLFNBQVM7SUFBQztJQUFZO0lBQVk7SUFBWTtHQUFPO0FBQ3BFO0FBRUEsS0FBSyxJQUFJLENBQUMsb0ZBQW9GO0VBQzVGLElBQUksT0FBTztFQUNYLE1BQU0sV0FBcUIsRUFBRTtFQUM3QixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixlQUFlO0lBQ2YsS0FBSztNQUNIO01BQ0EsSUFBSSxTQUFTLEdBQUc7UUFDZCxPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLE1BQU07Y0FDTixXQUFXO1lBQ2I7V0FBRTtRQUNKO01BQ0Y7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQUUsWUFBWTtjQUFlO1lBQ3pEO1dBQUU7UUFDSjtNQUNGO01BQ0EsSUFBSSxTQUFTLEdBQUc7UUFDZCxPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLE1BQU07Y0FDTixXQUFXLEtBQUssU0FBUyxDQUFDO2dCQUFFLFlBQVk7Y0FBRztZQUM3QztXQUFFO1FBQ0o7TUFDRjtNQUNBLE1BQU0sSUFBSSxNQUFNO0lBQ2xCO0lBQ0EsU0FBUyxPQUFPO01BQ2QsU0FBUyxJQUFJLENBQUMsS0FBSyxJQUFJO01BQ3ZCLE9BQU87UUFDTCxVQUFVO1VBQUM7WUFDVCxZQUFZO1lBQ1osU0FBUztZQUNULFlBQVk7VUFDZDtTQUFFO01BQ0o7SUFDRjtFQUNGO0VBRUEsYUFBYSxNQUFNO0VBQ25CLGFBQWEsVUFBVTtJQUFDO0dBQTBCO0VBQ2xELGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsYUFBYSxPQUFPLEtBQUssQ0FBQyxLQUFLLENBQUMsR0FBRyxJQUFJO0lBQ3JDO01BQUUsTUFBTTtNQUFpQyxJQUFJO0lBQU07SUFDbkQ7TUFBRSxNQUFNO01BQWlDLElBQUk7SUFBTTtHQUNwRDtFQUNELGFBQWEsT0FBTyxLQUFLLENBQUMsS0FBSyxDQUFDLENBQUMsSUFBSTtJQUNuQztNQUFFLE1BQU07TUFBeUIsSUFBSTtJQUFNO0dBQzVDO0FBQ0g7QUFFQSxLQUFLLElBQUksQ0FBQyxpRUFBaUU7RUFDekUsTUFBTSxTQUFTLElBQUksSUFBSSxrQkFBa0IsR0FBRyxDQUFDLENBQUMsT0FBUztNQUFDLEtBQUssSUFBSTtNQUFFO0tBQUs7RUFDeEUsTUFBTSxTQUFTLE9BQU8sR0FBRyxDQUFDO0VBQzFCLE1BQU0sWUFBWSxPQUFPLEdBQUcsQ0FBQztFQUM3QixNQUFNLGlCQUFpQixPQUFPLEdBQUcsQ0FBQztFQUNsQyxNQUFNLFVBQVUsT0FBTyxHQUFHLENBQUM7RUFDM0IsTUFBTSxjQUFjLE9BQU8sR0FBRyxDQUFDO0VBQy9CLGFBQWE7SUFBQyxPQUFPLFVBQVU7SUFBRSxPQUFPLEdBQUc7R0FBQyxFQUFFO0lBQzVDO0lBQ0E7R0FDRDtFQUNELGFBQWEsT0FBTyxJQUFJLENBQUM7SUFBRSxPQUFPO0lBQVMsT0FBTztFQUFFLElBQUk7SUFDdEQsVUFBVTtJQUNWLFNBQVM7RUFDWDtFQUNBLGFBQWEsWUFBWSxVQUFVLEVBQUU7RUFDckMsYUFBYSxZQUFZLEdBQUcsRUFBRTtFQUM5QixhQUFhLFlBQVksZUFBZSxFQUFFO0VBQzFDLGFBQ0UsWUFBWSxJQUFJLENBQUM7SUFDZixjQUFjO0lBQ2QsUUFBUTtJQUNSLGVBQWU7RUFDakIsSUFDQTtJQUNFLGdCQUFnQjtJQUNoQixVQUFVO0lBQ1YsaUJBQWlCO0lBQ2pCLFVBQVU7RUFDWjtFQUVGLGFBQWE7SUFBQyxVQUFVLFVBQVU7SUFBRSxVQUFVLEdBQUc7R0FBQyxFQUFFO0lBQ2xEO0lBQ0E7R0FDRDtFQUNELGFBQWEsVUFBVSxJQUFJLENBQUM7SUFBRSxPQUFPO0VBQVEsSUFBSTtJQUMvQyxVQUFVO0lBQ1YsU0FBUztFQUNYO0VBQ0EsYUFBYSxlQUFlLElBQUksQ0FBQztJQUFFLGFBQWE7RUFBYyxJQUFJO0lBQ2hFLGVBQWU7SUFDZixTQUFTO0VBQ1g7RUFDQSxhQUFhLGVBQWUsZUFBZSxFQUFFO0VBQzdDLGFBQWE7SUFBQyxRQUFRLFVBQVU7SUFBRSxRQUFRLEdBQUc7R0FBQyxFQUFFO0lBQzlDO0lBQ0E7R0FDRDtFQUNELGFBQWEsUUFBUSxJQUFJLENBQUMsQ0FBQyxJQUFJO0lBQUUsU0FBUztFQUFJO0FBQ2hEO0FBRUEsS0FBSyxJQUFJLENBQUMsMkVBQTJFO0VBQ25GLElBQUksT0FBTztFQUNYLE1BQU0sU0FBbUIsRUFBRTtFQUMzQixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixLQUFLLFVBQ0gsRUFBRSxTQUFTLElBQ1A7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUFFO01BQ0osSUFDRTtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FDRTtVQUNKO1NBQUU7TUFDSjtJQUNKLFNBQVMsT0FBTztNQUNkLE9BQU8sSUFBSSxDQUFDLEtBQUssSUFBSTtNQUNyQixJQUFJLEtBQUssSUFBSSxLQUFLLGlCQUFpQjtRQUNqQyxPQUFPO1VBQUUsV0FBVztVQUFPLE1BQU07WUFBQztjQUFFLGNBQWM7WUFBUTtXQUFFO1FBQUM7TUFDL0Q7TUFDQSxPQUFPO1FBQ0wsZ0JBQWdCLElBQUksTUFBTSxDQUFDO1FBQzNCLFlBQVk7UUFDWixjQUFjO1FBQ2QsWUFBWTtRQUNaLFlBQVk7TUFDZDtJQUNGO0VBQ0Y7RUFDQSxhQUFhLFFBQVE7SUFBQztJQUFpQjtHQUF1QjtFQUM5RCxNQUFNLGVBQWUsT0FBTyxtQkFBbUI7RUFDL0MsYUFBYSxhQUFhLFFBQVEsQ0FBQyxTQUFTLEVBQUU7RUFDOUMsYUFBYSxhQUFhLGNBQWMsRUFBRSxJQUFJLE1BQU0sQ0FBQztBQUN2RDtBQUVBLEtBQUssSUFBSSxDQUFDLG1FQUFtRTtFQUMzRSxJQUFJLE9BQU87RUFDWCxNQUFNLGFBQWE7RUFDbkIsTUFBTSxTQUFtQixFQUFFO0VBQzNCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFDSCxFQUFFLFNBQVMsSUFDUDtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSixJQUNFLFNBQVMsSUFDVDtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxDQUFDLGdCQUFnQixFQUFFLFdBQVcsRUFBRSxDQUFDO1VBQzlDO1NBQUU7TUFDSixJQUNFO1FBQUUsTUFBTTtNQUF1QjtJQUNyQyxTQUFTLE9BQU8sTUFBTTtNQUNwQixPQUFPLElBQUksQ0FBQyxLQUFLLElBQUk7TUFDckIsSUFBSSxLQUFLLElBQUksS0FBSyxvQkFBb0I7UUFDcEMsT0FBTztVQUFFLE1BQU07WUFBQztjQUFFLElBQUk7Y0FBWSxXQUFXO1lBQVE7V0FBRTtRQUFDO01BQzFEO01BQ0EsYUFBYSxNQUFNLFdBQVcsRUFBRTtNQUNoQyxPQUFPO1FBQUM7VUFBRSxJQUFJO1FBQVU7T0FBRTtJQUM1QjtFQUNGO0VBQ0EsYUFBYSxRQUFRO0lBQUM7SUFBb0I7R0FBc0I7RUFDaEUsYUFBYSxPQUFPLEtBQUssRUFBRTtJQUN6QjtNQUFFLE1BQU07TUFBb0IsSUFBSTtJQUFLO0lBQ3JDO01BQUUsTUFBTTtNQUF1QixJQUFJO0lBQUs7R0FDekM7RUFDRCxhQUFhLE9BQU8sS0FBSyxFQUFFO0FBQzdCO0FBRUEsS0FBSyxJQUFJLENBQUMsNERBQTREO0VBQ3BFLE1BQU0sYUFBYTtFQUNuQixJQUFJLE9BQU87RUFDWCxNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixnQkFBZ0I7TUFDZCxpQkFBaUI7UUFBRSxNQUFNO1VBQUM7WUFBRSxJQUFJO1lBQVksV0FBVztVQUFPO1NBQUU7TUFBQztJQUNuRTtJQUNBLEtBQUssVUFDSCxFQUFFLFNBQVMsSUFDUDtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztjQUFFLGFBQWE7WUFBVztVQUN0RDtTQUFFO01BQ0osSUFDRTtRQUFFLE1BQU07TUFBd0I7SUFDdEMsU0FBUyxPQUFPO01BQ2QsYUFBYSxLQUFLLElBQUksRUFBRTtNQUN4QixhQUFhLEtBQUssSUFBSSxFQUFFO1FBQ3RCLGVBQWU7UUFDZixTQUFTO01BQ1g7TUFDQSxPQUFPO1FBQUUsTUFBTSxFQUFFO01BQUM7SUFDcEI7RUFDRjtFQUNBLGFBQWEsT0FBTyxtQkFBbUIsRUFBRTtJQUN2QyxpQkFBaUI7TUFBRSxNQUFNO1FBQUM7VUFBRSxJQUFJO1VBQVksV0FBVztRQUFPO09BQUU7SUFBQztFQUNuRTtBQUNGO0FBRUEsS0FBSyxJQUFJLENBQUMsZ0ZBQWdGO0VBQ3hGLE1BQU0sWUFBWTtJQUFDO01BQUUsTUFBTTtJQUFhO0lBQUc7TUFBRSxNQUFNO0lBQVM7R0FBRTtFQUM5RCxhQUFhLHlCQUF5QixXQUFXLFdBQVc7RUFDNUQsYUFBYSx5QkFBeUIsV0FBVyxlQUFlLFNBQVMsQ0FBQyxFQUFFO0VBQzVFLGFBQWEseUJBQXlCLFdBQVcsT0FBTztBQUMxRDtBQUVBLEtBQUssSUFBSSxDQUFDLG1FQUFtRTtFQUMzRSxNQUFNLE9BQU8scUJBQXFCLHFCQUFxQjtJQUNyRCxRQUFRO0lBQ1IsUUFBUTtJQUNSLG1CQUFtQjtNQUFDO1FBQ2xCLGdCQUFnQjtRQUNoQixnQkFBZ0I7UUFDaEIsZUFBZTtRQUNmLFFBQVE7UUFDUixhQUFhO1FBQ2IsU0FBUztNQUNYO0tBQUU7RUFDSjtFQUNBLGFBQWEsTUFBTTtJQUNqQixNQUFNO0lBQ04sV0FBVztJQUNYLE1BQU07TUFDSixTQUFTO1FBQUUsUUFBUTtNQUFHO01BQ3RCLE1BQU07UUFBQztVQUNMLGdCQUFnQjtVQUNoQixnQkFBZ0I7VUFDaEIsZUFBZTtVQUNmLFFBQVE7VUFDUixhQUFhO1FBQ2Y7T0FBRTtJQUNKO0VBQ0Y7RUFDQSxNQUFNLGVBQWUscUJBQXFCLG9CQUFvQjtJQUM1RCxNQUFNO01BQUM7UUFBRSxJQUFJO1FBQWMsV0FBVztRQUFTLGNBQWM7TUFBRTtLQUFFO0VBQ25FO0VBQ0EsYUFBYSxjQUFjLEtBQUssTUFBTTtJQUNwQztNQUFFLFdBQVc7TUFBUyxjQUFjO0lBQUU7R0FDdkM7RUFDRCxNQUFNLGtCQUFrQixxQkFBcUIsMkJBQTJCO0lBQ3RFLE1BQU07SUFDTixPQUFPO0lBQ1AsVUFBVTtNQUFDO1FBQ1QsU0FBUztRQUNULFlBQVk7UUFDWixZQUFZO1FBQ1osYUFBYTtNQUNmO0tBQUU7RUFDSjtFQUNBLGFBQWEsaUJBQWlCLEtBQUssVUFBVTtJQUMzQztNQUFFLFNBQVM7TUFBUSxZQUFZO01BQUcsWUFBWTtJQUFHO0dBQ2xEO0FBQ0g7QUFFQSxLQUFLLElBQUksQ0FBQyw0RUFBNEU7RUFDcEYsYUFDRSw0QkFBNEIscUJBQzVCO0VBRUYsYUFDRSw0QkFBNEIsNEJBQzVCO0VBRUYsYUFDRSw0QkFBNEIsdUJBQzVCO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQyxtRUFBbUU7RUFDM0UsSUFBSSxVQUFVO0VBQ2QsSUFBSTtJQUNGLG1CQUFtQjtFQUNyQixFQUFFLE9BQU07SUFDTixVQUFVO0VBQ1o7RUFDQSxPQUFPO0VBQ1AsSUFBSSxRQUFRO0VBQ1osSUFBSTtJQUNGLG1CQUFtQjtFQUNyQixFQUFFLE9BQU07SUFDTixRQUFRO0VBQ1Y7RUFDQSxPQUFPO0VBQ1AsSUFBSSxTQUFTO0VBQ2IsSUFBSTtJQUNGLG1CQUNFO0VBRUosRUFBRSxPQUFNO0lBQ04sU0FBUztFQUNYO0VBQ0EsT0FBTztBQUNUO0FBRUEsS0FBSyxJQUFJLENBQUMsbUVBQW1FO0VBQzNFLElBQUksYUFBYTtFQUNqQixJQUFJO0lBQ0YsbUJBQ0UscUNBQ0E7RUFFSixFQUFFLE9BQU07SUFDTixhQUFhO0VBQ2Y7RUFDQSxPQUFPO0VBQ1AsSUFBSSxVQUFVO0VBQ2QsSUFBSTtJQUNGLG1CQUFtQixNQUFNO0VBQzNCLEVBQUUsT0FBTTtJQUNOLFVBQVU7RUFDWjtFQUNBLE9BQU87QUFDVDtBQUVBLEtBQUssSUFBSSxDQUFDLCtEQUErRDtFQUN2RSxNQUFNLFFBQVEsbUJBQ1osS0FBSyxTQUFTLENBQUM7SUFDYixTQUFTO0lBQ1QsV0FBVztJQUNYLFNBQVM7TUFBRSxtQkFBbUI7TUFBTSxhQUFhO0lBQUs7RUFDeEQsSUFDQTtFQUVGLGFBQWEsTUFBTSxPQUFPLEVBQUU7SUFBRSxtQkFBbUI7SUFBTSxhQUFhO0VBQUs7RUFDekUsSUFBSSxVQUFVO0VBQ2QsSUFBSTtJQUNGLG1CQUNFLEtBQUssU0FBUyxDQUFDO01BQ2IsU0FBUztNQUNULFdBQVc7TUFDWCxTQUFTO1FBQUUsbUJBQW1CO01BQU87SUFDdkMsSUFDQTtFQUVKLEVBQUUsT0FBTTtJQUNOLFVBQVU7RUFDWjtFQUNBLE9BQU87QUFDVDtBQUVBLEtBQUssSUFBSSxDQUFDLHlFQUF5RTtFQUNqRixNQUFNLE9BQU8sa0JBQWtCLElBQUksQ0FBQyxDQUFDLE9BQ25DLEtBQUssSUFBSSxLQUFLO0VBRWhCLGFBQ0UsS0FBSyxhQUFhLEdBQUc7SUFDbkIsY0FBYztJQUNkLFFBQVE7RUFDVixHQUFHO0lBQ0QsY0FBYztNQUFFLE1BQU07UUFBQztVQUFFLGNBQWM7UUFBUTtPQUFFO0lBQUM7RUFDcEQsSUFDQTtFQUVGLGFBQ0UsS0FBSyxhQUFhLEdBQUc7SUFDbkIsY0FBYztJQUNkLFFBQVE7RUFDVixHQUFHO0lBQ0QsY0FBYztNQUFFLE1BQU07UUFBQztVQUFFLGNBQWM7UUFBUTtPQUFFO0lBQUM7RUFDcEQsSUFDQTtFQUVGLGFBQ0UsS0FBSyxhQUFhLEdBQUc7SUFDbkIsY0FBYztJQUNkLFFBQVE7SUFDUixlQUFlO0VBQ2pCLEdBQUc7SUFDRCxjQUFjO01BQUUsTUFBTTtRQUFDO1VBQUUsY0FBYztRQUFRO09BQUU7SUFBQztFQUNwRCxJQUNBO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQyxpRUFBaUU7RUFDekUsTUFBTSxRQUFRLG1CQUNaLHVHQUNBO0VBRUYsYUFBYSxNQUFNLE9BQU8sRUFBRTtJQUFFLFlBQVk7SUFBSSxXQUFXO0VBQU07RUFDL0QsSUFBSSxxQkFBcUI7RUFDekIsSUFBSTtJQUNGLG1CQUNFLHNFQUNBO0VBRUosRUFBRSxPQUFNO0lBQ04scUJBQXFCO0VBQ3ZCO0VBQ0EsT0FBTztBQUNUO0FBRUEsS0FBSyxJQUFJLENBQUMsMkRBQTJEO0VBQ25FLE1BQU0sU0FBUyxxQkFBcUI7SUFDbEMsU0FBUztNQUFDO1FBQ1IsU0FBUztVQUNQLFNBQVM7VUFDVCxZQUFZO1lBQUM7Y0FDWCxJQUFJO2NBQ0osVUFBVTtnQkFBRSxNQUFNO2dCQUFxQixXQUFXO2NBQUs7WUFDekQ7V0FBRTtRQUNKO01BQ0Y7S0FBRTtJQUNGLE9BQU87TUFBRSxlQUFlO01BQUksbUJBQW1CO01BQUcsY0FBYztJQUFHO0VBQ3JFO0VBQ0EsYUFBYSxPQUFPLEtBQUssRUFBRSxDQUFDLEVBQUUsRUFBRTtJQUM5QixJQUFJO0lBQ0osTUFBTTtJQUNOLFdBQVc7RUFDYjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7SUFDekIsY0FBYztJQUNkLGtCQUFrQjtJQUNsQixhQUFhO0VBQ2Y7RUFDQSxJQUFJLFlBQVk7RUFDaEIsSUFBSTtJQUNGLHFCQUFxQjtNQUNuQixTQUFTO1FBQUM7VUFBRSxTQUFTO1lBQUUsWUFBWTtjQUFDO2dCQUFFLElBQUk7Z0JBQUksVUFBVSxDQUFDO2NBQUU7YUFBRTtVQUFDO1FBQUU7T0FBRTtJQUNwRTtFQUNGLEVBQUUsT0FBTTtJQUNOLFlBQVk7RUFDZDtFQUNBLE9BQU87RUFDUCxhQUNFLHFCQUFxQjtJQUNuQixTQUFTO01BQUM7UUFBRSxTQUFTO1VBQUUsU0FBUztZQUFDO2NBQUUsTUFBTTtjQUFRLE1BQU07WUFBUTtXQUFFO1FBQUM7TUFBRTtLQUFFO0VBQ3hFLEdBQUcsSUFBSSxFQUNQO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQyxzRUFBc0U7RUFDOUUsTUFBTSxTQUFTLGtCQUFrQixJQUFJLENBQUMsQ0FBQyxPQUNyQyxLQUFLLElBQUksS0FBSztFQUVoQixNQUFNLFFBQVEsd0JBQ1osbUZBQ0E7SUFBQztHQUFPLEVBQ1I7RUFFRixhQUFhLEtBQUssQ0FBQyxFQUFFLENBQUMsSUFBSSxFQUFFO0VBQzVCLElBQUksV0FBVztFQUNmLElBQUk7SUFDRix3QkFDRSwyRkFDQTtNQUFDO0tBQU8sRUFDUjtFQUVKLEVBQUUsT0FBTTtJQUNOLFdBQVc7RUFDYjtFQUNBLE9BQU87QUFDVDtBQUVBLEtBQUssSUFBSSxDQUFDLHFFQUFxRTtFQUM3RSxNQUFNLFFBQVE7SUFDWiwwQkFBMEIsSUFBSSxDQUFDO0lBQy9CLDBCQUEwQixJQUFJLENBQUM7SUFDL0IsMEJBQTBCLElBQUksQ0FBQztHQUNoQztFQUNELE1BQU0sUUFBUSx3QkFDWixLQUFLLFNBQVMsQ0FBQztJQUNiLFNBQVM7SUFDVCxXQUFXO0lBQ1gsa0JBQWtCO01BQUM7S0FBZ0I7SUFDbkMsT0FBTztNQUNMO1FBQ0UsSUFBSTtRQUNKLE1BQU07UUFDTixXQUFXO1VBQ1QsYUFBYTtZQUFDO2NBQUUsUUFBUTtjQUFXLE1BQU07WUFBWTtXQUFFO1VBQ3ZELFdBQVc7WUFBRSxRQUFRO1lBQVUsTUFBTTtVQUFVO1FBQ2pEO1FBQ0EsV0FBVztVQUFDO1VBQVM7U0FBVztRQUNoQyxrQkFBa0I7VUFBQztVQUF1QjtTQUEyQjtNQUN2RTtNQUNBO1FBQUUsSUFBSTtRQUFTLE1BQU07UUFBMkIsV0FBVyxDQUFDO01BQUU7TUFDOUQ7UUFDRSxJQUFJO1FBQ0osTUFBTTtRQUNOLFdBQVcsQ0FBQztNQUNkO0tBQ0Q7RUFDSCxJQUNBLE9BQ0E7RUFFRixhQUFhLE1BQU0sR0FBRyxDQUFDLENBQUMsT0FBUyxLQUFLLEVBQUUsR0FBRztJQUN6QztJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWEsS0FBSyxDQUFDLEVBQUUsQ0FBQyxTQUFTLEVBQUU7SUFBQztJQUFjO0dBQWdCO0VBQ2hFLGFBQWEsS0FBSyxDQUFDLEVBQUUsQ0FBQyxvQkFBb0IsRUFBRTtJQUFDO0dBQWdCO0VBQzdELElBQUksMEJBQTBCO0VBQzlCLElBQUk7SUFDRix3QkFDRSxLQUFLLFNBQVMsQ0FBQztNQUNiLFNBQVM7TUFDVCxXQUFXO01BQ1gsT0FBTztRQUFDO1VBQ04sSUFBSTtVQUNKLE1BQU07VUFDTixXQUFXO1lBQ1QsYUFBYTtjQUFDO2dCQUFFLFFBQVE7Z0JBQVcsTUFBTTtjQUFZO2FBQUU7WUFDdkQsV0FBVztjQUFFLFFBQVE7Y0FBVSxNQUFNO1lBQVU7VUFDakQ7VUFDQSxrQkFBa0I7WUFBQztXQUFtQjtRQUN4QztPQUFFO0lBQ0osSUFDQSxPQUNBO0VBRUosRUFBRSxPQUFNO0lBQ04sMEJBQTBCO0VBQzVCO0VBQ0EsT0FBTztBQUNUO0FBRUEsS0FBSyxJQUFJLENBQUMsc0VBQXNFO0VBQzlFLE1BQU0sWUFBWTtFQUNsQixNQUFNLFdBQVc7RUFDakIsTUFBTSxXQUFxQixFQUFFO0VBQzdCLE1BQU0sT0FBTztJQUNYLFNBQVM7SUFDVCxXQUFXO0lBQ1gsa0JBQWtCO01BQUM7S0FBZ0I7SUFDbkMsT0FBTztNQUNMO1FBQ0UsSUFBSTtRQUNKLE1BQU07UUFDTixXQUFXO1VBQ1QsYUFBYTtZQUFDO2NBQUUsUUFBUTtjQUFXLE1BQU07WUFBWTtXQUFFO1VBQ3ZELFdBQVc7WUFBRSxRQUFRO1lBQVUsTUFBTTtVQUFVO1FBQ2pEO1FBQ0EsV0FBVztVQUFDO1VBQVM7U0FBVztRQUNoQyxrQkFBa0I7VUFBQztVQUF1QjtTQUEyQjtNQUN2RTtNQUNBO1FBQUUsSUFBSTtRQUFTLE1BQU07UUFBMkIsV0FBVyxDQUFDO01BQUU7TUFDOUQ7UUFBRSxJQUFJO1FBQVksTUFBTTtRQUFpQyxXQUFXLENBQUM7TUFBRTtLQUN4RTtFQUNIO0VBQ0EsSUFBSSxhQUFhO0VBQ2pCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUs7TUFDSDtNQUNBLElBQUksZUFBZSxHQUFHLE1BQU0sSUFBSSxNQUFNO01BQ3RDLE9BQU87UUFBRSxNQUFNO01BQXlDO0lBQzFEO0lBQ0EsbUJBQW1CLFVBQVksQ0FBQztRQUFFLE1BQU0sS0FBSyxTQUFTLENBQUM7TUFBTSxDQUFDO0lBQzlELFNBQVMsT0FBTztNQUNkLFNBQVMsSUFBSSxDQUFDLEtBQUssSUFBSTtNQUN2QixJQUFJLEtBQUssSUFBSSxLQUFLLDJCQUEyQjtRQUMzQyxPQUFPO1VBQUUsVUFBVTtZQUFDO2NBQUUsWUFBWTtjQUFXLFNBQVM7WUFBWTtXQUFFO1FBQUM7TUFDdkU7TUFDQSxJQUFJLEtBQUssSUFBSSxLQUFLLGlDQUFpQztRQUNqRCxPQUFPO1VBQUM7WUFBRSxJQUFJO1lBQVUsU0FBUztZQUFXLFdBQVc7VUFBSztTQUFFO01BQ2hFO01BQ0EsT0FBTztRQUNMLFFBQVE7VUFBRSxJQUFJO1FBQVM7UUFDdkIsVUFBVTtVQUFDO1lBQUUsWUFBWTtVQUFVO1NBQUU7TUFDdkM7SUFDRjtFQUNGO0VBQ0EsYUFBYSxTQUFTLEtBQUssQ0FBQyxHQUFHLEdBQUcsSUFBSSxJQUFJO0lBQ3hDO0lBQ0E7R0FDRDtFQUNELGFBQWEsUUFBUSxDQUFDLEVBQUUsRUFBRTtFQUMxQixhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLE9BQU8sT0FBTyxlQUFlLENBQUMsUUFBUSxDQUFDO0FBQ3pDO0FBRUEsS0FBSyxJQUFJLENBQUMsa0ZBQWtGO0VBQzFGLElBQUksV0FBVztFQUNmLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUs7TUFDSCxNQUFNLElBQUksTUFBTTtJQUNsQjtJQUNBLG1CQUFtQixVQUFZLENBQUM7UUFDOUIsTUFDRTtNQUNKLENBQUM7SUFDRCxTQUFTLE9BQU87TUFDZCxXQUFXLEtBQUssSUFBSTtNQUNwQixPQUFPO1FBQUUsVUFBVSxFQUFFO1FBQUUsWUFBWSxFQUFFO01BQUM7SUFDeEM7RUFDRjtFQUNBLGFBQWEsVUFBVTtFQUN2QixhQUFhLE9BQU8sS0FBSyxDQUFDLEVBQUUsRUFBRTtJQUFFLE1BQU07SUFBa0IsSUFBSTtFQUFLO0FBQ25FO0FBRUEsS0FBSyxJQUFJLENBQUMsa0ZBQWtGO0VBQzFGLE1BQU0sUUFBUSxrQkFBa0IsTUFBTSxDQUFDLENBQUMsT0FDdEM7TUFBQztNQUFrQjtLQUEyQixDQUFDLFFBQVEsQ0FBQyxLQUFLLElBQUk7RUFFbkUsTUFBTSxXQUFXO0lBQUM7TUFDaEIsTUFBTTtNQUNOLFNBQ0U7SUFDSjtHQUFFO0VBQ0YsTUFBTSxTQUFTLGlDQUFpQyxVQUFVLE9BQU8sQ0FBQztFQUNsRSxhQUFhLFFBQVEsQ0FBQyxFQUFFLENBQUMsTUFBTTtFQUMvQixNQUFNLFVBQVUsaUNBQWlDLFVBQVUsT0FBTztJQUNoRSxnQkFBZ0I7TUFDZCxVQUFVLEVBQUU7TUFDWixZQUFZO1FBQUM7VUFDWCxJQUFJO1VBQ0osU0FBUztVQUNULFNBQVM7UUFDWDtPQUFFO0lBQ0o7RUFDRjtFQUNBLGFBQWEsU0FBUyxDQUFDLEVBQUUsQ0FBQyxNQUFNO0VBQ2hDLGFBQ0UsS0FBSyxLQUFLLENBQUMsT0FBUSxDQUFDLEVBQUUsQ0FBQyxTQUFTLEVBQUUsV0FBVyxFQUM3QztBQUVKO0FBRUEsS0FBSyxJQUFJLENBQUMsK0VBQStFO0VBQ3ZGLE1BQU0sU0FBUyxrQkFBa0IsTUFBTSxDQUFDLENBQUMsT0FDdkMsS0FBSyxJQUFJLEtBQUs7RUFFaEIsTUFBTSxTQUFTLCtCQUErQjtJQUM1QztNQUNFLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FDRCxFQUFFO0VBQ0gsYUFBYSxLQUFLLEtBQUssQ0FBQyxNQUFPLENBQUMsRUFBRSxDQUFDLFNBQVMsR0FBRztJQUM3QyxPQUFPO0VBQ1Q7RUFDQSxhQUNFLCtCQUErQjtJQUM3QjtNQUFFLE1BQU07TUFBUSxTQUFTO0lBQStCO0dBQ3pELEVBQUUsU0FDSDtBQUVKO0FBRUEsS0FBSyxJQUFJLENBQUMsa0VBQWtFO0VBQzFFLElBQUksWUFBWTtFQUNoQixNQUFNLFNBQVMsTUFBTSxjQUNuQjtJQUFDO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBYTtHQUFFLEVBQ3pDO0lBQ0UsS0FBSztNQUNILE1BQU0sSUFBSSxNQUFNO0lBQ2xCO0lBQ0EsbUJBQW1CO01BQ2pCO01BQ0EsT0FBTztRQUFFLE1BQU07TUFBSztJQUN0QjtJQUNBLFNBQVMsVUFBWTtFQUN2QjtFQUVGLGFBQWEsV0FBVztFQUN4QixhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLGFBQWEsT0FBTyxLQUFLLENBQUMsRUFBRSxFQUFFO0lBQUUsTUFBTTtJQUF5QixJQUFJO0VBQU07QUFDM0U7QUFFQSxLQUFLLElBQUksQ0FBQywyRUFBMkU7RUFDbkYsTUFBTSxRQUFRLGtCQUFrQixNQUFNLENBQUMsQ0FBQyxPQUN0QztNQUFDO01BQWtCO0tBQTJCLENBQUMsUUFBUSxDQUFDLEtBQUssSUFBSTtFQUVuRSxNQUFNLFdBQVc7SUFBQztNQUNoQixNQUFNO01BQ04sU0FDRTtJQUNKO0dBQUU7RUFDRixNQUFNLFNBQVMsTUFBTSxjQUFjLFVBQVU7SUFDM0MsS0FBSztNQUNILE1BQU0sSUFBSSxNQUFNO0lBQ2xCO0lBQ0EsbUJBQW1CLENBQUMsU0FBUyxTQUFTLFVBQ3BDLGlDQUFpQyxTQUFTLFNBQVM7SUFDckQsU0FBUyxPQUFPLE9BQ2QsS0FBSyxJQUFJLEtBQUssbUJBQ1Y7UUFDQSxPQUFPO1FBQ1AsVUFBVSxFQUFFO1FBQ1osWUFBWTtVQUFDO1lBQ1gsSUFBSTtZQUNKLFNBQVM7VUFDWDtTQUFFO01BQ0osSUFDRTtRQUFFLFlBQVk7TUFBZTtFQUNyQztFQUNBLGFBQWEsT0FBTyxtQkFBbUIsS0FBSyxXQUFXO0VBQ3ZELGFBQWEsT0FBTyxLQUFLLENBQUMsR0FBRyxDQUFDLENBQUMsUUFBVSxNQUFNLElBQUksR0FBRztJQUNwRDtJQUNBO0dBQ0Q7QUFDSDtBQUVBLEtBQUssSUFBSSxDQUFDLHlFQUF5RTtFQUNqRixJQUFJLE9BQU87RUFDWCxJQUFJLE9BQWdDLENBQUM7RUFDckMsTUFBTSxPQUFPLGdCQUFnQjtJQUMzQixLQUFLLE9BQU8sU0FBUztNQUNuQixPQUFPO01BQ1AsT0FBTztNQUNQLE9BQU87UUFBRSxNQUFNO1VBQUUsUUFBUTtRQUFFO1FBQUcsT0FBTztNQUFLO0lBQzVDO0VBQ0Y7RUFDQSxNQUFNLE9BQU8sa0JBQWtCLElBQUksQ0FBQyxDQUFDLE9BQ25DLEtBQUssSUFBSSxLQUFLO0VBRWhCLE1BQU0sU0FBUyxNQUFNLEtBQUssTUFBTTtJQUFFLE1BQU07RUFBdUI7RUFDL0QsYUFBYSxNQUFNO0VBQ25CLGFBQWEsTUFBTTtJQUNqQixRQUFRO0lBQ1IsU0FBUztJQUNULGFBQWE7RUFDZjtFQUNBLGFBQWEsUUFBUTtJQUFFLFFBQVE7RUFBRTtBQUNuQztBQUVBLEtBQUssSUFBSSxDQUFDLDREQUE0RDtFQUNwRSxNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FBQztFQUNsRCxPQUFPO0VBQ1AsSUFBSSxVQUFVO0VBQ2QsSUFBSSxVQUFtQyxDQUFDO0VBQ3hDLE1BQU0sT0FBTyxnQkFBZ0I7SUFDM0IsS0FBSyxPQUFPLE1BQU07TUFDaEIsVUFBVTtNQUNWLFVBQVU7TUFDVixPQUFPO1FBQ0wsTUFBTTtVQUNKLFNBQVM7WUFDUCxJQUFJO1lBQ0osU0FBUztZQUNULFlBQVk7WUFDWixlQUFlO1VBQ2pCO1VBQ0EsYUFBYTtVQUNiLGFBQWE7VUFDYixXQUFXO1VBQ1gsUUFBUTtZQUFDO2NBQ1AsSUFBSTtjQUNKLFNBQVM7Y0FDVCxnQkFBZ0I7Y0FDaEIsYUFBYTtjQUNiLFFBQVE7Z0JBQUM7a0JBQ1AsSUFBSTtrQkFDSixTQUFTO2tCQUNULGFBQWE7a0JBQ2IsbUJBQW1CO2tCQUNuQixZQUFZO2tCQUNaLGVBQWU7Z0JBQ2pCO2VBQUU7WUFDSjtXQUFFO1FBQ0o7UUFDQSxPQUFPO01BQ1Q7SUFDRjtFQUNGO0VBQ0EsTUFBTSxTQUFTLE1BQU0sS0FBSyxZQUFZO0lBQ3BDLFlBQVk7RUFDZDtFQUNBLGFBQWEsU0FBUztFQUN0QixhQUFhLFNBQVM7SUFDcEIsY0FBYztFQUNoQjtFQUNBLGFBQWEsT0FBTyxPQUFPLENBQUMsYUFBYSxFQUFFO0VBQzNDLGFBQWEsT0FBTyxNQUFNLENBQUMsRUFBRSxDQUFDLE1BQU0sQ0FBQyxFQUFFLENBQUMsYUFBYSxFQUFFO0VBQ3ZELGFBQWEsT0FBTyxNQUFNLENBQUMsRUFBRSxDQUFDLE1BQU0sQ0FBQyxFQUFFLENBQUMsV0FBVyxFQUFFO0VBQ3JELGFBQWEsT0FBTyxNQUFNLENBQUMsRUFBRSxDQUFDLE1BQU0sQ0FBQyxFQUFFLENBQUMsaUJBQWlCLEVBQUU7QUFDN0Q7QUFFQSxLQUFLLElBQUksQ0FBQywrREFBK0Q7RUFDdkUsTUFBTSxPQUFPLGdCQUFnQjtJQUMzQixLQUFLLE9BQU8sT0FDVixTQUFTLDJCQUNMO1FBQ0EsTUFBTTtVQUNKLFVBQVU7WUFBQztjQUNULElBQUk7Y0FDSixTQUFTO2NBQ1QsWUFBWTtjQUNaLFFBQVE7WUFDVjtXQUFFO1VBQ0YsWUFBWTtZQUFDO2NBQUUsSUFBSTtjQUFLLFNBQVM7Y0FBUSxRQUFRO1lBQU87V0FBRTtVQUMxRCxPQUFPO1VBQ1AsU0FBUztRQUNYO1FBQ0EsT0FBTztNQUNULElBQ0U7UUFDQSxNQUFNO1VBQ0osVUFBVTtZQUFDO2NBQ1QsSUFBSTtjQUNKLE1BQU07Y0FDTixTQUFTO2NBQ1QsVUFBVTtjQUNWLFdBQVc7Y0FDWCxPQUFPO1lBQ1Q7V0FBRTtVQUNGLFdBQVc7VUFDWCxTQUFTO1lBQUUsT0FBTztZQUFHLFFBQVE7WUFBRyxTQUFTO1VBQU87VUFDaEQsU0FBUztRQUNYO1FBQ0EsT0FBTztNQUNUO0VBQ047RUFDQSxNQUFNLFVBQVUsTUFBTSxLQUNwQixrQkFBa0IsSUFBSSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSyxtQkFDL0M7SUFBRSxPQUFPO0VBQVE7RUFFbkIsYUFBYSxTQUFTO0lBQ3BCLFdBQVc7SUFDWCxPQUFPO0lBQ1AsVUFBVTtNQUFDO1FBQUUsSUFBSTtRQUFLLFNBQVM7UUFBUyxZQUFZO01BQUc7S0FBRTtJQUN6RCxZQUFZO01BQUM7UUFBRSxJQUFJO1FBQUssU0FBUztNQUFPO0tBQUU7RUFDNUM7RUFDQSxNQUFNLFdBQVcsTUFBTSxLQUNyQixrQkFBa0IsSUFBSSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSyw2QkFDL0MsQ0FBQztFQUVILE1BQU0sYUFBYSxrQkFBa0IsSUFBSSxDQUFDLENBQUMsT0FDekMsS0FBSyxJQUFJLEtBQUs7RUFFaEIsYUFBYTtJQUFDLFdBQVcsVUFBVTtJQUFFLFdBQVcsR0FBRztHQUFDLEVBQUU7SUFDcEQ7SUFDQTtHQUNEO0VBQ0QsYUFBYSxVQUFVO0lBQ3JCLFdBQVc7SUFDWCxTQUFTO01BQUUsT0FBTztNQUFHLFFBQVE7SUFBRTtJQUMvQixVQUFVO01BQUM7UUFDVCxJQUFJO1FBQ0osTUFBTTtRQUNOLFNBQVM7UUFDVCxVQUFVO1FBQ1YsV0FBVztNQUNiO0tBQUU7RUFDSjtFQUNBLGFBQWEscUJBQXFCLFdBQVcsSUFBSSxFQUFFLFdBQVcsTUFBTTtJQUNsRSxXQUFXO0lBQ1gsU0FBUztNQUFFLE9BQU87TUFBRyxRQUFRO0lBQUU7SUFDL0IsTUFBTTtNQUFDO1FBQ0wsTUFBTTtRQUNOLFNBQVM7UUFDVCxVQUFVO1FBQ1YsV0FBVztNQUNiO0tBQUU7RUFDSjtBQUNGO0FBRUEsS0FBSyxJQUFJLENBQUMsZ0VBQWdFO0VBQ3hFLE1BQU0sT0FBTyxnQkFBZ0I7SUFDM0IsS0FBSyxVQUFZLENBQUM7UUFDaEIsTUFBTTtVQUNKLFdBQVc7VUFDWCxZQUFZO1VBQ1osTUFBTTtZQUFDO2NBQ0wsY0FBYztjQUNkLFFBQVE7Y0FDUixlQUFlO2NBQ2YsT0FBTztnQkFBQztrQkFBRSxpQkFBaUI7a0JBQVMsVUFBVTtnQkFBRTtlQUFFO2NBQ2xELG1CQUFtQjtZQUNyQjtXQUFFO1FBQ0o7UUFDQSxPQUFPO01BQ1QsQ0FBQztFQUNIO0VBQ0EsTUFBTSxTQUFTLE1BQU0sS0FDbkIsa0JBQWtCLElBQUksQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLEtBQUssa0JBQy9DO0lBQUUsT0FBTztFQUFRO0VBRW5CLGFBQWEsUUFBUTtJQUNuQixXQUFXO0lBQ1gsTUFBTTtNQUFDO1FBQ0wsY0FBYztRQUNkLFFBQVE7UUFDUixlQUFlO1FBQ2YsT0FBTztVQUFDO1lBQUUsaUJBQWlCO1lBQVMsVUFBVTtVQUFFO1NBQUU7TUFDcEQ7S0FBRTtFQUNKO0FBQ0Y7QUFFQSxLQUFLLElBQUksQ0FBQyw2REFBNkQ7RUFDckUsTUFBTSxTQUFTLElBQUksSUFBSSxrQkFBa0IsR0FBRyxDQUFDLENBQUMsT0FBUztNQUFDLEtBQUssSUFBSTtNQUFFO0tBQUs7RUFDeEUsTUFBTSxVQUFVLE9BQU8sR0FBRyxDQUFDO0VBQzNCLE1BQU0sWUFBWSxPQUFPLEdBQUcsQ0FBQztFQUM3QixhQUFhO0lBQUMsUUFBUSxVQUFVO0lBQUUsUUFBUSxHQUFHO0dBQUMsRUFBRTtJQUM5QztJQUNBO0dBQ0Q7RUFDRCxhQUFhLFFBQVEsSUFBSSxDQUFDLENBQUMsSUFBSTtJQUFFLGFBQWE7RUFBSztFQUNuRCxhQUFhO0lBQUMsVUFBVSxVQUFVO0lBQUUsVUFBVSxHQUFHO0dBQUMsRUFBRTtJQUNsRDtJQUNBO0dBQ0Q7RUFDRCxhQUFhLFVBQVUsSUFBSSxDQUFDO0lBQUUsT0FBTztJQUFRLFFBQVE7RUFBTSxJQUFJO0lBQzdELFVBQVU7SUFDVixZQUFZO0lBQ1osVUFBVTtJQUNWLGFBQWE7SUFDYixTQUFTO0lBQ1QsVUFBVTtFQUNaO0VBRUEsTUFBTSxPQUFPLGdCQUFnQjtJQUMzQixLQUFLLFVBQVksQ0FBQztRQUNoQixNQUFNO1VBQ0osT0FBTztVQUNQLFFBQVE7VUFDUixNQUFNO1lBQUM7Y0FDTCxJQUFJO2NBQ0osU0FBUztjQUNULGtCQUFrQjtjQUNsQixRQUFRO2NBQ1IsT0FBTztZQUNUO1dBQUU7UUFDSjtRQUNBLE9BQU87TUFDVCxDQUFDO0VBQ0g7RUFDQSxhQUFhLE1BQU0sS0FBSyxXQUFXO0lBQUUsT0FBTztFQUFPLElBQUk7SUFDckQsT0FBTztJQUNQLE1BQU07TUFBQztRQUNMLElBQUk7UUFDSixTQUFTO1FBQ1Qsa0JBQWtCO1FBQ2xCLFFBQVE7TUFDVjtLQUFFO0VBQ0o7QUFDRjtBQUVBLEtBQUssSUFBSSxDQUFDLGtGQUFrRjtFQUMxRixNQUFNLFVBQVUsMEJBQTBCLElBQUksQ0FBQztFQUMvQyxNQUFNLFVBQVUsMEJBQTBCLElBQUksQ0FBQztFQUMvQyxhQUFhO0lBQUMsUUFBUSxVQUFVO0lBQUUsUUFBUSxJQUFJO0lBQUUsUUFBUSxHQUFHO0dBQUMsRUFBRTtJQUM1RDtJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWE7SUFBQyxRQUFRLFVBQVU7SUFBRSxRQUFRLElBQUk7SUFBRSxRQUFRLEdBQUc7R0FBQyxFQUFFO0lBQzVEO0lBQ0E7SUFDQTtHQUNEO0VBQ0QsYUFBYSxRQUFRLElBQUksQ0FBQyxDQUFDLElBQUk7SUFBRSxhQUFhO0VBQUs7RUFDbkQsYUFBYSxRQUFRLElBQUksQ0FBQyxDQUFDLElBQUksQ0FBQztFQUNoQyxNQUFNLFdBQVc7RUFDakIsYUFBYSxRQUFRLElBQUksQ0FBQztJQUFFLFdBQVc7RUFBUyxJQUFJO0lBQ2xELGFBQWE7RUFDZjtFQUNBLE1BQU0sUUFBa0QsRUFBRTtFQUMxRCxNQUFNLE9BQU8sZ0JBQWdCO0lBQzNCLEtBQUssT0FBTyxNQUFNO01BQ2hCLE1BQU0sSUFBSSxDQUFDO1FBQUM7UUFBTTtPQUFLO01BQ3ZCLE9BQU87UUFDTCxNQUFNLFNBQVMsMEJBQ1g7VUFDQSxRQUFRO1VBQ1IsTUFBTTtVQUNOLGtCQUFrQjtVQUNsQixZQUFZO1lBQUM7V0FBUztRQUN4QixJQUNFO1VBQ0EsT0FBTztVQUNQLGdCQUFnQjtVQUNoQixjQUFjO1lBQUUsS0FBSztZQUFHLEtBQUs7WUFBRyxLQUFLO1lBQUcsS0FBSztZQUFHLEtBQUs7VUFBRztVQUN4RCxhQUFhO1FBQ2Y7UUFDRixPQUFPO01BQ1Q7SUFDRjtFQUNGO0VBQ0EsTUFBTSxnQkFBZ0IsTUFBTSxLQUFLLFNBQVM7SUFBRSxXQUFXO0VBQVM7RUFDaEUsYUFBYSxlQUFlO0lBQUUsUUFBUTtJQUFHLE1BQU07SUFBRyxrQkFBa0I7RUFBSTtFQUN4RSxNQUFNLGVBQWUsTUFBTSxLQUFLLFNBQVMsQ0FBQztFQUMxQyxhQUFhLGNBQWM7SUFDekIsT0FBTztJQUNQLGdCQUFnQjtJQUNoQixjQUFjO01BQUUsS0FBSztNQUFHLEtBQUs7TUFBRyxLQUFLO01BQUcsS0FBSztNQUFHLEtBQUs7SUFBRztFQUMxRDtFQUNBLGFBQWEsT0FBTztJQUNsQjtNQUFDO01BQXlCO1FBQUUsYUFBYTtNQUFTO0tBQUU7SUFDcEQ7TUFBQztNQUF3QixDQUFDO0tBQUU7R0FDN0I7RUFDRCxhQUFhLHFCQUFxQixzQkFBc0IsZUFBZSxNQUFNO0lBQzNFLFNBQVM7TUFDUCxPQUFPO01BQ1AsZ0JBQWdCO01BQ2hCLFVBQVU7TUFDVixVQUFVO01BQ1YsVUFBVTtNQUNWLFVBQVU7TUFDVixVQUFVO0lBQ1o7SUFDQSxNQUFNLEVBQUU7RUFDVjtBQUNGO0FBRUEsS0FBSyxJQUFJLENBQUMsMkRBQTJEO0VBQ25FLE1BQU0sWUFBWSwwQkFBMEIsSUFBSSxDQUFDO0VBQ2pELE1BQU0sVUFBVSwwQkFBMEIsSUFBSSxDQUFDO0VBQy9DLGFBQWE7SUFBQyxVQUFVLFVBQVU7SUFBRSxVQUFVLEdBQUc7R0FBQyxFQUFFO0lBQ2xEO0lBQ0E7R0FDRDtFQUNELE1BQU0sV0FBVztFQUNqQixNQUFNLGFBQWEsVUFBVSxlQUFlLENBQUU7SUFDNUMsVUFBVTtNQUFDO1FBQ1QsSUFBSTtRQUNKLE1BQU07UUFDTixTQUFTO1FBQ1QsV0FBVztRQUNYLGVBQWU7TUFDakI7S0FBRTtFQUNKO0VBQ0EsYUFBYSxZQUFZO0lBQ3ZCLFVBQVU7SUFDVixVQUFVO01BQUM7UUFDVCxJQUFJO1FBQ0osTUFBTTtRQUNOLFNBQVM7UUFDVCxTQUFTO1FBQ1QsV0FBVztNQUNiO0tBQUU7RUFDSjtFQUNBLGFBQ0UsUUFBUSxhQUFhLEdBQUc7SUFBRSxXQUFXO0VBQVMsR0FBRyxDQUFDLElBQ2xEO0VBRUYsYUFDRSxRQUFRLGFBQWEsR0FBRztJQUFFLFdBQVc7RUFBUyxHQUFHO0lBQy9DLGtCQUFrQjtFQUNwQixJQUNBO0VBRUYsSUFBSSxPQUFPO0VBQ1gsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSztNQUNIO01BQ0EsT0FBTyxTQUFTLElBQ1o7UUFBRSxPQUFPO1VBQUM7WUFBRSxJQUFJO1lBQVUsTUFBTSxVQUFVLElBQUk7WUFBRSxXQUFXO1VBQUs7U0FBRTtNQUFDLElBQ25FLFNBQVMsSUFDVDtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNLFFBQVEsSUFBSTtZQUNsQixXQUFXLEtBQUssU0FBUyxDQUFDO2NBQUUsV0FBVztZQUFTO1VBQ2xEO1NBQUU7TUFDSixJQUNFO1FBQUUsTUFBTTtNQUErQjtJQUM3QztJQUNBLFNBQVMsZ0JBQWdCO01BQ3ZCLEtBQUssT0FBTyxPQUFTLENBQUM7VUFDcEIsTUFBTSxTQUFTLFVBQVUsR0FBRyxHQUN4QjtZQUNBLFVBQVU7Y0FBQztnQkFDVCxJQUFJO2dCQUNKLFNBQVM7Z0JBQ1QsZUFBZTtjQUNqQjthQUFFO1VBQ0osSUFDRTtZQUFFLFFBQVE7WUFBRyxjQUFjO2NBQUM7YUFBVTtVQUFDO1VBQzNDLE9BQU87UUFDVCxDQUFDO0lBQ0g7RUFDRjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsYUFBYSxPQUFPLEtBQUssRUFBRTtJQUN6QjtNQUFFLE1BQU0sVUFBVSxJQUFJO01BQUUsSUFBSTtJQUFLO0lBQ2pDO01BQUUsTUFBTSxRQUFRLElBQUk7TUFBRSxJQUFJO0lBQUs7R0FDaEM7RUFDRCxPQUFPLENBQUMsS0FBSyxTQUFTLENBQUMsT0FBTyxXQUFXLEVBQUUsUUFBUSxDQUFDO0FBQ3REO0FBRUEsS0FBSyxJQUFJLENBQUMscUZBQXFGO0VBQzdGLE1BQU0sT0FBTywwQkFBMEIsSUFBSSxDQUFDO0VBQzVDLE1BQU0sV0FBVztFQUNqQixhQUFhO0lBQUMsS0FBSyxVQUFVO0lBQUUsS0FBSyxJQUFJO0lBQUUsS0FBSyxHQUFHO0dBQUMsRUFBRTtJQUNuRDtJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWEsS0FBSyxJQUFJLENBQUM7SUFBRSxXQUFXO0lBQVUsT0FBTztFQUFFLElBQUk7SUFDekQsYUFBYTtJQUNiLFVBQVU7SUFDVixTQUFTO0VBQ1g7RUFDQSxhQUNFLEtBQUssYUFBYSxHQUFHO0lBQUUsV0FBVztFQUFTLEdBQUcsQ0FBQyxJQUMvQztFQUVGLGFBQ0UsS0FBSyxhQUFhLEdBQUc7SUFBRSxXQUFXO0VBQVMsR0FBRztJQUM1QyxrQkFBa0I7TUFBRSxVQUFVO1FBQUM7VUFBRSxJQUFJO1FBQVM7T0FBRTtJQUFDO0VBQ25ELElBQ0E7RUFFRixNQUFNLE9BQU8sZ0JBQWdCO0lBQzNCLEtBQUssVUFBWSxDQUFDO1FBQ2hCLE1BQU07VUFDSixPQUFPO1VBQ1AsTUFBTTtZQUFDO2NBQ0wsSUFBSTtjQUNKLFVBQVU7Y0FDVixjQUFjO2NBQ2QsUUFBUTtjQUNSLGdCQUFnQjtjQUNoQixZQUFZO2NBQ1osYUFBYTtjQUNiLGVBQWU7Y0FDZixlQUFlO2NBQ2YsT0FBTztnQkFBQztrQkFBRSxNQUFNO2dCQUFlO2VBQUU7WUFDbkM7V0FBRTtRQUNKO1FBQ0EsT0FBTztNQUNULENBQUM7RUFDSDtFQUNBLE1BQU0sU0FBUyxNQUFNLEtBQUssTUFBTTtJQUFFLE9BQU87RUFBRTtFQUMzQyxhQUFhLFFBQVE7SUFDbkIsT0FBTztJQUNQLFdBQVc7SUFDWCxNQUFNO01BQUM7UUFDTCxjQUFjO1FBQ2QsUUFBUTtRQUNSLGdCQUFnQjtRQUNoQixZQUFZO1FBQ1osYUFBYTtNQUNmO0tBQUU7RUFDSjtFQUNBLGFBQWEscUJBQXFCLEtBQUssSUFBSSxFQUFFLFNBQVMsTUFBTTtFQUM1RCxPQUFPLENBQUMsS0FBSyxTQUFTLENBQUMsUUFBUSxRQUFRLENBQUM7QUFDMUM7QUFFQSxLQUFLLElBQUksQ0FBQyw4RUFBOEU7RUFDdEYsTUFBTSxPQUFPLDBCQUEwQixJQUFJLENBQUM7RUFDNUMsYUFBYTtJQUFDLEtBQUssVUFBVTtJQUFFLEtBQUssSUFBSTtJQUFFLEtBQUssR0FBRztHQUFDLEVBQUU7SUFDbkQ7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUNFLEtBQUssSUFBSSxDQUFDO0lBQUUsY0FBYztJQUFTLGVBQWU7RUFBWSxJQUM5RDtJQUNFLGdCQUFnQjtJQUNoQixpQkFBaUI7RUFDbkI7RUFFRixNQUFNLFVBQVU7SUFDZCxZQUFZO0lBQ1osY0FBYztJQUNkLGdCQUFnQjtJQUNoQixRQUFRO01BQUUsZUFBZTtNQUFVLGNBQWM7SUFBVTtJQUMzRCxlQUFlO0lBQ2YsdUJBQXVCO0VBQ3pCO0VBQ0EsYUFDRSxLQUFLLGdCQUFnQixHQUNuQixTQUNBO0lBQ0UsY0FBYztJQUNkLGVBQWU7RUFDakIsR0FDQSxDQUFDLEdBQ0QsQ0FBQyxJQUVIO0lBQ0UsR0FBRyxPQUFPO0lBQ1YsVUFBVTtNQUNSLFdBQVc7TUFDWCxjQUFjO01BQ2QsZUFBZTtJQUNqQjtFQUNGO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQywrREFBK0Q7RUFDdkUsTUFBTSxPQUFPLDBCQUEwQixJQUFJLENBQ3pDO0VBRUYsYUFBYTtJQUFDLEtBQUssVUFBVTtJQUFFLEtBQUssSUFBSTtJQUFFLEtBQUssR0FBRztHQUFDLEVBQUU7SUFDbkQ7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUFhLEtBQUssSUFBSSxDQUFDO0lBQUUsT0FBTztFQUFRLElBQUk7SUFDMUMsVUFBVTtJQUNWLFNBQVM7RUFDWDtFQUNBLE1BQU0sT0FBTyxnQkFBZ0I7SUFDM0IsS0FBSyxVQUFZLENBQUM7UUFDaEIsTUFBTTtVQUNKLFdBQVc7VUFDWCxVQUFVO1lBQUM7Y0FDVCxZQUFZO2NBQ1osU0FBUztjQUNULGNBQWM7Y0FDZCxhQUFhO2NBQ2IsZ0JBQWdCO2NBQ2hCLGdCQUFnQjtjQUNoQixTQUFTO1lBQ1g7V0FBRTtVQUNGLGNBQWM7WUFBQztXQUFVO1FBQzNCO1FBQ0EsT0FBTztNQUNULENBQUM7RUFDSDtFQUNBLE1BQU0sU0FBUyxNQUFNLEtBQUssTUFBTTtJQUFFLE9BQU87RUFBUTtFQUNqRCxhQUFhLFFBQVE7SUFDbkIsV0FBVztJQUNYLFVBQVU7TUFBQztRQUNULFlBQVk7UUFDWixTQUFTO1FBQ1QsY0FBYztRQUNkLGdCQUFnQjtRQUNoQixhQUFhO01BQ2Y7S0FBRTtFQUNKO0VBQ0EsTUFBTSxPQUFPLHFCQUFxQixLQUFLLElBQUksRUFBRTtFQUM3QyxhQUFhLE1BQU0sTUFBTTtJQUN2QixTQUFTO01BQUUsV0FBVztJQUFNO0lBQzVCLE1BQU07TUFBQztRQUNMLFNBQVM7UUFDVCxjQUFjO1FBQ2QsZ0JBQWdCO1FBQ2hCLGFBQWE7TUFDZjtLQUFFO0VBQ0o7RUFDQSxPQUFPLENBQUMsS0FBSyxTQUFTLENBQUMsUUFBUSxRQUFRLENBQUM7QUFDMUM7QUFFQSxLQUFLLElBQUksQ0FBQyxzRUFBc0U7RUFDOUUsSUFBSSxVQUFVO0VBQ2QsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSztNQUNIO01BQ0EsSUFBSSxZQUFZLEdBQUc7UUFDakIsT0FBTztVQUNMLE9BQU87WUFBQztjQUFFLElBQUk7Y0FBVSxNQUFNO2NBQXFCLFdBQVc7WUFBSztXQUFFO1FBQ3ZFO01BQ0Y7TUFDQSxNQUFNLElBQUksTUFBTTtJQUNsQjtJQUNBLFNBQVMsVUFBWSxDQUFDO1FBQUUsUUFBUTtNQUFFLENBQUM7RUFDckM7RUFDQSxhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLGFBQWEsT0FBTyxLQUFLLEVBQUU7SUFDekI7TUFBRSxNQUFNO01BQXFCLElBQUk7SUFBSztJQUN0QztNQUFFLE1BQU07TUFBd0IsSUFBSTtJQUFNO0dBQzNDO0VBQ0QsYUFBYSxPQUFPLFdBQVcsQ0FBQyxFQUFFLENBQUMsSUFBSSxDQUFDLE9BQU8sRUFBRTtJQUFFLFFBQVE7RUFBRTtFQUM3RCxPQUFPLENBQUMsS0FBSyxTQUFTLENBQUMsUUFBUSxRQUFRLENBQUM7QUFDMUM7QUFFQSxLQUFLLElBQUksQ0FBQywwRUFBMEU7RUFDbEYsSUFBSSxPQUFPO0VBQ1gsSUFBSSxlQUFlO0VBQ25CLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssT0FBTztNQUNWLElBQUksRUFBRSxTQUFTLEdBQUc7UUFDaEIsT0FBTztVQUNMLE9BQU87WUFBQztjQUNOLElBQUk7Y0FDSixNQUFNO2NBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztnQkFBRSxPQUFPO2NBQVk7WUFDakQ7V0FBRTtRQUNKO01BQ0Y7TUFDQSxlQUFlLFNBQVMsSUFBSSxDQUFDLENBQUMsVUFDNUIsUUFBUSxJQUFJLEtBQUssU0FDaEIsV0FBVztNQUNkLE9BQU87UUFBRSxNQUFNO01BQWdDO0lBQ2pEO0lBQ0EsU0FBUyxVQUFZLENBQUM7UUFDcEIsT0FBTztRQUNQLFdBQVc7UUFDWCxVQUFVO1VBQUM7WUFDVCxZQUFZO1lBQ1osU0FBUztZQUNULFlBQVk7WUFDWixrQkFBa0I7WUFDbEIsZ0JBQ0U7VUFDSjtTQUFFO01BQ0osQ0FBQztFQUNIO0VBQ0EsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixPQUFPLGFBQWEsUUFBUSxDQUFDO0VBQzdCLE9BQU8sYUFBYSxRQUFRLENBQUM7RUFDN0IsT0FBTyxDQUFDLGFBQWEsUUFBUSxDQUFDO0VBQzlCLE1BQU0sV0FBVyxPQUFPLFdBQVcsQ0FBQyxFQUFFLENBQUMsSUFBSTtFQUczQyxhQUFhLFNBQVMsUUFBUSxDQUFDLEVBQUUsQ0FBQyxPQUFPLEVBQUU7QUFDN0M7QUFFQSxLQUFLLElBQUksQ0FBQywrREFBK0Q7RUFDdkUsSUFBSSxPQUFPO0VBQ1gsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSztNQUNILElBQUksRUFBRSxTQUFTLEdBQUc7UUFDaEIsT0FBTztVQUNMLE9BQU87WUFBQztjQUFFLElBQUk7Y0FBVSxNQUFNO2NBQXFCLFdBQVc7WUFBSztXQUFFO1FBQ3ZFO01BQ0Y7TUFDQSxNQUFNLElBQUksTUFBTTtJQUNsQjtJQUNBLFNBQVMsVUFBWSxDQUFDO1FBQUUsUUFBUTtNQUFFLENBQUM7RUFDckM7RUFDQSxhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLGFBQWEsT0FBTyxLQUFLLEVBQUU7SUFDekI7TUFBRSxNQUFNO01BQXFCLElBQUk7SUFBSztJQUN0QztNQUFFLE1BQU07TUFBNkIsSUFBSTtJQUFNO0dBQ2hEO0VBQ0QsYUFBYSxPQUFPLFdBQVcsQ0FBQyxFQUFFLENBQUMsSUFBSSxDQUFDLE9BQU8sRUFBRTtJQUFFLFFBQVE7RUFBRTtFQUM3RCxPQUFPLE9BQU8sSUFBSSxDQUFDLFVBQVUsQ0FBQztBQUNoQztBQUVBLEtBQUssSUFBSSxDQUFDLDhFQUE4RTtFQUN0RixJQUFJLE9BQU87RUFDWCxJQUFJLGFBQWE7RUFDakIsSUFBSSxrQkFBa0I7RUFDdEIsTUFBTSxXQUFXO0lBQ2YsSUFBSTtJQUNKLE1BQU07SUFDTixXQUFXLEtBQUssU0FBUyxDQUFDO01BQUUsT0FBTztJQUFZO0VBQ2pEO0VBQ0EsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxPQUFPO01BQ1Y7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLE9BQU87VUFBRSxPQUFPO1lBQUM7WUFBVTtjQUFFLEdBQUcsUUFBUTtjQUFFLElBQUk7WUFBWTtXQUFFO1FBQUM7TUFDL0Q7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLGtCQUFrQixTQUFTLElBQUksQ0FBQyxDQUFDLFVBQy9CLFFBQVEsSUFBSSxLQUFLLFlBQ2pCLFFBQVEsT0FBTyxDQUFDLFFBQVEsQ0FBQywwQ0FDekIsUUFBUSxPQUFPLENBQUMsUUFBUSxDQUN0QjtRQUdKLE9BQU87VUFBRSxPQUFPO1lBQUM7Y0FBRSxHQUFHLFFBQVE7Y0FBRSxJQUFJO1lBQVk7V0FBRTtRQUFDO01BQ3JEO01BQ0EsT0FBTztRQUFFLE1BQU07TUFBeUM7SUFDMUQ7SUFDQSxTQUFTO01BQ1A7TUFDQSxPQUFPO1FBQ0wsT0FBTztRQUNQLFVBQVU7VUFBQztZQUFFLElBQUk7WUFBYSxTQUFTO1lBQWEsWUFBWTtVQUFHO1NBQUU7TUFDdkU7SUFDRjtFQUNGO0VBQ0EsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixhQUFhLFlBQVk7RUFDekIsYUFBYSxpQkFBaUI7RUFDOUIsYUFBYSxPQUFPLFdBQVcsQ0FBQyxNQUFNLEVBQUU7RUFDeEMsYUFBYSxPQUFPLEtBQUssRUFBRTtJQUN6QjtNQUFFLE1BQU07TUFBa0IsSUFBSTtJQUFLO0lBQ25DO01BQUUsTUFBTTtNQUFrQixJQUFJO01BQU0sUUFBUTtJQUFLO0lBQ2pEO01BQUUsTUFBTTtNQUFrQixJQUFJO01BQU0sUUFBUTtJQUFLO0dBQ2xEO0FBQ0g7QUFFQSxLQUFLLElBQUksQ0FBQyw4REFBOEQ7RUFDdEUsSUFBSSxpQkFBaUI7RUFDckIsSUFBSSxPQUFPO0VBQ1gsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxPQUFPO01BQ1Y7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQUUsT0FBTztjQUFJO1lBQ3pDO1dBQUU7UUFDSjtNQUNGO01BQ0EsaUJBQWlCLEtBQUssU0FBUyxDQUFDO01BQ2hDLE9BQU87UUFBRSxNQUFNO01BQWdDO0lBQ2pEO0lBQ0EsU0FBUyxVQUFZLENBQUM7UUFDcEIsVUFBVSxNQUFNLElBQUksQ0FBQztVQUFFLFFBQVE7UUFBSSxHQUFHLENBQUMsR0FBRyxRQUFVLENBQUM7WUFDbkQsWUFBWSxDQUFDLHdCQUF3QixFQUNuQyxPQUFPLE9BQU8sUUFBUSxDQUFDLElBQUksTUFDM0I7WUFDRixTQUFTLENBQUMsUUFBUSxFQUFFLE9BQU87WUFDM0IsWUFBWTtZQUNaLGNBQWM7VUFDaEIsQ0FBQztNQUNILENBQUM7RUFDSDtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsT0FBTyxlQUFlLE1BQU0sR0FBRztFQUMvQixPQUFPLGVBQWUsTUFBTSxHQUFHO0VBQy9CLE9BQU8sQ0FBQyxlQUFlLFFBQVEsQ0FBQztFQUNoQyxPQUFPLGVBQWUsUUFBUSxDQUFDO0FBQ2pDO0FBRUEsS0FBSyxJQUFJLENBQUMsMEVBQTBFO0VBQ2xGLElBQUksT0FBTztFQUNYLElBQUksK0JBQStCO0VBQ25DLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssT0FBTyxXQUFXLFFBQVE7TUFDN0I7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLCtCQUErQixTQUFTLGVBQWU7TUFDekQ7TUFDQSxPQUFPLFNBQVMsSUFDWjtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSixJQUNFO1FBQUUsTUFBTTtNQUEwQztJQUN4RDtJQUNBLFNBQVMsVUFBWSxDQUFDO1FBQ3BCLFVBQVU7VUFBQztZQUFFLFNBQVM7WUFBYSxZQUFZO1VBQUU7U0FBRTtNQUNyRCxDQUFDO0lBQ0QsZUFBZTtFQUNqQjtFQUNBLGFBQWEsT0FBTyxLQUFLLEVBQUU7RUFDM0IsYUFBYSxPQUFPLEtBQUssQ0FBQyxFQUFFLENBQUMsQ0FBQyxJQUFJO0lBQ2hDLE1BQU07SUFDTixJQUFJO0VBQ047RUFDQSxhQUFhLDhCQUE4QjtFQUMzQyxPQUFPLE9BQU8sSUFBSSxDQUFDLFVBQVUsQ0FBQztBQUNoQztBQUVBLEtBQUssSUFBSSxDQUFDLHVFQUF1RTtFQUMvRSxNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixLQUFLLFVBQVksQ0FBQztRQUNoQixPQUFPO1VBQUM7WUFBRSxJQUFJO1lBQVUsTUFBTTtZQUFxQixXQUFXO1VBQUs7U0FBRTtNQUN2RSxDQUFDO0lBQ0QsU0FBUyxVQUFZLENBQUM7UUFBRSxRQUFRO01BQUUsQ0FBQztJQUNuQyxlQUFlO0VBQ2pCO0VBQ0EsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixhQUFhLE9BQU8sS0FBSyxDQUFDLEVBQUUsQ0FBQyxDQUFDLElBQUk7SUFDaEMsTUFBTTtJQUNOLElBQUk7RUFDTjtFQUNBLGFBQWEsT0FBTyxXQUFXLENBQUMsRUFBRSxDQUFDLElBQUksQ0FBQyxPQUFPLEVBQUU7SUFBRSxRQUFRO0VBQUU7RUFDN0QsT0FBTyxPQUFPLElBQUksQ0FBQyxVQUFVLENBQUM7QUFDaEM7QUFFQSxLQUFLLElBQUksQ0FBQyw0REFBNEQ7RUFDcEUsSUFBSSxhQUFhO0VBQ2pCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFBWSxDQUFDO1FBQ2hCLE9BQU87VUFDTDtZQUFFLElBQUk7WUFBVSxNQUFNO1lBQXFCLFdBQVc7VUFBSztVQUMzRDtZQUFFLElBQUk7WUFBVSxNQUFNO1lBQXVCLFdBQVc7VUFBSztTQUM5RDtNQUNILENBQUM7SUFDRCxTQUFTO01BQ1A7TUFDQSxPQUFPLENBQUM7SUFDVjtJQUNBLGNBQWM7RUFDaEI7RUFDQSxhQUFhLFlBQVk7RUFDekIsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixhQUFhLE9BQU8sS0FBSyxFQUFFO0lBQUM7TUFBRSxNQUFNO01BQW1CLElBQUk7SUFBTTtHQUFFO0FBQ3JFO0FBRUEsS0FBSyxJQUFJLENBQUMsdUVBQXVFO0VBQy9FLE1BQU0sYUFBeUIsRUFBRTtFQUNqQyxJQUFJLFdBQVc7RUFDZixJQUFJLGdCQUFnQjtFQUNwQixJQUFJLFFBQVE7RUFDWixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixrQkFBa0IsVUFBWSxDQUFDO1FBQzdCLE9BQU8sRUFBRTtRQUNULE9BQU87VUFBRSxhQUFhO1FBQUU7TUFDMUIsQ0FBQztJQUNELFNBQVMsT0FBTztNQUNkLElBQUksQUFBQyxPQUFvQyxnQkFBZ0IsR0FBRztRQUMxRCxnQkFBZ0I7TUFDbEI7SUFDRjtJQUNBLEtBQUssT0FBTyxXQUFXO01BQ3JCLFdBQVcsSUFBSSxDQUFDLE1BQU0sR0FBRyxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUk7TUFDN0M7TUFDQSxPQUFPLFVBQVUsSUFDYjtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSixJQUNFO1FBQUUsTUFBTTtNQUErQjtJQUM3QztJQUNBLFNBQVM7TUFDUCxXQUFXO01BQ1gsT0FBTyxDQUFDO0lBQ1Y7RUFDRjtFQUNBLE9BQU8sVUFBVSxDQUFDLEVBQUUsQ0FBQyxRQUFRLENBQUM7RUFDOUIsT0FBTyxDQUFDLFVBQVUsQ0FBQyxFQUFFLENBQUMsUUFBUSxDQUFDO0VBQy9CLE9BQU8sVUFBVSxDQUFDLEVBQUUsQ0FBQyxRQUFRLENBQUM7RUFDOUIsT0FBTyxDQUFDLFVBQVUsQ0FBQyxFQUFFLENBQUMsUUFBUSxDQUFDO0VBQy9CLGFBQWEsVUFBVTtFQUN2QixhQUFhLGVBQWU7RUFDNUIsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixhQUFhLE9BQU8sS0FBSyxDQUFDLEVBQUUsRUFBRTtJQUM1QixNQUFNO0lBQ04sSUFBSTtFQUNOO0FBQ0Y7QUFFQSxLQUFLLElBQUksQ0FBQyx3RUFBd0U7RUFDaEYsSUFBSSxhQUF1QixFQUFFO0VBQzdCLE1BQU0sY0FBYztJQUFDO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBb0I7R0FBRSxFQUFFO0lBQ3BFLGtCQUFrQixVQUFZLENBQUM7UUFBRSxPQUFPO1VBQUM7U0FBVTtNQUFDLENBQUM7SUFDckQsS0FBSyxPQUFPLFdBQVc7TUFDckIsYUFBYSxNQUFNLEdBQUcsQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJO01BQzFDLE9BQU87UUFBRSxNQUFNO01BQVE7SUFDekI7SUFDQSxTQUFTLFVBQVk7RUFDdkI7RUFDQSxPQUFPLFdBQVcsUUFBUSxDQUFDO0VBQzNCLE9BQU8sQ0FBQyxXQUFXLFFBQVEsQ0FBQztFQUM1QixPQUFPLENBQUMsV0FBVyxRQUFRLENBQUM7QUFDOUI7QUFFQSxLQUFLLElBQUksQ0FBQywrREFBK0Q7RUFDdkUsSUFBSSxhQUEwQixFQUFFO0VBQ2hDLElBQUksT0FBTztFQUNYLE1BQU0sY0FBYztJQUFDO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBc0I7R0FBRSxFQUFFO0lBQ3RFLGtCQUFrQixVQUFZLENBQUM7UUFBRSxPQUFPO1VBQUM7U0FBMkI7TUFBQyxDQUFDO0lBQ3RFLEtBQUssT0FBTyxXQUFXO01BQ3JCLGFBQWE7TUFDYjtNQUNBLElBQUksU0FBUyxHQUFHO1FBQ2QsT0FBTyxDQUFDLE1BQU0sSUFBSSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSztRQUMzQyxPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLE1BQU07Y0FDTixXQUFXO1lBQ2I7V0FBRTtRQUNKO01BQ0Y7TUFDQSxPQUFPO1FBQUUsTUFBTTtNQUE0QjtJQUM3QztJQUNBLFNBQVMsT0FBTyxPQUNkLEtBQUssSUFBSSxLQUFLLG1CQUNWO1FBQUUsT0FBTztRQUFHLFVBQVUsRUFBRTtRQUFFLFlBQVksRUFBRTtNQUFDLElBQ3pDO0VBQ1I7RUFDQSxhQUNFLFdBQVcsTUFBTSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSyxpQkFBaUIsR0FBRyxDQUFDLENBQUMsT0FDOUQsS0FBSyxJQUFJLEdBRVg7SUFBQztHQUEyQjtFQUU5QixPQUFPLFdBQVcsSUFBSSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSztBQUNqRDtBQUVBLEtBQUssSUFBSSxDQUFDLGlGQUFpRjtFQUN6RixNQUFNLE9BQU8sa0JBQWtCLElBQUksQ0FBQyxDQUFDLE9BQ25DLEtBQUssSUFBSSxLQUFLO0VBRWhCLElBQUksWUFBWTtFQUNoQixJQUFJLGFBQXNDLENBQUM7RUFDM0MsTUFBTSxPQUFPLGdCQUFnQjtJQUMzQixLQUFLLE9BQU8sTUFBTTtNQUNoQixZQUFZO01BQ1osYUFBYTtNQUNiLE9BQU87UUFDTCxNQUFNO1VBQUUsWUFBWTtVQUFXLFlBQVk7UUFBdUI7UUFDbEUsT0FBTztNQUNUO0lBQ0Y7RUFDRjtFQUNBLE1BQU0sS0FBSyxNQUFNO0lBQ2YsWUFBWTtJQUNaLFNBQVM7TUFBRSxZQUFZO0lBQUc7SUFDMUIsbUJBQW1CO01BQ2pCLElBQUk7TUFDSixTQUFTO01BQ1QsU0FBUztNQUNULFlBQVk7TUFDWixXQUFXO01BQ1gsYUFBYTtNQUNiLGdCQUFnQjtNQUNoQixnQkFBZ0I7TUFDaEIsS0FBSztNQUNMLE1BQU07TUFDTixrQkFBa0I7TUFDbEIsV0FBVztNQUNYLGFBQWE7TUFDYixjQUFjO01BQ2QscUJBQXFCO01BQ3JCLG9CQUFvQjtNQUNwQixrQkFBa0I7TUFDbEIsVUFBVTtNQUNWLFdBQVcsRUFBRTtJQUNmO0VBQ0Y7RUFDQSxhQUFhLFdBQVc7RUFDeEIsTUFBTSxVQUFVLFdBQVcsU0FBUztFQUNwQyxhQUFhLFFBQVEsVUFBVSxFQUFFO0VBQ2pDLGFBQWEsUUFBUSxPQUFPLEVBQUU7RUFDOUIsYUFBYSxRQUFRLE9BQU8sRUFBRTtFQUM5QixhQUFhLFFBQVEsU0FBUyxFQUFFO0VBQ2hDLGFBQWEsUUFBUSxFQUFFLEVBQUU7QUFDM0I7QUFFQSxLQUFLLElBQUksQ0FBQyxxRUFBcUU7RUFDN0UsTUFBTSxXQUFrQjtJQUFDO01BQ3ZCLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRTtFQUNGLElBQUksUUFBUTtFQUNaLElBQUksV0FBVztFQUNmLE1BQU0sU0FBUyxNQUFNLGNBQWMsVUFBVTtJQUMzQyxLQUFLLFVBQ0gsRUFBRSxVQUFVLElBQ1I7UUFDQSxPQUFPO1VBQUM7WUFBRSxJQUFJO1lBQVUsTUFBTTtZQUFxQixXQUFXO1VBQUs7U0FBRTtNQUN2RSxJQUNFO1FBQUUsTUFBTTtNQUE4QjtJQUM1QyxTQUFTO01BQ1A7TUFDQSxPQUFPO1FBQUUsUUFBUTtNQUFHO0lBQ3RCO0VBQ0Y7RUFDQSxhQUFhLFVBQVU7RUFDdkIsYUFBYSxPQUFPLFVBQVUsRUFBRTtFQUNoQyxhQUFhLE9BQU8sS0FBSyxFQUFFO0lBQUM7TUFBRSxNQUFNO01BQXFCLElBQUk7SUFBSztHQUFFO0VBQ3BFLGFBQWEsT0FBTyxXQUFXLEVBQUU7SUFBQztNQUNoQyxNQUFNO01BQ04sV0FBVztNQUNYLE1BQU07UUFBRSxTQUFTO1VBQUUsUUFBUTtRQUFHO1FBQUcsTUFBTSxFQUFFO01BQUM7SUFDNUM7R0FBRTtFQUNGLGFBQWEsT0FBTyxJQUFJLEVBQUU7RUFDMUIsT0FDRSxTQUFTLElBQUksQ0FBQyxDQUFDLFVBQ2IsUUFBUSxJQUFJLEtBQUssVUFBVSxRQUFRLE9BQU8sQ0FBQyxRQUFRLENBQUM7QUFHMUQ7QUFFQSxLQUFLLElBQUksQ0FBQyxrRUFBa0U7RUFDMUUsTUFBTSxVQUFvQixFQUFFO0VBQzVCLE1BQU0sY0FBYztJQUFDO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBWTtHQUFFLEVBQUU7SUFDNUQsS0FBSyxVQUFZLENBQUM7UUFBRSxNQUFNO1FBQVMsT0FBTztVQUFFLGFBQWE7UUFBRTtNQUFFLENBQUM7SUFDOUQsU0FBUztNQUNQLE1BQU0sSUFBSSxNQUFNO0lBQ2xCO0lBQ0EsU0FBUyxPQUFPLFFBQVE7TUFDdEIsUUFBUSxJQUFJLENBQUM7SUFDZjtFQUNGO0VBQ0EsYUFBYSxRQUFRLE1BQU0sRUFBRTtFQUM3QixPQUFPLE9BQU8sU0FBUyxDQUFDLE9BQU8sQ0FBQyxFQUFFLEtBQUssT0FBTyxDQUFDLEVBQUUsSUFBSTtBQUN2RDtBQUVBLEtBQUssSUFBSSxDQUFDLDhDQUE4QztFQUN0RCxNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFBRSxNQUFNO01BQVEsU0FBUztJQUFZO0dBQUUsRUFBRTtJQUMzRSxLQUFLLFVBQVksQ0FBQztRQUFFLE1BQU07TUFBUSxDQUFDO0lBQ25DLFNBQVM7TUFDUCxNQUFNLElBQUksTUFBTTtJQUNsQjtJQUNBLFNBQVM7TUFDUCxNQUFNLElBQUksTUFBTTtJQUNsQjtFQUNGO0VBQ0EsYUFBYSxPQUFPLElBQUksRUFBRTtBQUM1QjtBQUVBLEtBQUssSUFBSSxDQUFDLHNFQUFzRTtFQUM5RSxJQUFJLE9BQU87RUFDWCxNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixLQUFLLFVBQ0gsRUFBRSxTQUFTLElBQ1A7UUFDQSxPQUFPO1VBQ0w7WUFBRSxJQUFJO1lBQVUsTUFBTTtZQUFxQixXQUFXO1VBQUs7VUFDM0Q7WUFDRSxJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUNEO01BQ0gsSUFDRTtRQUFFLE1BQU07TUFBaUQ7SUFDL0QsU0FBUyxPQUFPO01BQ2QsSUFBSSxLQUFLLElBQUksS0FBSyw0QkFBNEI7UUFDNUMsTUFBTSxJQUFJLE1BQU07TUFDbEI7TUFDQSxPQUFPO1FBQUUsUUFBUTtNQUFHO0lBQ3RCO0VBQ0Y7RUFDQSxhQUFhLE9BQU8sS0FBSyxFQUFFO0VBQzNCLGFBQWEsT0FBTyxLQUFLLEVBQUU7SUFDekI7TUFBRSxNQUFNO01BQXFCLElBQUk7SUFBSztJQUN0QztNQUFFLE1BQU07TUFBNEIsSUFBSTtJQUFNO0dBQy9DO0VBQ0QsYUFDRSxPQUFPLElBQUksRUFDWDtFQUVGLGFBQWEsT0FBTyxXQUFXLENBQUMsTUFBTSxFQUFFO0FBQzFDO0FBRUEsS0FBSyxJQUFJLENBQUMsMERBQTBEO0VBQ2xFLElBQUksT0FBTztFQUNYLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFDSCxFQUFFLFNBQVMsSUFDUDtRQUNBLE9BQU87VUFBQztZQUFFLElBQUk7WUFBVSxNQUFNO1lBQXFCLFdBQVc7VUFBSztTQUFFO01BQ3ZFLElBQ0U7UUFBRSxNQUFNO01BQW9CO0lBQ2xDLFNBQVM7TUFDUCxNQUFNLElBQUksTUFBTTtJQUNsQjtFQUNGO0VBQ0EsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixhQUNFLE9BQU8sSUFBSSxFQUNYO0FBRUo7QUFFQSxLQUFLLElBQUksQ0FBQyxrRUFBa0U7RUFDMUUsSUFBSSxXQUFXO0VBQ2YsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxPQUFPLFdBQ1YsU0FBUyxJQUFJLENBQUMsQ0FBQyxVQUFZLFFBQVEsSUFBSSxLQUFLLFVBQ3hDO1FBQUUsTUFBTTtNQUFzQyxJQUM5QztRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSjtJQUNKLFNBQVM7TUFDUCxXQUFXO01BQ1gsT0FBTztRQUFFLFlBQVk7TUFBUztJQUNoQztFQUNGO0VBQ0EsYUFBYSxVQUFVO0VBQ3ZCLGFBQWEsT0FBTyxLQUFLLEVBQUU7SUFBQztNQUFFLE1BQU07TUFBNEIsSUFBSTtJQUFNO0dBQUU7QUFDOUU7QUFFQSxLQUFLLElBQUksQ0FBQyxrRkFBa0Y7RUFDMUYsSUFBSSxPQUFPO0VBQ1gsSUFBSSxXQUFXO0VBQ2YsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxVQUNILEVBQUUsU0FBUyxJQUNQO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7U0FBRTtNQUNKLElBQ0U7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUFFO01BQ0o7SUFDSixTQUFTLE9BQU87TUFDZDtNQUNBLE9BQU8sS0FBSyxJQUFJLEtBQUssa0JBQ2pCO1FBQUUsWUFBWTtRQUFrQixZQUFZO01BQXVCLElBQ25FO1FBQUUsVUFBVSxFQUFFO1FBQUUsWUFBWSxFQUFFO01BQUM7SUFDckM7RUFDRjtFQUNBLGFBQWEsTUFBTTtFQUNuQixhQUFhLFVBQVU7RUFDdkIsYUFBYSxPQUFPLEtBQUssQ0FBQyxHQUFHLENBQUMsQ0FBQyxRQUFVLE1BQU0sSUFBSSxHQUFHO0lBQ3BEO0lBQ0E7R0FDRDtFQUNELE9BQU8sT0FBTyxtQkFBbUIsS0FBSztFQUN0QyxNQUFNLGVBQWUsT0FBTyxtQkFBbUI7RUFDL0MsYUFBYSxhQUFhLFVBQVUsRUFBRTtFQUN0QyxhQUFhLGFBQWEsUUFBUSxDQUFDLE9BQU8sRUFBRTtBQUM5QztBQUVBLEtBQUssSUFBSSxDQUFDLHlFQUF5RTtFQUNqRixJQUFJO0VBQ0osTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxVQUFZLENBQUM7UUFDaEIsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXLEtBQUssU0FBUyxDQUFDO2NBQ3hCLE1BQU07Y0FDTixTQUFTO2NBQ1QsU0FBUztjQUNULFVBQVU7Y0FDVixVQUFVO2NBQ1YsU0FBUztjQUNULFNBQVM7WUFDWDtVQUNGO1NBQUU7TUFDSixDQUFDO0lBQ0QsU0FBUyxPQUFPLE1BQU07TUFDcEIsV0FBVztRQUFFLEtBQUssS0FBSyxHQUFHO1FBQUU7TUFBSztNQUNqQyxPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7TUFDZDtJQUNGO0VBQ0Y7RUFDQSxhQUFhLE9BQU8sS0FBSyxFQUFFO0lBQUM7TUFBRSxNQUFNO01BQTBCLElBQUk7SUFBSztHQUFFO0VBQ3pFLE9BQU87RUFDUCxhQUFhLFNBQVMsR0FBRyxFQUFFO0VBQzNCLGFBQWEsU0FBUyxJQUFJLEVBQUU7SUFDMUIsTUFBTTtJQUNOLFNBQVM7SUFDVCxTQUFTO0lBQ1QsVUFBVTtJQUNWLFVBQVU7SUFDVixTQUFTO0lBQ1QsU0FBUztFQUNYO0VBQ0EsYUFDRSwwQkFBMEIsSUFBSSxDQUFDLDJCQUEyQixLQUN4RCxTQUFTLElBQUksR0FFZjtJQUNFLFlBQVk7TUFDVixNQUFNO01BQ04sU0FBUztNQUNULFNBQVM7TUFDVCxVQUFVO01BQ1YsVUFBVTtNQUNWLFNBQVM7TUFDVCxTQUFTO0lBQ1g7RUFDRjtFQUVGLE1BQU0sZUFBZSxPQUFPLG1CQUFtQjtFQUMvQyxhQUFhLGFBQWEsUUFBUSxDQUFDLGNBQWMsRUFBRTtFQUNuRCxhQUFhLGFBQWEsUUFBUSxDQUFDLGlCQUFpQixFQUFFO0FBQ3hEO0FBRUEsS0FBSyxJQUFJLENBQUMsd0VBQXdFO0VBQ2hGLElBQUksV0FBVztFQUNmLE1BQU0sUUFBZ0UsRUFBRTtFQUN4RSxNQUFNLFlBQVk7RUFDbEIsTUFBTSxXQUFXO0VBQ2pCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFDSCxFQUFFLGFBQWEsSUFDWDtRQUNBLE9BQU87VUFDTDtZQUNFLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1VBQ0E7WUFDRSxJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUNEO01BQ0gsSUFDRTtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztjQUN4QixZQUFZO2NBQ1osV0FBVztjQUNYLHFCQUFxQjtjQUNyQixzQkFBc0I7WUFDeEI7VUFDRjtTQUFFO01BQ0o7SUFDSixTQUFTLE9BQU8sTUFBTTtNQUNwQixNQUFNLElBQUksQ0FBQztRQUFFLE1BQU0sS0FBSyxJQUFJO1FBQUU7TUFBSztNQUNuQyxJQUFJLEtBQUssSUFBSSxLQUFLLGtCQUFrQjtRQUNsQyxPQUFPO1VBQ0wsT0FBTztVQUNQLFVBQVU7WUFBQztjQUNULElBQUk7Y0FDSixTQUFTO2NBQ1QsU0FBUztZQUNYO1dBQUU7UUFDSjtNQUNGO01BQ0EsSUFBSSxLQUFLLElBQUksS0FBSyxpQ0FBaUM7UUFDakQsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixTQUFTO1lBQ1QsU0FBUztZQUNULFdBQVc7VUFDYjtTQUFFO01BQ0o7TUFDQSxPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7UUFDWixRQUFRO1VBQUUsUUFBUTtRQUFNO01BQzFCO0lBQ0Y7RUFDRjtFQUNBLGFBQWEsVUFBVTtFQUN2QixhQUFhLE1BQU0sR0FBRyxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksR0FBRztJQUMzQztJQUNBO0lBQ0E7R0FDRDtFQUNELGFBQWEsS0FBSyxDQUFDLEVBQUUsQ0FBQyxJQUFJLEVBQUU7SUFDMUIsWUFBWTtJQUNaLFdBQVc7SUFDWCxxQkFBcUI7SUFDckIsc0JBQXNCO0VBQ3hCO0VBQ0EsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLGFBQWEsV0FBVyxVQUFVLEVBQUU7RUFDcEMsYUFBYSxXQUFXLElBQUksRUFBRTtFQUM5QixhQUFhLFdBQVcsSUFBSSxDQUFDLEtBQUssQ0FBQyxFQUFFLENBQUMsSUFBSSxHQUFHO0lBQzNDLGNBQWM7SUFDZCxhQUFhO0lBQ2IsdUJBQXVCO0lBQ3ZCLHNCQUFzQjtJQUN0QixvQkFBb0I7SUFDcEIsd0JBQXdCO0lBQ3hCLDRCQUE0QjtJQUM1QiwwQkFBMEI7RUFDNUI7RUFDQSxNQUFNLGVBQWUsT0FBTyxtQkFBbUI7RUFDL0MsYUFBYSxhQUFhLFFBQVEsQ0FBQyxjQUFjLEVBQUU7RUFDbkQsYUFBYSxhQUFhLFFBQVEsQ0FBQyxZQUFZLEVBQUU7QUFDbkQ7QUFFQSxLQUFLLElBQUksQ0FBQyx5RUFBeUU7RUFDakYsSUFBSSxXQUFXO0VBQ2YsTUFBTSxRQUFrQixFQUFFO0VBQzFCLE1BQU0sWUFBWTtFQUNsQixNQUFNLFdBQVc7RUFDakIsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxVQUNILEVBQUUsYUFBYSxJQUNYO1FBQ0EsT0FBTztVQUNMO1lBQ0UsSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7VUFDQTtZQUNFLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQ0Q7TUFDSCxJQUNFO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXLEtBQUssU0FBUyxDQUFDO2NBQ3hCLFlBQVk7Y0FDWixXQUFXO2NBQ1gsY0FBYztZQUNoQjtVQUNGO1NBQUU7TUFDSjtJQUNKLFNBQVMsT0FBTyxNQUFNO01BQ3BCLE1BQU0sSUFBSSxDQUFDLEtBQUssSUFBSTtNQUNwQixJQUFJLEtBQUssSUFBSSxLQUFLLGtCQUFrQjtRQUNsQyxPQUFPO1VBQ0wsT0FBTztVQUNQLFVBQVU7WUFBQztjQUNULElBQUk7Y0FDSixTQUFTO2NBQ1QsU0FBUztZQUNYO1dBQUU7UUFDSjtNQUNGO01BQ0EsSUFBSSxLQUFLLElBQUksS0FBSyxpQ0FBaUM7UUFDakQsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLFNBQVM7WUFDVCxTQUFTO1lBQ1QsV0FBVztVQUNiO1NBQUU7TUFDSjtNQUNBLGFBQWEsTUFBTTtRQUNqQixZQUFZO1FBQ1osV0FBVztRQUNYLGNBQWM7TUFDaEI7TUFDQSxPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7UUFDWixRQUFRO1VBQUUsUUFBUTtVQUFNLGNBQWM7UUFBSztNQUM3QztJQUNGO0VBQ0Y7RUFDQSxhQUFhLE9BQU87SUFDbEI7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FDL0M7RUFFRixPQUFPO0VBQ1AsYUFBYSxXQUFXLFVBQVUsRUFBRTtFQUNwQyxhQUFhLFdBQVcsSUFBSSxFQUFFO0VBQzlCLGFBQWEsV0FBVyxHQUFHLEVBQUU7RUFDN0IsTUFBTSxlQUFlLE9BQU8sbUJBQW1CO0VBQy9DLGFBQWEsYUFBYSxRQUFRLENBQUMsWUFBWSxFQUFFO0VBQ2pELGFBQWEsYUFBYSxRQUFRLENBQUMsS0FBSyxFQUFFO0VBQzFDLGFBQWEsYUFBYSxRQUFRLENBQUMsY0FBYyxFQUFFO0FBQ3JEO0FBRUEsS0FBSyxJQUFJLENBQUMsK0RBQStEO0VBQ3ZFLElBQUksV0FBVztFQUNmLE1BQU0sUUFBZ0UsRUFBRTtFQUN4RSxNQUFNLFlBQVk7RUFDbEIsTUFBTSxXQUFXO0VBQ2pCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFDSCxFQUFFLGFBQWEsSUFDWDtRQUNBLE9BQU87VUFDTDtZQUNFLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1VBQ0E7WUFDRSxJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUNEO01BQ0gsSUFDRTtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztjQUN4QixZQUFZO2NBQ1osV0FBVztjQUNYLGdCQUFnQjtjQUNoQixnQkFBZ0I7WUFDbEI7VUFDRjtTQUFFO01BQ0o7SUFDSixTQUFTLE9BQU8sTUFBTTtNQUNwQixNQUFNLElBQUksQ0FBQztRQUFFLE1BQU0sS0FBSyxJQUFJO1FBQUU7TUFBSztNQUNuQyxJQUFJLEtBQUssSUFBSSxLQUFLLGtCQUFrQjtRQUNsQyxPQUFPO1VBQ0wsT0FBTztVQUNQLFVBQVU7WUFBQztjQUNULElBQUk7Y0FDSixTQUFTO2NBQ1QsU0FBUztjQUNULFdBQVc7WUFDYjtXQUFFO1FBQ0o7TUFDRjtNQUNBLElBQUksS0FBSyxJQUFJLEtBQUssaUNBQWlDO1FBQ2pELE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixTQUFTO1lBQ1QsU0FBUztZQUNULFdBQVc7VUFDYjtTQUFFO01BQ0o7TUFDQSxPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7UUFDWixRQUFRO1VBQUUsUUFBUTtVQUFNLGdCQUFnQjtRQUFHO1FBQzNDLFlBQVk7UUFDWixpQkFBaUI7TUFDbkI7SUFDRjtFQUNGO0VBQ0EsYUFBYSxNQUFNLEdBQUcsQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLEdBQUc7SUFDM0M7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUFhLEtBQUssQ0FBQyxFQUFFLENBQUMsSUFBSSxFQUFFO0lBQzFCLFlBQVk7SUFDWixXQUFXO0lBQ1gsZ0JBQWdCO0lBQ2hCLGdCQUFnQjtFQUNsQjtFQUNBLE1BQU0sYUFBYSwwQkFBMEIsSUFBSSxDQUMvQztFQUVGLE9BQU87RUFDUCxhQUFhLFdBQVcsVUFBVSxFQUFFO0VBQ3BDLGFBQWEsV0FBVyxJQUFJLEVBQUU7RUFDOUIsYUFBYSxXQUFXLEdBQUcsRUFBRTtFQUM3QixhQUFhLFdBQVcsSUFBSSxDQUFDLEtBQUssQ0FBQyxFQUFFLENBQUMsSUFBSSxHQUFHO0lBQzNDLGNBQWM7SUFDZCxhQUFhO0lBQ2Isa0JBQWtCO0lBQ2xCLGtCQUFrQjtFQUNwQjtFQUNBLE1BQU0sZUFBZSxPQUFPLG1CQUFtQjtFQUMvQyxhQUFhLGFBQWEsUUFBUSxDQUFDLGNBQWMsRUFBRTtFQUNuRCxhQUFhLGFBQWEsUUFBUSxDQUFDLEtBQUssRUFBRTtBQUM1QztBQUVBLEtBQUssSUFBSSxDQUFDLDBFQUEwRTtFQUNsRixJQUFJLFdBQVc7RUFDZixJQUFJLG1CQUFtQjtFQUN2QixNQUFNLFlBQVk7RUFDbEIsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxVQUNILEVBQUUsYUFBYSxJQUNYO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7U0FBRTtNQUNKLElBQ0UsYUFBYSxJQUNiO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXLEtBQUssU0FBUyxDQUFDO2NBQUUsWUFBWTtZQUFVO1VBQ3BEO1NBQUU7TUFDSixJQUNFO1FBQUUsTUFBTTtNQUFtQztJQUNqRCxTQUFTLE9BQU87TUFDZCxJQUFJLEtBQUssSUFBSSxLQUFLLGtCQUFrQjtRQUNsQyxPQUFPO1VBQ0wsT0FBTztVQUNQLFVBQVU7WUFBQztjQUFFLElBQUk7Y0FBVyxTQUFTO1lBQWE7V0FBRTtRQUN0RDtNQUNGO01BQ0E7TUFDQSxPQUFPO1FBQ0wsU0FBUztVQUNQLElBQUk7VUFDSixTQUFTO1VBQ1QsWUFBWTtVQUNaLGVBQWU7UUFDakI7UUFDQSxhQUFhO1FBQ2IsYUFBYTtRQUNiLFFBQVE7VUFBQztZQUNQLElBQUk7WUFDSixTQUFTO1lBQ1QsZ0JBQWdCO1lBQ2hCLFlBQVk7WUFDWixZQUFZO1lBQ1osYUFBYTtZQUNiLFFBQVE7Y0FBQztnQkFDUCxJQUFJO2dCQUNKLFNBQVM7Z0JBQ1QsYUFBYTtnQkFDYixZQUFZO2NBQ2Q7YUFBRTtVQUNKO1NBQUU7TUFDSjtJQUNGO0VBQ0Y7RUFDQSxhQUFhLFVBQVU7RUFDdkIsYUFBYSxrQkFBa0I7RUFDL0IsYUFBYSxPQUFPLEtBQUssQ0FBQyxHQUFHLENBQUMsQ0FBQyxRQUFVLE1BQU0sSUFBSSxHQUFHO0lBQ3BEO0lBQ0E7R0FDRDtFQUNELGFBQWEsT0FBTyxXQUFXLENBQUMsRUFBRSxDQUFDLFNBQVMsRUFBRTtFQUM5QyxhQUFhLE9BQU8sV0FBVyxDQUFDLEVBQUUsQ0FBQyxJQUFJLENBQUMsSUFBSSxFQUFFO0lBQUM7TUFDN0MsaUJBQWlCO01BQ2pCLGlCQUFpQjtNQUNqQixnQkFBZ0I7TUFDaEIsYUFBYTtNQUNiLFNBQVM7TUFDVCxTQUFTO01BQ1QsYUFBYTtNQUNiLFlBQVk7SUFDZDtHQUFFO0VBQ0YsTUFBTSxZQUFZLE9BQU8sbUJBQW1CO0VBQzVDLGFBQWEsVUFBVSxlQUFlLENBQUMsT0FBTyxDQUFDLE9BQU8sRUFBRTtFQUN4RCxhQUFhLFVBQVUsZUFBZSxDQUFDLE1BQU0sQ0FBQyxFQUFFLENBQUMsTUFBTSxDQUFDLEVBQUUsQ0FBQyxXQUFXLEVBQUU7QUFDMUU7QUFFQSxLQUFLLElBQUksQ0FBQyx5RkFBeUY7RUFDakcsSUFBSSxXQUFXO0VBQ2YsTUFBTSxXQUFxQixFQUFFO0VBQzdCLE1BQU0sWUFBWTtFQUNsQixNQUFNLFVBQVU7RUFDaEIsTUFBTSxVQUFVO0VBQ2hCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUs7TUFDSDtNQUNBLElBQUksYUFBYSxHQUFHO1FBQ2xCLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVc7WUFDYjtXQUFFO1FBQ0o7TUFDRjtNQUNBLElBQUksYUFBYSxHQUFHO1FBQ2xCLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Z0JBQUUsWUFBWTtjQUFVO1lBQ3BEO1dBQUU7UUFDSjtNQUNGO01BQ0EsT0FBTztRQUNMLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztjQUN4QixZQUFZO2NBQ1osVUFBVTtjQUNWLGFBQWE7WUFDZjtVQUNGO1NBQUU7TUFDSjtJQUNGO0lBQ0EsU0FBUyxPQUFPLE1BQU07TUFDcEIsU0FBUyxJQUFJLENBQUMsS0FBSyxJQUFJO01BQ3ZCLElBQUksS0FBSyxJQUFJLEtBQUssa0JBQWtCO1FBQ2xDLE9BQU87VUFDTCxPQUFPO1VBQ1AsVUFBVTtZQUFDO2NBQUUsSUFBSTtjQUFXLFNBQVM7WUFBYTtXQUFFO1FBQ3REO01BQ0Y7TUFDQSxJQUFJLEtBQUssSUFBSSxLQUFLLHVCQUF1QjtRQUN2QyxPQUFPO1VBQ0wsU0FBUztZQUFFLElBQUk7WUFBVyxTQUFTO1VBQWE7VUFDaEQsUUFBUTtZQUFDO2NBQ1AsSUFBSTtjQUNKLFNBQVM7Y0FDVCxRQUFRO2dCQUFDO2tCQUNQLElBQUk7a0JBQ0osU0FBUztrQkFDVCxhQUFhO2tCQUNiLG1CQUFtQjtnQkFDckI7ZUFBRTtZQUNKO1dBQUU7VUFDRixhQUFhO1VBQ2IsYUFBYTtVQUNiLFdBQVc7UUFDYjtNQUNGO01BQ0EsYUFBYSxNQUFNO1FBQ2pCLFlBQVk7UUFDWixVQUFVO1FBQ1YsYUFBYTtNQUNmO01BQ0EsT0FBTztRQUNMLFlBQVk7UUFDWixZQUFZO1FBQ1osUUFBUTtVQUNOLGdCQUFnQjtVQUNoQixlQUFlO1VBQ2YsaUJBQWlCO1FBQ25CO1FBQ0EsaUJBQWlCO1FBQ2pCLGVBQWU7UUFDZixlQUFlO1FBQ2YsYUFBYTtNQUNmO0lBQ0Y7RUFDRjtFQUNBLGFBQWEsVUFBVTtFQUN2QixhQUFhLFVBQVU7SUFDckI7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxNQUFNLGFBQWEsMEJBQTBCLElBQUksQ0FDL0M7RUFFRixPQUFPO0VBQ1AsYUFBYTtJQUFDLFdBQVcsVUFBVTtJQUFFLFdBQVcsSUFBSTtJQUFFLFdBQVcsR0FBRztHQUFDLEVBQUU7SUFDckU7SUFDQTtJQUNBO0dBQ0Q7RUFDRCxhQUNFLFdBQVcsSUFBSSxDQUFDO0lBQ2QsWUFBWTtJQUNaLFVBQVU7SUFDVixhQUFhO0VBQ2YsSUFDQTtJQUNFLGNBQWM7SUFDZCxZQUFZO0lBQ1osZUFBZTtFQUNqQjtFQUVGLE1BQU0sZUFBZSxPQUFPLG1CQUFtQjtFQUMvQyxhQUFhLGFBQWEsUUFBUSxDQUFDLEtBQUssRUFBRTtFQUMxQyxhQUFhLGFBQWEsUUFBUSxDQUFDLGFBQWEsRUFBRTtFQUNsRCxhQUFhLGFBQWEsTUFBTSxDQUFDLGNBQWMsRUFBRTtBQUNuRDtBQUVBLEtBQUssSUFBSSxDQUFDLHFEQUFxRDtFQUM3RCxJQUFJLE9BQU87RUFDWCxJQUFJLG9CQUFvQjtFQUN4QixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFDbEMsTUFBTTtNQUNOLFNBQVM7SUFDWDtHQUFFLEVBQUU7SUFDRixLQUFLO01BQ0g7TUFDQSxJQUFJLFNBQVMsR0FBRztRQUNkLE9BQU87VUFDTCxPQUFPO1lBQUM7Y0FDTixJQUFJO2NBQ0osTUFBTTtjQUNOLFdBQVc7WUFDYjtXQUFFO1FBQ0o7TUFDRjtNQUNBLElBQUksU0FBUyxHQUFHO1FBQ2QsT0FBTztVQUNMLE9BQU87WUFBQztjQUNOLElBQUk7Y0FDSixNQUFNO2NBQ04sV0FBVztZQUNiO1dBQUU7UUFDSjtNQUNGO01BQ0EsT0FBTztRQUNMLE1BQU07TUFDUjtJQUNGO0lBQ0EsU0FBUyxPQUFPO01BQ2QsSUFBSSxLQUFLLElBQUksS0FBSyxpQkFBaUI7TUFDbkMsT0FBTyxLQUFLLElBQUksS0FBSyxtQkFDakI7UUFBRSxVQUFVO1VBQUM7WUFBRSxJQUFJO1lBQVksU0FBUztVQUFRO1NBQUU7UUFBRSxZQUFZLEVBQUU7TUFBQyxJQUNuRTtRQUFFLFlBQVk7TUFBbUI7SUFDdkM7RUFDRjtFQUNBLGFBQWEsbUJBQW1CO0VBQ2hDLGFBQWEsT0FBTyxLQUFLLENBQUMsRUFBRSxDQUFDLENBQUMsSUFBSSxJQUFJO0FBQ3hDO0FBRUEsS0FBSyxJQUFJLENBQUMscUVBQXFFO0VBQzdFLElBQUksT0FBTztFQUNYLElBQUksb0JBQW9CO0VBQ3hCLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUs7TUFDSDtNQUNBLElBQUksU0FBUyxHQUFHO1FBQ2QsT0FBTztVQUNMLE9BQU87WUFBQztjQUNOLElBQUk7Y0FDSixNQUFNO2NBQ04sV0FBVztZQUNiO1dBQUU7UUFDSjtNQUNGO01BQ0EsSUFBSSxTQUFTLEdBQUc7UUFDZCxPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLE1BQU07Y0FDTixXQUFXO1lBQ2I7V0FBRTtRQUNKO01BQ0Y7TUFDQSxPQUFPO1FBQUUsTUFBTTtNQUFxRDtJQUN0RTtJQUNBLFNBQVMsT0FBTztNQUNkLElBQUksS0FBSyxJQUFJLEtBQUssaUJBQWlCO01BQ25DLE9BQU8sS0FBSyxJQUFJLEtBQUssbUJBQ2pCO1FBQUUsVUFBVTtVQUFDO1lBQUUsSUFBSTtVQUFNO1NBQUU7UUFBRSxZQUFZLEVBQUU7UUFBRSxPQUFPO01BQUUsSUFDdEQ7UUFBRSxZQUFZO01BQWlCO0lBQ3JDO0VBQ0Y7RUFDQSxhQUFhLG1CQUFtQjtFQUNoQyxhQUFhLE9BQU8sS0FBSyxDQUFDLEVBQUUsQ0FBQyxDQUFDLElBQUksSUFBSTtBQUN4QztBQUVBLEtBQUssSUFBSSxDQUFDLDRFQUE0RTtFQUNwRixJQUFJLE9BQU87RUFDWCxNQUFNLFdBQTREO0lBQ2hFLGFBQWE7RUFDZjtFQUNBLE1BQU0sVUFBVTtJQUNkLElBQUk7SUFDSixTQUFTO0lBQ1QsU0FBUztJQUNULFlBQVk7SUFDWixXQUFXO0lBQ1gsYUFBYTtJQUNiLGtCQUFrQjtJQUNsQixnQkFBZ0I7SUFDaEIsZ0JBQWdCO0lBQ2hCLEtBQUs7SUFDTCxNQUFNO0lBQ04sa0JBQWtCO0lBQ2xCLFdBQVc7SUFDWCxhQUFhO0lBQ2IsY0FBYztJQUNkLHFCQUFxQjtJQUNyQixvQkFBb0I7SUFDcEIsa0JBQWtCO0lBQ2xCLFVBQVU7SUFDVixXQUFXLEVBQUU7RUFDZjtFQUNBLE1BQU0sU0FBUyxNQUFNLGNBQWM7SUFBQztNQUNsQyxNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUs7TUFDSDtNQUNBLE9BQU8sU0FBUyxJQUNaO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7U0FBRTtNQUNKLElBQ0U7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQ0UsQ0FBQyxlQUFlLEVBQUUsUUFBUSxFQUFFLENBQUMsOEJBQThCLENBQUM7VUFDaEU7U0FBRTtNQUNKO0lBQ0o7SUFDQSxTQUFTLE9BQU8sTUFBTTtNQUNwQixJQUFJLEtBQUssSUFBSSxLQUFLLGtCQUFrQjtRQUNsQyxPQUFPO1VBQUUsVUFBVTtZQUFDO1dBQVE7VUFBRSxZQUFZLEVBQUU7UUFBQztNQUMvQztNQUNBLFNBQVMsV0FBVyxHQUFHO01BQ3ZCLE9BQU87UUFDTCxZQUFZO1FBQ1osWUFBWTtNQUNkO0lBQ0Y7RUFDRjtFQUNBLE9BQU8sT0FBTyxtQkFBbUIsS0FBSztFQUN0QyxPQUFPLFNBQVMsV0FBVyxLQUFLO0VBQ2hDLGFBQ0UsQUFBQyxTQUFTLFdBQVcsQ0FBQyxpQkFBaUIsQ0FBNkIsRUFBRSxFQUN0RSxRQUFRLEVBQUU7RUFFWixNQUFNLGVBQWUsT0FBTyxtQkFBbUI7RUFDL0MsYUFBYSxhQUFhLFFBQVEsQ0FBQyxPQUFPLEVBQUU7SUFBRSxZQUFZO0VBQUc7RUFDN0QsYUFBYSxhQUFhLFFBQVEsQ0FBQyxNQUFNLENBQUMsVUFBVSxFQUFFO0VBQ3RELGFBQWEsYUFBYSxRQUFRLENBQUMsb0JBQW9CLEVBQUU7QUFDM0Q7QUFFQSxLQUFLLElBQUksQ0FBQyxzRUFBc0U7RUFDOUUsSUFBSSxPQUFPO0VBQ1gsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSztNQUNIO01BQ0EsT0FBTyxTQUFTLElBQ1o7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVc7VUFDYjtTQUFFO01BQ0osSUFDRTtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSjtJQUNKO0lBQ0EsU0FBUyxPQUFPLE9BQ2QsS0FBSyxJQUFJLEtBQUssbUJBQW1CO1FBQUUsVUFBVSxFQUFFO1FBQUUsWUFBWSxFQUFFO01BQUMsSUFBSTtRQUNsRSxZQUFZO1FBQ1osWUFBWTtNQUNkO0VBQ0o7RUFDQSxPQUFPLE9BQU8sbUJBQW1CLEtBQUs7RUFDdEMsTUFBTSxlQUFlLE9BQU8sbUJBQW1CO0VBQy9DLGFBQWEsYUFBYSxRQUFRLENBQUMsU0FBUyxFQUFFO0VBQzlDLGFBQWEsYUFBYSxRQUFRLENBQUMsY0FBYyxFQUFFO0FBQ3JEO0FBRUEsS0FBSyxJQUFJLENBQUMsb0ZBQW9GO0VBQzVGLElBQUksT0FBTztFQUNYLElBQUk7RUFDSixNQUFNLGFBQWE7RUFDbkIsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxVQUNILEVBQUUsU0FBUyxJQUNQO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7U0FBRTtNQUNKLElBQ0U7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Y0FDeEIsYUFBYTtjQUNiLFNBQVM7Z0JBQUUsU0FBUztjQUFnQjtZQUN0QztVQUNGO1NBQUU7TUFDSjtJQUNKLFNBQVMsT0FBTyxNQUFNO01BQ3BCLElBQUksS0FBSyxJQUFJLEtBQUsscUJBQXFCO1FBQ3JDLE9BQU87VUFDTCxZQUFZO1lBQUM7Y0FDWCxJQUFJO2NBQ0osU0FBUztjQUNULFNBQVM7Y0FDVCxnQkFBZ0I7Y0FDaEIsZ0JBQWdCO2NBQ2hCLFdBQVc7WUFDYjtXQUFFO1VBQ0YsT0FBTztVQUNQLFdBQVc7UUFDYjtNQUNGO01BQ0EsZ0JBQWdCO01BQ2hCLE9BQU87UUFDTCxZQUFZO1FBQ1osWUFBWTtRQUNaLFlBQVk7VUFDVixJQUFJO1VBQ0osU0FBUztVQUNULFNBQVM7VUFDVCxnQkFBZ0I7VUFDaEIsZ0JBQWdCO1FBQ2xCO01BQ0Y7SUFDRjtFQUNGO0VBQ0EsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLGFBQWEsV0FBVyxVQUFVLEVBQUU7RUFDcEMsYUFBYSxXQUFXLElBQUksRUFBRTtFQUM5QixhQUFhLFdBQVcsSUFBSSxDQUFDLGdCQUFpQjtJQUM1QyxlQUFlO0lBQ2YsV0FBVztNQUNULFNBQVM7TUFDVCxTQUFTO01BQ1QsZ0JBQWdCO01BQ2hCLGdCQUFnQjtJQUNsQjtFQUNGO0VBQ0EsTUFBTSxlQUFlLE9BQU8sbUJBQW1CO0VBQy9DLGFBQWEsYUFBYSxRQUFRLENBQUMsZUFBZSxFQUFFO0lBQ2xELFNBQVM7SUFDVCxTQUFTO0lBQ1QsZ0JBQWdCO0lBQ2hCLGdCQUFnQjtFQUNsQjtFQUNBLGFBQWEsYUFBYSxRQUFRLENBQUMsT0FBTyxFQUFFO0lBQUUsU0FBUztFQUFnQjtBQUN6RTtBQUVBLEtBQUssSUFBSSxDQUFDLGlFQUFpRTtFQUN6RSxJQUFJLE9BQU87RUFDWCxNQUFNLGFBQWE7RUFDbkIsTUFBTSxTQUFTLE1BQU0sY0FBYztJQUFDO01BQ2xDLE1BQU07TUFDTixTQUFTO0lBQ1g7R0FBRSxFQUFFO0lBQ0YsS0FBSyxVQUNILEVBQUUsU0FBUyxJQUNQO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXO1VBQ2I7U0FBRTtNQUNKLElBQ0U7UUFDQSxPQUFPO1VBQUM7WUFDTixJQUFJO1lBQ0osTUFBTTtZQUNOLFdBQVcsS0FBSyxTQUFTLENBQUM7Y0FDeEIsYUFBYTtjQUNiLFdBQVc7WUFDYjtVQUNGO1NBQUU7TUFDSjtJQUNKLFNBQVMsT0FBTyxNQUFNO01BQ3BCLElBQUksS0FBSyxJQUFJLEtBQUsscUJBQXFCO1FBQ3JDLE9BQU87VUFDTCxZQUFZO1lBQUM7Y0FDWCxJQUFJO2NBQ0osU0FBUztjQUNULFNBQVM7Y0FDVCxnQkFBZ0I7Y0FDaEIsZ0JBQWdCO2NBQ2hCLFdBQVc7WUFDYjtXQUFFO1VBQ0YsT0FBTztVQUNQLFdBQVc7UUFDYjtNQUNGO01BQ0EsYUFBYSxNQUFNO1FBQUUsYUFBYTtRQUFZLFdBQVc7TUFBTTtNQUMvRCxPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7UUFDWixrQkFBa0I7TUFDcEI7SUFDRjtFQUNGO0VBQ0EsTUFBTSxhQUFhLDBCQUEwQixJQUFJLENBQUM7RUFDbEQsT0FBTztFQUNQLGFBQWEsV0FBVyxVQUFVLEVBQUU7RUFDcEMsYUFBYSxXQUFXLElBQUksRUFBRTtFQUM5QixhQUFhLFdBQVcsSUFBSSxDQUFDO0lBQUUsYUFBYTtJQUFZLFdBQVc7RUFBTSxJQUFJO0lBQzNFLGVBQWU7SUFDZixhQUFhO0VBQ2Y7RUFDQSxNQUFNLGVBQWUsT0FBTyxtQkFBbUI7RUFDL0MsYUFBYSxhQUFhLFFBQVEsQ0FBQyxnQkFBZ0IsRUFBRTtFQUNyRCxhQUFhLGFBQWEsUUFBUSxDQUFDLFNBQVMsRUFBRTtFQUM5QyxhQUFhLGFBQWEsUUFBUSxDQUFDLE9BQU8sRUFBRTtBQUM5QztBQUVBLEtBQUssSUFBSSxDQUFDLGlFQUFpRTtFQUN6RSxNQUFNLFNBQVM7RUFDZixNQUFNLFdBQVc7RUFDakIsSUFBSSxPQUFPO0VBQ1gsSUFBSSxhQUFhO0VBQ2pCLElBQUk7RUFDSixNQUFNLFNBQVMsTUFBTSxjQUNuQjtJQUFDO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBa0M7R0FBRSxFQUM5RDtJQUNFLEtBQUssT0FBTztNQUNWO01BQ0EsSUFBSSxTQUFTLEdBQUc7UUFDZCxNQUFNLFdBQVcsU0FBUyxNQUFNLENBQUMsQ0FBQyxVQUFZLFFBQVEsSUFBSSxLQUFLLFFBQzVELEVBQUUsQ0FBQyxDQUFDO1FBQ1Asb0JBQW9CLFVBQVU7TUFDaEM7TUFDQSxPQUFPLFNBQVMsSUFDWjtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVztVQUNiO1NBQUU7TUFDSixJQUNFLFNBQVMsSUFDVDtRQUNBLE9BQU87VUFBQztZQUNOLElBQUk7WUFDSixNQUFNO1lBQ04sV0FBVyxLQUFLLFNBQVMsQ0FBQztjQUN4QixPQUFPO2NBQ1AsV0FBVztZQUNiO1VBQ0Y7U0FBRTtNQUNKLElBQ0UsU0FBUyxJQUNUO1FBQ0EsT0FBTztVQUFDO1lBQ04sSUFBSTtZQUNKLE1BQU07WUFDTixXQUFXLEtBQUssU0FBUyxDQUFDO2NBQ3hCLFNBQVM7Y0FDVCxXQUFXO2NBQ1gsU0FBUztnQkFBRSxrQkFBa0I7Y0FBRztZQUNsQztVQUNGO1NBQUU7TUFDSixJQUNFO1FBQUUsTUFBTTtNQUFpQjtJQUMvQjtJQUNBLFNBQVMsT0FBTyxNQUFNO01BQ3BCO01BQ0EsSUFBSSxLQUFLLElBQUksS0FBSyxrQ0FBa0M7UUFDbEQsT0FBTztVQUNMLE9BQU87VUFDUCxVQUFVO1VBQ1YsVUFBVTtZQUFDO2NBQ1QsSUFBSTtjQUNKLFNBQVM7Y0FDVCxXQUFXO1lBQ2I7V0FBRTtRQUNKO01BQ0Y7TUFDQSxJQUFJLEtBQUssSUFBSSxLQUFLLHlCQUF5QjtRQUN6QyxPQUFPO1VBQ0wsT0FBTztZQUFDO2NBQ04sSUFBSTtjQUNKLFNBQVM7Y0FDVCxTQUFTO2NBQ1QsWUFBWTtnQkFBQztlQUFTO2NBQ3RCLGNBQWM7Z0JBQUM7ZUFBaUI7Y0FDaEMsY0FBYztjQUNkLGtCQUFrQjtjQUNsQixXQUFXO1lBQ2I7V0FBRTtVQUNGLE9BQU87VUFDUCxPQUFPO1VBQ1AsV0FBVztVQUNYLFdBQVc7UUFDYjtNQUNGO01BQ0EsYUFBYSxLQUFLLElBQUksRUFBRTtNQUN4QixhQUFhLE1BQU07UUFDakIsU0FBUztRQUNULFdBQVc7UUFDWCxTQUFTO1VBQUUsa0JBQWtCO1FBQUc7TUFDbEM7TUFDQSxPQUFPO1FBQ0wsWUFBWTtRQUNaLFlBQVk7UUFDWixRQUFRO1VBQUUsa0JBQWtCO1FBQUc7UUFDL0IsT0FBTztVQUFFLGtCQUFrQjtRQUFHO1FBQzlCLFVBQVU7VUFDUixXQUFXO1VBQ1gsU0FBUztZQUFFLGtCQUFrQjtVQUFHO1VBQ2hDLFNBQVM7VUFDVCxTQUFTO1FBQ1g7TUFDRjtJQUNGO0VBQ0Y7RUFFRixJQUFJLGVBQWUsR0FBRztJQUNwQixNQUFNLElBQUksTUFBTSxLQUFLLFNBQVMsQ0FBQztNQUM3QjtNQUNBO01BQ0EsT0FBTyxPQUFPLEtBQUs7TUFDbkIsT0FBTyxPQUFPLEtBQUs7TUFDbkIsTUFBTSxPQUFPLElBQUk7SUFDbkI7RUFDRjtFQUNBLElBQUksQ0FBQyxPQUFPLG1CQUFtQixFQUFFO0lBQy9CLE1BQU0sSUFBSSxNQUFNLEtBQUssU0FBUyxDQUFDO01BQzdCLE9BQU8sT0FBTyxLQUFLO01BQ25CLE9BQU8sT0FBTyxLQUFLO01BQ25CLE1BQU0sT0FBTyxJQUFJO01BQ2pCLFlBQVksT0FBTyxVQUFVO01BQzdCO0lBQ0Y7RUFDRjtFQUNBLE1BQU0sZUFBZSxPQUFPLG1CQUFtQjtFQUMvQyxhQUFhLGFBQWEsUUFBUSxDQUFDLFNBQVMsRUFBRTtFQUM5QyxhQUFhLGFBQWEsUUFBUSxDQUFDLE9BQU8sRUFBRTtFQUM1QyxhQUFhLGFBQWEsUUFBUSxDQUFDLFNBQVMsRUFBRTtFQUM5QyxhQUFhLGFBQWEsUUFBUSxDQUFDLE9BQU8sRUFBRTtJQUFFLGtCQUFrQjtFQUFHO0FBQ3JFO0FBRUEsS0FBSyxJQUFJLENBQUMsMERBQTBEO0VBQ2xFLE1BQU0sVUFBb0IsRUFBRTtFQUM1QixJQUFJLFNBQVM7RUFDYixJQUFJLGdCQUFnQjtFQUNwQixJQUFJLE9BQU87RUFDWCxNQUFNLGNBQWM7SUFBQztNQUNuQixNQUFNO01BQ04sU0FBUztJQUNYO0dBQUUsRUFBRTtJQUNGLEtBQUssVUFDSCxFQUFFLFNBQVMsSUFDUDtRQUNBLE9BQU87VUFDTDtZQUFFLElBQUk7WUFBTSxNQUFNO1lBQXFCLFdBQVc7VUFBSztVQUN2RDtZQUFFLElBQUk7WUFBTSxNQUFNO1lBQXVCLFdBQVc7VUFBSztTQUMxRDtNQUNILElBQ0U7UUFBRSxNQUFNO01BQVE7SUFDdEIsU0FBUyxPQUFPO01BQ2QsUUFBUSxJQUFJLENBQUMsS0FBSyxJQUFJO01BQ3RCO01BQ0EsZ0JBQWdCLEtBQUssR0FBRyxDQUFDLGVBQWU7TUFDeEMsTUFBTSxJQUFJLFFBQVEsQ0FBQyxVQUFZLFdBQVcsU0FBUztNQUNuRDtNQUNBLE9BQU8sQ0FBQztJQUNWO0VBQ0Y7RUFDQSxhQUFhLElBQUksSUFBSSxTQUFTLElBQUksRUFBRTtFQUNwQyxPQUFPLGdCQUFnQjtBQUN6QjtBQUVBLEtBQUssSUFBSSxDQUFDLCtDQUErQztFQUN2RCxJQUFJLFdBQVc7RUFDZixNQUFNLFNBQVMsTUFBTSxjQUNuQjtJQUFDO01BQUUsTUFBTTtNQUFRLFNBQVM7SUFBYztHQUFFLEVBQzFDO0lBQ0UsS0FBSyxPQUFPLFdBQ1YsU0FBUyxJQUFJLENBQUMsQ0FBQyxVQUFZLFFBQVEsSUFBSSxLQUFLLFVBQ3hDO1FBQUUsTUFBTTtNQUFvQyxJQUM1QztRQUFFLE9BQU87VUFBQztZQUFFLElBQUk7WUFBSyxNQUFNO1lBQVcsV0FBVztVQUFLO1NBQUU7TUFBQztJQUMvRCxTQUFTO01BQ1AsV0FBVztNQUNYLE9BQU87SUFDVDtFQUNGO0VBRUYsYUFBYSxVQUFVO0VBQ3ZCLGFBQWEsT0FBTyxLQUFLLENBQUMsRUFBRSxDQUFDLEVBQUUsRUFBRTtBQUNuQztBQUVBLEtBQUssSUFBSSxDQUFDLGlEQUFpRDtFQUN6RCxJQUFJLFdBQVc7RUFDZixNQUFNLFNBQVMsTUFBTSxjQUFjO0lBQUM7TUFBRSxNQUFNO01BQVEsU0FBUztJQUFTO0dBQUUsRUFBRTtJQUN4RSxlQUFlO0lBQ2YsS0FBSztNQUNIO01BQ0EsT0FBTztRQUNMLE9BQU87VUFBQztZQUFFLElBQUk7WUFBSyxNQUFNO1lBQXFCLFdBQVc7VUFBSztTQUFFO01BQ2xFO0lBQ0Y7SUFDQSxTQUFTLFVBQVksQ0FBQztRQUFFLFFBQVE7TUFBRSxDQUFDO0VBQ3JDO0VBQ0EsYUFBYSxPQUFPLEtBQUssRUFBRTtFQUMzQixhQUFhLE9BQU8sS0FBSyxDQUFDLEVBQUUsQ0FBQyxDQUFDLElBQUk7SUFDaEMsTUFBTTtJQUNOLElBQUk7RUFDTjtFQUNBLGFBQWEsVUFBVTtBQUN6QjtBQUVBLEtBQUssSUFBSSxDQUFDLDBEQUEwRDtFQUNsRSxJQUFJLFVBQXVCLEVBQUU7RUFDN0IsSUFBSTtFQUNKLE1BQU0sU0FBUyxNQUFNLGNBQ25CO0lBQUM7TUFBRSxNQUFNO01BQVEsU0FBUztJQUE4QjtHQUFFLEVBQzFEO0lBQ0Usb0JBQW9CO0lBQ3BCLGVBQWU7SUFDZixLQUFLLE9BQU8sV0FBVztNQUNyQixVQUFVO01BQ1YsTUFBTSxTQUFTLE1BQU0sSUFBSSxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSztNQUNsRCxJQUFJLENBQUMsUUFBUSxNQUFNLElBQUksTUFBTTtNQUM3QixPQUFPO1FBQ0wsT0FBTztVQUNMO1lBQ0UsSUFBSTtZQUNKLE1BQU0sT0FBTyxJQUFJO1lBQ2pCLFdBQVcsS0FBSyxTQUFTLENBQUM7Y0FBRSxPQUFPO1lBQU87VUFDNUM7U0FDRDtNQUNIO0lBQ0Y7SUFDQSxTQUFTLE9BQU87TUFDZCxXQUFXLEtBQUssSUFBSTtNQUNwQixPQUFPO1FBQUUsVUFBVSxFQUFFO01BQUM7SUFDeEI7RUFDRjtFQUVGLGFBQWEsUUFBUSxNQUFNLEdBQUcsR0FBRztFQUNqQyxhQUFhLFFBQVEsS0FBSyxDQUFDLENBQUMsT0FBUyxLQUFLLElBQUksS0FBSyxjQUFjO0VBQ2pFLGFBQWEsVUFBVTtFQUN2QixhQUNFLE9BQU8sS0FBSyxDQUFDLElBQUksQ0FBQyxDQUFDLE9BQVMsS0FBSyxJQUFJLENBQUMsUUFBUSxDQUFDLGNBQy9DO0FBRUoifQ==
// denoCacheMetadata=12965973557299402889,18126254881937520206