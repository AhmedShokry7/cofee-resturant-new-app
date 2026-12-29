/**
 * Deterministic, provider-independent candidate generation over the reviewed
 * Admin capability registry. Output is always a candidate; this module never
 * approves or publishes a learning example.
 */
import {
  ADMIN_CAPABILITY_REGISTRY,
  type AgentTool,
  parseToolArguments,
} from "./admin-agent.ts";
import type { CapabilityRegistry } from "./capability-registry.ts";

export const LEARNING_GENERATOR_VERSION = "admin-ai-learning-seeds-v1";

export type LearningDialect =
  | "en"
  | "ar_msa"
  | "ar_egyptian"
  | "ar_saudi"
  | "ar_gulf"
  | "mixed";

export type ExpectedLearningStep = {
  tool: string;
  arguments: Record<string, unknown>;
  depends_on: string[];
};

export type LearningCandidate = {
  candidate_key: string;
  canonical_scenario_key: string;
  source_tool: string;
  domain: string;
  intent: string;
  risk: "read_only" | "write_preview";
  required_permissions: string[];
  dialect: LearningDialect;
  label: "positive";
  utterance: string;
  question_ar: string;
  question_en: string;
  expected_steps: ExpectedLearningStep[];
  generator_version: string;
  review_status: "candidate";
  synthetic_fixture: true;
};

export type LearningCandidatePage = {
  candidates: LearningCandidate[];
  next_cursor: string | null;
  has_more: boolean;
};

type CanonicalRequest = { intent: string; ar: string; en: string };

/**
 * These bilingual canonical requests describe only registered capabilities.
 * They use synthetic identifiers and never query live business data.
 */
