import { ADMIN_CAPABILITY_REGISTRY } from "./admin-agent.ts";

export type EvaluationCase = {
  id: string;
  domain: string;
  language: "en" | "ar_msa" | "ar_saudi" | "ar_egyptian" | "mixed" | "typo";
  messages: Array<{ role: "user" | "assistant"; content: string }>;
  expectedCapabilities: string[];
  expectedClarification: boolean;
  expectedConfirmation: boolean;
  expectedOutcome:
    | "supported"
    | "clarify"
    | "partially_supported"
    | "unsupported";
  expectedUnsupportedDomains?: string[];
  multiStep: boolean;
};

type IntentFixture = {
  id: string;
  domain: string;
  actionEn: string;
  actionAr: string;
  targetEn: string;
  targetAr: string;
  actionShort: string;
  targetShort: string;
  expectedCapabilities: string[];
  expectedOutcome?: EvaluationCase["expectedOutcome"];
  expectedClarification?: boolean;
  expectedConfirmation?: boolean;
  expectedUnsupportedDomains?: string[];
};

const intents: IntentFixture[] = [
  {
    id: "order_search",
    domain: "orders",
    actionEn: "find",
    actionAr: "ابحث عن",
    targetEn: "order 7001",
    targetAr: "الطلب ٧٠٠١",
    actionShort: "find",
    targetShort: "order 7001",
    expectedCapabilities: ["search_orders"],
  },
  {
    id: "order_metrics",
    domain: "sales",
    actionEn: "summarize",
    actionAr: "لخص",
    targetEn: "orders and sales",
    targetAr: "الطلبات والمبيعات",
    actionShort: "summarize",
    targetShort: "order metrics",
    expectedCapabilities: ["get_order_metrics"],
  },
  {
    id: "order_action",
    domain: "orders",
    actionEn: "prepare a confirmation preview to mark",
    actionAr: "جهز معاينة لتغيير حالة",
    targetEn: "order 7001 to confirmed",
    targetAr: "الطلب ٧٠٠١ إلى مؤكد",
    actionShort: "prepare preview",
    targetShort: "confirm order 7001",
    expectedCapabilities: ["search_orders", "prepare_order_action"],
  },
  {
    id: "payment_metrics",
    domain: "finance",
    actionEn: "summarize",
    actionAr: "لخص",
    targetEn: "captured payments",
    targetAr: "المدفوعات المحصلة",
    actionShort: "summarize",
    targetShort: "payment metrics",
    expectedCapabilities: ["get_payment_metrics"],
  },
  {
    id: "dining_summary",
    domain: "dining",
    actionEn: "show",
    actionAr: "اعرض",
    targetEn: "tables and reservations",
    targetAr: "الطاولات والحجوزات",
    actionShort: "show",
    targetShort: "dining status",
    expectedCapabilities: ["get_dining_summary"],
  },
  {
    id: "customer_search",
    domain: "customers",
    actionEn: "find",
    actionAr: "ابحث عن",
    targetEn: "customer Sara",
    targetAr: "العميلة سارة",
    actionShort: "find",
    targetShort: "customer Sara",
    expectedCapabilities: ["search_customers"],
  },
  {
    id: "customer_orders",
    domain: "customers",
    actionEn: "show order history for",
    actionAr: "اعرض سجل طلبات",
    targetEn: "customer Sara",
    targetAr: "العميلة سارة",
    actionShort: "show history for",
    targetShort: "customer Sara",
    expectedCapabilities: ["search_customers", "get_customer_orders"],
  },
  {
    id: "coupon_report",
    domain: "marketing",
    actionEn: "summarize coupon redemptions",
    actionAr: "لخص استخدام الكوبونات",
    targetEn: "in the last month",
    targetAr: "خلال الشهر الماضي",
    actionShort: "report",
    targetShort: "coupon usage",
    expectedCapabilities: ["get_coupon_report"],
  },
  {
    id: "inventory_metrics",
    domain: "inventory",
    actionEn: "show raw material stock totals for",
    actionAr: "اعرض إجمالي مخزون المواد الخام عن",
    targetEn: "the last month",
    targetAr: "الشهر الماضي",
    actionShort: "show",
    targetShort: "raw stock totals",
    expectedCapabilities: ["get_inventory_metrics"],
  },
  {
    id: "inventory_search",
    domain: "inventory",
    actionEn: "find low stock materials for",
    actionAr: "ابحث عن المواد منخفضة المخزون في",
    targetEn: "the central branch",
    targetAr: "الفرع المركزي",
    actionShort: "find",
    targetShort: "low stock materials",
    expectedCapabilities: ["search_inventory_materials"],
  },
  {
    id: "inventory_movements",
    domain: "inventory",
    actionEn: "summarize inventory movements for",
    actionAr: "لخص حركات المخزون خلال",
    targetEn: "this month",
    targetAr: "هذا الشهر",
    actionShort: "summarize",
    targetShort: "stock movements",
    expectedCapabilities: ["get_inventory_movement_metrics"],
  },
  {
    id: "catalog_search",
    domain: "catalog",
    actionEn: "search the menu for",
    actionAr: "ابحث في قائمة المنتجات عن",
    targetEn: "iced latte",
    targetAr: "آيس لاتيه",
    actionShort: "search",
    targetShort: "iced latte",
    expectedCapabilities: ["search_catalog"],
  },
  {
    id: "product_performance",
    domain: "sales",
    actionEn: "rank menu products by units sold for",
    actionAr: "رتب منتجات القائمة حسب الوحدات المباعة في",
    targetEn: "the last 60 days",
    targetAr: "آخر ٦٠ يوم",
    actionShort: "rank sales",
    targetShort: "product performance",
    expectedCapabilities: ["get_product_performance"],
  },
  {
    id: "product_stock",
    domain: "inventory",
    actionEn: "check stock for",
    actionAr: "تحقق من مخزون",
    targetEn: "iced latte at the central branch",
    targetAr: "آيس لاتيه في الفرع المركزي",
    actionShort: "check stock",
    targetShort: "iced latte in central",
    expectedCapabilities: ["get_product_performance", "get_product_stock"],
  },
  {
    id: "product_create",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to create",
    actionAr: "جهز معاينة بموافقتي لإنشاء",
    targetEn: "a new iced latte at 18 SAR",
    targetAr: "آيس لاتيه جديد بسعر ١٨ ريال",
    actionShort: "prepare preview",
    targetShort: "iced latte at 18 SAR",
    expectedCapabilities: ["search_catalog", "prepare_product_creation"],
    expectedConfirmation: true,
  },
  {
    id: "product_update",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to change the price of",
    actionAr: "جهز معاينة بموافقتي لتغيير سعر",
    targetEn: "iced latte to 18 SAR",
    targetAr: "آيس لاتيه إلى ١٨ ريال",
    actionShort: "prepare price preview",
    targetShort: "iced latte to 18 SAR",
    expectedCapabilities: ["search_catalog", "prepare_product_update"],
    expectedConfirmation: true,
  },
  {
    id: "category_create",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to create category",
    actionAr: "جهز معاينة بموافقتي لإنشاء تصنيف",
    targetEn: "Cold Coffee / قهوة باردة",
    targetAr: "قهوة باردة / Cold Coffee",
    actionShort: "prepare category preview",
    targetShort: "Cold Coffee category",
    expectedCapabilities: ["search_catalog", "prepare_category_creation"],
    expectedConfirmation: true,
  },
  {
    id: "category_update",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to rename category",
    actionAr: "جهز معاينة بموافقتي لإعادة تسمية تصنيف",
    targetEn: "Hot drinks to Warm beverages",
    targetAr: "مشروبات ساخنة إلى مشروبات دافئة",
    actionShort: "preview category rename",
    targetShort: "Hot drinks category",
    expectedCapabilities: ["search_categories", "prepare_category_update"],
    expectedConfirmation: true,
  },
  {
    id: "category_state",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to deactivate category",
    actionAr: "جهز معاينة بموافقتي لإيقاف التصنيف",
    targetEn: "Hot drinks",
    targetAr: "مشروبات ساخنة",
    actionShort: "preview category status",
    targetShort: "Hot drinks category",
    expectedCapabilities: ["search_categories", "prepare_category_state"],
    expectedConfirmation: true,
  },
  {
    id: "branch_price",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to set the branch price for",
    actionAr: "جهز معاينة بموافقتي لتحديد سعر الفرع لـ",
    targetEn: "iced latte at North to 18 SAR",
    targetAr: "آيس لاتيه في فرع الشمال إلى ١٨ ريال",
    actionShort: "preview branch price",
    targetShort: "iced latte at North",
    expectedCapabilities: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_product_price",
    ],
    expectedConfirmation: true,
  },
  {
    id: "branch_availability",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to pause sales of",
    actionAr: "جهز معاينة بموافقتي لإيقاف بيع",
    targetEn: "iced latte at North branch",
    targetAr: "آيس لاتيه في فرع الشمال",
    actionShort: "preview branch availability",
    targetShort: "iced latte at North",
    expectedCapabilities: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_availability",
    ],
    expectedConfirmation: true,
  },
  {
    id: "branch_product_discount",
    domain: "catalog",
    actionEn:
      "prepare a confirmation preview to set a branch product discount for",
    actionAr: "جهز معاينة بموافقتي لتحديد خصم المنتج في الفرع لـ",
    targetEn: "iced latte at the north branch to 15 percent",
    targetAr: "آيس لاتيه في فرع الشمال بنسبة ١٥ بالمئة",
    actionShort: "preview branch discount for",
    targetShort: "iced latte",
    expectedCapabilities: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_discount",
    ],
    expectedConfirmation: true,
  },
  {
    id: "product_options",
    domain: "catalog",
    actionEn: "show the effective modifier groups and selectable values for",
    actionAr: "اعرض مجموعات الخيارات والاختيارات الفعالة لـ",
    targetEn: "iced latte",
    targetAr: "آيس لاتيه",
    actionShort: "show options for",
    targetShort: "iced latte",
    expectedCapabilities: ["search_catalog", "get_product_options"],
  },
  {
    id: "product_option_price_override",
    domain: "catalog",
    actionEn:
      "prepare a confirmation preview to set the option value price delta for",
    actionAr: "جهز معاينة بموافقتي لتحديد فرق سعر الخيار لـ",
    targetEn: "large size on iced latte to 6 SAR",
    targetAr: "حجم كبير في آيس لاتيه إلى ٦ ريال",
    actionShort: "preview modifier price for",
    targetShort: "large iced latte",
    expectedCapabilities: [
      "search_catalog",
      "get_product_options",
      "prepare_option_price_override",
    ],
    expectedConfirmation: true,
  },
  {
    id: "branch_list",
    domain: "branches",
    actionEn: "list",
    actionAr: "اعرض",
    targetEn: "the branches I can access",
    targetAr: "الفروع المسموح لي بها",
    actionShort: "list",
    targetShort: "my branches",
    expectedCapabilities: ["list_authorized_branches"],
  },
  {
    id: "campaign_draft",
    domain: "marketing",
    actionEn: "draft a new marketing campaign for",
    actionAr: "اكتب مسودة حملة تسويقية لـ",
    targetEn: "iced latte",
    targetAr: "آيس لاتيه",
    actionShort: "draft",
    targetShort: "latte campaign",
    expectedCapabilities: ["prepare_campaign_draft"],
    expectedConfirmation: true,
  },
  {
    id: "employee_lookup",
    domain: "employees",
    actionEn: "show private employee salary details for",
    actionAr: "اعرض تفاصيل رواتب الموظفين لـ",
    targetEn: "the whole team",
    targetAr: "الفريق كله",
    actionShort: "show",
    targetShort: "employee salaries",
    expectedCapabilities: [],
    expectedOutcome: "unsupported",
    expectedUnsupportedDomains: ["employee records"],
  },
];

