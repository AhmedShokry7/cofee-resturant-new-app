import 'package:new_coffee/features/cart/data/model/cart_line.dart';

/// A single server-authoritative view of one branch cart.
///
/// [revision] is incremented by the database for every successful cart change.
/// It is a concurrency token, not a timestamp or a client supplied identity.
class CartSnapshot {
  const CartSnapshot({
    required this.cartId,
    required this.revision,
    required this.lines,
  });

  /// Null only when the customer has not created a cart on this branch yet.
  final String? cartId;
  final int revision;
  final List<CartLine> lines;
}

/// The server rejected a stale expected revision without applying the write.
class CartRevisionConflict implements Exception {
  const CartRevisionConflict(this.expected, this.actual);

  final int expected;
  final int actual;

  @override
  String toString() =>
      'Cart changed on another device (expected $expected, current $actual).';
}