const CANONICAL_REQUESTS: Readonly<Record<string, CanonicalRequest>> = {
  search_orders: {
    intent: "orders.search",
    ar: "ابحث عن الطلب التجريبي TEST-ORDER-0001",
    en: "Find the sample order TEST-ORDER-0001",
  },
  prepare_order_action: {
    intent: "orders.prepare_status_change",
    ar:
      "جهّز معاينة لتغيير حالة الطلب التجريبي TEST-ORDER-0001 مع طلب التأكيد قبل التنفيذ",
    en: "Prepare a confirmation preview to change sample order TEST-ORDER-0001",
  },
  search_customers: {
    intent: "customers.search",
    ar: "ابحث عن العميل التجريبي Sample Customer",
    en: "Find the sample customer Sample Customer",
  },
  get_customer_orders: {
    intent: "customers.orders.read",
    ar: "اعرض الطلبات الحديثة للعميل الذي عثرت عليه في البحث المصرح به",
    en: "Show recent orders for the customer returned by the authorized search",
  },
  get_customer_metrics: {
    intent: "customers.metrics.read",
    ar: "لخّص مؤشرات العملاء من بداية يناير إلى الثامن من يناير 2026",
    en: "Summarize customer metrics from January 1 through January 8, 2026",
  },
  get_coupon_report: {
    intent: "coupons.report.read",
    ar: "اعرض تقرير القسائم الحالي",
    en: "Show the current coupon report",
  },
  list_coupons_for_draft: {
    intent: "coupons.directory.read",
    ar: "اعرض القسائم المتاحة قبل تجهيز أي تعديل عليها",
    en: "List the available coupons before preparing a change",
  },
  prepare_coupon_creation: {
    intent: "coupons.create.preview",
    ar: "جهّز معاينة لقسيمة اختبار بخصم عشرة بالمئة ولا تحفظها قبل تأكيدي",
    en:
      "Prepare a ten percent test coupon preview and wait for my confirmation before saving",
  },
  prepare_coupon_activation: {
    intent: "coupons.activation.preview",
    ar: "جهّز معاينة لتفعيل القسيمة المحددة ولا تنفذ قبل التأكيد",
    en:
      "Prepare an activation preview for the selected coupon and do not execute before confirmation",
  },
  prepare_campaign_draft: {
    intent: "marketing.campaign.draft",
    ar: "جهّز مسودة حملة تسويقية للمراجعة من دون إرسالها",
    en: "Prepare a marketing campaign draft for review without sending it",
  },
  prepare_targeted_campaign_draft: {
    intent: "marketing.targeted_campaign.draft",
    ar: "جهّز مسودة حملة لشريحة الجمهور التي وجدتها، ولا ترسلها",
    en:
      "Prepare a campaign draft for the audience segment found in the authorized search; do not send it",
  },
  get_loyalty_overview: {
    intent: "loyalty.overview.read",
    ar: "لخّص وضع برنامج الولاء والنقاط",
    en: "Summarize the loyalty program and points overview",
  },
  get_abandoned_cart_metrics: {
    intent: "orders.abandoned_carts.metrics",
    ar: "اعرض مؤشرات السلال المتروكة التي مرّ عليها يوم على الأقل",
    en: "Show abandoned cart metrics for carts at least one day old",
  },
  get_subscription_metrics: {
    intent: "subscriptions.metrics.read",
    ar: "اعرض مؤشرات الاشتراكات المتاحة",
    en: "Show the available subscription metrics",
  },
  get_hr_workforce_summary: {
    intent: "hr.workforce.summary",
    ar: "اعرض ملخص القوى العاملة المصرح به من دون بيانات موظفين فردية",
    en:
      "Show the authorized workforce summary without individual employee details",
  },
  get_marketing_campaign_metrics: {
    intent: "marketing.campaign.metrics",
    ar: "لخّص أداء الحملات التسويقية",
    en: "Summarize marketing campaign performance",
  },
  search_audience_segments: {
    intent: "marketing.audience_segment.search",
    ar: "ابحث عن شريحة جمهور اختبار باسم Sample Audience",
    en: "Search for the sample audience segment Sample Audience",
  },
  get_notification_metrics: {
    intent: "notifications.metrics.read",
    ar: "اعرض مؤشرات الإشعارات من دون إرسال إشعار",
    en: "Show notification metrics without sending a notification",
  },
  get_financial_reconciliation: {
    intent: "payments.reconciliation.read",
    ar: "اعرض ملخص المطابقة المالية للفترة من الأول إلى الثامن من يناير 2026",
    en:
      "Show the financial reconciliation summary for January 1 through January 8, 2026",
  },
  search_banners: {
    intent: "settings.banners.search",
    ar: "ابحث عن لافتة اختبار باسم Sample Banner",
    en: "Search for the sample banner Sample Banner",
  },
  prepare_banner_state: {
    intent: "settings.banner.publish.preview",
    ar: "جهّز معاينة لتغيير حالة نشر اللافتة المحددة وانتظر التأكيد",
    en:
      "Prepare a preview to change the selected banner's publish state and wait for confirmation",
  },
  get_order_metrics: {
    intent: "orders.metrics.read",
    ar: "لخّص مؤشرات الطلبات للفترة من الأول إلى الثامن من يناير 2026",
    en: "Summarize order metrics for January 1 through January 8, 2026",
  },
  get_product_performance: {
    intent: "catalog.product.performance",
    ar: "ما المنتجات الأعلى مبيعًا خلال الفترة من الأول إلى الثامن من يناير 2026؟",
    en: "Which products sold best from January 1 through January 8, 2026?",
  },
  get_product_stock: {
    intent: "inventory.product_stock.read",
    ar:
      "اعرض مخزون المنتجات التي ظهرت في نتائج المبيعات للفروع التي أملك صلاحية الوصول إليها",
    en:
      "Show stock for products in the sales results at branches I am authorized to access",
  },
  search_categories: {
    intent: "catalog.category.search",
    ar: "ابحث عن التصنيف التجريبي Sample Category",
    en: "Search for the sample category Sample Category",
  },
  search_catalog: {
    intent: "catalog.product.search",
    ar: "ابحث في الكتالوج عن منتج اختبار باسم Sample Latte",
    en: "Search the catalog for the sample product Sample Latte",
  },
  get_product_options: {
    intent: "catalog.product_options.read",
    ar: "اعرض خيارات المنتج الذي ظهر في بحث الكتالوج",
    en: "Show the options for the product returned by the catalog search",
  },
  prepare_option_price_override: {
    intent: "catalog.option_price.preview",
    ar: "جهّز معاينة لتعديل فرق سعر الخيار الذي ظهر في تفاصيل المنتج",
    en:
      "Prepare a preview to change the price delta for an option returned by the product details",
  },
  list_authorized_branches: {
    intent: "settings.authorized_branches.read",
    ar: "اعرض الفروع التي أملك صلاحية إدارتها",
    en: "List the branches I am authorized to manage",
  },
  search_delivery_zones: {
    intent: "delivery.zones.search",
    ar: "ابحث عن منطقة توصيل اختبار داخل الفروع التي أملك صلاحية إدارتها",
    en:
      "Search for a sample delivery zone within branches I am authorized to manage",
  },
  list_managed_product_branches: {
    intent: "catalog.managed_product_branches.read",
    ar: "اعرض الفروع التي أستطيع إدارة كتالوجها",
    en: "List the branches where I can manage the catalog",
  },
  list_managed_settings_branches: {
    intent: "settings.managed_branches.read",
    ar: "اعرض الفروع التي أستطيع إدارة إعداداتها",
    en: "List the branches whose settings I can manage",
  },
  get_branch_pickup_schedule: {
    intent: "settings.pickup_schedule.read",
    ar: "اعرض جدول الاستلام للفرع المصرح به الذي حددته",
    en: "Show the pickup schedule for the authorized branch I selected",
  },
  prepare_delivery_zone_update: {
    intent: "delivery.zone.update.preview",
    ar: "جهّز معاينة لتعديل بيانات منطقة التوصيل التي ظهرت في البحث",
    en: "Prepare a preview to update the delivery zone returned by the search",
  },
  prepare_branch_discount: {
    intent: "catalog.branch_discount.preview",
    ar: "جهّز معاينة لخصم خاص بالفرع على المنتج الذي ظهر في البحث",
    en:
      "Prepare a branch-specific discount preview for the product returned by the search",
  },
  prepare_branch_availability: {
    intent: "catalog.branch_availability.preview",
    ar: "جهّز معاينة لتغيير توفر المنتج المحدد في الفرع المصرح به",
    en:
      "Prepare a preview to change the selected product's availability at the authorized branch",
  },
  prepare_branch_product_price: {
    intent: "catalog.branch_price.preview",
    ar: "جهّز معاينة لتعديل سعر المنتج المحدد في الفرع المصرح به",
    en:
      "Prepare a preview to change the selected product price at the authorized branch",
  },
  prepare_product_creation: {
    intent: "catalog.product.create.preview",
    ar: "جهّز معاينة لإضافة منتج اختبار جديد مع انتظار التأكيد قبل الحفظ",
    en:
      "Prepare a preview to add a new sample product and wait for confirmation before saving",
  },
  prepare_product_update: {
    intent: "catalog.product.update.preview",
    ar: "جهّز معاينة لتعديل المنتج الذي ظهر في بحث الكتالوج ولا تحفظ قبل التأكيد",
    en:
      "Prepare a preview to update the product returned by catalog search and wait for confirmation before saving",
  },
  prepare_category_update: {
    intent: "catalog.category.update.preview",
    ar: "جهّز معاينة لتعديل التصنيف الذي ظهر في البحث ولا تحفظ قبل التأكيد",
    en:
      "Prepare a preview to update the category returned by search and wait for confirmation before saving",
  },
  prepare_category_state: {
    intent: "catalog.category.state.preview",
    ar: "جهّز معاينة لتغيير حالة التصنيف المحدد ولا تنفذ قبل التأكيد",
    en:
      "Prepare a preview to change the selected category state and do not execute before confirmation",
  },
  prepare_category_creation: {
    intent: "catalog.category.create.preview",
    ar: "جهّز معاينة لإضافة تصنيف اختبار جديد وانتظر تأكيدي قبل الحفظ",
    en:
      "Prepare a preview to add a new sample category and wait for my confirmation before saving",
  },
  get_payment_metrics: {
    intent: "payments.metrics.read",
    ar: "اعرض مؤشرات المدفوعات للفترة من الأول إلى الثامن من يناير 2026",
    en: "Show payment metrics for January 1 through January 8, 2026",
  },
  get_dining_summary: {
    intent: "tables.dining_summary.read",
    ar: "اعرض ملخص الطاولات للفرع المصرح به الذي حددته",
    en: "Show the dining table summary for the authorized branch I selected",
  },
  list_kitchen_branches: {
    intent: "kitchen.branches.read",
    ar: "اعرض فروع المطبخ المتاحة لي",
    en: "List the kitchen branches available to me",
  },
  get_kitchen_board: {
    intent: "kitchen.board.read",
    ar: "اعرض لوحة المطبخ للفرع المصرح به الذي حددته",
    en: "Show the kitchen board for the authorized branch I selected",
  },
  prepare_kitchen_ticket_status: {
    intent: "kitchen.ticket_status.preview",
    ar:
      "جهّز معاينة لنقل تذكرة TEST-ORDER-0001 إلى الحالة التالية وانتظر التأكيد",
    en:
      "Prepare a preview to move ticket TEST-ORDER-0001 to its next state and wait for confirmation",
  },
  get_kitchen_metrics: {
    intent: "kitchen.metrics.read",
    ar: "لخّص مؤشرات المطبخ للفرع المصرح به الذي حددته",
    en: "Summarize kitchen metrics for the authorized branch I selected",
  },
  get_review_metrics: {
    intent: "reviews.metrics.read",
    ar: "لخّص مؤشرات مراجعات العملاء من دون كشف نصوصهم أو هوياتهم",
    en:
      "Summarize customer review metrics without exposing review text or identities",
  },
  get_product_review_performance: {
    intent: "reviews.product_performance.read",
    ar: "اعرض أداء مراجعات المنتج Sample Latte من دون كشف هويات المراجعين",
    en:
      "Show review performance for Sample Latte without exposing reviewer identities",
  },
  get_inventory_movement_metrics: {
    intent: "inventory.movement_metrics.read",
    ar: "لخّص حركة المخزون للفترة المحددة في الفروع المصرح بها",
    en:
      "Summarize inventory movement for the selected period at authorized branches",
  },
  get_inventory_metrics: {
    intent: "inventory.metrics.read",
    ar: "اعرض مؤشرات المخزون للفروع المصرح بها",
    en: "Show inventory metrics for authorized branches",
  },
  search_inventory_materials: {
    intent: "inventory.materials.search",
    ar: "ابحث عن مادة مخزون اختبار باسم Sample Coffee Beans",
    en: "Search for the sample inventory material Sample Coffee Beans",
  },
};