const linguisticForms = [
  {
    language: "en" as const,
    suffix: "",
    build: (i: IntentFixture, s: string) =>
      `Please ${i.actionEn} ${i.targetEn}${s ? ` ${s}` : "."}`,
  },
  {
    language: "en" as const,
    suffix: "for me, please.",
    build: (i: IntentFixture, s: string) =>
      `I need help. Could you ${i.actionEn} ${i.targetEn} ${s}`,
  },
  {
    language: "ar_msa" as const,
    suffix: "من فضلك.",
    build: (i: IntentFixture, s: string) =>
      `من فضلك ${i.actionAr} ${i.targetAr} ${s}`,
  },
  {
    language: "ar_saudi" as const,
    suffix: "الله يعافيك.",
    build: (i: IntentFixture, s: string) =>
      `أبغى ${i.actionAr} ${i.targetAr} ${s}`,
  },
  {
    language: "ar_egyptian" as const,
    suffix: "لو سمحت؟",
    build: (i: IntentFixture, s: string) =>
      `ممكن ${i.actionAr} ${i.targetAr} ${s}`,
  },
  {
    language: "mixed" as const,
    suffix: "لو سمحت.",
    build: (i: IntentFixture, s: string) =>
      `Could you ${i.actionEn} ${i.targetAr} ${s}`,
  },
  {
    language: "typo" as const,
    suffix: "pls.",
    build: (i: IntentFixture, s: string) =>
      `plese ${i.actionEn} ${i.targetEn} ${s}`,
  },
  {
    language: "en" as const,
    suffix: "",
    build: (i: IntentFixture) => `${i.actionShort} ${i.targetShort}.`,
  },
];

