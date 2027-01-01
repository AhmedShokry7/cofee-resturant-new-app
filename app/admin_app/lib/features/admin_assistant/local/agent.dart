import 'dart:convert';

enum LocalDecisionKind { call, answer, clarify }

enum LocalToolName {
  orders,
  sales,
  payments,
  inventory,
  inventoryMovements,
  products,
  coupons,
  dining,
  catalogPreview,
}

class LocalToolCall {
  const LocalToolCall(this.tool, {this.period});

  final LocalToolName tool;
  final String? period;
  String get fingerprint => '${tool.wireName}:${period ?? 'default'}';

  Map<String, Object?> toJson() => {
    'action': 'call',
    'tool': tool.wireName,
    if (period != null) 'period': period,
  };
}

class LocalToolResult {
  const LocalToolResult({
    required this.context,
    required this.fallbackAnswer,
    this.deterministicFinal = false,
  });

  final String context;
  final String fallbackAnswer;
  final bool deterministicFinal;
}

class LocalDecision {
  const LocalDecision.call(this.call)
    : kind = LocalDecisionKind.call,
      text = '';
  const LocalDecision.answer(this.text)
    : kind = LocalDecisionKind.answer,
      call = null;
  const LocalDecision.clarify(this.text)
    : kind = LocalDecisionKind.clarify,
      call = null;

  final LocalDecisionKind kind;
  final LocalToolCall? call;
  final String text;
}

extension LocalToolNameWire on LocalToolName {
  String get wireName => switch (this) {
    LocalToolName.orders => 'orders',
    LocalToolName.sales => 'sales',
    LocalToolName.payments => 'payments',
    LocalToolName.inventory => 'inventory',
    LocalToolName.inventoryMovements => 'inventory_movements',
    LocalToolName.products => 'products',
    LocalToolName.coupons => 'coupons',
    LocalToolName.dining => 'dining',
    LocalToolName.catalogPreview => 'catalog_preview',
  };

  bool get acceptsPeriod => switch (this) {
    LocalToolName.orders ||
    LocalToolName.payments ||
    LocalToolName.inventoryMovements => true,
    _ => false,
  };
}

const localToolDescriptions = <String>[
  'orders: read authorized order totals/statuses',
  'sales: read authorized dashboard sales',
  'payments: read authorized payment aggregates',
  'inventory: read authorized stock totals',
  'inventory_movements: read authorized stock movement totals',
  'products: search the authorized product catalog',
  'coupons: read authorized coupon totals',
  'dining: read authorized table/reservation totals',
  'catalog_preview: prepare an existing confirmation-gated product, category or coupon preview; never commit',
];

String localToolQuery(LocalToolCall call) {
  final period = switch (call.period) {
    'today' => 'today',
    'yesterday' => 'yesterday',
    'week' => 'last 7 days',
    'previous_week' => 'previous week',
    'month' => 'this month',
    'previous_month' => 'previous month',
    'last_30_days' => 'last 30 days',
    _ => '',
  };
  return switch (call.tool) {
    LocalToolName.orders => 'order metrics $period',
    LocalToolName.sales => 'sales $period',
    LocalToolName.payments => 'payment metrics $period',
    LocalToolName.inventory => 'inventory stock',
    LocalToolName.inventoryMovements => 'inventory movements $period',
    LocalToolName.products => 'product catalog',
    LocalToolName.coupons => 'coupon report',
    LocalToolName.dining => 'dining summary',
    LocalToolName.catalogPreview => 'catalog preview',
  }.trim();
}

const localPeriods = <String>{
  'today',
  'yesterday',
  'week',
  'previous_week',
  'month',
  'previous_month',
  'last_30_days',
};