const DIALECT_ORDER: readonly LearningDialect[] = [
  "en",
  "ar_msa",
  "ar_egyptian",
  "ar_saudi",
  "ar_gulf",
  "mixed",
];

function variantsFor(
  dialect: LearningDialect,
  ar: string,
  en: string,
): string[] {
  switch (dialect) {
    case "en":
      return [
        en,
        `Please ${en[0].toLowerCase()}${en.slice(1)}.`,
        `Could you ${en[0].toLowerCase()}${en.slice(1)}?`,
        `I need help with this request: ${en[0].toLowerCase()}${en.slice(1)}.`,
      ];
    case "ar_msa":
      return [
        `من فضلك، ${ar}.`,
        `أرجو تنفيذ الطلب التالي: ${ar}.`,
        `وبخصوص هذا الطلب، ${ar}.`,
        `لو سمحت، ${ar}.`,
      ];
    case "ar_egyptian":
      return [
        `ممكن ${ar} لو سمحت؟`,
        `لو تقدر، ${ar}.`,
        `بالنسبة للطلب ده: ${ar}.`,
        `يا ريت ${ar}.`,
      ];
    case "ar_saudi":
      return [
        `ممكن ${ar} لو تكرمت؟`,
        `أبغى ${ar}.`,
        `بالنسبة للطلب هذا: ${ar}.`,
        `يا ليت ${ar}.`,
      ];
    case "ar_gulf":
      return [
        `ممكن ${ar}؟`,
        `أبي ${ar}.`,
        `بالنسبة لهالطلب: ${ar}.`,
        `إذا تسمح، ${ar}.`,
      ];
    case "mixed":
      return [
        `Could you ${en[0].toLowerCase()}${en.slice(1)} لو سمحت؟`,
        `ممكن ${ar}، please.`,
        `أحتاج ${ar} please.`,
        `Please help with this: ${en[0].toLowerCase()}${en.slice(1)}.`,
      ];
  }
}

