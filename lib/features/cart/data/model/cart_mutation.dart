import 'package:new_coffee/features/cart/data/model/cart_line.dart';

/// A local intent relative to one cart line. Positive/negative deltas let a
/// stale device preserve independent changes made after its last server read.
class CartLineDelta {
  const CartLineDelta({required this.line, required this.quantityDelta});

  final CartLine line;
  final int quantityDelta;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'line': line.toServerPayload(),
    'quantity_delta': quantityDelta,
  };

  factory CartLineDelta.fromJson(Map<String, dynamic> json) {
    final raw = Map<String, dynamic>.from(json['line'] as Map);
    return CartLineDelta(
      line: CartLine(
        productId: raw['product_id']?.toString() ?? '',
        quantity: (raw['quantity'] as num?)?.toInt() ?? 1,
        note: raw['note']?.toString() ?? '',
        optionValueIds: canonicalOptionIds(
          (raw['option_value_ids'] as List? ?? const []).map(
            (value) => value.toString(),
          ),
        ),
        bundleId: raw['bundle_id']?.toString(),
      ),
      quantityDelta: (json['quantity_delta'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One durable, ordered, idempotent local cart operation.
class CartMutation {
  const CartMutation({
    required this.id,
    required this.branchId,
    required this.changes,
    this.expectedRevision,
    this.requestLines,
  });

  final String id;
  final String branchId;
  final List<CartLineDelta> changes;

  /// Only after a definitive server rejection. The undo must never have
  /// been sent, and must reverse every component of the rejected addition.
  bool isUndoneBundleAddition(CartMutation undo, String bundleId) {
    if (branchId != undo.branchId ||
        undo.expectedRevision != null ||
        undo.requestLines != null ||
        changes.isEmpty ||
        changes.length != undo.changes.length) {
      return false;
    }
    final amounts = <String, int>{};
    for (final change in changes) {
      if (change.line.bundleId != bundleId ||
          change.quantityDelta <= 0 ||
          amounts.containsKey(change.line.identity)) {
        return false;
      }
      amounts[change.line.identity] = change.quantityDelta;
    }
    return undo.changes.every(
      (change) => amounts.remove(change.line.identity) == -change.quantityDelta,
    );
  }

  final int? expectedRevision;

  /// Exact request pinned before sending. Unknown network outcomes must retry
  /// these identical bytes with the same operation id for safe idempotency.
  final List<CartLine>? requestLines;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'branch_id': branchId,
    'changes': changes.map((change) => change.toJson()).toList(),
    if (expectedRevision != null) 'expected_revision': expectedRevision,
    if (requestLines != null)
      'request_lines': requestLines!
          .map((line) => line.toServerPayload())
          .toList(),
  };

  factory CartMutation.fromJson(Map<String, dynamic> json) => CartMutation(
    id: json['id']?.toString() ?? '',
    branchId: json['branch_id']?.toString() ?? '',
    expectedRevision: (json['expected_revision'] as num?)?.toInt(),
    requestLines: json['request_lines'] is List
        ? [
            for (final raw in json['request_lines'] as List)
              if (raw is Map)
                CartLineDelta.fromJson({
                  'line': Map<String, dynamic>.from(raw),
                  'quantity_delta': 0,
                }).line,
          ]
        : null,
    changes: [
      for (final raw in json['changes'] as List? ?? const [])
        if (raw is Map) CartLineDelta.fromJson(Map<String, dynamic>.from(raw)),
    ],
  );
}

/// Builds a compact semantic change from the previous and next device carts.
/// This is also used for explicit clear/remove/quantity operations: a negative
/// delta removes only the quantity observed by that device, preserving later
/// independent additions made elsewhere.
List<CartLineDelta> cartDeltasBetween(
  List<CartLine> before,
  List<CartLine> after,
) {
  final oldByIdentity = <String, CartLine>{
    for (final line in before) line.identity: line,
  };
  final newByIdentity = <String, CartLine>{
    for (final line in after) line.identity: line,
  };
  final identities = <String>{...oldByIdentity.keys, ...newByIdentity.keys};
  final deltas = <CartLineDelta>[];
  for (final identity in identities) {
    final oldLine = oldByIdentity[identity];
    final newLine = newByIdentity[identity];
    final delta = (newLine?.quantity ?? 0) - (oldLine?.quantity ?? 0);
    if (delta == 0) continue;
    deltas.add(CartLineDelta(line: newLine ?? oldLine!, quantityDelta: delta));
  }
  return List<CartLineDelta>.unmodifiable(deltas);
}

/// Rebases pending customer intent over a newer server cart without replacing
/// unrelated lines or discarding concurrent quantities.
List<CartLine> applyCartDeltas(
  List<CartLine> serverLines,
  List<CartLineDelta> changes,
) {
  final byIdentity = <String, CartLine>{
    for (final line in serverLines) line.identity: line,
  };
  for (final change in changes) {
    final identity = change.line.identity;
    final current = byIdentity[identity];
    final quantity = ((current?.quantity ?? 0) + change.quantityDelta).clamp(
      0,
      99,
    );
    if (quantity == 0) {
      byIdentity.remove(identity);
    } else {
      byIdentity[identity] = CartLine(
        productId: change.line.productId,
        quantity: quantity,
        note: change.line.note,
        optionValueIds: change.line.optionValueIds,
        bundleId: change.line.bundleId,
        unitPrice: current?.unitPrice,
      );
    }
  }
  return List<CartLine>.unmodifiable(byIdentity.values);
}
