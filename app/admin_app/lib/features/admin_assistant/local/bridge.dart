import '../data/admin_assistant_offline_responder.dart';
import '../data/admin_assistant_catalog_action_router.dart';
import 'agent.dart';
import 'native.dart';

/// The model can select a read, never supply a record ID, RPC name or argument.
/// Independently parse the original turn before dispatching the existing adapter.
bool permitsRead(Intent tool, String query) {
  final kind = AdminAssistantOfflineResponder.understand(query).liveDataKind;
  return switch (tool) {
    Intent.orders => kind == 'orders' || kind == 'order_metrics',
    Intent.inventory => kind == 'inventory' || kind == 'inventory_movements',
    Intent.payments => kind == 'payment_metrics',
    Intent.products => const {
      'product_catalog',
      'product_details',
      'top_products',
    }.contains(kind),
    Intent.customers =>
      kind.startsWith('customer_') || kind == 'customer_lookup',
    Intent.sales => kind == 'sales',
    _ => false,
  };
}

/// A second application-side intent check gates model tool selection. The
/// model still chooses among the bounded tools; this check prevents an
/// unrelated or injected turn from opening a different business data path.
bool permitsLocalCall(LocalToolCall call, String query) {
  final text = _normalize(query);
  bool mentions(List<String> terms) =>
      terms.any((term) => text.contains(_normalize(term)));
  final asksForWrite = mentions([
    'create',
    'create product',
    'add product',
    'create category',
    'add category',
    'create coupon',
    'add coupon',
    'make the coupon active',
    'make coupon active',
    'add a',
    'update',
    'change',
    'set the',
    'delete',
    'remove',
    'cancel',
    'refund',
    'approve',
    'activate',
    'deactivate',
    'انشئ',
    'أنشئ',
    'اضف',
    'أضف',
    'عدل',
    'عدّل',
    'غير',
    'غيّر',
    'احذف',
    'حذف',
    'الغاء',
    'إلغاء',
    'استرداد',
    'اعتمد',
    'تفعيل',
    'ايقاف',
    'إيقاف',
    'حدث',
    'تحديث',
  ]);
  if (asksForWrite &&
      (call.tool != LocalToolName.catalogPreview ||
          AdminAssistantCatalogActionParser.parse(query) == null)) {
    return false;
  }
  final salesNeedsServerWindowOrCalculation = mentions([
    'today',
    'yesterday',
    'this week',
    'last 7 days',
    'previous week',
    'this month',
    'هذا الشهر',
    'previous month',
    'last 30 days',
    'compare',
    'versus',
    'difference',
    'percentage',
    'percent',
    'change by',
    'قارن',
    'مقارنة',
    'الفرق',
    'النسبة',
    'اليوم',
    'امبارح',
    'أمس',
    'الأسبوع',
    'الشهر',
    'كم زاد',
    'كم نقص',
  ]);
  final movementRequest = mentions([
    'movement',
    'movements',
    'stock movement',
    'حركة المخزون',
    'حركات المخزون',
  ]);
  final recognized = switch (call.tool) {
    LocalToolName.orders => mentions([
      'order',
      'orders',
      'order metrics',
      'طلبات',
      'الطلبات',
      'حالة الطلب',
      'عدد الطلبات',
      'كم طلب',
    ]),
    LocalToolName.sales =>
      !salesNeedsServerWindowOrCalculation &&
          mentions(['sales', 'revenue', 'مبيعات', 'ايراد', 'دخل']),
    LocalToolName.payments => mentions([
      'payment',
      'payments',
      'payment metrics',
      'مدفوعات',
      'دفع',
    ]),
    LocalToolName.inventory =>
      !movementRequest &&
          mentions(['inventory', 'stock', 'مخزون', 'المواد', 'المخزون']),
    LocalToolName.inventoryMovements => movementRequest,
    LocalToolName.products => mentions([
      'product',
      'products',
      'catalog',
      'منتج',
      'المنتجات',
      'كتالوج',
    ]),
    LocalToolName.coupons => mentions([
      'coupon',
      'coupons',
      'discount',
      'كوبون',
      'خصم',
      'قسيمة',
      'القسائم',
      'قسائم',
    ]),
    LocalToolName.dining => mentions([
      'dining',
      'table',
      'reservation',
      'طاولة',
      'طاولات',
      'الصالة',
      'حجز',
      'حجوزات',
    ]),
    LocalToolName.catalogPreview =>
      AdminAssistantCatalogActionParser.parse(query) != null,
  };
  if (!recognized) return false;
  if (!call.tool.acceptsPeriod) return call.period == null;
  if (RegExp(
    r'\b(?:\d{4}[-/]\d{1,2}[-/]\d{1,2}|\d{1,2}[-/]\d{1,2}[-/]\d{4})\b|\b(?:jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\s+\d{1,2}\b',
    caseSensitive: false,
  ).hasMatch(query)) {
    return false;
  }
  final previousWeek = mentions([
    'previous week',
    'prior week',
    'last week',
    'الأسبوع السابق',
    'الاسبوع السابق',
    'الأسبوع اللي فات',
    'الاسبوع اللي فات',
  ]);
  final previousMonth = mentions([
    'previous month',
    'prior month',
    'last month',
    'الشهر السابق',
    'الشهر اللي فات',
  ]);
  final currentMonth = mentions([
    'this month',
    'هذا الشهر',
    'هالشهر',
    'month to date',
    'monthly',
    'الشهر الحالي',
    'للشهر الحالي',
    'الشهر ده',
    'شهري',
  ]);
  final currentWeek = mentions([
    'last 7 days',
    'past 7 days',
    'this week',
    'هذا الأسبوع',
    'هذا الاسبوع',
    'weekly',
    'الاسبوع الحالي',
    'الأسبوع الحالي',
    'للأسبوع الحالي',
  ]);
  final periods = <String>{
    if (mentions(['today', 'اليوم', 'لليوم', 'النهارده', 'النهاردة'])) 'today',
    if (mentions(['yesterday', 'امس', 'أمس', 'امبارح'])) 'yesterday',
    if (previousWeek) 'previous_week',
    if (currentWeek ||
        (!previousWeek && mentions(['week', 'weekly', 'اسبوع', 'أسبوع'])))
      'week',
    if (previousMonth) 'previous_month',
    if (currentMonth ||
        (!previousMonth && mentions(['month', 'monthly', 'الشهر', 'شهري'])))
      'month',
    if (mentions(['last 30 days', '30 days', 'آخر 30 يوم', 'اخر 30 يوم']))
      'last_30_days',
  };
  if (periods.isEmpty) return call.period == null;
  return call.period != null && periods.contains(call.period);
}

