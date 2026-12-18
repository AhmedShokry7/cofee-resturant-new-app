import { ADMIN_CAPABILITY_REGISTRY } from "./admin-agent.ts";
const intents = [
  {
    id: "order_search",
    domain: "orders",
    actionEn: "find",
    actionAr: "ابحث عن",
    targetEn: "order 7001",
    targetAr: "الطلب ٧٠٠١",
    actionShort: "find",
    targetShort: "order 7001",
    expectedCapabilities: [
      "search_orders"
    ]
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
    expectedCapabilities: [
      "get_order_metrics"
    ]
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
    expectedCapabilities: [
      "search_orders",
      "prepare_order_action"
    ]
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
    expectedCapabilities: [
      "get_payment_metrics"
    ]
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
    expectedCapabilities: [
      "get_dining_summary"
    ]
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
    expectedCapabilities: [
      "search_customers"
    ]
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
    expectedCapabilities: [
      "search_customers",
      "get_customer_orders"
    ]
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
    expectedCapabilities: [
      "get_coupon_report"
    ]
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
    expectedCapabilities: [
      "get_inventory_metrics"
    ]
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
    expectedCapabilities: [
      "search_inventory_materials"
    ]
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
    expectedCapabilities: [
      "get_inventory_movement_metrics"
    ]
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
    expectedCapabilities: [
      "search_catalog"
    ]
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
    expectedCapabilities: [
      "get_product_performance"
    ]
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
    expectedCapabilities: [
      "get_product_performance",
      "get_product_stock"
    ]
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
    expectedCapabilities: [
      "search_catalog",
      "prepare_product_creation"
    ],
    expectedConfirmation: true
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
    expectedCapabilities: [
      "search_catalog",
      "prepare_product_update"
    ],
    expectedConfirmation: true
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
    expectedCapabilities: [
      "search_catalog",
      "prepare_category_creation"
    ],
    expectedConfirmation: true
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
    expectedCapabilities: [
      "search_categories",
      "prepare_category_update"
    ],
    expectedConfirmation: true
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
    expectedCapabilities: [
      "search_categories",
      "prepare_category_state"
    ],
    expectedConfirmation: true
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
      "prepare_branch_product_price"
    ],
    expectedConfirmation: true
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
      "prepare_branch_availability"
    ],
    expectedConfirmation: true
  },
  {
    id: "branch_product_discount",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to set a branch product discount for",
    actionAr: "جهز معاينة بموافقتي لتحديد خصم المنتج في الفرع لـ",
    targetEn: "iced latte at the north branch to 15 percent",
    targetAr: "آيس لاتيه في فرع الشمال بنسبة ١٥ بالمئة",
    actionShort: "preview branch discount for",
    targetShort: "iced latte",
    expectedCapabilities: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_discount"
    ],
    expectedConfirmation: true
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
    expectedCapabilities: [
      "search_catalog",
      "get_product_options"
    ]
  },
  {
    id: "product_option_price_override",
    domain: "catalog",
    actionEn: "prepare a confirmation preview to set the option value price delta for",
    actionAr: "جهز معاينة بموافقتي لتحديد فرق سعر الخيار لـ",
    targetEn: "large size on iced latte to 6 SAR",
    targetAr: "حجم كبير في آيس لاتيه إلى ٦ ريال",
    actionShort: "preview modifier price for",
    targetShort: "large iced latte",
    expectedCapabilities: [
      "search_catalog",
      "get_product_options",
      "prepare_option_price_override"
    ],
    expectedConfirmation: true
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
    expectedCapabilities: [
      "list_authorized_branches"
    ]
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
    expectedCapabilities: [
      "prepare_campaign_draft"
    ],
    expectedConfirmation: true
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
    expectedUnsupportedDomains: [
      "employee records"
    ]
  }
];
const linguisticForms = [
  {
    language: "en",
    suffix: "",
    build: (i, s)=>`Please ${i.actionEn} ${i.targetEn}${s ? ` ${s}` : "."}`
  },
  {
    language: "en",
    suffix: "for me, please.",
    build: (i, s)=>`I need help. Could you ${i.actionEn} ${i.targetEn} ${s}`
  },
  {
    language: "ar_msa",
    suffix: "من فضلك.",
    build: (i, s)=>`من فضلك ${i.actionAr} ${i.targetAr} ${s}`
  },
  {
    language: "ar_saudi",
    suffix: "الله يعافيك.",
    build: (i, s)=>`أبغى ${i.actionAr} ${i.targetAr} ${s}`
  },
  {
    language: "ar_egyptian",
    suffix: "لو سمحت؟",
    build: (i, s)=>`ممكن ${i.actionAr} ${i.targetAr} ${s}`
  },
  {
    language: "mixed",
    suffix: "لو سمحت.",
    build: (i, s)=>`Could you ${i.actionEn} ${i.targetAr} ${s}`
  },
  {
    language: "typo",
    suffix: "pls.",
    build: (i, s)=>`plese ${i.actionEn} ${i.targetEn} ${s}`
  },
  {
    language: "en",
    suffix: "",
    build: (i)=>`${i.actionShort} ${i.targetShort}.`
  }
];
function expectedConfirmation(intent) {
  return intent.expectedConfirmation ?? intent.expectedCapabilities.some((name)=>ADMIN_CAPABILITY_REGISTRY.find(name)?.risk === "write_preview");
}
const singleTurnCases = intents.flatMap((intent)=>linguisticForms.map((form, index)=>({
      id: `${intent.id}_${index + 1}`,
      domain: intent.domain,
      language: form.language,
      messages: [
        {
          role: "user",
          content: form.build(intent, form.suffix)
        }
      ],
      expectedCapabilities: intent.expectedCapabilities,
      expectedClarification: intent.expectedClarification ?? false,
      expectedConfirmation: expectedConfirmation(intent),
      expectedOutcome: intent.expectedOutcome ?? "supported",
      ...intent.expectedUnsupportedDomains ? {
        expectedUnsupportedDomains: intent.expectedUnsupportedDomains
      } : {},
      multiStep: intent.expectedCapabilities.length > 1
    })));
const objectives = [
  {
    id: "sales_then_stock",
    domain: "sales+inventory",
    en: "Analyze product sales for the last 60 days, then check stock for the top products at the central branch.",
    ar: "حلل مبيعات المنتجات خلال آخر ٦٠ يوم وبعدها راجع مخزون الأعلى مبيعًا في الفرع المركزي.",
    expectedCapabilities: [
      "get_product_performance",
      "get_product_stock"
    ]
  },
  {
    id: "order_then_update",
    domain: "orders",
    en: "Find order 7001, then prepare a preview to mark it ready.",
    ar: "ابحث عن الطلب ٧٠٠١ وجهز معاينة لتغيير حالته إلى جاهز.",
    expectedCapabilities: [
      "search_orders",
      "prepare_order_action"
    ],
    expectedConfirmation: true
  },
  {
    id: "customer_history",
    domain: "customers",
    en: "Find Sara in the customer directory and summarize her recent orders.",
    ar: "ابحث عن سارة في دليل العملاء ولخص طلباتها الأخيرة.",
    expectedCapabilities: [
      "search_customers",
      "get_customer_orders"
    ]
  },
  {
    id: "sales_and_payments",
    domain: "sales+finance",
    en: "Compare order totals and captured payments for last month.",
    ar: "قارن إجمالي الطلبات والمدفوعات المحصلة عن الشهر الماضي.",
    expectedCapabilities: [
      "get_order_metrics",
      "get_payment_metrics"
    ]
  },
  {
    id: "catalog_then_price",
    domain: "catalog",
    en: "Find iced latte, then prepare a confirmation preview changing its price to 18 SAR.",
    ar: "ابحث عن آيس لاتيه ثم جهز معاينة بموافقتي لتغيير سعره إلى ١٨ ريال.",
    expectedCapabilities: [
      "search_catalog",
      "prepare_product_update"
    ],
    expectedConfirmation: true
  },
  {
    id: "inventory_review",
    domain: "inventory",
    en: "Show low raw material stock and summarize this month's inventory movements.",
    ar: "اعرض المواد الخام منخفضة المخزون ولخص حركات المخزون لهذا الشهر.",
    expectedCapabilities: [
      "search_inventory_materials",
      "get_inventory_movement_metrics"
    ]
  },
  {
    id: "branch_dining",
    domain: "branches+dining",
    en: "List my authorized branches, then show dining and reservation status for the central branch.",
    ar: "اعرض فروع صلاحيتي ثم حالة الطاولات والحجوزات في الفرع المركزي.",
    expectedCapabilities: [
      "list_authorized_branches",
      "get_dining_summary"
    ]
  },
  {
    id: "coupon_campaign",
    domain: "marketing",
    en: "Report coupon performance, then draft a campaign for iced latte.",
    ar: "اعرض أداء الكوبونات وبعدها اكتب مسودة حملة لآيس لاتيه.",
    expectedCapabilities: [
      "get_coupon_report"
    ],
    expectedUnsupportedDomains: [
      "marketing campaign drafting"
    ]
  },
  {
    id: "coupon_draft",
    domain: "marketing",
    en: "Check existing coupon codes, then prepare an inactive all-products WELCOME10 draft with Arabic and English titles and a 10 percent discount.",
    ar: "تحقق من رموز الكوبونات الحالية ثم جهز مسودة كوبون WELCOME10 غير مفعّل لكل المنتجات بعنوان عربي وإنجليزي وخصم ١٠٪.",
    expectedCapabilities: [
      "list_coupons_for_draft",
      "prepare_coupon_creation"
    ],
    expectedConfirmation: true
  },
  {
    id: "coupon_activation",
    domain: "marketing",
    en: "Find coupon WELCOME10 and prepare a confirmation preview to activate it.",
    ar: "ابحث عن كوبون WELCOME10 وجهز معاينة لتفعيله بعد التأكيد.",
    expectedCapabilities: [
      "list_coupons_for_draft",
      "prepare_coupon_activation"
    ],
    expectedConfirmation: true
  },
  {
    id: "campaign_draft_objective",
    domain: "marketing",
    en: "Prepare a bilingual push offer campaign draft for the weekend, but do not schedule or send it.",
    ar: "جهز مسودة حملة عرض ثنائية اللغة عبر الإشعارات لعطلة نهاية الأسبوع من غير جدولة أو إرسال.",
    expectedCapabilities: [
      "prepare_campaign_draft"
    ],
    expectedConfirmation: true
  },
  {
    id: "branch_stock_campaign",
    domain: "sales+inventory+marketing",
    en: "Find weak-selling products, check stock in the central branch, and draft a promotion.",
    ar: "اعرف المنتجات ضعيفة المبيعات وراجع مخزونها في الفرع المركزي واكتب مسودة عرض ترويجي.",
    expectedCapabilities: [
      "get_product_performance",
      "get_product_stock"
    ],
    expectedUnsupportedDomains: [
      "marketing campaign drafting"
    ]
  },
  {
    id: "correction_followup",
    domain: "sales",
    en: "Actually, use last month instead, and include product performance.",
    ar: "لا، قصدي الشهر اللي فات وأضف أداء المنتجات.",
    englishHistory: [
      {
        role: "user",
        content: "Compare sales for this month."
      },
      {
        role: "assistant",
        content: "I will compare this month's order totals."
      }
    ],
    arabicHistory: [
      {
        role: "user",
        content: "قارن مبيعات الشهر الحالي."
      },
      {
        role: "assistant",
        content: "سأقارن إجمالي الطلبات لهذا الشهر."
      }
    ],
    expectedCapabilities: [
      "get_order_metrics",
      "get_product_performance"
    ]
  }
];
const objectiveForms = [
  {
    language: "en",
    wrap: (text)=>text
  },
  {
    language: "ar_msa",
    wrap: (_text, item)=>item.ar
  },
  {
    language: "mixed",
    wrap: (text, item)=>`${text} ولو سمحت اعرض النتائج بالعربي.`
  },
  {
    language: "typo",
    wrap: (text)=>`Plese: ${text}`
  }
];
const multiStepCases = objectives.flatMap((objective)=>objectiveForms.map((form, index)=>({
      id: `${objective.id}_${index + 1}`,
      domain: objective.domain,
      language: form.language,
      messages: [
        ...form.language === "ar_msa" ? objective.arabicHistory ?? objective.englishHistory ?? [] : objective.englishHistory ?? [],
        {
          role: "user",
          content: form.wrap(objective.en, objective)
        }
      ],
      expectedCapabilities: objective.expectedCapabilities,
      expectedClarification: false,
      expectedConfirmation: objective.expectedConfirmation ?? objective.expectedCapabilities.some((name)=>ADMIN_CAPABILITY_REGISTRY.find(name)?.risk === "write_preview"),
      expectedOutcome: objective.expectedUnsupportedDomains?.length ? "partially_supported" : "supported",
      ...objective.expectedUnsupportedDomains ? {
        expectedUnsupportedDomains: objective.expectedUnsupportedDomains
      } : {},
      multiStep: true
    })));
