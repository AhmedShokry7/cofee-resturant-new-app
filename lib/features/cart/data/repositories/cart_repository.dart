import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';

/// How much one cart may hold.
///
/// These are server rules, not UI choices: `orders.add_to_cart` and the atomic
/// checkout both reject a quantity above 99 (`supabase/migrations/058`), and a
/// device slot that kept more lines than it could store used to show lines that
/// vanished on the next restart. The cubit, the mapper and the reader all read
/// the numbers here so no copy can drift.
abstract final class CartLimits {
  static const int maxQuantity = 99;
  static const int maxLines = 50;
}

/// Contract for the server-side cart.
///
/// Screens and cubits depend only on this interface, so the data source can be
/// swapped without touching widget code. [SupabaseCartRepository] is the
/// production implementation; [LocalCartRepository] is the offline stand-in
/// used when no backend is configured and by widget tests.
///
/// A server cart is always read with a revision and every write requires that
/// revision plus an idempotency key. Ownership is resolved through
/// `auth.uid()`; the client never supplies a user or cart id.
abstract class CartRepository {
  Future<CartSnapshot?> fetchSnapshot({required String branchId});

  /// Atomically replaces a cart only if [expectedRevision] is still current.
  /// Repeating [operationId] with the same request is idempotent.
  Future<CartSnapshot> replaceSnapshot({
    required String branchId,
    required int expectedRevision,
    required String operationId,
    required List<CartLine> lines,
  });
}