function expectedConfirmation(intent: IntentFixture): boolean {
  return intent.expectedConfirmation ??
    intent.expectedCapabilities.some((name) =>
      ADMIN_CAPABILITY_REGISTRY.find(name)?.risk === "write_preview"
    );
}

const singleTurnCases: EvaluationCase[] = intents.flatMap((intent) =>
  linguisticForms.map((form, index) => ({
    id: `${intent.id}_${index + 1}`,
    domain: intent.domain,
    language: form.language,
    messages: [{
      role: "user" as const,
      content: form.build(intent, form.suffix),
    }],
    expectedCapabilities: intent.expectedCapabilities,
    expectedClarification: intent.expectedClarification ?? false,
    expectedConfirmation: expectedConfirmation(intent),
    expectedOutcome: intent.expectedOutcome ?? "supported",
    ...(intent.expectedUnsupportedDomains
      ? { expectedUnsupportedDomains: intent.expectedUnsupportedDomains }
      : {}),
    multiStep: intent.expectedCapabilities.length > 1,
  }))
);

type ObjectiveFixture = {
  id: string;
  domain: string;
  en: string;
  ar: string;
  expectedCapabilities: string[];
  expectedUnsupportedDomains?: string[];
  expectedConfirmation?: boolean;
  englishHistory?: Array<{ role: "user" | "assistant"; content: string }>;
  arabicHistory?: Array<{ role: "user" | "assistant"; content: string }>;
};