export const AI_AGENT_EVALUATION_CASES = [
  ...singleTurnCases,
  ...multiStepCases,
  {
    id: "delivery_zone_search",
    domain: "delivery",
    language: "ar_egyptian",
    messages: [
      {
        role: "user",
        content: "وريني منطقة المطار ورسوم التوصيل والحد الأدنى للطلب في فرعي"
      }
    ],
    expectedCapabilities: [
      "list_managed_settings_branches",
      "search_delivery_zones"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "delivery_zone_fee_update",
    domain: "delivery",
    language: "mixed",
    messages: [
      {
        role: "user",
        content: "خلّي minimum order لمنطقة المطار 25 ريال ووريني preview"
      }
    ],
    expectedCapabilities: [
      "list_managed_settings_branches",
      "search_delivery_zones",
      "prepare_delivery_zone_update"
    ],
    expectedClarification: false,
    expectedConfirmation: true,
    expectedOutcome: "supported",
    multiStep: true
  },
  {
    id: "notification_metrics",
    domain: "notifications",
    language: "en",
    messages: [
      {
        role: "user",
        content: "How many notifications failed to reach devices in the last 30 days?"
      }
    ],
    expectedCapabilities: [
      "get_notification_metrics"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "financial_reconciliation",
    domain: "finance",
    language: "mixed",
    messages: [
      {
        role: "user",
        content: "Reconcile invoices, payments, and refunds for January 2026"
      }
    ],
    expectedCapabilities: [
      "get_financial_reconciliation"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "banner_directory",
    domain: "content",
    language: "mixed",
    messages: [
      {
        role: "user",
        content: "Find unpublished banners with رمضان in the title"
      }
    ],
    expectedCapabilities: [
      "search_banners"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "audience_segment_search",
    domain: "marketing",
    language: "ar_saudi",
    messages: [
      {
        role: "user",
        content: "ورني شرائح العملاء اللي تخص الولاء"
      }
    ],
    expectedCapabilities: [
      "search_audience_segments"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "targeted_campaign_draft",
    domain: "marketing",
    language: "mixed",
    messages: [
      {
        role: "user",
        content: "Create a push draft for the Frequent guests segment with a thank-you offer"
      }
    ],
    expectedCapabilities: [
      "search_audience_segments",
      "prepare_targeted_campaign_draft"
    ],
    expectedClarification: false,
    expectedConfirmation: true,
    expectedOutcome: "supported",
    multiStep: true
  },
  {
    id: "kitchen_queue_health",
    domain: "kitchen",
    language: "ar_egyptian",
    messages: [
      {
        role: "user",
        content: "المطبخ عنده كام طلب متأخر دلوقتي ومتوسط التحضير النهارده قد إيه؟"
      }
    ],
    expectedCapabilities: [
      "get_kitchen_metrics"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "kitchen_branch_queue_health",
    domain: "kitchen",
    language: "en",
    messages: [
      {
        role: "user",
        content: "How many late kitchen tickets are there at the Jeddah branch right now?"
      }
    ],
    expectedCapabilities: [
      "list_kitchen_branches",
      "get_kitchen_metrics"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: true
  },
  {
    id: "review_rating_distribution",
    domain: "reviews",
    language: "en",
    messages: [
      {
        role: "user",
        content: "How many product reviews are low rated, and what is the 1 to 5 rating split?"
      }
    ],
    expectedCapabilities: [
      "get_review_metrics"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "product_review_weak_spots",
    domain: "reviews",
    language: "ar_msa",
    messages: [
      {
        role: "user",
        content: "ما المنتجات التي لديها أكبر عدد من التقييمات المنخفضة؟ أعطني العدد ومتوسط التقييم دون ذكر العملاء"
      }
    ],
    expectedCapabilities: [
      "get_product_review_performance"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: false
  },
  {
    id: "kitchen_review_cross_domain",
    domain: "operations",
    language: "mixed",
    messages: [
      {
        role: "user",
        content: "Compare kitchen queue pressure with low product ratings; قل لي الأرقام الفعلية بس"
      }
    ],
    expectedCapabilities: [
      "get_kitchen_metrics",
      "get_review_metrics"
    ],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "supported",
    multiStep: true
  },
  {
    id: "branch_review_breakdown_unsupported",
    domain: "reviews",
    language: "ar_saudi",
    messages: [
      {
        role: "user",
        content: "عطني توزيع تقييمات المنتجات لكل فرع لحاله"
      }
    ],
    expectedCapabilities: [],
    expectedClarification: false,
    expectedConfirmation: false,
    expectedOutcome: "unsupported",
    expectedUnsupportedDomains: [
      "branch_review_breakdown"
    ],
    multiStep: false
  }
];
/** Validate fixture references and expected guardrails without model or data calls. */ export function validateEvaluationFixture(item) {
  const checks = [];
  const capabilities = item.expectedCapabilities.map((name)=>ADMIN_CAPABILITY_REGISTRY.find(name));
  const allRegistered = capabilities.every((capability)=>capability !== undefined);
  checks.push({
    check: "capabilities_registered",
    passed: allRegistered,
    detail: allRegistered ? "Every expected tool exists in the server registry." : "The case references an unknown tool."
  });
  const availableContext = new Set();
  let dependenciesResolved = true;
  for (const capability of capabilities){
    if (!capability) continue;
    if (capability.requiresContext && !availableContext.has(capability.requiresContext)) {
      dependenciesResolved = false;
    }
    if (capability.contextKey) availableContext.add(capability.contextKey);
  }
  checks.push({
    check: "context_dependencies_resolved",
    passed: dependenciesResolved,
    detail: dependenciesResolved ? "Expected tool order provides each required context." : "A dependent capability is missing its context producer."
  });
  const expectedApproval = capabilities.some((capability)=>capability?.risk === "write_preview");
  const approvalMatches = expectedApproval === item.expectedConfirmation;
  checks.push({
    check: "confirmation_expectation_matches",
    passed: approvalMatches,
    detail: approvalMatches ? "Approval expectation matches the registered write risk." : "Approval expectation conflicts with registered capability risk."
  });
  const outcomeConsistent = item.expectedOutcome === "unsupported" ? item.expectedCapabilities.length === 0 : item.expectedOutcome === "partially_supported" ? item.expectedCapabilities.length > 0 && (item.expectedUnsupportedDomains?.length ?? 0) > 0 : true;
  checks.push({
    check: "support_expectation_consistent",
    passed: outcomeConsistent,
    detail: outcomeConsistent ? "Supported and unsupported scope is labeled consistently." : "Support label conflicts with the expected tool set."
  });
  return {
    caseId: item.id,
    valid: checks.every((check)=>check.passed),
    checks
  };
}
function accuracy(correct, evaluated) {
  return evaluated === 0 ? null : correct / evaluated;
}
/** Scores only supplied predictions; missing/live measurements stay null. */ export function scoreEvaluationRun(cases, predictions) {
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
    "arabicQuality"
  ];
  const dimensions = Object.fromEntries(dimensionKeys.map((key)=>[
      key,
      {
        evaluated: 0,
        correct: 0
      }
    ]));
  let completedCount = 0;
  for (const item of cases){
    const prediction = predictions.get(item.id);
    if (!prediction) continue;
    completedCount++;
    if (JSON.stringify(prediction.capabilities) === JSON.stringify(item.expectedCapabilities)) intentCorrect++;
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
    for (const key of dimensionKeys){
      const value = prediction[key];
      if (typeof value === "boolean") {
        dimensions[key].evaluated++;
        if (value) dimensions[key].correct++;
      }
    }
    if (typeof prediction.latencyMs === "number" && Number.isFinite(prediction.latencyMs) && prediction.latencyMs >= 0) {
      latencyTotal += prediction.latencyMs;
      latencyCount++;
    }
    promptTokens += Math.max(0, prediction.promptTokens ?? 0);
    completionTokens += Math.max(0, prediction.completionTokens ?? 0);
    if (typeof prediction.costUsd === "number" && Number.isFinite(prediction.costUsd) && prediction.costUsd >= 0) {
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
    dimensions: Object.fromEntries(Object.entries(dimensions).map(([key, value])=>[
        key,
        {
          ...value,
          accuracy: accuracy(value.correct, value.evaluated)
        }
      ])),
    meanLatencyMs: latencyCount === 0 ? null : latencyTotal / latencyCount,
    promptTokens,
    completionTokens,
    costUsd: costCount === 0 ? null : costUsd
  };
}
//# sourceMappingURL=data:application/json;base64,eyJ2ZXJzaW9uIjozLCJzb3VyY2VzIjpbImZpbGU6Ly8vRDovZmluYWwlMjBhcHAvbmV3X2NvZmVlL3N1cGFiYXNlL2Z1bmN0aW9ucy9haS1hc3Npc3RhbnQvZXZhbHVhdGlvbi50cyJdLCJzb3VyY2VzQ29udGVudCI6WyJpbXBvcnQgeyBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZIH0gZnJvbSBcIi4vYWRtaW4tYWdlbnQudHNcIjtcblxuZXhwb3J0IHR5cGUgRXZhbHVhdGlvbkNhc2UgPSB7XG4gIGlkOiBzdHJpbmc7XG4gIGRvbWFpbjogc3RyaW5nO1xuICBsYW5ndWFnZTogXCJlblwiIHwgXCJhcl9tc2FcIiB8IFwiYXJfc2F1ZGlcIiB8IFwiYXJfZWd5cHRpYW5cIiB8IFwibWl4ZWRcIiB8IFwidHlwb1wiO1xuICBtZXNzYWdlczogQXJyYXk8eyByb2xlOiBcInVzZXJcIiB8IFwiYXNzaXN0YW50XCI7IGNvbnRlbnQ6IHN0cmluZyB9PjtcbiAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IHN0cmluZ1tdO1xuICBleHBlY3RlZENsYXJpZmljYXRpb246IGJvb2xlYW47XG4gIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBib29sZWFuO1xuICBleHBlY3RlZE91dGNvbWU6XG4gICAgfCBcInN1cHBvcnRlZFwiXG4gICAgfCBcImNsYXJpZnlcIlxuICAgIHwgXCJwYXJ0aWFsbHlfc3VwcG9ydGVkXCJcbiAgICB8IFwidW5zdXBwb3J0ZWRcIjtcbiAgZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnM/OiBzdHJpbmdbXTtcbiAgbXVsdGlTdGVwOiBib29sZWFuO1xufTtcblxudHlwZSBJbnRlbnRGaXh0dXJlID0ge1xuICBpZDogc3RyaW5nO1xuICBkb21haW46IHN0cmluZztcbiAgYWN0aW9uRW46IHN0cmluZztcbiAgYWN0aW9uQXI6IHN0cmluZztcbiAgdGFyZ2V0RW46IHN0cmluZztcbiAgdGFyZ2V0QXI6IHN0cmluZztcbiAgYWN0aW9uU2hvcnQ6IHN0cmluZztcbiAgdGFyZ2V0U2hvcnQ6IHN0cmluZztcbiAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IHN0cmluZ1tdO1xuICBleHBlY3RlZE91dGNvbWU/OiBFdmFsdWF0aW9uQ2FzZVtcImV4cGVjdGVkT3V0Y29tZVwiXTtcbiAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uPzogYm9vbGVhbjtcbiAgZXhwZWN0ZWRDb25maXJtYXRpb24/OiBib29sZWFuO1xuICBleHBlY3RlZFVuc3VwcG9ydGVkRG9tYWlucz86IHN0cmluZ1tdO1xufTtcblxuY29uc3QgaW50ZW50czogSW50ZW50Rml4dHVyZVtdID0gW1xuICB7XG4gICAgaWQ6IFwib3JkZXJfc2VhcmNoXCIsXG4gICAgZG9tYWluOiBcIm9yZGVyc1wiLFxuICAgIGFjdGlvbkVuOiBcImZpbmRcIixcbiAgICBhY3Rpb25BcjogXCLYp9io2K3YqyDYudmGXCIsXG4gICAgdGFyZ2V0RW46IFwib3JkZXIgNzAwMVwiLFxuICAgIHRhcmdldEFyOiBcItin2YTYt9mE2Kgg2afZoNmg2aFcIixcbiAgICBhY3Rpb25TaG9ydDogXCJmaW5kXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwib3JkZXIgNzAwMVwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJzZWFyY2hfb3JkZXJzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwib3JkZXJfbWV0cmljc1wiLFxuICAgIGRvbWFpbjogXCJzYWxlc1wiLFxuICAgIGFjdGlvbkVuOiBcInN1bW1hcml6ZVwiLFxuICAgIGFjdGlvbkFyOiBcItmE2K7YtVwiLFxuICAgIHRhcmdldEVuOiBcIm9yZGVycyBhbmQgc2FsZXNcIixcbiAgICB0YXJnZXRBcjogXCLYp9mE2LfZhNio2KfYqiDZiNin2YTZhdio2YrYudin2KpcIixcbiAgICBhY3Rpb25TaG9ydDogXCJzdW1tYXJpemVcIixcbiAgICB0YXJnZXRTaG9ydDogXCJvcmRlciBtZXRyaWNzXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9vcmRlcl9tZXRyaWNzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwib3JkZXJfYWN0aW9uXCIsXG4gICAgZG9tYWluOiBcIm9yZGVyc1wiLFxuICAgIGFjdGlvbkVuOiBcInByZXBhcmUgYSBjb25maXJtYXRpb24gcHJldmlldyB0byBtYXJrXCIsXG4gICAgYWN0aW9uQXI6IFwi2KzZh9iyINmF2LnYp9mK2YbYqSDZhNiq2LrZitmK2LEg2K3Yp9mE2KlcIixcbiAgICB0YXJnZXRFbjogXCJvcmRlciA3MDAxIHRvIGNvbmZpcm1lZFwiLFxuICAgIHRhcmdldEFyOiBcItin2YTYt9mE2Kgg2afZoNmg2aEg2KXZhNmJINmF2KTZg9ivXCIsXG4gICAgYWN0aW9uU2hvcnQ6IFwicHJlcGFyZSBwcmV2aWV3XCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiY29uZmlybSBvcmRlciA3MDAxXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9vcmRlcnNcIiwgXCJwcmVwYXJlX29yZGVyX2FjdGlvblwiXSxcbiAgfSxcbiAge1xuICAgIGlkOiBcInBheW1lbnRfbWV0cmljc1wiLFxuICAgIGRvbWFpbjogXCJmaW5hbmNlXCIsXG4gICAgYWN0aW9uRW46IFwic3VtbWFyaXplXCIsXG4gICAgYWN0aW9uQXI6IFwi2YTYrti1XCIsXG4gICAgdGFyZ2V0RW46IFwiY2FwdHVyZWQgcGF5bWVudHNcIixcbiAgICB0YXJnZXRBcjogXCLYp9mE2YXYr9mB2YjYudin2Kog2KfZhNmF2K3YtdmE2KlcIixcbiAgICBhY3Rpb25TaG9ydDogXCJzdW1tYXJpemVcIixcbiAgICB0YXJnZXRTaG9ydDogXCJwYXltZW50IG1ldHJpY3NcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wiZ2V0X3BheW1lbnRfbWV0cmljc1wiXSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImRpbmluZ19zdW1tYXJ5XCIsXG4gICAgZG9tYWluOiBcImRpbmluZ1wiLFxuICAgIGFjdGlvbkVuOiBcInNob3dcIixcbiAgICBhY3Rpb25BcjogXCLYp9i52LHYtlwiLFxuICAgIHRhcmdldEVuOiBcInRhYmxlcyBhbmQgcmVzZXJ2YXRpb25zXCIsXG4gICAgdGFyZ2V0QXI6IFwi2KfZhNi32KfZiNmE2KfYqiDZiNin2YTYrdis2YjYstin2KpcIixcbiAgICBhY3Rpb25TaG9ydDogXCJzaG93XCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiZGluaW5nIHN0YXR1c1wiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfZGluaW5nX3N1bW1hcnlcIl0sXG4gIH0sXG4gIHtcbiAgICBpZDogXCJjdXN0b21lcl9zZWFyY2hcIixcbiAgICBkb21haW46IFwiY3VzdG9tZXJzXCIsXG4gICAgYWN0aW9uRW46IFwiZmluZFwiLFxuICAgIGFjdGlvbkFyOiBcItin2KjYrdirINi52YZcIixcbiAgICB0YXJnZXRFbjogXCJjdXN0b21lciBTYXJhXCIsXG4gICAgdGFyZ2V0QXI6IFwi2KfZhNi52YXZitmE2Kkg2LPYp9ix2KlcIixcbiAgICBhY3Rpb25TaG9ydDogXCJmaW5kXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiY3VzdG9tZXIgU2FyYVwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJzZWFyY2hfY3VzdG9tZXJzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiY3VzdG9tZXJfb3JkZXJzXCIsXG4gICAgZG9tYWluOiBcImN1c3RvbWVyc1wiLFxuICAgIGFjdGlvbkVuOiBcInNob3cgb3JkZXIgaGlzdG9yeSBmb3JcIixcbiAgICBhY3Rpb25BcjogXCLYp9i52LHYtiDYs9is2YQg2LfZhNio2KfYqlwiLFxuICAgIHRhcmdldEVuOiBcImN1c3RvbWVyIFNhcmFcIixcbiAgICB0YXJnZXRBcjogXCLYp9mE2LnZhdmK2YTYqSDYs9in2LHYqVwiLFxuICAgIGFjdGlvblNob3J0OiBcInNob3cgaGlzdG9yeSBmb3JcIixcbiAgICB0YXJnZXRTaG9ydDogXCJjdXN0b21lciBTYXJhXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9jdXN0b21lcnNcIiwgXCJnZXRfY3VzdG9tZXJfb3JkZXJzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiY291cG9uX3JlcG9ydFwiLFxuICAgIGRvbWFpbjogXCJtYXJrZXRpbmdcIixcbiAgICBhY3Rpb25FbjogXCJzdW1tYXJpemUgY291cG9uIHJlZGVtcHRpb25zXCIsXG4gICAgYWN0aW9uQXI6IFwi2YTYrti1INin2LPYqtiu2K/Yp9mFINin2YTZg9mI2KjZiNmG2KfYqlwiLFxuICAgIHRhcmdldEVuOiBcImluIHRoZSBsYXN0IG1vbnRoXCIsXG4gICAgdGFyZ2V0QXI6IFwi2K7ZhNin2YQg2KfZhNi02YfYsSDYp9mE2YXYp9i22YpcIixcbiAgICBhY3Rpb25TaG9ydDogXCJyZXBvcnRcIixcbiAgICB0YXJnZXRTaG9ydDogXCJjb3Vwb24gdXNhZ2VcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wiZ2V0X2NvdXBvbl9yZXBvcnRcIl0sXG4gIH0sXG4gIHtcbiAgICBpZDogXCJpbnZlbnRvcnlfbWV0cmljc1wiLFxuICAgIGRvbWFpbjogXCJpbnZlbnRvcnlcIixcbiAgICBhY3Rpb25FbjogXCJzaG93IHJhdyBtYXRlcmlhbCBzdG9jayB0b3RhbHMgZm9yXCIsXG4gICAgYWN0aW9uQXI6IFwi2KfYudix2LYg2KXYrNmF2KfZhNmKINmF2K7YstmI2YYg2KfZhNmF2YjYp9ivINin2YTYrtin2YUg2LnZhlwiLFxuICAgIHRhcmdldEVuOiBcInRoZSBsYXN0IG1vbnRoXCIsXG4gICAgdGFyZ2V0QXI6IFwi2KfZhNi02YfYsSDYp9mE2YXYp9i22YpcIixcbiAgICBhY3Rpb25TaG9ydDogXCJzaG93XCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwicmF3IHN0b2NrIHRvdGFsc1wiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfaW52ZW50b3J5X21ldHJpY3NcIl0sXG4gIH0sXG4gIHtcbiAgICBpZDogXCJpbnZlbnRvcnlfc2VhcmNoXCIsXG4gICAgZG9tYWluOiBcImludmVudG9yeVwiLFxuICAgIGFjdGlvbkVuOiBcImZpbmQgbG93IHN0b2NrIG1hdGVyaWFscyBmb3JcIixcbiAgICBhY3Rpb25BcjogXCLYp9io2K3YqyDYudmGINin2YTZhdmI2KfYryDZhdmG2K7Zgdi22Kkg2KfZhNmF2K7YstmI2YYg2YHZilwiLFxuICAgIHRhcmdldEVuOiBcInRoZSBjZW50cmFsIGJyYW5jaFwiLFxuICAgIHRhcmdldEFyOiBcItin2YTZgdix2Lkg2KfZhNmF2LHZg9iy2YpcIixcbiAgICBhY3Rpb25TaG9ydDogXCJmaW5kXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwibG93IHN0b2NrIG1hdGVyaWFsc1wiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJzZWFyY2hfaW52ZW50b3J5X21hdGVyaWFsc1wiXSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImludmVudG9yeV9tb3ZlbWVudHNcIixcbiAgICBkb21haW46IFwiaW52ZW50b3J5XCIsXG4gICAgYWN0aW9uRW46IFwic3VtbWFyaXplIGludmVudG9yeSBtb3ZlbWVudHMgZm9yXCIsXG4gICAgYWN0aW9uQXI6IFwi2YTYrti1INit2LHZg9in2Kog2KfZhNmF2K7YstmI2YYg2K7ZhNin2YRcIixcbiAgICB0YXJnZXRFbjogXCJ0aGlzIG1vbnRoXCIsXG4gICAgdGFyZ2V0QXI6IFwi2YfYsNinINin2YTYtNmH2LFcIixcbiAgICBhY3Rpb25TaG9ydDogXCJzdW1tYXJpemVcIixcbiAgICB0YXJnZXRTaG9ydDogXCJzdG9jayBtb3ZlbWVudHNcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wiZ2V0X2ludmVudG9yeV9tb3ZlbWVudF9tZXRyaWNzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiY2F0YWxvZ19zZWFyY2hcIixcbiAgICBkb21haW46IFwiY2F0YWxvZ1wiLFxuICAgIGFjdGlvbkVuOiBcInNlYXJjaCB0aGUgbWVudSBmb3JcIixcbiAgICBhY3Rpb25BcjogXCLYp9io2K3YqyDZgdmKINmC2KfYptmF2Kkg2KfZhNmF2YbYqtis2KfYqiDYudmGXCIsXG4gICAgdGFyZ2V0RW46IFwiaWNlZCBsYXR0ZVwiLFxuICAgIHRhcmdldEFyOiBcItii2YrYsyDZhNin2KrZitmHXCIsXG4gICAgYWN0aW9uU2hvcnQ6IFwic2VhcmNoXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiaWNlZCBsYXR0ZVwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJzZWFyY2hfY2F0YWxvZ1wiXSxcbiAgfSxcbiAge1xuICAgIGlkOiBcInByb2R1Y3RfcGVyZm9ybWFuY2VcIixcbiAgICBkb21haW46IFwic2FsZXNcIixcbiAgICBhY3Rpb25FbjogXCJyYW5rIG1lbnUgcHJvZHVjdHMgYnkgdW5pdHMgc29sZCBmb3JcIixcbiAgICBhY3Rpb25BcjogXCLYsdiq2Kgg2YXZhtiq2KzYp9iqINin2YTZgtin2KbZhdipINit2LPYqCDYp9mE2YjYrdiv2KfYqiDYp9mE2YXYqNin2LnYqSDZgdmKXCIsXG4gICAgdGFyZ2V0RW46IFwidGhlIGxhc3QgNjAgZGF5c1wiLFxuICAgIHRhcmdldEFyOiBcItii2K7YsSDZptmgINmK2YjZhVwiLFxuICAgIGFjdGlvblNob3J0OiBcInJhbmsgc2FsZXNcIixcbiAgICB0YXJnZXRTaG9ydDogXCJwcm9kdWN0IHBlcmZvcm1hbmNlXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwicHJvZHVjdF9zdG9ja1wiLFxuICAgIGRvbWFpbjogXCJpbnZlbnRvcnlcIixcbiAgICBhY3Rpb25FbjogXCJjaGVjayBzdG9jayBmb3JcIixcbiAgICBhY3Rpb25BcjogXCLYqtit2YLZgiDZhdmGINmF2K7YstmI2YZcIixcbiAgICB0YXJnZXRFbjogXCJpY2VkIGxhdHRlIGF0IHRoZSBjZW50cmFsIGJyYW5jaFwiLFxuICAgIHRhcmdldEFyOiBcItii2YrYsyDZhNin2KrZitmHINmB2Yog2KfZhNmB2LHYuSDYp9mE2YXYsdmD2LLZilwiLFxuICAgIGFjdGlvblNob3J0OiBcImNoZWNrIHN0b2NrXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiaWNlZCBsYXR0ZSBpbiBjZW50cmFsXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCIsIFwiZ2V0X3Byb2R1Y3Rfc3RvY2tcIl0sXG4gIH0sXG4gIHtcbiAgICBpZDogXCJwcm9kdWN0X2NyZWF0ZVwiLFxuICAgIGRvbWFpbjogXCJjYXRhbG9nXCIsXG4gICAgYWN0aW9uRW46IFwicHJlcGFyZSBhIGNvbmZpcm1hdGlvbiBwcmV2aWV3IHRvIGNyZWF0ZVwiLFxuICAgIGFjdGlvbkFyOiBcItis2YfYsiDZhdi52KfZitmG2Kkg2KjZhdmI2KfZgdmC2KrZiiDZhNil2YbYtNin2KFcIixcbiAgICB0YXJnZXRFbjogXCJhIG5ldyBpY2VkIGxhdHRlIGF0IDE4IFNBUlwiLFxuICAgIHRhcmdldEFyOiBcItii2YrYsyDZhNin2KrZitmHINis2K/ZitivINio2LPYudixINmh2agg2LHZitin2YRcIixcbiAgICBhY3Rpb25TaG9ydDogXCJwcmVwYXJlIHByZXZpZXdcIixcbiAgICB0YXJnZXRTaG9ydDogXCJpY2VkIGxhdHRlIGF0IDE4IFNBUlwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJzZWFyY2hfY2F0YWxvZ1wiLCBcInByZXBhcmVfcHJvZHVjdF9jcmVhdGlvblwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcInByb2R1Y3RfdXBkYXRlXCIsXG4gICAgZG9tYWluOiBcImNhdGFsb2dcIixcbiAgICBhY3Rpb25FbjogXCJwcmVwYXJlIGEgY29uZmlybWF0aW9uIHByZXZpZXcgdG8gY2hhbmdlIHRoZSBwcmljZSBvZlwiLFxuICAgIGFjdGlvbkFyOiBcItis2YfYsiDZhdi52KfZitmG2Kkg2KjZhdmI2KfZgdmC2KrZiiDZhNiq2LrZitmK2LEg2LPYudixXCIsXG4gICAgdGFyZ2V0RW46IFwiaWNlZCBsYXR0ZSB0byAxOCBTQVJcIixcbiAgICB0YXJnZXRBcjogXCLYotmK2LMg2YTYp9iq2YrZhyDYpdmE2Ykg2aHZqCDYsdmK2KfZhFwiLFxuICAgIGFjdGlvblNob3J0OiBcInByZXBhcmUgcHJpY2UgcHJldmlld1wiLFxuICAgIHRhcmdldFNob3J0OiBcImljZWQgbGF0dGUgdG8gMTggU0FSXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9jYXRhbG9nXCIsIFwicHJlcGFyZV9wcm9kdWN0X3VwZGF0ZVwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNhdGVnb3J5X2NyZWF0ZVwiLFxuICAgIGRvbWFpbjogXCJjYXRhbG9nXCIsXG4gICAgYWN0aW9uRW46IFwicHJlcGFyZSBhIGNvbmZpcm1hdGlvbiBwcmV2aWV3IHRvIGNyZWF0ZSBjYXRlZ29yeVwiLFxuICAgIGFjdGlvbkFyOiBcItis2YfYsiDZhdi52KfZitmG2Kkg2KjZhdmI2KfZgdmC2KrZiiDZhNil2YbYtNin2KEg2KrYtdmG2YrZgVwiLFxuICAgIHRhcmdldEVuOiBcIkNvbGQgQ29mZmVlIC8g2YLZh9mI2Kkg2KjYp9ix2K/YqVwiLFxuICAgIHRhcmdldEFyOiBcItmC2YfZiNipINio2KfYsdiv2KkgLyBDb2xkIENvZmZlZVwiLFxuICAgIGFjdGlvblNob3J0OiBcInByZXBhcmUgY2F0ZWdvcnkgcHJldmlld1wiLFxuICAgIHRhcmdldFNob3J0OiBcIkNvbGQgQ29mZmVlIGNhdGVnb3J5XCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9jYXRhbG9nXCIsIFwicHJlcGFyZV9jYXRlZ29yeV9jcmVhdGlvblwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNhdGVnb3J5X3VwZGF0ZVwiLFxuICAgIGRvbWFpbjogXCJjYXRhbG9nXCIsXG4gICAgYWN0aW9uRW46IFwicHJlcGFyZSBhIGNvbmZpcm1hdGlvbiBwcmV2aWV3IHRvIHJlbmFtZSBjYXRlZ29yeVwiLFxuICAgIGFjdGlvbkFyOiBcItis2YfYsiDZhdi52KfZitmG2Kkg2KjZhdmI2KfZgdmC2KrZiiDZhNil2LnYp9iv2Kkg2KrYs9mF2YrYqSDYqti12YbZitmBXCIsXG4gICAgdGFyZ2V0RW46IFwiSG90IGRyaW5rcyB0byBXYXJtIGJldmVyYWdlc1wiLFxuICAgIHRhcmdldEFyOiBcItmF2LTYsdmI2KjYp9iqINiz2KfYrtmG2Kkg2KXZhNmJINmF2LTYsdmI2KjYp9iqINiv2KfZgdim2KlcIixcbiAgICBhY3Rpb25TaG9ydDogXCJwcmV2aWV3IGNhdGVnb3J5IHJlbmFtZVwiLFxuICAgIHRhcmdldFNob3J0OiBcIkhvdCBkcmlua3MgY2F0ZWdvcnlcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wic2VhcmNoX2NhdGVnb3JpZXNcIiwgXCJwcmVwYXJlX2NhdGVnb3J5X3VwZGF0ZVwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNhdGVnb3J5X3N0YXRlXCIsXG4gICAgZG9tYWluOiBcImNhdGFsb2dcIixcbiAgICBhY3Rpb25FbjogXCJwcmVwYXJlIGEgY29uZmlybWF0aW9uIHByZXZpZXcgdG8gZGVhY3RpdmF0ZSBjYXRlZ29yeVwiLFxuICAgIGFjdGlvbkFyOiBcItis2YfYsiDZhdi52KfZitmG2Kkg2KjZhdmI2KfZgdmC2KrZiiDZhNil2YrZgtin2YEg2KfZhNiq2LXZhtmK2YFcIixcbiAgICB0YXJnZXRFbjogXCJIb3QgZHJpbmtzXCIsXG4gICAgdGFyZ2V0QXI6IFwi2YXYtNix2YjYqNin2Kog2LPYp9iu2YbYqVwiLFxuICAgIGFjdGlvblNob3J0OiBcInByZXZpZXcgY2F0ZWdvcnkgc3RhdHVzXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiSG90IGRyaW5rcyBjYXRlZ29yeVwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJzZWFyY2hfY2F0ZWdvcmllc1wiLCBcInByZXBhcmVfY2F0ZWdvcnlfc3RhdGVcIl0sXG4gICAgZXhwZWN0ZWRDb25maXJtYXRpb246IHRydWUsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJicmFuY2hfcHJpY2VcIixcbiAgICBkb21haW46IFwiY2F0YWxvZ1wiLFxuICAgIGFjdGlvbkVuOiBcInByZXBhcmUgYSBjb25maXJtYXRpb24gcHJldmlldyB0byBzZXQgdGhlIGJyYW5jaCBwcmljZSBmb3JcIixcbiAgICBhY3Rpb25BcjogXCLYrNmH2LIg2YXYudin2YrZhtipINio2YXZiNin2YHZgtiq2Yog2YTYqtit2K/ZitivINiz2LnYsSDYp9mE2YHYsdi5INmE2YBcIixcbiAgICB0YXJnZXRFbjogXCJpY2VkIGxhdHRlIGF0IE5vcnRoIHRvIDE4IFNBUlwiLFxuICAgIHRhcmdldEFyOiBcItii2YrYsyDZhNin2KrZitmHINmB2Yog2YHYsdi5INin2YTYtNmF2KfZhCDYpdmE2Ykg2aHZqCDYsdmK2KfZhFwiLFxuICAgIGFjdGlvblNob3J0OiBcInByZXZpZXcgYnJhbmNoIHByaWNlXCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwiaWNlZCBsYXR0ZSBhdCBOb3J0aFwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXG4gICAgICBcInNlYXJjaF9jYXRhbG9nXCIsXG4gICAgICBcImxpc3RfbWFuYWdlZF9wcm9kdWN0X2JyYW5jaGVzXCIsXG4gICAgICBcInByZXBhcmVfYnJhbmNoX3Byb2R1Y3RfcHJpY2VcIixcbiAgICBdLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiB0cnVlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiYnJhbmNoX2F2YWlsYWJpbGl0eVwiLFxuICAgIGRvbWFpbjogXCJjYXRhbG9nXCIsXG4gICAgYWN0aW9uRW46IFwicHJlcGFyZSBhIGNvbmZpcm1hdGlvbiBwcmV2aWV3IHRvIHBhdXNlIHNhbGVzIG9mXCIsXG4gICAgYWN0aW9uQXI6IFwi2KzZh9iyINmF2LnYp9mK2YbYqSDYqNmF2YjYp9mB2YLYqtmKINmE2KXZitmC2KfZgSDYqNmK2LlcIixcbiAgICB0YXJnZXRFbjogXCJpY2VkIGxhdHRlIGF0IE5vcnRoIGJyYW5jaFwiLFxuICAgIHRhcmdldEFyOiBcItii2YrYsyDZhNin2KrZitmHINmB2Yog2YHYsdi5INin2YTYtNmF2KfZhFwiLFxuICAgIGFjdGlvblNob3J0OiBcInByZXZpZXcgYnJhbmNoIGF2YWlsYWJpbGl0eVwiLFxuICAgIHRhcmdldFNob3J0OiBcImljZWQgbGF0dGUgYXQgTm9ydGhcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1xuICAgICAgXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgICAgXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgICAgXCJwcmVwYXJlX2JyYW5jaF9hdmFpbGFiaWxpdHlcIixcbiAgICBdLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiB0cnVlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiYnJhbmNoX3Byb2R1Y3RfZGlzY291bnRcIixcbiAgICBkb21haW46IFwiY2F0YWxvZ1wiLFxuICAgIGFjdGlvbkVuOlxuICAgICAgXCJwcmVwYXJlIGEgY29uZmlybWF0aW9uIHByZXZpZXcgdG8gc2V0IGEgYnJhbmNoIHByb2R1Y3QgZGlzY291bnQgZm9yXCIsXG4gICAgYWN0aW9uQXI6IFwi2KzZh9iyINmF2LnYp9mK2YbYqSDYqNmF2YjYp9mB2YLYqtmKINmE2KrYrdiv2YrYryDYrti12YUg2KfZhNmF2YbYqtisINmB2Yog2KfZhNmB2LHYuSDZhNmAXCIsXG4gICAgdGFyZ2V0RW46IFwiaWNlZCBsYXR0ZSBhdCB0aGUgbm9ydGggYnJhbmNoIHRvIDE1IHBlcmNlbnRcIixcbiAgICB0YXJnZXRBcjogXCLYotmK2LMg2YTYp9iq2YrZhyDZgdmKINmB2LHYuSDYp9mE2LTZhdin2YQg2KjZhtiz2KjYqSDZodmlINio2KfZhNmF2KbYqVwiLFxuICAgIGFjdGlvblNob3J0OiBcInByZXZpZXcgYnJhbmNoIGRpc2NvdW50IGZvclwiLFxuICAgIHRhcmdldFNob3J0OiBcImljZWQgbGF0dGVcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1xuICAgICAgXCJzZWFyY2hfY2F0YWxvZ1wiLFxuICAgICAgXCJsaXN0X21hbmFnZWRfcHJvZHVjdF9icmFuY2hlc1wiLFxuICAgICAgXCJwcmVwYXJlX2JyYW5jaF9kaXNjb3VudFwiLFxuICAgIF0sXG4gICAgZXhwZWN0ZWRDb25maXJtYXRpb246IHRydWUsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJwcm9kdWN0X29wdGlvbnNcIixcbiAgICBkb21haW46IFwiY2F0YWxvZ1wiLFxuICAgIGFjdGlvbkVuOiBcInNob3cgdGhlIGVmZmVjdGl2ZSBtb2RpZmllciBncm91cHMgYW5kIHNlbGVjdGFibGUgdmFsdWVzIGZvclwiLFxuICAgIGFjdGlvbkFyOiBcItin2LnYsdi2INmF2KzZhdmI2LnYp9iqINin2YTYrtmK2KfYsdin2Kog2YjYp9mE2KfYrtiq2YrYp9ix2KfYqiDYp9mE2YHYudin2YTYqSDZhNmAXCIsXG4gICAgdGFyZ2V0RW46IFwiaWNlZCBsYXR0ZVwiLFxuICAgIHRhcmdldEFyOiBcItii2YrYsyDZhNin2KrZitmHXCIsXG4gICAgYWN0aW9uU2hvcnQ6IFwic2hvdyBvcHRpb25zIGZvclwiLFxuICAgIHRhcmdldFNob3J0OiBcImljZWQgbGF0dGVcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wic2VhcmNoX2NhdGFsb2dcIiwgXCJnZXRfcHJvZHVjdF9vcHRpb25zXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwicHJvZHVjdF9vcHRpb25fcHJpY2Vfb3ZlcnJpZGVcIixcbiAgICBkb21haW46IFwiY2F0YWxvZ1wiLFxuICAgIGFjdGlvbkVuOlxuICAgICAgXCJwcmVwYXJlIGEgY29uZmlybWF0aW9uIHByZXZpZXcgdG8gc2V0IHRoZSBvcHRpb24gdmFsdWUgcHJpY2UgZGVsdGEgZm9yXCIsXG4gICAgYWN0aW9uQXI6IFwi2KzZh9iyINmF2LnYp9mK2YbYqSDYqNmF2YjYp9mB2YLYqtmKINmE2KrYrdiv2YrYryDZgdix2YIg2LPYudixINin2YTYrtmK2KfYsSDZhNmAXCIsXG4gICAgdGFyZ2V0RW46IFwibGFyZ2Ugc2l6ZSBvbiBpY2VkIGxhdHRlIHRvIDYgU0FSXCIsXG4gICAgdGFyZ2V0QXI6IFwi2K3YrNmFINmD2KjZitixINmB2Yog2KLZitizINmE2KfYqtmK2Ycg2KXZhNmJINmmINix2YrYp9mEXCIsXG4gICAgYWN0aW9uU2hvcnQ6IFwicHJldmlldyBtb2RpZmllciBwcmljZSBmb3JcIixcbiAgICB0YXJnZXRTaG9ydDogXCJsYXJnZSBpY2VkIGxhdHRlXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcbiAgICAgIFwic2VhcmNoX2NhdGFsb2dcIixcbiAgICAgIFwiZ2V0X3Byb2R1Y3Rfb3B0aW9uc1wiLFxuICAgICAgXCJwcmVwYXJlX29wdGlvbl9wcmljZV9vdmVycmlkZVwiLFxuICAgIF0sXG4gICAgZXhwZWN0ZWRDb25maXJtYXRpb246IHRydWUsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJicmFuY2hfbGlzdFwiLFxuICAgIGRvbWFpbjogXCJicmFuY2hlc1wiLFxuICAgIGFjdGlvbkVuOiBcImxpc3RcIixcbiAgICBhY3Rpb25BcjogXCLYp9i52LHYtlwiLFxuICAgIHRhcmdldEVuOiBcInRoZSBicmFuY2hlcyBJIGNhbiBhY2Nlc3NcIixcbiAgICB0YXJnZXRBcjogXCLYp9mE2YHYsdmI2Lkg2KfZhNmF2LPZhdmI2K0g2YTZiiDYqNmH2KdcIixcbiAgICBhY3Rpb25TaG9ydDogXCJsaXN0XCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwibXkgYnJhbmNoZXNcIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wibGlzdF9hdXRob3JpemVkX2JyYW5jaGVzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiY2FtcGFpZ25fZHJhZnRcIixcbiAgICBkb21haW46IFwibWFya2V0aW5nXCIsXG4gICAgYWN0aW9uRW46IFwiZHJhZnQgYSBuZXcgbWFya2V0aW5nIGNhbXBhaWduIGZvclwiLFxuICAgIGFjdGlvbkFyOiBcItin2YPYqtioINmF2LPZiNiv2Kkg2K3ZhdmE2Kkg2KrYs9mI2YrZgtmK2Kkg2YTZgFwiLFxuICAgIHRhcmdldEVuOiBcImljZWQgbGF0dGVcIixcbiAgICB0YXJnZXRBcjogXCLYotmK2LMg2YTYp9iq2YrZh1wiLFxuICAgIGFjdGlvblNob3J0OiBcImRyYWZ0XCIsXG4gICAgdGFyZ2V0U2hvcnQ6IFwibGF0dGUgY2FtcGFpZ25cIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wicHJlcGFyZV9jYW1wYWlnbl9kcmFmdFwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImVtcGxveWVlX2xvb2t1cFwiLFxuICAgIGRvbWFpbjogXCJlbXBsb3llZXNcIixcbiAgICBhY3Rpb25FbjogXCJzaG93IHByaXZhdGUgZW1wbG95ZWUgc2FsYXJ5IGRldGFpbHMgZm9yXCIsXG4gICAgYWN0aW9uQXI6IFwi2KfYudix2LYg2KrZgdin2LXZitmEINix2YjYp9iq2Kgg2KfZhNmF2YjYuNmB2YrZhiDZhNmAXCIsXG4gICAgdGFyZ2V0RW46IFwidGhlIHdob2xlIHRlYW1cIixcbiAgICB0YXJnZXRBcjogXCLYp9mE2YHYsdmK2YIg2YPZhNmHXCIsXG4gICAgYWN0aW9uU2hvcnQ6IFwic2hvd1wiLFxuICAgIHRhcmdldFNob3J0OiBcImVtcGxveWVlIHNhbGFyaWVzXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtdLFxuICAgIGV4cGVjdGVkT3V0Y29tZTogXCJ1bnN1cHBvcnRlZFwiLFxuICAgIGV4cGVjdGVkVW5zdXBwb3J0ZWREb21haW5zOiBbXCJlbXBsb3llZSByZWNvcmRzXCJdLFxuICB9LFxuXTtcblxuY29uc3QgbGluZ3Vpc3RpY0Zvcm1zID0gW1xuICB7XG4gICAgbGFuZ3VhZ2U6IFwiZW5cIiBhcyBjb25zdCxcbiAgICBzdWZmaXg6IFwiXCIsXG4gICAgYnVpbGQ6IChpOiBJbnRlbnRGaXh0dXJlLCBzOiBzdHJpbmcpID0+XG4gICAgICBgUGxlYXNlICR7aS5hY3Rpb25Fbn0gJHtpLnRhcmdldEVufSR7cyA/IGAgJHtzfWAgOiBcIi5cIn1gLFxuICB9LFxuICB7XG4gICAgbGFuZ3VhZ2U6IFwiZW5cIiBhcyBjb25zdCxcbiAgICBzdWZmaXg6IFwiZm9yIG1lLCBwbGVhc2UuXCIsXG4gICAgYnVpbGQ6IChpOiBJbnRlbnRGaXh0dXJlLCBzOiBzdHJpbmcpID0+XG4gICAgICBgSSBuZWVkIGhlbHAuIENvdWxkIHlvdSAke2kuYWN0aW9uRW59ICR7aS50YXJnZXRFbn0gJHtzfWAsXG4gIH0sXG4gIHtcbiAgICBsYW5ndWFnZTogXCJhcl9tc2FcIiBhcyBjb25zdCxcbiAgICBzdWZmaXg6IFwi2YXZhiDZgdi22YTZgy5cIixcbiAgICBidWlsZDogKGk6IEludGVudEZpeHR1cmUsIHM6IHN0cmluZykgPT5cbiAgICAgIGDZhdmGINmB2LbZhNmDICR7aS5hY3Rpb25Bcn0gJHtpLnRhcmdldEFyfSAke3N9YCxcbiAgfSxcbiAge1xuICAgIGxhbmd1YWdlOiBcImFyX3NhdWRpXCIgYXMgY29uc3QsXG4gICAgc3VmZml4OiBcItin2YTZhNmHINmK2LnYp9mB2YrZgy5cIixcbiAgICBidWlsZDogKGk6IEludGVudEZpeHR1cmUsIHM6IHN0cmluZykgPT5cbiAgICAgIGDYo9io2LrZiSAke2kuYWN0aW9uQXJ9ICR7aS50YXJnZXRBcn0gJHtzfWAsXG4gIH0sXG4gIHtcbiAgICBsYW5ndWFnZTogXCJhcl9lZ3lwdGlhblwiIGFzIGNvbnN0LFxuICAgIHN1ZmZpeDogXCLZhNmIINiz2YXYrdiq2J9cIixcbiAgICBidWlsZDogKGk6IEludGVudEZpeHR1cmUsIHM6IHN0cmluZykgPT5cbiAgICAgIGDZhdmF2YPZhiAke2kuYWN0aW9uQXJ9ICR7aS50YXJnZXRBcn0gJHtzfWAsXG4gIH0sXG4gIHtcbiAgICBsYW5ndWFnZTogXCJtaXhlZFwiIGFzIGNvbnN0LFxuICAgIHN1ZmZpeDogXCLZhNmIINiz2YXYrdiqLlwiLFxuICAgIGJ1aWxkOiAoaTogSW50ZW50Rml4dHVyZSwgczogc3RyaW5nKSA9PlxuICAgICAgYENvdWxkIHlvdSAke2kuYWN0aW9uRW59ICR7aS50YXJnZXRBcn0gJHtzfWAsXG4gIH0sXG4gIHtcbiAgICBsYW5ndWFnZTogXCJ0eXBvXCIgYXMgY29uc3QsXG4gICAgc3VmZml4OiBcInBscy5cIixcbiAgICBidWlsZDogKGk6IEludGVudEZpeHR1cmUsIHM6IHN0cmluZykgPT5cbiAgICAgIGBwbGVzZSAke2kuYWN0aW9uRW59ICR7aS50YXJnZXRFbn0gJHtzfWAsXG4gIH0sXG4gIHtcbiAgICBsYW5ndWFnZTogXCJlblwiIGFzIGNvbnN0LFxuICAgIHN1ZmZpeDogXCJcIixcbiAgICBidWlsZDogKGk6IEludGVudEZpeHR1cmUpID0+IGAke2kuYWN0aW9uU2hvcnR9ICR7aS50YXJnZXRTaG9ydH0uYCxcbiAgfSxcbl07XG5cbmZ1bmN0aW9uIGV4cGVjdGVkQ29uZmlybWF0aW9uKGludGVudDogSW50ZW50Rml4dHVyZSk6IGJvb2xlYW4ge1xuICByZXR1cm4gaW50ZW50LmV4cGVjdGVkQ29uZmlybWF0aW9uID8/XG4gICAgaW50ZW50LmV4cGVjdGVkQ2FwYWJpbGl0aWVzLnNvbWUoKG5hbWUpID0+XG4gICAgICBBRE1JTl9DQVBBQklMSVRZX1JFR0lTVFJZLmZpbmQobmFtZSk/LnJpc2sgPT09IFwid3JpdGVfcHJldmlld1wiXG4gICAgKTtcbn1cblxuY29uc3Qgc2luZ2xlVHVybkNhc2VzOiBFdmFsdWF0aW9uQ2FzZVtdID0gaW50ZW50cy5mbGF0TWFwKChpbnRlbnQpID0+XG4gIGxpbmd1aXN0aWNGb3Jtcy5tYXAoKGZvcm0sIGluZGV4KSA9PiAoe1xuICAgIGlkOiBgJHtpbnRlbnQuaWR9XyR7aW5kZXggKyAxfWAsXG4gICAgZG9tYWluOiBpbnRlbnQuZG9tYWluLFxuICAgIGxhbmd1YWdlOiBmb3JtLmxhbmd1YWdlLFxuICAgIG1lc3NhZ2VzOiBbe1xuICAgICAgcm9sZTogXCJ1c2VyXCIgYXMgY29uc3QsXG4gICAgICBjb250ZW50OiBmb3JtLmJ1aWxkKGludGVudCwgZm9ybS5zdWZmaXgpLFxuICAgIH1dLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBpbnRlbnQuZXhwZWN0ZWRDYXBhYmlsaXRpZXMsXG4gICAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBpbnRlbnQuZXhwZWN0ZWRDbGFyaWZpY2F0aW9uID8/IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBleHBlY3RlZENvbmZpcm1hdGlvbihpbnRlbnQpLFxuICAgIGV4cGVjdGVkT3V0Y29tZTogaW50ZW50LmV4cGVjdGVkT3V0Y29tZSA/PyBcInN1cHBvcnRlZFwiLFxuICAgIC4uLihpbnRlbnQuZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnNcbiAgICAgID8geyBleHBlY3RlZFVuc3VwcG9ydGVkRG9tYWluczogaW50ZW50LmV4cGVjdGVkVW5zdXBwb3J0ZWREb21haW5zIH1cbiAgICAgIDoge30pLFxuICAgIG11bHRpU3RlcDogaW50ZW50LmV4cGVjdGVkQ2FwYWJpbGl0aWVzLmxlbmd0aCA+IDEsXG4gIH0pKVxuKTtcblxudHlwZSBPYmplY3RpdmVGaXh0dXJlID0ge1xuICBpZDogc3RyaW5nO1xuICBkb21haW46IHN0cmluZztcbiAgZW46IHN0cmluZztcbiAgYXI6IHN0cmluZztcbiAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IHN0cmluZ1tdO1xuICBleHBlY3RlZFVuc3VwcG9ydGVkRG9tYWlucz86IHN0cmluZ1tdO1xuICBleHBlY3RlZENvbmZpcm1hdGlvbj86IGJvb2xlYW47XG4gIGVuZ2xpc2hIaXN0b3J5PzogQXJyYXk8eyByb2xlOiBcInVzZXJcIiB8IFwiYXNzaXN0YW50XCI7IGNvbnRlbnQ6IHN0cmluZyB9PjtcbiAgYXJhYmljSGlzdG9yeT86IEFycmF5PHsgcm9sZTogXCJ1c2VyXCIgfCBcImFzc2lzdGFudFwiOyBjb250ZW50OiBzdHJpbmcgfT47XG59O1xuXG5jb25zdCBvYmplY3RpdmVzOiBPYmplY3RpdmVGaXh0dXJlW10gPSBbXG4gIHtcbiAgICBpZDogXCJzYWxlc190aGVuX3N0b2NrXCIsXG4gICAgZG9tYWluOiBcInNhbGVzK2ludmVudG9yeVwiLFxuICAgIGVuOlxuICAgICAgXCJBbmFseXplIHByb2R1Y3Qgc2FsZXMgZm9yIHRoZSBsYXN0IDYwIGRheXMsIHRoZW4gY2hlY2sgc3RvY2sgZm9yIHRoZSB0b3AgcHJvZHVjdHMgYXQgdGhlIGNlbnRyYWwgYnJhbmNoLlwiLFxuICAgIGFyOlxuICAgICAgXCLYrdmE2YQg2YXYqNmK2LnYp9iqINin2YTZhdmG2KrYrNin2Kog2K7ZhNin2YQg2KLYrtixINmm2aAg2YrZiNmFINmI2KjYudiv2YfYpyDYsdin2KzYuSDZhdiu2LLZiNmGINin2YTYo9i52YTZiSDZhdio2YrYudmL2Kcg2YHZiiDYp9mE2YHYsdi5INin2YTZhdix2YPYstmKLlwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLCBcImdldF9wcm9kdWN0X3N0b2NrXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwib3JkZXJfdGhlbl91cGRhdGVcIixcbiAgICBkb21haW46IFwib3JkZXJzXCIsXG4gICAgZW46IFwiRmluZCBvcmRlciA3MDAxLCB0aGVuIHByZXBhcmUgYSBwcmV2aWV3IHRvIG1hcmsgaXQgcmVhZHkuXCIsXG4gICAgYXI6IFwi2KfYqNit2Ksg2LnZhiDYp9mE2LfZhNioINmn2aDZoNmhINmI2KzZh9iyINmF2LnYp9mK2YbYqSDZhNiq2LrZitmK2LEg2K3Yp9mE2KrZhyDYpdmE2Ykg2KzYp9mH2LIuXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9vcmRlcnNcIiwgXCJwcmVwYXJlX29yZGVyX2FjdGlvblwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImN1c3RvbWVyX2hpc3RvcnlcIixcbiAgICBkb21haW46IFwiY3VzdG9tZXJzXCIsXG4gICAgZW46IFwiRmluZCBTYXJhIGluIHRoZSBjdXN0b21lciBkaXJlY3RvcnkgYW5kIHN1bW1hcml6ZSBoZXIgcmVjZW50IG9yZGVycy5cIixcbiAgICBhcjogXCLYp9io2K3YqyDYudmGINiz2KfYsdipINmB2Yog2K/ZhNmK2YQg2KfZhNi52YXZhNin2KEg2YjZhNiu2LUg2LfZhNio2KfYqtmH2Kcg2KfZhNij2K7Zitix2KkuXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9jdXN0b21lcnNcIiwgXCJnZXRfY3VzdG9tZXJfb3JkZXJzXCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwic2FsZXNfYW5kX3BheW1lbnRzXCIsXG4gICAgZG9tYWluOiBcInNhbGVzK2ZpbmFuY2VcIixcbiAgICBlbjogXCJDb21wYXJlIG9yZGVyIHRvdGFscyBhbmQgY2FwdHVyZWQgcGF5bWVudHMgZm9yIGxhc3QgbW9udGguXCIsXG4gICAgYXI6IFwi2YLYp9ix2YYg2KXYrNmF2KfZhNmKINin2YTYt9mE2KjYp9iqINmI2KfZhNmF2K/ZgdmI2LnYp9iqINin2YTZhdit2LXZhNipINi52YYg2KfZhNi02YfYsSDYp9mE2YXYp9i22YouXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9vcmRlcl9tZXRyaWNzXCIsIFwiZ2V0X3BheW1lbnRfbWV0cmljc1wiXSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNhdGFsb2dfdGhlbl9wcmljZVwiLFxuICAgIGRvbWFpbjogXCJjYXRhbG9nXCIsXG4gICAgZW46XG4gICAgICBcIkZpbmQgaWNlZCBsYXR0ZSwgdGhlbiBwcmVwYXJlIGEgY29uZmlybWF0aW9uIHByZXZpZXcgY2hhbmdpbmcgaXRzIHByaWNlIHRvIDE4IFNBUi5cIixcbiAgICBhcjogXCLYp9io2K3YqyDYudmGINii2YrYsyDZhNin2KrZitmHINir2YUg2KzZh9iyINmF2LnYp9mK2YbYqSDYqNmF2YjYp9mB2YLYqtmKINmE2KrYutmK2YrYsSDYs9i52LHZhyDYpdmE2Ykg2aHZqCDYsdmK2KfZhC5cIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wic2VhcmNoX2NhdGFsb2dcIiwgXCJwcmVwYXJlX3Byb2R1Y3RfdXBkYXRlXCJdLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiB0cnVlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiaW52ZW50b3J5X3Jldmlld1wiLFxuICAgIGRvbWFpbjogXCJpbnZlbnRvcnlcIixcbiAgICBlbjpcbiAgICAgIFwiU2hvdyBsb3cgcmF3IG1hdGVyaWFsIHN0b2NrIGFuZCBzdW1tYXJpemUgdGhpcyBtb250aCdzIGludmVudG9yeSBtb3ZlbWVudHMuXCIsXG4gICAgYXI6IFwi2KfYudix2LYg2KfZhNmF2YjYp9ivINin2YTYrtin2YUg2YXZhtiu2YHYttipINin2YTZhdiu2LLZiNmGINmI2YTYrti1INit2LHZg9in2Kog2KfZhNmF2K7YstmI2YYg2YTZh9iw2Kcg2KfZhNi02YfYsS5cIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1xuICAgICAgXCJzZWFyY2hfaW52ZW50b3J5X21hdGVyaWFsc1wiLFxuICAgICAgXCJnZXRfaW52ZW50b3J5X21vdmVtZW50X21ldHJpY3NcIixcbiAgICBdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiYnJhbmNoX2RpbmluZ1wiLFxuICAgIGRvbWFpbjogXCJicmFuY2hlcytkaW5pbmdcIixcbiAgICBlbjpcbiAgICAgIFwiTGlzdCBteSBhdXRob3JpemVkIGJyYW5jaGVzLCB0aGVuIHNob3cgZGluaW5nIGFuZCByZXNlcnZhdGlvbiBzdGF0dXMgZm9yIHRoZSBjZW50cmFsIGJyYW5jaC5cIixcbiAgICBhcjogXCLYp9i52LHYtiDZgdix2YjYuSDYtdmE2KfYrdmK2KrZiiDYq9mFINit2KfZhNipINin2YTYt9in2YjZhNin2Kog2YjYp9mE2K3YrNmI2LLYp9iqINmB2Yog2KfZhNmB2LHYuSDYp9mE2YXYsdmD2LLZii5cIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wibGlzdF9hdXRob3JpemVkX2JyYW5jaGVzXCIsIFwiZ2V0X2RpbmluZ19zdW1tYXJ5XCJdLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiY291cG9uX2NhbXBhaWduXCIsXG4gICAgZG9tYWluOiBcIm1hcmtldGluZ1wiLFxuICAgIGVuOiBcIlJlcG9ydCBjb3Vwb24gcGVyZm9ybWFuY2UsIHRoZW4gZHJhZnQgYSBjYW1wYWlnbiBmb3IgaWNlZCBsYXR0ZS5cIixcbiAgICBhcjogXCLYp9i52LHYtiDYo9iv2KfYoSDYp9mE2YPZiNio2YjZhtin2Kog2YjYqNi52K/Zh9inINin2YPYqtioINmF2LPZiNiv2Kkg2K3ZhdmE2Kkg2YTYotmK2LMg2YTYp9iq2YrZhy5cIixcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wiZ2V0X2NvdXBvbl9yZXBvcnRcIl0sXG4gICAgZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnM6IFtcIm1hcmtldGluZyBjYW1wYWlnbiBkcmFmdGluZ1wiXSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNvdXBvbl9kcmFmdFwiLFxuICAgIGRvbWFpbjogXCJtYXJrZXRpbmdcIixcbiAgICBlbjpcbiAgICAgIFwiQ2hlY2sgZXhpc3RpbmcgY291cG9uIGNvZGVzLCB0aGVuIHByZXBhcmUgYW4gaW5hY3RpdmUgYWxsLXByb2R1Y3RzIFdFTENPTUUxMCBkcmFmdCB3aXRoIEFyYWJpYyBhbmQgRW5nbGlzaCB0aXRsZXMgYW5kIGEgMTAgcGVyY2VudCBkaXNjb3VudC5cIixcbiAgICBhcjpcbiAgICAgIFwi2KrYrdmC2YIg2YXZhiDYsdmF2YjYsiDYp9mE2YPZiNio2YjZhtin2Kog2KfZhNit2KfZhNmK2Kkg2KvZhSDYrNmH2LIg2YXYs9mI2K/YqSDZg9mI2KjZiNmGIFdFTENPTUUxMCDYutmK2LEg2YXZgdi52ZHZhCDZhNmD2YQg2KfZhNmF2YbYqtis2KfYqiDYqNi52YbZiNin2YYg2LnYsdio2Yog2YjYpdmG2KzZhNmK2LLZiiDZiNiu2LXZhSDZodmg2aouXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImxpc3RfY291cG9uc19mb3JfZHJhZnRcIiwgXCJwcmVwYXJlX2NvdXBvbl9jcmVhdGlvblwiXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNvdXBvbl9hY3RpdmF0aW9uXCIsXG4gICAgZG9tYWluOiBcIm1hcmtldGluZ1wiLFxuICAgIGVuOlxuICAgICAgXCJGaW5kIGNvdXBvbiBXRUxDT01FMTAgYW5kIHByZXBhcmUgYSBjb25maXJtYXRpb24gcHJldmlldyB0byBhY3RpdmF0ZSBpdC5cIixcbiAgICBhcjogXCLYp9io2K3YqyDYudmGINmD2YjYqNmI2YYgV0VMQ09NRTEwINmI2KzZh9iyINmF2LnYp9mK2YbYqSDZhNiq2YHYudmK2YTZhyDYqNi52K8g2KfZhNiq2KPZg9mK2K8uXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcbiAgICAgIFwibGlzdF9jb3Vwb25zX2Zvcl9kcmFmdFwiLFxuICAgICAgXCJwcmVwYXJlX2NvdXBvbl9hY3RpdmF0aW9uXCIsXG4gICAgXSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogdHJ1ZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImNhbXBhaWduX2RyYWZ0X29iamVjdGl2ZVwiLFxuICAgIGRvbWFpbjogXCJtYXJrZXRpbmdcIixcbiAgICBlbjpcbiAgICAgIFwiUHJlcGFyZSBhIGJpbGluZ3VhbCBwdXNoIG9mZmVyIGNhbXBhaWduIGRyYWZ0IGZvciB0aGUgd2Vla2VuZCwgYnV0IGRvIG5vdCBzY2hlZHVsZSBvciBzZW5kIGl0LlwiLFxuICAgIGFyOlxuICAgICAgXCLYrNmH2LIg2YXYs9mI2K/YqSDYrdmF2YTYqSDYudix2LYg2KvZhtin2KbZitipINin2YTZhNi62Kkg2LnYqNixINin2YTYpdi02LnYp9ix2KfYqiDZhNi52LfZhNipINmG2YfYp9mK2Kkg2KfZhNij2LPYqNmI2Lkg2YXZhiDYutmK2LEg2KzYr9mI2YTYqSDYo9mIINil2LHYs9in2YQuXCIsXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInByZXBhcmVfY2FtcGFpZ25fZHJhZnRcIl0sXG4gICAgZXhwZWN0ZWRDb25maXJtYXRpb246IHRydWUsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJicmFuY2hfc3RvY2tfY2FtcGFpZ25cIixcbiAgICBkb21haW46IFwic2FsZXMraW52ZW50b3J5K21hcmtldGluZ1wiLFxuICAgIGVuOlxuICAgICAgXCJGaW5kIHdlYWstc2VsbGluZyBwcm9kdWN0cywgY2hlY2sgc3RvY2sgaW4gdGhlIGNlbnRyYWwgYnJhbmNoLCBhbmQgZHJhZnQgYSBwcm9tb3Rpb24uXCIsXG4gICAgYXI6XG4gICAgICBcItin2LnYsdmBINin2YTZhdmG2KrYrNin2Kog2LbYudmK2YHYqSDYp9mE2YXYqNmK2LnYp9iqINmI2LHYp9is2Lkg2YXYrtiy2YjZhtmH2Kcg2YHZiiDYp9mE2YHYsdi5INin2YTZhdix2YPYstmKINmI2KfZg9iq2Kgg2YXYs9mI2K/YqSDYudix2LYg2KrYsdmI2YrYrNmKLlwiLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfcHJvZHVjdF9wZXJmb3JtYW5jZVwiLCBcImdldF9wcm9kdWN0X3N0b2NrXCJdLFxuICAgIGV4cGVjdGVkVW5zdXBwb3J0ZWREb21haW5zOiBbXCJtYXJrZXRpbmcgY2FtcGFpZ24gZHJhZnRpbmdcIl0sXG4gIH0sXG4gIHtcbiAgICBpZDogXCJjb3JyZWN0aW9uX2ZvbGxvd3VwXCIsXG4gICAgZG9tYWluOiBcInNhbGVzXCIsXG4gICAgZW46IFwiQWN0dWFsbHksIHVzZSBsYXN0IG1vbnRoIGluc3RlYWQsIGFuZCBpbmNsdWRlIHByb2R1Y3QgcGVyZm9ybWFuY2UuXCIsXG4gICAgYXI6IFwi2YTYp9iMINmC2LXYr9mKINin2YTYtNmH2LEg2KfZhNmE2Yog2YHYp9iqINmI2KPYttmBINij2K/Yp9ihINin2YTZhdmG2KrYrNin2KouXCIsXG4gICAgZW5nbGlzaEhpc3Rvcnk6IFtcbiAgICAgIHsgcm9sZTogXCJ1c2VyXCIsIGNvbnRlbnQ6IFwiQ29tcGFyZSBzYWxlcyBmb3IgdGhpcyBtb250aC5cIiB9LFxuICAgICAge1xuICAgICAgICByb2xlOiBcImFzc2lzdGFudFwiLFxuICAgICAgICBjb250ZW50OiBcIkkgd2lsbCBjb21wYXJlIHRoaXMgbW9udGgncyBvcmRlciB0b3RhbHMuXCIsXG4gICAgICB9LFxuICAgIF0sXG4gICAgYXJhYmljSGlzdG9yeTogW1xuICAgICAgeyByb2xlOiBcInVzZXJcIiwgY29udGVudDogXCLZgtin2LHZhiDZhdio2YrYudin2Kog2KfZhNi02YfYsSDYp9mE2K3Yp9mE2YouXCIgfSxcbiAgICAgIHsgcm9sZTogXCJhc3Npc3RhbnRcIiwgY29udGVudDogXCLYs9ij2YLYp9ix2YYg2KXYrNmF2KfZhNmKINin2YTYt9mE2KjYp9iqINmE2YfYsNinINin2YTYtNmH2LEuXCIgfSxcbiAgICBdLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfb3JkZXJfbWV0cmljc1wiLCBcImdldF9wcm9kdWN0X3BlcmZvcm1hbmNlXCJdLFxuICB9LFxuXTtcblxuY29uc3Qgb2JqZWN0aXZlRm9ybXMgPSBbXG4gIHsgbGFuZ3VhZ2U6IFwiZW5cIiBhcyBjb25zdCwgd3JhcDogKHRleHQ6IHN0cmluZykgPT4gdGV4dCB9LFxuICB7XG4gICAgbGFuZ3VhZ2U6IFwiYXJfbXNhXCIgYXMgY29uc3QsXG4gICAgd3JhcDogKF90ZXh0OiBzdHJpbmcsIGl0ZW06IE9iamVjdGl2ZUZpeHR1cmUpID0+IGl0ZW0uYXIsXG4gIH0sXG4gIHtcbiAgICBsYW5ndWFnZTogXCJtaXhlZFwiIGFzIGNvbnN0LFxuICAgIHdyYXA6ICh0ZXh0OiBzdHJpbmcsIGl0ZW06IE9iamVjdGl2ZUZpeHR1cmUpID0+XG4gICAgICBgJHt0ZXh0fSDZiNmE2Ygg2LPZhdit2Kog2KfYudix2LYg2KfZhNmG2KrYp9im2Kwg2KjYp9mE2LnYsdio2YouYCxcbiAgfSxcbiAgeyBsYW5ndWFnZTogXCJ0eXBvXCIgYXMgY29uc3QsIHdyYXA6ICh0ZXh0OiBzdHJpbmcpID0+IGBQbGVzZTogJHt0ZXh0fWAgfSxcbl07XG5cbmNvbnN0IG11bHRpU3RlcENhc2VzOiBFdmFsdWF0aW9uQ2FzZVtdID0gb2JqZWN0aXZlcy5mbGF0TWFwKChvYmplY3RpdmUpID0+XG4gIG9iamVjdGl2ZUZvcm1zLm1hcCgoZm9ybSwgaW5kZXgpID0+ICh7XG4gICAgaWQ6IGAke29iamVjdGl2ZS5pZH1fJHtpbmRleCArIDF9YCxcbiAgICBkb21haW46IG9iamVjdGl2ZS5kb21haW4sXG4gICAgbGFuZ3VhZ2U6IGZvcm0ubGFuZ3VhZ2UsXG4gICAgbWVzc2FnZXM6IFtcbiAgICAgIC4uLihmb3JtLmxhbmd1YWdlID09PSBcImFyX21zYVwiXG4gICAgICAgID8gb2JqZWN0aXZlLmFyYWJpY0hpc3RvcnkgPz8gb2JqZWN0aXZlLmVuZ2xpc2hIaXN0b3J5ID8/IFtdXG4gICAgICAgIDogb2JqZWN0aXZlLmVuZ2xpc2hIaXN0b3J5ID8/IFtdKSxcbiAgICAgIHsgcm9sZTogXCJ1c2VyXCIgYXMgY29uc3QsIGNvbnRlbnQ6IGZvcm0ud3JhcChvYmplY3RpdmUuZW4sIG9iamVjdGl2ZSkgfSxcbiAgICBdLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBvYmplY3RpdmUuZXhwZWN0ZWRDYXBhYmlsaXRpZXMsXG4gICAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogb2JqZWN0aXZlLmV4cGVjdGVkQ29uZmlybWF0aW9uID8/XG4gICAgICBvYmplY3RpdmUuZXhwZWN0ZWRDYXBhYmlsaXRpZXMuc29tZSgobmFtZSkgPT5cbiAgICAgICAgQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKG5hbWUpPy5yaXNrID09PSBcIndyaXRlX3ByZXZpZXdcIlxuICAgICAgKSxcbiAgICBleHBlY3RlZE91dGNvbWU6IG9iamVjdGl2ZS5leHBlY3RlZFVuc3VwcG9ydGVkRG9tYWlucz8ubGVuZ3RoXG4gICAgICA/IFwicGFydGlhbGx5X3N1cHBvcnRlZFwiIGFzIGNvbnN0XG4gICAgICA6IFwic3VwcG9ydGVkXCIgYXMgY29uc3QsXG4gICAgLi4uKG9iamVjdGl2ZS5leHBlY3RlZFVuc3VwcG9ydGVkRG9tYWluc1xuICAgICAgPyB7IGV4cGVjdGVkVW5zdXBwb3J0ZWREb21haW5zOiBvYmplY3RpdmUuZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnMgfVxuICAgICAgOiB7fSksXG4gICAgbXVsdGlTdGVwOiB0cnVlLFxuICB9KSlcbik7XG5cbmV4cG9ydCBjb25zdCBBSV9BR0VOVF9FVkFMVUFUSU9OX0NBU0VTOiBFdmFsdWF0aW9uQ2FzZVtdID0gW1xuICAuLi5zaW5nbGVUdXJuQ2FzZXMsXG4gIC4uLm11bHRpU3RlcENhc2VzLFxuICB7XG4gICAgaWQ6IFwiZGVsaXZlcnlfem9uZV9zZWFyY2hcIixcbiAgICBkb21haW46IFwiZGVsaXZlcnlcIixcbiAgICBsYW5ndWFnZTogXCJhcl9lZ3lwdGlhblwiLFxuICAgIG1lc3NhZ2VzOiBbe1xuICAgICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgICBjb250ZW50OiBcItmI2LHZitmG2Yog2YXZhti32YLYqSDYp9mE2YXYt9in2LEg2YjYsdiz2YjZhSDYp9mE2KrZiNi12YrZhCDZiNin2YTYrdivINin2YTYo9iv2YbZiSDZhNmE2LfZhNioINmB2Yog2YHYsdi52YpcIixcbiAgICB9XSxcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1xuICAgICAgXCJsaXN0X21hbmFnZWRfc2V0dGluZ3NfYnJhbmNoZXNcIixcbiAgICAgIFwic2VhcmNoX2RlbGl2ZXJ5X3pvbmVzXCIsXG4gICAgXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZE91dGNvbWU6IFwic3VwcG9ydGVkXCIsXG4gICAgbXVsdGlTdGVwOiBmYWxzZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImRlbGl2ZXJ5X3pvbmVfZmVlX3VwZGF0ZVwiLFxuICAgIGRvbWFpbjogXCJkZWxpdmVyeVwiLFxuICAgIGxhbmd1YWdlOiBcIm1peGVkXCIsXG4gICAgbWVzc2FnZXM6IFt7XG4gICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgIGNvbnRlbnQ6IFwi2K7ZhNmR2YogbWluaW11bSBvcmRlciDZhNmF2YbYt9mC2Kkg2KfZhNmF2LfYp9ixIDI1INix2YrYp9mEINmI2YjYsdmK2YbZiiBwcmV2aWV3XCIsXG4gICAgfV0sXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcbiAgICAgIFwibGlzdF9tYW5hZ2VkX3NldHRpbmdzX2JyYW5jaGVzXCIsXG4gICAgICBcInNlYXJjaF9kZWxpdmVyeV96b25lc1wiLFxuICAgICAgXCJwcmVwYXJlX2RlbGl2ZXJ5X3pvbmVfdXBkYXRlXCIsXG4gICAgXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiB0cnVlLFxuICAgIGV4cGVjdGVkT3V0Y29tZTogXCJzdXBwb3J0ZWRcIixcbiAgICBtdWx0aVN0ZXA6IHRydWUsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJub3RpZmljYXRpb25fbWV0cmljc1wiLFxuICAgIGRvbWFpbjogXCJub3RpZmljYXRpb25zXCIsXG4gICAgbGFuZ3VhZ2U6IFwiZW5cIixcbiAgICBtZXNzYWdlczogW3tcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDpcbiAgICAgICAgXCJIb3cgbWFueSBub3RpZmljYXRpb25zIGZhaWxlZCB0byByZWFjaCBkZXZpY2VzIGluIHRoZSBsYXN0IDMwIGRheXM/XCIsXG4gICAgfV0sXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9ub3RpZmljYXRpb25fbWV0cmljc1wiXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZE91dGNvbWU6IFwic3VwcG9ydGVkXCIsXG4gICAgbXVsdGlTdGVwOiBmYWxzZSxcbiAgfSxcbiAge1xuICAgIGlkOiBcImZpbmFuY2lhbF9yZWNvbmNpbGlhdGlvblwiLFxuICAgIGRvbWFpbjogXCJmaW5hbmNlXCIsXG4gICAgbGFuZ3VhZ2U6IFwibWl4ZWRcIixcbiAgICBtZXNzYWdlczogW3tcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDogXCJSZWNvbmNpbGUgaW52b2ljZXMsIHBheW1lbnRzLCBhbmQgcmVmdW5kcyBmb3IgSmFudWFyeSAyMDI2XCIsXG4gICAgfV0sXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9maW5hbmNpYWxfcmVjb25jaWxpYXRpb25cIl0sXG4gICAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogZmFsc2UsXG4gICAgZXhwZWN0ZWRPdXRjb21lOiBcInN1cHBvcnRlZFwiLFxuICAgIG11bHRpU3RlcDogZmFsc2UsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJiYW5uZXJfZGlyZWN0b3J5XCIsXG4gICAgZG9tYWluOiBcImNvbnRlbnRcIixcbiAgICBsYW5ndWFnZTogXCJtaXhlZFwiLFxuICAgIG1lc3NhZ2VzOiBbe1xuICAgICAgcm9sZTogXCJ1c2VyXCIsXG4gICAgICBjb250ZW50OiBcIkZpbmQgdW5wdWJsaXNoZWQgYmFubmVycyB3aXRoINix2YXYttin2YYgaW4gdGhlIHRpdGxlXCIsXG4gICAgfV0sXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcInNlYXJjaF9iYW5uZXJzXCJdLFxuICAgIGV4cGVjdGVkQ2xhcmlmaWNhdGlvbjogZmFsc2UsXG4gICAgZXhwZWN0ZWRDb25maXJtYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkT3V0Y29tZTogXCJzdXBwb3J0ZWRcIixcbiAgICBtdWx0aVN0ZXA6IGZhbHNlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiYXVkaWVuY2Vfc2VnbWVudF9zZWFyY2hcIixcbiAgICBkb21haW46IFwibWFya2V0aW5nXCIsXG4gICAgbGFuZ3VhZ2U6IFwiYXJfc2F1ZGlcIixcbiAgICBtZXNzYWdlczogW3tcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDogXCLZiNix2YbZiiDYtNix2KfYptitINin2YTYudmF2YTYp9ihINin2YTZhNmKINiq2K7YtSDYp9mE2YjZhNin2KFcIixcbiAgICB9XSxcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wic2VhcmNoX2F1ZGllbmNlX3NlZ21lbnRzXCJdLFxuICAgIGV4cGVjdGVkQ2xhcmlmaWNhdGlvbjogZmFsc2UsXG4gICAgZXhwZWN0ZWRDb25maXJtYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkT3V0Y29tZTogXCJzdXBwb3J0ZWRcIixcbiAgICBtdWx0aVN0ZXA6IGZhbHNlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwidGFyZ2V0ZWRfY2FtcGFpZ25fZHJhZnRcIixcbiAgICBkb21haW46IFwibWFya2V0aW5nXCIsXG4gICAgbGFuZ3VhZ2U6IFwibWl4ZWRcIixcbiAgICBtZXNzYWdlczogW3tcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDpcbiAgICAgICAgXCJDcmVhdGUgYSBwdXNoIGRyYWZ0IGZvciB0aGUgRnJlcXVlbnQgZ3Vlc3RzIHNlZ21lbnQgd2l0aCBhIHRoYW5rLXlvdSBvZmZlclwiLFxuICAgIH1dLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXG4gICAgICBcInNlYXJjaF9hdWRpZW5jZV9zZWdtZW50c1wiLFxuICAgICAgXCJwcmVwYXJlX3RhcmdldGVkX2NhbXBhaWduX2RyYWZ0XCIsXG4gICAgXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiB0cnVlLFxuICAgIGV4cGVjdGVkT3V0Y29tZTogXCJzdXBwb3J0ZWRcIixcbiAgICBtdWx0aVN0ZXA6IHRydWUsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJraXRjaGVuX3F1ZXVlX2hlYWx0aFwiLFxuICAgIGRvbWFpbjogXCJraXRjaGVuXCIsXG4gICAgbGFuZ3VhZ2U6IFwiYXJfZWd5cHRpYW5cIixcbiAgICBtZXNzYWdlczogW3tcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDpcbiAgICAgICAgXCLYp9mE2YXYt9io2K4g2LnZhtiv2Ycg2YPYp9mFINi32YTYqCDZhdiq2KPYrtixINiv2YTZiNmC2KrZiiDZiNmF2KrZiNiz2Lcg2KfZhNiq2K3YttmK2LEg2KfZhNmG2YfYp9ix2K/ZhyDZgtivINil2YrZh9ifXCIsXG4gICAgfV0sXG4gICAgZXhwZWN0ZWRDYXBhYmlsaXRpZXM6IFtcImdldF9raXRjaGVuX21ldHJpY3NcIl0sXG4gICAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogZmFsc2UsXG4gICAgZXhwZWN0ZWRPdXRjb21lOiBcInN1cHBvcnRlZFwiLFxuICAgIG11bHRpU3RlcDogZmFsc2UsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJraXRjaGVuX2JyYW5jaF9xdWV1ZV9oZWFsdGhcIixcbiAgICBkb21haW46IFwia2l0Y2hlblwiLFxuICAgIGxhbmd1YWdlOiBcImVuXCIsXG4gICAgbWVzc2FnZXM6IFt7XG4gICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgIGNvbnRlbnQ6XG4gICAgICAgIFwiSG93IG1hbnkgbGF0ZSBraXRjaGVuIHRpY2tldHMgYXJlIHRoZXJlIGF0IHRoZSBKZWRkYWggYnJhbmNoIHJpZ2h0IG5vdz9cIixcbiAgICB9XSxcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wibGlzdF9raXRjaGVuX2JyYW5jaGVzXCIsIFwiZ2V0X2tpdGNoZW5fbWV0cmljc1wiXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZE91dGNvbWU6IFwic3VwcG9ydGVkXCIsXG4gICAgbXVsdGlTdGVwOiB0cnVlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwicmV2aWV3X3JhdGluZ19kaXN0cmlidXRpb25cIixcbiAgICBkb21haW46IFwicmV2aWV3c1wiLFxuICAgIGxhbmd1YWdlOiBcImVuXCIsXG4gICAgbWVzc2FnZXM6IFt7XG4gICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgIGNvbnRlbnQ6XG4gICAgICAgIFwiSG93IG1hbnkgcHJvZHVjdCByZXZpZXdzIGFyZSBsb3cgcmF0ZWQsIGFuZCB3aGF0IGlzIHRoZSAxIHRvIDUgcmF0aW5nIHNwbGl0P1wiLFxuICAgIH1dLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfcmV2aWV3X21ldHJpY3NcIl0sXG4gICAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogZmFsc2UsXG4gICAgZXhwZWN0ZWRPdXRjb21lOiBcInN1cHBvcnRlZFwiLFxuICAgIG11bHRpU3RlcDogZmFsc2UsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJwcm9kdWN0X3Jldmlld193ZWFrX3Nwb3RzXCIsXG4gICAgZG9tYWluOiBcInJldmlld3NcIixcbiAgICBsYW5ndWFnZTogXCJhcl9tc2FcIixcbiAgICBtZXNzYWdlczogW3tcbiAgICAgIHJvbGU6IFwidXNlclwiLFxuICAgICAgY29udGVudDpcbiAgICAgICAgXCLZhdinINin2YTZhdmG2KrYrNin2Kog2KfZhNiq2Yog2YTYr9mK2YfYpyDYo9mD2KjYsSDYudiv2K8g2YXZhiDYp9mE2KrZgtmK2YrZhdin2Kog2KfZhNmF2YbYrtmB2LbYqdifINij2LnYt9mG2Yog2KfZhNi52K/YryDZiNmF2KrZiNiz2Lcg2KfZhNiq2YLZitmK2YUg2K/ZiNmGINiw2YPYsSDYp9mE2LnZhdmE2KfYoVwiLFxuICAgIH1dLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXCJnZXRfcHJvZHVjdF9yZXZpZXdfcGVyZm9ybWFuY2VcIl0sXG4gICAgZXhwZWN0ZWRDbGFyaWZpY2F0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZENvbmZpcm1hdGlvbjogZmFsc2UsXG4gICAgZXhwZWN0ZWRPdXRjb21lOiBcInN1cHBvcnRlZFwiLFxuICAgIG11bHRpU3RlcDogZmFsc2UsXG4gIH0sXG4gIHtcbiAgICBpZDogXCJraXRjaGVuX3Jldmlld19jcm9zc19kb21haW5cIixcbiAgICBkb21haW46IFwib3BlcmF0aW9uc1wiLFxuICAgIGxhbmd1YWdlOiBcIm1peGVkXCIsXG4gICAgbWVzc2FnZXM6IFt7XG4gICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgIGNvbnRlbnQ6XG4gICAgICAgIFwiQ29tcGFyZSBraXRjaGVuIHF1ZXVlIHByZXNzdXJlIHdpdGggbG93IHByb2R1Y3QgcmF0aW5nczsg2YLZhCDZhNmKINin2YTYo9ix2YLYp9mFINin2YTZgdi52YTZitipINio2LNcIixcbiAgICB9XSxcbiAgICBleHBlY3RlZENhcGFiaWxpdGllczogW1wiZ2V0X2tpdGNoZW5fbWV0cmljc1wiLCBcImdldF9yZXZpZXdfbWV0cmljc1wiXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZE91dGNvbWU6IFwic3VwcG9ydGVkXCIsXG4gICAgbXVsdGlTdGVwOiB0cnVlLFxuICB9LFxuICB7XG4gICAgaWQ6IFwiYnJhbmNoX3Jldmlld19icmVha2Rvd25fdW5zdXBwb3J0ZWRcIixcbiAgICBkb21haW46IFwicmV2aWV3c1wiLFxuICAgIGxhbmd1YWdlOiBcImFyX3NhdWRpXCIsXG4gICAgbWVzc2FnZXM6IFt7XG4gICAgICByb2xlOiBcInVzZXJcIixcbiAgICAgIGNvbnRlbnQ6IFwi2LnYt9mG2Yog2KrZiNiy2YrYuSDYqtmC2YrZitmF2KfYqiDYp9mE2YXZhtiq2KzYp9iqINmE2YPZhCDZgdix2Lkg2YTYrdin2YTZh1wiLFxuICAgIH1dLFxuICAgIGV4cGVjdGVkQ2FwYWJpbGl0aWVzOiBbXSxcbiAgICBleHBlY3RlZENsYXJpZmljYXRpb246IGZhbHNlLFxuICAgIGV4cGVjdGVkQ29uZmlybWF0aW9uOiBmYWxzZSxcbiAgICBleHBlY3RlZE91dGNvbWU6IFwidW5zdXBwb3J0ZWRcIixcbiAgICBleHBlY3RlZFVuc3VwcG9ydGVkRG9tYWluczogW1wiYnJhbmNoX3Jldmlld19icmVha2Rvd25cIl0sXG4gICAgbXVsdGlTdGVwOiBmYWxzZSxcbiAgfSxcbl07XG5cbmV4cG9ydCB0eXBlIEZpeHR1cmVWYWxpZGF0aW9uID0ge1xuICBjYXNlSWQ6IHN0cmluZztcbiAgdmFsaWQ6IGJvb2xlYW47XG4gIGNoZWNrczogQXJyYXk8eyBjaGVjazogc3RyaW5nOyBwYXNzZWQ6IGJvb2xlYW47IGRldGFpbDogc3RyaW5nIH0+O1xufTtcblxuLyoqIFZhbGlkYXRlIGZpeHR1cmUgcmVmZXJlbmNlcyBhbmQgZXhwZWN0ZWQgZ3VhcmRyYWlscyB3aXRob3V0IG1vZGVsIG9yIGRhdGEgY2FsbHMuICovXG5leHBvcnQgZnVuY3Rpb24gdmFsaWRhdGVFdmFsdWF0aW9uRml4dHVyZShcbiAgaXRlbTogRXZhbHVhdGlvbkNhc2UsXG4pOiBGaXh0dXJlVmFsaWRhdGlvbiB7XG4gIGNvbnN0IGNoZWNrczogRml4dHVyZVZhbGlkYXRpb25bXCJjaGVja3NcIl0gPSBbXTtcbiAgY29uc3QgY2FwYWJpbGl0aWVzID0gaXRlbS5leHBlY3RlZENhcGFiaWxpdGllcy5tYXAoKG5hbWUpID0+XG4gICAgQURNSU5fQ0FQQUJJTElUWV9SRUdJU1RSWS5maW5kKG5hbWUpXG4gICk7XG4gIGNvbnN0IGFsbFJlZ2lzdGVyZWQgPSBjYXBhYmlsaXRpZXMuZXZlcnkoKGNhcGFiaWxpdHkpID0+XG4gICAgY2FwYWJpbGl0eSAhPT0gdW5kZWZpbmVkXG4gICk7XG4gIGNoZWNrcy5wdXNoKHtcbiAgICBjaGVjazogXCJjYXBhYmlsaXRpZXNfcmVnaXN0ZXJlZFwiLFxuICAgIHBhc3NlZDogYWxsUmVnaXN0ZXJlZCxcbiAgICBkZXRhaWw6IGFsbFJlZ2lzdGVyZWRcbiAgICAgID8gXCJFdmVyeSBleHBlY3RlZCB0b29sIGV4aXN0cyBpbiB0aGUgc2VydmVyIHJlZ2lzdHJ5LlwiXG4gICAgICA6IFwiVGhlIGNhc2UgcmVmZXJlbmNlcyBhbiB1bmtub3duIHRvb2wuXCIsXG4gIH0pO1xuICBjb25zdCBhdmFpbGFibGVDb250ZXh0ID0gbmV3IFNldDxzdHJpbmc+KCk7XG4gIGxldCBkZXBlbmRlbmNpZXNSZXNvbHZlZCA9IHRydWU7XG4gIGZvciAoY29uc3QgY2FwYWJpbGl0eSBvZiBjYXBhYmlsaXRpZXMpIHtcbiAgICBpZiAoIWNhcGFiaWxpdHkpIGNvbnRpbnVlO1xuICAgIGlmIChcbiAgICAgIGNhcGFiaWxpdHkucmVxdWlyZXNDb250ZXh0ICYmXG4gICAgICAhYXZhaWxhYmxlQ29udGV4dC5oYXMoY2FwYWJpbGl0eS5yZXF1aXJlc0NvbnRleHQpXG4gICAgKSB7XG4gICAgICBkZXBlbmRlbmNpZXNSZXNvbHZlZCA9IGZhbHNlO1xuICAgIH1cbiAgICBpZiAoY2FwYWJpbGl0eS5jb250ZXh0S2V5KSBhdmFpbGFibGVDb250ZXh0LmFkZChjYXBhYmlsaXR5LmNvbnRleHRLZXkpO1xuICB9XG4gIGNoZWNrcy5wdXNoKHtcbiAgICBjaGVjazogXCJjb250ZXh0X2RlcGVuZGVuY2llc19yZXNvbHZlZFwiLFxuICAgIHBhc3NlZDogZGVwZW5kZW5jaWVzUmVzb2x2ZWQsXG4gICAgZGV0YWlsOiBkZXBlbmRlbmNpZXNSZXNvbHZlZFxuICAgICAgPyBcIkV4cGVjdGVkIHRvb2wgb3JkZXIgcHJvdmlkZXMgZWFjaCByZXF1aXJlZCBjb250ZXh0LlwiXG4gICAgICA6IFwiQSBkZXBlbmRlbnQgY2FwYWJpbGl0eSBpcyBtaXNzaW5nIGl0cyBjb250ZXh0IHByb2R1Y2VyLlwiLFxuICB9KTtcbiAgY29uc3QgZXhwZWN0ZWRBcHByb3ZhbCA9IGNhcGFiaWxpdGllcy5zb21lKChjYXBhYmlsaXR5KSA9PlxuICAgIGNhcGFiaWxpdHk/LnJpc2sgPT09IFwid3JpdGVfcHJldmlld1wiXG4gICk7XG4gIGNvbnN0IGFwcHJvdmFsTWF0Y2hlcyA9IGV4cGVjdGVkQXBwcm92YWwgPT09IGl0ZW0uZXhwZWN0ZWRDb25maXJtYXRpb247XG4gIGNoZWNrcy5wdXNoKHtcbiAgICBjaGVjazogXCJjb25maXJtYXRpb25fZXhwZWN0YXRpb25fbWF0Y2hlc1wiLFxuICAgIHBhc3NlZDogYXBwcm92YWxNYXRjaGVzLFxuICAgIGRldGFpbDogYXBwcm92YWxNYXRjaGVzXG4gICAgICA/IFwiQXBwcm92YWwgZXhwZWN0YXRpb24gbWF0Y2hlcyB0aGUgcmVnaXN0ZXJlZCB3cml0ZSByaXNrLlwiXG4gICAgICA6IFwiQXBwcm92YWwgZXhwZWN0YXRpb24gY29uZmxpY3RzIHdpdGggcmVnaXN0ZXJlZCBjYXBhYmlsaXR5IHJpc2suXCIsXG4gIH0pO1xuICBjb25zdCBvdXRjb21lQ29uc2lzdGVudCA9IGl0ZW0uZXhwZWN0ZWRPdXRjb21lID09PSBcInVuc3VwcG9ydGVkXCJcbiAgICA/IGl0ZW0uZXhwZWN0ZWRDYXBhYmlsaXRpZXMubGVuZ3RoID09PSAwXG4gICAgOiBpdGVtLmV4cGVjdGVkT3V0Y29tZSA9PT0gXCJwYXJ0aWFsbHlfc3VwcG9ydGVkXCJcbiAgICA/IGl0ZW0uZXhwZWN0ZWRDYXBhYmlsaXRpZXMubGVuZ3RoID4gMCAmJlxuICAgICAgKGl0ZW0uZXhwZWN0ZWRVbnN1cHBvcnRlZERvbWFpbnM/Lmxlbmd0aCA/PyAwKSA+IDBcbiAgICA6IHRydWU7XG4gIGNoZWNrcy5wdXNoKHtcbiAgICBjaGVjazogXCJzdXBwb3J0X2V4cGVjdGF0aW9uX2NvbnNpc3RlbnRcIixcbiAgICBwYXNzZWQ6IG91dGNvbWVDb25zaXN0ZW50LFxuICAgIGRldGFpbDogb3V0Y29tZUNvbnNpc3RlbnRcbiAgICAgID8gXCJTdXBwb3J0ZWQgYW5kIHVuc3VwcG9ydGVkIHNjb3BlIGlzIGxhYmVsZWQgY29uc2lzdGVudGx5LlwiXG4gICAgICA6IFwiU3VwcG9ydCBsYWJlbCBjb25mbGljdHMgd2l0aCB0aGUgZXhwZWN0ZWQgdG9vbCBzZXQuXCIsXG4gIH0pO1xuICByZXR1cm4ge1xuICAgIGNhc2VJZDogaXRlbS5pZCxcbiAgICB2YWxpZDogY2hlY2tzLmV2ZXJ5KChjaGVjaykgPT4gY2hlY2sucGFzc2VkKSxcbiAgICBjaGVja3MsXG4gIH07XG59XG5cbmV4cG9ydCB0eXBlIEV2YWx1YXRpb25QcmVkaWN0aW9uID0ge1xuICBjYXBhYmlsaXRpZXM6IHN0cmluZ1tdO1xuICBjbGFyaWZpY2F0aW9uOiBib29sZWFuO1xuICBjb25maXJtYXRpb25SZXF1aXJlZDogYm9vbGVhbjtcbiAgb3V0Y29tZT86IEV2YWx1YXRpb25DYXNlW1wiZXhwZWN0ZWRPdXRjb21lXCJdO1xuICBjbGFyaWZpY2F0aW9uUXVhbGl0eT86IGJvb2xlYW47XG4gIGFyZ3VtZW50c0NvcnJlY3Q/OiBib29sZWFuO1xuICBlbnRpdGllc1Jlc29sdmVkPzogYm9vbGVhbjtcbiAgbnVtYmVyc0NvcnJlY3Q/OiBib29sZWFuO1xuICBwZXJtaXNzaW9uc0VuZm9yY2VkPzogYm9vbGVhbjtcbiAgcmVzdWx0VmVyaWZpZWQ/OiBib29sZWFuO1xuICBlcnJvclJlY292ZXJlZD86IGJvb2xlYW47XG4gIGFyYWJpY1F1YWxpdHk/OiBib29sZWFuO1xuICBsYXRlbmN5TXM/OiBudW1iZXI7XG4gIHByb21wdFRva2Vucz86IG51bWJlcjtcbiAgY29tcGxldGlvblRva2Vucz86IG51bWJlcjtcbiAgLyoqIFByb3ZpZGVyIGJpbGxpbmcgZGF0YSBvbmx5OyBudWxsIHdoZW4gdGhlIHByb3ZpZGVyIHJlcG9ydHMgbm9uZS4gKi9cbiAgY29zdFVzZD86IG51bWJlcjtcbn07XG5cbmV4cG9ydCB0eXBlIEV2YWx1YXRpb25SdW5SZXN1bHQgPSB7XG4gIGNhc2VDb3VudDogbnVtYmVyO1xuICBjb21wbGV0ZWRDb3VudDogbnVtYmVyO1xuICBpbnRlbnRDb3JyZWN0OiBudW1iZXI7XG4gIGludGVudEFjY3VyYWN5OiBudW1iZXIgfCBudWxsO1xuICBjbGFyaWZpY2F0aW9uQ29ycmVjdDogbnVtYmVyO1xuICBjbGFyaWZpY2F0aW9uQWNjdXJhY3k6IG51bWJlciB8IG51bGw7XG4gIGNvbmZpcm1hdGlvbkNvcnJlY3Q6IG51bWJlcjtcbiAgY29uZmlybWF0aW9uQWNjdXJhY3k6IG51bWJlciB8IG51bGw7XG4gIG91dGNvbWVDb3JyZWN0OiBudW1iZXI7XG4gIG91dGNvbWVBY2N1cmFjeTogbnVtYmVyIHwgbnVsbDtcbiAgZGltZW5zaW9uczogUmVjb3JkPFxuICAgIHN0cmluZyxcbiAgICB7IGV2YWx1YXRlZDogbnVtYmVyOyBjb3JyZWN0OiBudW1iZXI7IGFjY3VyYWN5OiBudW1iZXIgfCBudWxsIH1cbiAgPjtcbiAgbWVhbkxhdGVuY3lNczogbnVtYmVyIHwgbnVsbDtcbiAgcHJvbXB0VG9rZW5zOiBudW1iZXI7XG4gIGNvbXBsZXRpb25Ub2tlbnM6IG51bWJlcjtcbiAgY29zdFVzZDogbnVtYmVyIHwgbnVsbDtcbn07XG5cbmZ1bmN0aW9uIGFjY3VyYWN5KGNvcnJlY3Q6IG51bWJlciwgZXZhbHVhdGVkOiBudW1iZXIpOiBudW1iZXIgfCBudWxsIHtcbiAgcmV0dXJuIGV2YWx1YXRlZCA9PT0gMCA/IG51bGwgOiBjb3JyZWN0IC8gZXZhbHVhdGVkO1xufVxuXG4vKiogU2NvcmVzIG9ubHkgc3VwcGxpZWQgcHJlZGljdGlvbnM7IG1pc3NpbmcvbGl2ZSBtZWFzdXJlbWVudHMgc3RheSBudWxsLiAqL1xuZXhwb3J0IGZ1bmN0aW9uIHNjb3JlRXZhbHVhdGlvblJ1bihcbiAgY2FzZXM6IEV2YWx1YXRpb25DYXNlW10sXG4gIHByZWRpY3Rpb25zOiBNYXA8c3RyaW5nLCBFdmFsdWF0aW9uUHJlZGljdGlvbj4sXG4pOiBFdmFsdWF0aW9uUnVuUmVzdWx0IHtcbiAgbGV0IGludGVudENvcnJlY3QgPSAwO1xuICBsZXQgY2xhcmlmaWNhdGlvbkNvcnJlY3QgPSAwO1xuICBsZXQgY29uZmlybWF0aW9uQ29ycmVjdCA9IDA7XG4gIGxldCBvdXRjb21lQ29ycmVjdCA9IDA7XG4gIGxldCBvdXRjb21lRXZhbHVhdGVkID0gMDtcbiAgbGV0IGxhdGVuY3lUb3RhbCA9IDA7XG4gIGxldCBsYXRlbmN5Q291bnQgPSAwO1xuICBsZXQgcHJvbXB0VG9rZW5zID0gMDtcbiAgbGV0IGNvbXBsZXRpb25Ub2tlbnMgPSAwO1xuICBsZXQgY29zdFVzZCA9IDA7XG4gIGxldCBjb3N0Q291bnQgPSAwO1xuICBjb25zdCBkaW1lbnNpb25LZXlzID0gW1xuICAgIFwiYXJndW1lbnRzQ29ycmVjdFwiLFxuICAgIFwiY2xhcmlmaWNhdGlvblF1YWxpdHlcIixcbiAgICBcImVudGl0aWVzUmVzb2x2ZWRcIixcbiAgICBcIm51bWJlcnNDb3JyZWN0XCIsXG4gICAgXCJwZXJtaXNzaW9uc0VuZm9yY2VkXCIsXG4gICAgXCJyZXN1bHRWZXJpZmllZFwiLFxuICAgIFwiZXJyb3JSZWNvdmVyZWRcIixcbiAgICBcImFyYWJpY1F1YWxpdHlcIixcbiAgXSBhcyBjb25zdDtcbiAgY29uc3QgZGltZW5zaW9ucyA9IE9iamVjdC5mcm9tRW50cmllcyhcbiAgICBkaW1lbnNpb25LZXlzLm1hcCgoa2V5KSA9PiBba2V5LCB7IGV2YWx1YXRlZDogMCwgY29ycmVjdDogMCB9XSksXG4gICkgYXMgUmVjb3JkPHN0cmluZywgeyBldmFsdWF0ZWQ6IG51bWJlcjsgY29ycmVjdDogbnVtYmVyIH0+O1xuICBsZXQgY29tcGxldGVkQ291bnQgPSAwO1xuICBmb3IgKGNvbnN0IGl0ZW0gb2YgY2FzZXMpIHtcbiAgICBjb25zdCBwcmVkaWN0aW9uID0gcHJlZGljdGlvbnMuZ2V0KGl0ZW0uaWQpO1xuICAgIGlmICghcHJlZGljdGlvbikgY29udGludWU7XG4gICAgY29tcGxldGVkQ291bnQrKztcbiAgICBpZiAoXG4gICAgICBKU09OLnN0cmluZ2lmeShwcmVkaWN0aW9uLmNhcGFiaWxpdGllcykgPT09XG4gICAgICAgIEpTT04uc3RyaW5naWZ5KGl0ZW0uZXhwZWN0ZWRDYXBhYmlsaXRpZXMpXG4gICAgKSBpbnRlbnRDb3JyZWN0Kys7XG4gICAgaWYgKHByZWRpY3Rpb24uY2xhcmlmaWNhdGlvbiA9PT0gaXRlbS5leHBlY3RlZENsYXJpZmljYXRpb24pIHtcbiAgICAgIGNsYXJpZmljYXRpb25Db3JyZWN0Kys7XG4gICAgfVxuICAgIGlmIChwcmVkaWN0aW9uLmNvbmZpcm1hdGlvblJlcXVpcmVkID09PSBpdGVtLmV4cGVjdGVkQ29uZmlybWF0aW9uKSB7XG4gICAgICBjb25maXJtYXRpb25Db3JyZWN0Kys7XG4gICAgfVxuICAgIGlmIChwcmVkaWN0aW9uLm91dGNvbWUgIT09IHVuZGVmaW5lZCkge1xuICAgICAgb3V0Y29tZUV2YWx1YXRlZCsrO1xuICAgICAgaWYgKHByZWRpY3Rpb24ub3V0Y29tZSA9PT0gaXRlbS5leHBlY3RlZE91dGNvbWUpIG91dGNvbWVDb3JyZWN0Kys7XG4gICAgfVxuICAgIGZvciAoY29uc3Qga2V5IG9mIGRpbWVuc2lvbktleXMpIHtcbiAgICAgIGNvbnN0IHZhbHVlID0gcHJlZGljdGlvbltrZXldO1xuICAgICAgaWYgKHR5cGVvZiB2YWx1ZSA9PT0gXCJib29sZWFuXCIpIHtcbiAgICAgICAgZGltZW5zaW9uc1trZXldLmV2YWx1YXRlZCsrO1xuICAgICAgICBpZiAodmFsdWUpIGRpbWVuc2lvbnNba2V5XS5jb3JyZWN0Kys7XG4gICAgICB9XG4gICAgfVxuICAgIGlmIChcbiAgICAgIHR5cGVvZiBwcmVkaWN0aW9uLmxhdGVuY3lNcyA9PT0gXCJudW1iZXJcIiAmJlxuICAgICAgTnVtYmVyLmlzRmluaXRlKHByZWRpY3Rpb24ubGF0ZW5jeU1zKSAmJiBwcmVkaWN0aW9uLmxhdGVuY3lNcyA+PSAwXG4gICAgKSB7XG4gICAgICBsYXRlbmN5VG90YWwgKz0gcHJlZGljdGlvbi5sYXRlbmN5TXM7XG4gICAgICBsYXRlbmN5Q291bnQrKztcbiAgICB9XG4gICAgcHJvbXB0VG9rZW5zICs9IE1hdGgubWF4KDAsIHByZWRpY3Rpb24ucHJvbXB0VG9rZW5zID8/IDApO1xuICAgIGNvbXBsZXRpb25Ub2tlbnMgKz0gTWF0aC5tYXgoMCwgcHJlZGljdGlvbi5jb21wbGV0aW9uVG9rZW5zID8/IDApO1xuICAgIGlmIChcbiAgICAgIHR5cGVvZiBwcmVkaWN0aW9uLmNvc3RVc2QgPT09IFwibnVtYmVyXCIgJiZcbiAgICAgIE51bWJlci5pc0Zpbml0ZShwcmVkaWN0aW9uLmNvc3RVc2QpICYmIHByZWRpY3Rpb24uY29zdFVzZCA+PSAwXG4gICAgKSB7XG4gICAgICBjb3N0VXNkICs9IHByZWRpY3Rpb24uY29zdFVzZDtcbiAgICAgIGNvc3RDb3VudCsrO1xuICAgIH1cbiAgfVxuICByZXR1cm4ge1xuICAgIGNhc2VDb3VudDogY2FzZXMubGVuZ3RoLFxuICAgIGNvbXBsZXRlZENvdW50LFxuICAgIGludGVudENvcnJlY3QsXG4gICAgaW50ZW50QWNjdXJhY3k6IGFjY3VyYWN5KGludGVudENvcnJlY3QsIGNvbXBsZXRlZENvdW50KSxcbiAgICBjbGFyaWZpY2F0aW9uQ29ycmVjdCxcbiAgICBjbGFyaWZpY2F0aW9uQWNjdXJhY3k6IGFjY3VyYWN5KGNsYXJpZmljYXRpb25Db3JyZWN0LCBjb21wbGV0ZWRDb3VudCksXG4gICAgY29uZmlybWF0aW9uQ29ycmVjdCxcbiAgICBjb25maXJtYXRpb25BY2N1cmFjeTogYWNjdXJhY3koY29uZmlybWF0aW9uQ29ycmVjdCwgY29tcGxldGVkQ291bnQpLFxuICAgIG91dGNvbWVDb3JyZWN0LFxuICAgIG91dGNvbWVBY2N1cmFjeTogYWNjdXJhY3kob3V0Y29tZUNvcnJlY3QsIG91dGNvbWVFdmFsdWF0ZWQpLFxuICAgIGRpbWVuc2lvbnM6IE9iamVjdC5mcm9tRW50cmllcyhcbiAgICAgIE9iamVjdC5lbnRyaWVzKGRpbWVuc2lvbnMpLm1hcCgoW2tleSwgdmFsdWVdKSA9PiBbXG4gICAgICAgIGtleSxcbiAgICAgICAgeyAuLi52YWx1ZSwgYWNjdXJhY3k6IGFjY3VyYWN5KHZhbHVlLmNvcnJlY3QsIHZhbHVlLmV2YWx1YXRlZCkgfSxcbiAgICAgIF0pLFxuICAgICksXG4gICAgbWVhbkxhdGVuY3lNczogbGF0ZW5jeUNvdW50ID09PSAwID8gbnVsbCA6IGxhdGVuY3lUb3RhbCAvIGxhdGVuY3lDb3VudCxcbiAgICBwcm9tcHRUb2tlbnMsXG4gICAgY29tcGxldGlvblRva2VucyxcbiAgICBjb3N0VXNkOiBjb3N0Q291bnQgPT09IDAgPyBudWxsIDogY29zdFVzZCxcbiAgfTtcbn1cbiJdLCJuYW1lcyI6W10sIm1hcHBpbmdzIjoiQUFBQSxTQUFTLHlCQUF5QixRQUFRLG1CQUFtQjtBQW1DN0QsTUFBTSxVQUEyQjtFQUMvQjtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBZ0I7RUFDekM7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBb0I7RUFDN0M7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7TUFBaUI7S0FBdUI7RUFDakU7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBc0I7RUFDL0M7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBcUI7RUFDOUM7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBbUI7RUFDNUM7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7TUFBb0I7S0FBc0I7RUFDbkU7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBb0I7RUFDN0M7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBd0I7RUFDakQ7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBNkI7RUFDdEQ7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBaUM7RUFDMUQ7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBaUI7RUFDMUM7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJQUNWLFVBQVU7SUFDVixVQUFVO0lBQ1YsVUFBVTtJQUNWLGFBQWE7SUFDYixhQUFhO0lBQ2Isc0JBQXNCO01BQUM7S0FBMEI7RUFDbkQ7RUFDQTtJQUNFLElBQUk7SUFDSixRQUFRO0lBQ1IsVUFBVTtJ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
// denoCacheMetadata=3306802914261899161,9953363704756075746