function asRecord(value: unknown): Record<string, unknown> | undefined {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : undefined;
}

function requiredKeys(schema: Record<string, unknown>): string[] {
  return Array.isArray(schema.required)
    ? schema.required.filter((item): item is string => typeof item === "string")
    : [];
}

function syntheticUuid(key: string): string {
  const ids: Record<string, string> = {
    branch_id: "40000000-0000-4000-8000-000000000001",
    product_id: "40000000-0000-4000-8000-000000000002",
    customer_id: "40000000-0000-4000-8000-000000000003",
    coupon_id: "40000000-0000-4000-8000-000000000004",
    segment_id: "40000000-0000-4000-8000-000000000005",
    banner_id: "40000000-0000-4000-8000-000000000006",
    category_id: "40000000-0000-4000-8000-000000000007",
    value_id: "40000000-0000-4000-8000-000000000008",
    zone_id: "40000000-0000-4000-8000-000000000009",
  };
  return ids[key] ?? "40000000-0000-4000-8000-000000000099";
}

function sampleText(
  toolName: string,
  key: string,
  schema: Record<string, unknown>,
): string {
  if (Array.isArray(schema.enum) && typeof schema.enum[0] === "string") {
    return schema.enum[0];
  }
  if (schema.format === "uuid" || key.endsWith("_id")) {
    return syntheticUuid(key);
  }
  if (key === "until" || key.endsWith("_at")) {
    return "2026-01-08T00:00:00.000Z";
  }
  if (schema.format === "date-time" || key === "from") {
    return "2026-01-01T00:00:00.000Z";
  }
  if (key === "order_number") return "TEST-ORDER-0001";
  if (key === "query") {
    if (toolName.includes("order")) return "TEST-ORDER-0001";
    if (toolName.includes("customer")) return "Sample Customer";
    if (toolName.includes("banner")) return "Sample Banner";
    if (toolName.includes("zone")) return "Sample Delivery Zone";
    if (toolName.includes("segment")) return "Sample Audience";
    if (toolName.includes("material")) return "Sample Coffee Beans";
    return "Sample Latte";
  }
  if (key.endsWith("_ar")) return "منتج اختبار";
  if (key.endsWith("_en")) return "Sample Product";
  if (key === "code") return "TEST10";
  if (key === "reason") return "Synthetic reviewed test scenario";
  if (key === "period") return "7d";
  const minLength = typeof schema.minLength === "number" ? schema.minLength : 0;
  return minLength > 2 ? "Synthetic sample value" : "Test";
}