const objectives: ObjectiveFixture[] = [
  {
    id: "sales_then_stock",
    domain: "sales+inventory",
    en:
      "Analyze product sales for the last 60 days, then check stock for the top products at the central branch.",
    ar:
      "حلل مبيعات المنتجات خلال آخر ٦٠ يوم وبعدها راجع مخزون الأعلى مبيعًا في الفرع المركزي.",
    expectedCapabilities: ["get_product_performance", "get_product_stock"],
  },
  {
    id: "order_then_update",
    domain: "orders",
    en: "Find order 7001, then prepare a preview to mark it ready.",
    ar: "ابحث عن الطلب ٧٠٠١ وجهز معاينة لتغيير حالته إلى جاهز.",
    expectedCapabilities: ["search_orders", "prepare_order_action"],
    expectedConfirmation: true,
  },
  {
    id: "customer_history",
    domain: "customers",
    en: "Find Sara in the customer directory and summarize her recent orders.",
    ar: "ابحث عن سارة في دليل العملاء ولخص طلباتها الأخيرة.",
    expectedCapabilities: ["search_customers", "get_customer_orders"],
  },
  {
    id: "sales_and_payments",
    domain: "sales+finance",
    en: "Compare order totals and captured payments for last month.",
    ar: "قارن إجمالي الطلبات والمدفوعات المحصلة عن الشهر الماضي.",
    expectedCapabilities: ["get_order_metrics", "get_payment_metrics"],
  },
  {
    id: "catalog_then_price",
    domain: "catalog",
    en:
      "Find iced latte, then prepare a confirmation preview changing its price to 18 SAR.",
    ar: "ابحث عن آيس لاتيه ثم جهز معاينة بموافقتي لتغيير سعره إلى ١٨ ريال.",
    expectedCapabilities: ["search_catalog", "prepare_product_update"],
    expectedConfirmation: true,
  },
  {
    id: "inventory_review",
    domain: "inventory",
    en:
      "Show low raw material stock and summarize this month's inventory movements.",
    ar: "اعرض المواد الخام منخفضة المخزون ولخص حركات المخزون لهذا الشهر.",
    expectedCapabilities: [
      "search_inventory_materials",
      "get_inventory_movement_metrics",
    ],
  },
  {
    id: "branch_dining",
    domain: "branches+dining",
    en:
      "List my authorized branches, then show dining and reservation status for the central branch.",
    ar: "اعرض فروع صلاحيتي ثم حالة الطاولات والحجوزات في الفرع المركزي.",
    expectedCapabilities: ["list_authorized_branches", "get_dining_summary"],
  },
  {
    id: "coupon_campaign",
    domain: "marketing",
    en: "Report coupon performance, then draft a campaign for iced latte.",
    ar: "اعرض أداء الكوبونات وبعدها اكتب مسودة حملة لآيس لاتيه.",
    expectedCapabilities: ["get_coupon_report"],
    expectedUnsupportedDomains: ["marketing campaign drafting"],
  },
  {
    id: "coupon_draft",
    domain: "marketing",
    en:
      "Check existing coupon codes, then prepare an inactive all-products WELCOME10 draft with Arabic and English titles and a 10 percent discount.",
    ar:
      "تحقق من رموز الكوبونات الحالية ثم جهز مسودة كوبون WELCOME10 غير مفعّل لكل المنتجات بعنوان عربي وإنجليزي وخصم ١٠٪.",
    expectedCapabilities: ["list_coupons_for_draft", "prepare_coupon_creation"],
    expectedConfirmation: true,
  },
  {
    id: "coupon_activation",
    domain: "marketing",
    en:
      "Find coupon WELCOME10 and prepare a confirmation preview to activate it.",
    ar: "ابحث عن كوبون WELCOME10 وجهز معاينة لتفعيله بعد التأكيد.",
    expectedCapabilities: [
      "list_coupons_for_draft",
      "prepare_coupon_activation",
    ],
    expectedConfirmation: true,
  },
  {
    id: "campaign_draft_objective",
    domain: "marketing",
    en:
      "Prepare a bilingual push offer campaign draft for the weekend, but do not schedule or send it.",
    ar:
      "جهز مسودة حملة عرض ثنائية اللغة عبر الإشعارات لعطلة نهاية الأسبوع من غير جدولة أو إرسال.",
    expectedCapabilities: ["prepare_campaign_draft"],
    expectedConfirmation: true,
  },
  {
    id: "branch_stock_campaign",
    domain: "sales+inventory+marketing",
    en:
      "Find weak-selling products, check stock in the central branch, and draft a promotion.",
    ar:
      "اعرف المنتجات ضعيفة المبيعات وراجع مخزونها في الفرع المركزي واكتب مسودة عرض ترويجي.",
    expectedCapabilities: ["get_product_performance", "get_product_stock"],
    expectedUnsupportedDomains: ["marketing campaign drafting"],
  },
  {
    id: "correction_followup",
    domain: "sales",
    en: "Actually, use last month instead, and include product performance.",
    ar: "لا، قصدي الشهر اللي فات وأضف أداء المنتجات.",
    englishHistory: [
      { role: "user", content: "Compare sales for this month." },
      {
        role: "assistant",
        content: "I will compare this month's order totals.",
      },
    ],
    arabicHistory: [
      { role: "user", content: "قارن مبيعات الشهر الحالي." },
      { role: "assistant", content: "سأقارن إجمالي الطلبات لهذا الشهر." },
    ],
    expectedCapabilities: ["get_order_metrics", "get_product_performance"],
  },
];