LocalDecision parseLocalDecision(String raw) {
  final value = jsonDecode(raw);
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Invalid local decision shape');
  }
  final action = value['action'];
  final wireTool = value['tool'];
  if (action == 'call') {
    if (wireTool is! String) {
      throw const FormatException('Invalid local call shape');
    }
    final expectedKeys = value.containsKey('period')
        ? const {'action', 'tool', 'period'}
        : const {'action', 'tool'};
    if (value.keys.toSet().difference(expectedKeys).isNotEmpty ||
        value.keys.length != expectedKeys.length) {
      throw const FormatException('Invalid local call shape');
    }
    final matches = LocalToolName.values.where(
      (candidate) => candidate.wireName == wireTool,
    );
    if (matches.length != 1) {
      throw const FormatException('Unknown local tool');
    }
    final selected = matches.single;
    final period = value['period'];
    final validPeriod =
        period is String &&
        (selected == LocalToolName.inventoryMovements
            ? const {'today', 'week', 'month'}.contains(period)
            : localPeriods.contains(period));
    if (value.containsKey('period') &&
        (!selected.acceptsPeriod || !validPeriod)) {
      throw const FormatException('Invalid tool arguments');
    }
    return LocalDecision.call(
      LocalToolCall(selected, period: period as String?),
    );
  }

  final text = value['text'];
  if (action is! String ||
      value.keys.toSet().difference(const {'action', 'text'}).isNotEmpty ||
      value.keys.length != 2 ||
      text is! String ||
      text.length > 240) {
    throw const FormatException('Invalid local decision fields');
  }
  if (action == 'answer') return LocalDecision.answer(text.trim());
  if (action == 'clarify') return LocalDecision.clarify(text.trim());
  throw const FormatException('Unknown local decision');
}

String localDecisionGrammar([List<LocalToolCall>? allowedCalls]) {
  if (allowedCalls != null) {
    if (allowedCalls.isEmpty) {
      throw ArgumentError.value(allowedCalls, 'allowedCalls');
    }
    final choices = allowedCalls
        .map((call) => jsonEncode(jsonEncode(call.toJson())))
        .toSet()
        .join(' | ');
    return 'root ::= $choices';
  }
  const periods = [
    'today',
    'yesterday',
    'week',
    'previous_week',
    'month',
    'previous_month',
    'last_30_days',
  ];
  // Tool arguments below are a closed enum. Previous periods are explicit
  // calendar windows and remain available for separate validated reads.
  const movementPeriods = ['today', 'week', 'month'];
  const periodTools = ['orders', 'payments'];
  const noArgumentTools = [
    'sales',
    'inventory',
    'products',
    'coupons',
    'dining',
    'catalog_preview',
  ];
  return '''
root ::= call | answer | clarify
call ::= periodCall | movementCall | noArgumentCall
periodCall ::= "{\\"action\\":\\"call\\",\\"tool\\":" periodTool ",\\"period\\":\\"" period "\\"}"
movementCall ::= "{\\"action\\":\\"call\\",\\"tool\\":\\"inventory_movements\\"}" | "{\\"action\\":\\"call\\",\\"tool\\":\\"inventory_movements\\",\\"period\\":\\"" movementPeriod "\\"}"
noArgumentCall ::= "{\\"action\\":\\"call\\",\\"tool\\":" noArgumentTool "}"
answer ::= "{\\"action\\":\\"answer\\",\\"text\\":" string "}"
clarify ::= "{\\"action\\":\\"clarify\\",\\"text\\":" string "}"
periodTool ::= ${periodTools.map((tool) => '"\\"$tool\\""').join(' | ')}
noArgumentTool ::= ${noArgumentTools.map((tool) => '"\\"$tool\\""').join(' | ')}
period ::= ${periods.map((period) => '"$period"').join(' | ')}
movementPeriod ::= ${movementPeriods.map((period) => '"$period"').join(' | ')}
string ::= "\\"" chars "\\""
chars ::= ( [^\\"\\\\\\u0000-\\u001F] | "\\\\" ( [\\"\\\\/bfnrt] | "u" [0-9a-fA-F] [0-9a-fA-F] [0-9a-fA-F] [0-9a-fA-F] ) )*
''';
}

String localAnswerGrammar() => '''
root ::= answer | clarify
answer ::= "{\\"action\\":\\"answer\\",\\"text\\":" string "}"
clarify ::= "{\\"action\\":\\"clarify\\",\\"text\\":" string "}"
string ::= "\\"" chars "\\""
chars ::= ( [^\\"\\\\\\u0000-\\u001F] | "\\\\" ( [\\"\\\\/bfnrt] | "u" [0-9a-fA-F] [0-9a-fA-F] [0-9a-fA-F] [0-9a-fA-F] ) )*
''';