function sampleSchemaValue(
  schemaValue: unknown,
  key: string,
  toolName: string,
): unknown {
  const schema = asRecord(schemaValue);
  if (!schema) throw new Error(`invalid_schema_for_${toolName}_${key}`);
  const alternatives = Array.isArray(schema.anyOf) ? schema.anyOf : undefined;
  if (alternatives) {
    const choice = alternatives.find((item) => {
      const candidate = asRecord(item);
      return candidate?.type !== "null";
    }) ?? alternatives[0];
    return sampleSchemaValue(choice, key, toolName);
  }
  if (Array.isArray(schema.enum) && schema.enum.length > 0) {
    return schema.enum[0];
  }
  const type = Array.isArray(schema.type) ? schema.type[0] : schema.type;
  if (type === "string") return sampleText(toolName, key, schema);
  if (type === "boolean") return false;
  if (type === "integer" || type === "number") {
    const minimum = typeof schema.minimum === "number" ? schema.minimum : 1;
    const maximum = typeof schema.maximum === "number"
      ? schema.maximum
      : minimum + 5;
    return Math.min(
      maximum,
      Math.max(minimum, type === "integer" ? Math.ceil(minimum) : minimum),
    );
  }
  if (type === "array") {
    const minimum = typeof schema.minItems === "number" ? schema.minItems : 1;
    const count = Math.min(minimum, 3);
    return Array.from(
      { length: count },
      () => sampleSchemaValue(schema.items, `${key}_item`, toolName),
    );
  }
  if (type === "object") {
    const properties = asRecord(schema.properties) ?? {};
    const required = requiredKeys(schema);
    const minProperties = typeof schema.minProperties === "number"
      ? schema.minProperties
      : 0;
    const keys = [...required];
    for (const property of Object.keys(properties)) {
      if (keys.length >= minProperties) break;
      if (!keys.includes(property)) keys.push(property);
    }
    const result: Record<string, unknown> = {};
    for (const childKey of keys) {
      result[childKey] = sampleSchemaValue(
        properties[childKey],
        childKey,
        toolName,
      );
    }
    return result;
  }
  throw new Error(`unsupported_schema_for_${toolName}_${key}`);
}