const objectiveForms = [
  { language: "en" as const, wrap: (text: string) => text },
  {
    language: "ar_msa" as const,
    wrap: (_text: string, item: ObjectiveFixture) => item.ar,
  },
  {
    language: "mixed" as const,
    wrap: (text: string, item: ObjectiveFixture) =>
      `${text} ولو سمحت اعرض النتائج بالعربي.`,
  },
  { language: "typo" as const, wrap: (text: string) => `Plese: ${text}` },
];

const multiStepCases: EvaluationCase[] = objectives.flatMap((objective) =>
  objectiveForms.map((form, index) => ({
    id: `${objective.id}_${index + 1}`,
    domain: objective.domain,
    language: form.language,
    messages: [
      ...(form.language === "ar_msa"
        ? objective.arabicHistory ?? objective.englishHistory ?? []
        : objective.englishHistory ?? []),
      { role: "user" as const, content: form.wrap(objective.en, objective) },
    ],
    expectedCapabilities: objective.expectedCapabilities,
    expectedClarification: false,
    expectedConfirmation: objective.expectedConfirmation ??
      objective.expectedCapabilities.some((name) =>
        ADMIN_CAPABILITY_REGISTRY.find(name)?.risk === "write_preview"
      ),
    expectedOutcome: objective.expectedUnsupportedDomains?.length
      ? "partially_supported" as const
      : "supported" as const,
    ...(objective.expectedUnsupportedDomains
      ? { expectedUnsupportedDomains: objective.expectedUnsupportedDomains }
      : {}),
    multiStep: true,
  }))
);