List<LocalToolCall> relevantLocalCalls(String query) {
  final calls = <LocalToolCall>[];
  for (final tool in LocalToolName.values) {
    if (!tool.acceptsPeriod) {
      final call = LocalToolCall(tool);
      if (permitsLocalCall(call, query)) calls.add(call);
      continue;
    }
    final periods = switch (tool) {
      LocalToolName.inventoryMovements => const ['today', 'week', 'month'],
      _ => localPeriods.toList(growable: false),
    };
    final matching = periods
        .map((period) => LocalToolCall(tool, period: period))
        .where((call) => permitsLocalCall(call, query))
        .toList(growable: false);
    if (matching.isNotEmpty) {
      calls.addAll(matching);
    } else {
      final defaultCall = LocalToolCall(tool);
      if (permitsLocalCall(defaultCall, query)) calls.add(defaultCall);
    }
  }
  return List<LocalToolCall>.unmodifiable(_scopeMixedPeriods(calls, query));
}

/// When a user names two period-aware datasets, bind each explicit period to
/// the closest dataset mention. This prevents an accidental Cartesian product
/// while preserving calls such as “orders today and payments yesterday”.
List<LocalToolCall> _scopeMixedPeriods(
  List<LocalToolCall> calls,
  String query,
) {
  final hasOrders = calls.any((call) => call.tool == LocalToolName.orders);
  final hasPayments = calls.any((call) => call.tool == LocalToolName.payments);
  final namedPeriods = calls
      .where(
        (call) =>
            (call.tool == LocalToolName.orders ||
                call.tool == LocalToolName.payments) &&
            call.period != null,
      )
      .map((call) => call.period!)
      .toSet();
  if (!hasOrders || !hasPayments || namedPeriods.length < 2) return calls;

  final text = _normalize(query);
  int firstIndex(List<String> aliases) {
    var result = -1;
    for (final alias in aliases) {
      final index = text.indexOf(_normalize(alias));
      if (index >= 0 && (result < 0 || index < result)) result = index;
    }
    return result;
  }

  final orderIndex = firstIndex([
    'order',
    'orders',
    'طلبات',
    'الطلبات',
    'عدد الطلبات',
    'كم طلب',
  ]);
  final paymentIndex = firstIndex([
    'payment',
    'payments',
    'transaction',
    'transactions',
    'مدفوعات',
    'دفع',
  ]);
  if (orderIndex < 0 || paymentIndex < 0) return const [];

  final aliasesByPeriod = <String, List<String>>{
    'today': ['today', 'اليوم', 'لليوم', 'النهارده', 'النهاردة'],
    'yesterday': ['yesterday', 'امس', 'أمس', 'امبارح'],
    'week': ['this week', 'weekly', 'هذا الأسبوع', 'هذا الاسبوع'],
    'previous_week': [
      'previous week',
      'prior week',
      'last week',
      'الأسبوع السابق',
      'الاسبوع السابق',
      'الأسبوع اللي فات',
      'الاسبوع اللي فات',
    ],
    'month': [
      'this month',
      'monthly',
      'month to date',
      'هذا الشهر',
      'هالشهر',
      'الشهر الحالي',
      'للشهر الحالي',
      'الشهر ده',
    ],
    'previous_month': [
      'previous month',
      'prior month',
      'last month',
      'الشهر السابق',
      'الشهر اللي فات',
    ],
    'last_30_days': ['last 30 days', '30 days', 'آخر 30 يوم', 'اخر 30 يوم'],
  };
  final allowedToolByPeriod = <String, LocalToolName>{};
  for (final period in namedPeriods) {
    final aliases = aliasesByPeriod[period];
    if (aliases == null) continue;
    final position = firstIndex(aliases);
    if (position < 0) continue;
    final orderDistance = (position - orderIndex).abs();
    final paymentDistance = (position - paymentIndex).abs();
    if (orderDistance == paymentDistance) return const [];
    allowedToolByPeriod[period] = orderDistance < paymentDistance
        ? LocalToolName.orders
        : LocalToolName.payments;
  }
  if (allowedToolByPeriod.length != namedPeriods.length) return const [];
  // If every period is nearer to the same dataset, the phrasing likely scopes
  // all periods across both datasets (for example, a side-by-side comparison).
  // Keep those calls intact instead of silently dropping a dataset.
  if (allowedToolByPeriod.values.toSet().length < 2) return calls;
  return calls
      .where((call) {
        if (call.tool != LocalToolName.orders &&
            call.tool != LocalToolName.payments) {
          return true;
        }
        return call.period != null &&
            allowedToolByPeriod[call.period] == call.tool;
      })
      .toList(growable: false);
}

String _normalize(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