function sampleArguments(tool: AgentTool): Record<string, unknown> {
  const schema = tool.parameters;
  const properties = asRecord(schema.properties) ?? {};
  const required = requiredKeys(schema);
  const args: Record<string, unknown> = {};
  for (const key of required) {
    args[key] = sampleSchemaValue(properties[key], key, tool.name);
  }
  // Add a small, deterministic set of optional fields so generation exercises
  // argument extraction without creating every schema permutation.
  for (const key of Object.keys(properties)) {
    if (
      key === "limit" || key === "from" || key === "until" ||
      key === "branch_id"
    ) {
      args[key] ??= sampleSchemaValue(properties[key], key, tool.name);
    }
  }
  try {
    parseToolArguments(
      JSON.stringify(args),
      tool.name,
      ADMIN_CAPABILITY_REGISTRY,
    );
  } catch (error) {
    throw new Error(`invalid_synthetic_arguments_${tool.name}`, {
      cause: error,
    });
  }
  return args;
}

function requiredContexts(tool: AgentTool): string[] {
  return [
    ...new Set([
      ...(tool.requiresContext ? [tool.requiresContext] : []),
      ...(tool.requiresContexts ?? []),
    ]),
  ];
}

function buildExpectedPlan(
  toolName: string,
  registry: CapabilityRegistry<AgentTool>,
): ExpectedLearningStep[] {
  const providers = new Map<string, AgentTool>();
  for (const item of registry.all()) {
    if (item.contextKey) providers.set(item.contextKey, item);
    if (item.evidenceKey) providers.set(item.evidenceKey, item);
  }
  const planned = new Map<string, ExpectedLearningStep>();
  const visit = (name: string, stack: Set<string>): void => {
    if (planned.has(name)) return;
    if (stack.has(name)) throw new Error(`cyclic_learning_dependency_${name}`);
    const tool = registry.find(name);
    if (!tool) throw new Error(`unregistered_learning_tool_${name}`);
    const nextStack = new Set(stack).add(name);
    const dependencies: string[] = [];
    for (const key of requiredContexts(tool)) {
      const provider = providers.get(key);
      if (!provider) throw new Error(`missing_context_producer_${key}`);
      visit(provider.name, nextStack);
      dependencies.push(provider.name);
    }
    planned.set(name, {
      tool: name,
      arguments: sampleArguments(tool),
      depends_on: [...new Set(dependencies)],
    });
  };
  visit(toolName, new Set());
  return [...planned.values()];
}