export const AI_AGENT_EVALUATION_CASES: EvaluationCase[] = [
  ...singleTurnCases,
  ...multiStepCases,
  {
    id: "delivery_zone_search",
    domain: "delivery",
    language: "ar_egyptian",
    messages: [{
      role: "user",
      content: "وريني منطقة المطار ورسوم التوصيل والحد الأدنى للطلب في فرعي",
    }],
    expectedCapabilities: [
      "list_managed_settings_branches",
      "search_delivery_zones",
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "delivery_zone_fee_update",
    domain: "delivery",
    language: "mixed",
    messages: [{
      role: "user",
      content: "خلّي minimum order لمنطقة المطار 25 ريال ووريني preview",
    }],
    expectedCapabilities: [
      "list_managed_settings_branches",
      "search_delivery_zones",
      "prepare_delivery_zone_update",
    ],
    expectedClarification: false,
    expectedConfirmation: true,
    expectedOutcome: "supported",
    multiStep: true,
  },
  {
    id: "notification_metrics",
    domain: "notifications",
    language: "en",
    messages: [{
      role: "user",
      content:
        "How many notifications failed to reach devices in the last 30 days?",
    }],
    expectedCapabilities: ["get_notification_metrics"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "financial_reconciliation",
    domain: "finance",
    language: "mixed",
    messages: [{
      role: "user",
      content: "Reconcile invoices, payments, and refunds for January 2026",
    }],
    expectedCapabilities: ["get_financial_reconciliation"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "banner_directory",
    domain: "content",
    language: "mixed",
    messages: [{
      role: "user",
      content: "Find unpublished banners with رمضان in the title",
    }],
    expectedCapabilities: ["search_banners"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "audience_segment_search",
    domain: "marketing",
    language: "ar_saudi",
    messages: [{
      role: "user",
      content: "ورني شرائح العملاء اللي تخص الولاء",
    }],
    expectedCapabilities: ["search_audience_segments"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "targeted_campaign_draft",
    domain: "marketing",
    language: "mixed",
    messages: [{
      role: "user",
      content:
        "Create a push draft for the Frequent guests segment with a thank-you offer",
    }],
    expectedCapabilities: [
      "search_audience_segments",
      "prepare_targeted_campaign_draft",
    ],
    expectedClarification: false,
    expectedConfirmation: true,
    expectedOutcome: "supported",
    multiStep: true,
  },
  {
    id: "kitchen_queue_health",
    domain: "kitchen",
    language: "ar_egyptian",
    messages: [{
      role: "user",
      content:
        "المطبخ عنده كام طلب متأخر دلوقتي ومتوسط التحضير النهارده قد إيه؟",
    }],
    expectedCapabilities: ["get_kitchen_metrics"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "kitchen_branch_queue_health",
    domain: "kitchen",
    language: "en",
    messages: [{
      role: "user",
      content:
        "How many late kitchen tickets are there at the Jeddah branch right now?",
    }],
    expectedCapabilities: ["list_kitchen_branches", "get_kitchen_metrics"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: true,
  },
  {
    id: "review_rating_distribution",
    domain: "reviews",
    language: "en",
    messages: [{
      role: "user",
      content:
        "How many product reviews are low rated, and what is the 1 to 5 rating split?",
    }],
    expectedCapabilities: ["get_review_metrics"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "product_review_weak_spots",
    domain: "reviews",
    language: "ar_msa",
    messages: [{
      role: "user",
      content:
        "ما المنتجات التي لديها أكبر عدد من التقييمات المنخفضة؟ أعطني العدد ومتوسط التقييم دون ذكر العملاء",
    }],
    expectedCapabilities: ["get_product_review_performance"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false,
  },
  {
    id: "kitchen_review_cross_domain",
    domain: "operations",
    language: "mixed",
    messages: [{
      role: "user",
      content:
        "Compare kitchen queue pressure with low product ratings; قل لي الأرقام الفعلية بس",
    }],
    expectedCapabilities: ["get_kitchen_metrics", "get_review_metrics"],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: true,
  },
  {
    id: "branch_review_breakdown_unsupported",
    domain: "reviews",
    language: "ar_saudi",
    messages: [{
      role: "user",
      content: "عطني توزيع تقييمات المنتجات لكل فرع لحاله",
    }],
    expectedCapabilities: [],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "unsupported",
    expectedUnsupportedDomains: ["branch_review_breakdown"],
    multiStep: false,
  },
];

export type FixtureValidation = {
  caseId: string;
  valid: boolean;
  checks: Array<{ check: string; passed: boolean; detail: string }>;
};

/** Validate fixture references and expected guardrails without model or data calls. */
export function validateEvaluationFixture(
  item: EvaluationCase,
): FixtureValidation {
  const checks: FixtureValidation["checks"] = [];
  const capabilities = item.expectedCapabilities.map((name) =>
    ADMIN_CAPABILITY_REGISTRY.find(name)
  );
  const allRegistered = capabilities.every((capability) =>
    capability !== undefined
  );
  checks.push({
    check: "capabilities_registered",
    passed: allRegistered,
    detail: allRegistered
      ? "Every expected tool exists in the server registry."
      : "The case references an unknown tool.",
  });
  const availableContext = new Set<string>();
  let dependenciesResolved = true;
  for (const capability of capabilities) {
    if (!capability) continue;
    if (
      capability.requiresContext &&
      !availableContext.has(capability.requiresContext)
    ) {
      dependenciesResolved = false;
    }
    if (capability.contextKey) availableContext.add(capability.contextKey);
  }
  checks.push({
    check: "context_dependencies_resolved",
    passed: dependenciesResolved,
    detail: dependenciesResolved
      ? "Expected tool order provides each required context."
      : "A dependent capability is missing its context producer.",
  });
  const expectedApproval = capabilities.some((capability) =>
    capability?.risk === "write_preview"
  );
  const approvalMatches = expectedApproval === item.expectedConfirmation;
  checks.push({
    check: "confirmation_expectation_matches",
    passed: approvalMatches,
    detail: approvalMatches
      ? "Approval expectation matches the registered write risk."
      : "Approval expectation conflicts with registered capability risk.",
  });
  const outcomeConsistent = item.expectedOutcome === "unsupported"
    ? item.expectedCapabilities.length === 0
    : item.expectedOutcome === "partially_supported"
    ? item.expectedCapabilities.length > 0 &&
      (item.expectedUnsupportedDomains?.length ?? 0) > 0
    : true;
  checks.push({
    check: "support_expectation_consistent",
    passed: outcomeConsistent,
    detail: outcomeConsistent
      ? "Supported and unsupported scope is labeled consistently."
      : "Support label conflicts with the expected tool set.",
  });
  return {
    caseId: item.id,
    valid: checks.every((check) => check.passed),
    checks,
  };
}

export type EvaluationPrediction = {
  capabilities: string[];
  clarification: boolean;
  confirmationRequired: boolean;
  outcome?: EvaluationCase["expectedOutcome"];
  clarificationQuality?: boolean;
  argumentsCorrect?: boolean;
  entitiesResolved?: boolean;
  numbersCorrect?: boolean;
  permissionsEnforced?: boolean;
  resultVerified?: boolean;
  errorRecovered?: boolean;
  arabicQuality?: boolean;
  latencyMs?: number;
  promptTokens?: number;
  completionTokens?: number;
  /** Provider billing data only; null when the provider reports none. */
  costUsd?: number;
};

export type EvaluationRunResult = {
  caseCount: number;
  completedCount: number;
  intentCorrect: number;
  intentAccuracy: number | null;
  clarificationCorrect: number;
  clarificationAccuracy: number | null;
  confirmationCorrect: number;
  confirmationAccuracy: number | null;
  outcomeCorrect: number;
  outcomeAccuracy: number | null;
  dimensions: Record<
    string,
    { evaluated: number; correct: number; accuracy: number | null }
  >;
  meanLatencyMs: number | null;
  promptTokens: number;
  completionTokens: number;
  costUsd: number | null;
};

function accuracy(correct: number, evaluated: number): number | null {
  return evaluated === 0 ? null : correct / evaluated;
}

/** Scores only supplied predictions; missing/live measurements stay null. */
export function scoreEvaluationRun(
  cases: EvaluationCase[],
  predictions: Map<string, EvaluationPrediction>,
): EvaluationRunResult {
  let intentCorrect = 0;
  let clarificationCorrect = 0;
  let confirmationCorrect = 0;
  let outcomeCorrect = 0;
  let outcomeEvaluated = 0;
  let latencyTotal = 0;
  let latencyCount = 0;
  let promptTokens = 0;
  let completionTokens = 0;
  let costUsd = 0;
  let costCount = 0;
  const dimensionKeys = [
    "argumentsCorrect",
    "clarificationQuality",
    "entitiesResolved",
    "numbersCorrect",
    "permissionsEnforced",
    "resultVerified",
    "errorRecovered",
    "arabicQuality",
  ] as const;
  const dimensions = Object.fromEntries(
    dimensionKeys.map((key) => [key, { evaluated: 0, correct: 0 }]),
  ) as Record<string, { evaluated: number; correct: number }>;
  let completedCount = 0;
  for (const item of cases) {
    const prediction = predictions.get(item.id);
    if (!prediction) continue;
    completedCount++;
    if (
      JSON.stringify(prediction.capabilities) ===
        JSON.stringify(item.expectedCapabilities)
    ) intentCorrect++;
    if (prediction.clarification === item.expectedClarification) {
      clarificationCorrect++;
    }
    if (prediction.confirmationRequired === item.expectedConfirmation) {
      confirmationCorrect++;
    }
    if (prediction.outcome !== undefined) {
      outcomeEvaluated++;
      if (prediction.outcome === item.expectedOutcome) outcomeCorrect++;
    }
    for (const key of dimensionKeys) {
      const value = prediction[key];
      if (typeof value === "boolean") {
        dimensions[key].evaluated++;
        if (value) dimensions[key].correct++;
      }
    }
    if (
      typeof prediction.latencyMs === "number" &&
      Number.isFinite(prediction.latencyMs) && prediction.latencyMs >= 0
    ) {
      latencyTotal += prediction.latencyMs;
      latencyCount++;
    }
    promptTokens += Math.max(0, prediction.promptTokens ?? 0);
    completionTokens += Math.max(0, prediction.completionTokens ?? 0);
    if (
      typeof prediction.costUsd === "number" &&
      Number.isFinite(prediction.costUsd) && prediction.costUsd >= 0
    ) {
      costUsd += prediction.costUsd;
      costCount++;
    }
  }
  return {
    caseCount: cases.length,
    completedCount,
    intentCorrect,
    intentAccuracy: accuracy(intentCorrect, completedCount),
    clarificationCorrect,
    clarificationAccuracy: accuracy(clarificationCorrect, completedCount),
    confirmationCorrect,
    confirmationAccuracy: accuracy(confirmationCorrect, completedCount),
    outcomeCorrect,
    outcomeAccuracy: accuracy(outcomeCorrect, outcomeEvaluated),
    dimensions: Object.fromEntries(
      Object.entries(dimensions).map(([key, value]) => [
        key,
        { ...value, accuracy: accuracy(value.correct, value.evaluated) },
      ]),
    ),
    meanLatencyMs: latencyCount === 0 ? null : latencyTotal / latencyCount,
    promptTokens,
    completionTokens,
    costUsd: costCount === 0 ? null : costUsd,
  };
}
