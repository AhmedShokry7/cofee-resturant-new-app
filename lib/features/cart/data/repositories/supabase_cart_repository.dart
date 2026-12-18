import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/shared/utils/rate_limit_client.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The signed-in customer's revision-aware cart. Ownership is always resolved
/// server-side, and every mutation carries its expected revision and operation
/// id.
class SupabaseCartRepository implements CartRepository {
  SupabaseCartRepository({
    SupabaseClient? client,
    Future<dynamic> Function(String name, Map<String, dynamic> params)? rpc,
  }) : _clientOverride = client,
       _rpcOverride = rpc;

  final SupabaseClient? _clientOverride;
  final Future<dynamic> Function(String name, Map<String, dynamic> params)?
  _rpcOverride;

  bool get _signedIn => _client.auth.currentSession != null;

  SupabaseClient get _client {
    final override = _clientOverride;
    if (override != null) return override;
    if (SupabaseService.isReady) return SupabaseService.client;
    throw StateError('The cart needs a configured Supabase backend.');
  }

  @override
  Future<CartSnapshot?> fetchSnapshot({required String branchId}) async {
    final branch = branchId.trim();
    if (branch.isEmpty || _client.auth.currentSession == null) return null;
    final response = await _rpc('get_my_cart_snapshot', <String, dynamic>{
      'p_branch_id': branch,
    });
    if (response is! List || response.isEmpty || response.first is! Map) {
      return null;
    }
    return _snapshotFromRow(Db.asMap(response.first));
  }

  @override
  Future<CartSnapshot> replaceSnapshot({
    required String branchId,
    required int expectedRevision,
    required String operationId,
    required List<CartLine> lines,
  }) async {
    final branch = branchId.trim();
    if (branch.isEmpty || !_signedIn) {
      throw StateError('A signed-in customer and branch are required.');
    }
    final allowed = await RateLimitClient().check('replace_cart');
    if (!allowed) {
      throw StateError('replace_cart rate limit exceeded. Try again later.');
    }
    try {
      final response = await _rpc('replace_cart_versioned', <String, dynamic>{
        'p_branch_id': branch,
        'p_lines': [for (final line in lines) line.toServerPayload()],
        'p_expected_revision': expectedRevision,
        'p_operation_id': operationId,
      });
      if (response is! List || response.isEmpty || response.first is! Map) {
        throw StateError('replace_cart_versioned returned no cart.');
      }
      return _snapshotFromRow(Db.asMap(response.first));
    } on PostgrestException catch (error) {
      if ((error.code == 'PT409' || error.code == '40001') &&
          (error.message.contains('cart_revision_conflict') ||
              error.details?.toString().contains('cart_revision_conflict') ==
                  true)) {
        final actual = int.tryParse(
          RegExp(r'actual_revision=(\d+)')
                  .firstMatch('${error.message} ${error.details}')
                  ?.group(1) ??
              '',
        );
        throw CartRevisionConflict(
          expectedRevision,
          actual ?? expectedRevision + 1,
        );
      }
      rethrow;
    }
  }

  CartSnapshot _snapshotFromRow(Map<String, dynamic> row) {
    final rawLines = row['lines'];
    final lines = <CartLine>[];
    if (rawLines is List) {
      for (final raw in rawLines) {
        if (raw is! Map) continue;
        final line = Map<String, dynamic>.from(raw);
        lines.add(
          CartLine(
            productId: Db.text(line['product_id']),
            quantity: Db.asInt(line['quantity'], fallback: 1),
            note: Db.text(line['note']),
            optionValueIds: canonicalOptionIds(
              (line['option_value_ids'] as List? ?? const []).map(
                (value) => value.toString(),
              ),
            ),
            unitPrice: Db.asDoubleOrNull(line['unit_price']),
            bundleId: Db.text(line['bundle_id']).trim().isEmpty
                ? null
                : Db.text(line['bundle_id']).trim(),
          ),
        );
      }
    }
    final rawCartId = Db.text(row['cart_id']);
    final cartId = rawCartId.isEmpty ? null : rawCartId;
    final revision = int.tryParse(row['revision'].toString());
    if (revision == null || revision < 0) {
      throw StateError('Invalid cart snapshot revision.');
    }
    return CartSnapshot(
      cartId: cartId,
      revision: revision,
      lines: List<CartLine>.unmodifiable(lines),
    );
  }

  Future<dynamic> _rpc(String name, Map<String, dynamic> params) {
    final override = _rpcOverride;
    return override == null
        ? _client.rpc(name, params: params)
        : override(name, params);
  }
}
