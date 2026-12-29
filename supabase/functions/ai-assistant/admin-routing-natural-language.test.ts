import {
  ADMIN_CAPABILITY_REGISTRY,
  relevantAdminTools,
} from "./admin-agent.ts";

function assert(value: unknown, message: string): asserts value {
  if (!value) throw new Error(message);
}

const probes = [
  {
    q: "Rank drinks by units sold over the last two months",
    x: ["get_product_performance"],
  },
  {
    q: "Show raw materials that are running low",
    x: ["search_inventory_materials"],
  },
  {
    q: "Stop selling mocha at the downtown shop for now",
    x: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_availability",
    ],
  },
  {
    q: "Make a ten percent coupon draft called SPRING10 and keep it disabled",
    x: ["list_coupons_for_draft", "prepare_coupon_creation"],
  },
  {
    q: "How are refunds and invoices lining up this quarter",
    x: ["get_financial_reconciliation"],
  },
  {
    q: "Show customers in the rewards program",
    x: ["search_audience_segments"],
  },
  {
    q: "What is the kitchen backlog and average prep time today",
    x: ["get_kitchen_metrics"],
  },
  {
    q: "Compare ratings from one star to five stars",
    x: ["get_review_metrics"],
  },
  {
    q: "Find products with the most poor reviews",
    x: ["get_product_review_performance"],
  },
  { q: "Which branches can I manage", x: ["list_authorized_branches"] },
  { q: "Look up customer named Samira", x: ["search_customers"] },
  { q: "Give me sales totals for last week", x: ["get_order_metrics"] },
  { q: "Show payments that failed yesterday", x: ["get_payment_metrics"] },
  {
    q: "Pause coupon WINTER5",
    x: ["list_coupons_for_draft", "prepare_coupon_activation"],
  },
  {
    q: "Set North branch price of espresso to 20 riyals",
    x: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_product_price",
    ],
  },
  { q: "How much inventory do we have in total", x: ["get_inventory_metrics"] },
  { q: "Find the order from yesterday with number 104", x: ["search_orders"] },
  {
    q: "Create a new category named Iced drinks",
    x: ["prepare_category_creation"],
  },
  {
    q: "Change category to inactive",
    x: ["search_categories", "prepare_category_state"],
  },
  {
    q: "How many people received yesterday notification",
    x: ["get_notification_metrics"],
  },
  { q: "وريني أكتر منتج اتباع الشهر اللي فات", x: ["get_product_performance"] },
  { q: "ابحث عن عميل اسمه سميرة", x: ["search_customers"] },
  { q: "المطبخ متأخر كام طلب النهارده؟", x: ["get_kitchen_metrics"] },
  { q: "فيه كام كوبون اتستخدم؟", x: ["get_coupon_report"] },
  { q: "إجمالي مخزون المواد الخام في الفرع", x: ["get_inventory_metrics"] },
  {
    q: "وقف بيع اللاتيه في فرع الروضة",
    x: [
      "search_catalog",
      "list_managed_product_branches",
      "prepare_branch_availability",
    ],
  },
  { q: "عايز أعرف إجمالي المدفوعات امبارح", x: ["get_payment_metrics"] },
];

Deno.test("natural-language Admin prompts retain expected business tools", () => {
  const tools = [...ADMIN_CAPABILITY_REGISTRY.all()];
  let expected = 0;
  let covered = 0;
  let selectedSchemas = 0;
  const missing: string[] = [];
  for (const probe of probes) {
    const selected = new Set(
      relevantAdminTools(tools, probe.q).map((tool) => tool.name),
    );
    selectedSchemas += selected.size;
    for (const capability of probe.x) {
      expected++;
      if (selected.has(capability)) covered++;
      else missing.push(`${probe.q} -> ${capability}`);
    }
  }
  assert(
    covered === expected,
    `natural-language coverage ${covered}/${expected}: ${missing.join("; ")}`,
  );
  assert(
    selectedSchemas / probes.length < 18.5,
    "schema count exceeded natural prompt budget",
  );
});