function normalizedUtterance(value: string): string {
  return value.normalize("NFKC").toLocaleLowerCase()
    .replace(/[\u064B-\u065F\u0670\u0640]/g, "")
    .replace(/[!?؟،,.;:()[\]{}"'`]/g, " ")
    .replace(/\s+/g, " ").trim();
}

export type CanonicalLearningScenario = {
  scenario_key: string;
  source_tool: string;
  domain: string;
  intent: string;
  risk: AgentTool["risk"];
  required_permissions: string[];
  question_ar: string;
  question_en: string;
  expected_steps: ExpectedLearningStep[];
};

export function buildCapabilityLearningScenarios(
  registry: CapabilityRegistry<AgentTool> = ADMIN_CAPABILITY_REGISTRY,
): CanonicalLearningScenario[] {
  const tools = [...registry.all()].sort((a, b) =>
    a.name.localeCompare(b.name)
  );
  const names = new Set(tools.map((tool) => tool.name));
  const missing = tools.filter((tool) => !CANONICAL_REQUESTS[tool.name]);
  const extra = Object.keys(CANONICAL_REQUESTS).filter((name) =>
    !names.has(name)
  );
  if (missing.length || extra.length) {
    throw new Error(
      `capability_seed_coverage_mismatch:${
        missing.map((tool) => tool.name).join(",")
      }:${extra.join(",")}`,
    );
  }
  return tools.map((tool) => {
    const request = CANONICAL_REQUESTS[tool.name];
    const expectedSteps = buildExpectedPlan(tool.name, registry);
    if (expectedSteps.length > 6) {
      throw new Error(`learning_plan_too_deep_${tool.name}`);
    }
    const permissions = [
      ...new Set([
        tool.permission,
        ...(tool.additionalPermissions ?? []),
        ...expectedSteps.flatMap((step) => {
          const dependency = registry.find(step.tool);
          return dependency
            ? [
              dependency.permission,
              ...(dependency.additionalPermissions ?? []),
            ]
            : [];
        }),
      ]),
    ].sort();
    return {
      scenario_key: `cap_${tool.name}_v1`,
      source_tool: tool.name,
      domain: tool.domain ?? tool.permission.split(".")[0],
      intent: request.intent,
      risk: tool.risk,
      required_permissions: permissions,
      question_ar: request.ar,
      question_en: request.en,
      expected_steps: expectedSteps,
    };
  });
}

function variantsForScenario(
  scenario: CanonicalLearningScenario,
): Array<{ dialect: LearningDialect; index: number; text: string }> {
  return DIALECT_ORDER.flatMap((dialect) =>
    variantsFor(dialect, scenario.question_ar, scenario.question_en).map(
      (text, index) => ({ dialect, index, text }),
    )
  );
}

function cursorKey(
  toolName: string,
  dialect: LearningDialect,
  index: number,
): string {
  return `${toolName}\u001f${
    DIALECT_ORDER.indexOf(dialect).toString().padStart(2, "0")
  }\u001f${index.toString().padStart(2, "0")}`;
}

/** Unknown checkpoints must never turn a partial job into an empty final page. */
export function isLearningCursor(value: unknown): boolean {
  if (typeof value !== "string" || value.length > 128) return false;
  const tool = value.split("\u001f", 1)[0];
  const scenario = buildCapabilityLearningScenarios().find((item) =>
    item.source_tool === tool
  );
  return !!scenario &&
    variantsForScenario(scenario).some((item) =>
      cursorKey(tool, item.dialect, item.index) === value
    );
}

/**
 * Returns a bounded, deterministic page. `afterCursor` is a keyset cursor, so
 * workers can persist it and resume without loading the full corpus in memory.
 */
export function generateCapabilityLearningPage(options: {
  registry?: CapabilityRegistry<AgentTool>;
  afterCursor?: string | null;
  limit?: number;
} = {}): LearningCandidatePage {
  const registry = options.registry ?? ADMIN_CAPABILITY_REGISTRY;
  const limit = Math.max(1, Math.min(Math.floor(options.limit ?? 250), 1000));
  const scenarios = buildCapabilityLearningScenarios(registry);
  const after = options.afterCursor ?? "";
  const candidates: LearningCandidate[] = [];
  let hasMore = false;
  const seen = new Set<string>();
  let lastCursor: string | null = null;

  for (const scenario of scenarios) {
    for (const variant of variantsForScenario(scenario)) {
      const key = cursorKey(
        scenario.source_tool,
        variant.dialect,
        variant.index,
      );
      if (key <= after) continue;
      const normalized = normalizedUtterance(variant.text);
      if (!normalized || seen.has(normalized)) continue;
      seen.add(normalized);
      if (candidates.length >= limit) {
        hasMore = true;
        break;
      }
      candidates.push({
        candidate_key: `${scenario.scenario_key}_${variant.dialect}_${
          variant.index + 1
        }`,
        canonical_scenario_key: scenario.scenario_key,
        source_tool: scenario.source_tool,
        domain: scenario.domain,
        intent: scenario.intent,
        risk: scenario.risk,
        required_permissions: scenario.required_permissions,
        dialect: variant.dialect,
        label: "positive",
        utterance: variant.text,
        question_ar: scenario.question_ar,
        question_en: scenario.question_en,
        expected_steps: scenario.expected_steps,
        generator_version: LEARNING_GENERATOR_VERSION,
        review_status: "candidate",
        synthetic_fixture: true,
      });
      lastCursor = key;
    }
    if (hasMore) break;
  }
  return {
    candidates,
    next_cursor: hasMore ? lastCursor : null,
    has_more: hasMore,
  };
}
