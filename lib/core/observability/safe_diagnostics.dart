import 'package:flutter/foundation.dart';

/// Writes an operational failure label without emitting its message or data.
abstract final class SafeDiagnostics {
  static void recordFailure({
    required String operation,
    required Object error,
  }) {
    debugPrint('[Failure] $operation failed (${error.runtimeType}).');
  }

  /// Records only allow-listed database messages. PostgREST/Dart exceptions do
  /// not expose the gateway HTTP status or response request id, so those are
  /// explicitly marked unavailable rather than inferred or logged from a
  /// request body.
  static void recordBackendRpcFailure({
    required String rpcName,
    required int? httpStatus,
    required String? sqlState,
    required String message,
    required String? requestId,
  }) {
    const safeMessages = <String>{
      'verified phone required',
      'cart_revision_conflict',
      'checkout_quote_mismatch',
      'checkout cart not found',
      'checkout cart is empty',
      'rate_limit_exceeded',
      'checkout inventory unavailable',
      'delivery address not available for checkout',
    };
    final normalized = message.trim().toLowerCase();
    final safeMessage = safeMessages.contains(normalized)
        ? normalized
        : 'redacted';
    final safeRpcName = RegExp(r'^[a-z][a-z0-9_]{0,62}$').hasMatch(rpcName)
        ? rpcName
        : 'unknown';
    final safeSqlState =
        sqlState != null && RegExp(r'^[0-9A-Z]{5}$').hasMatch(sqlState)
        ? sqlState
        : 'unavailable';
    final safeRequestId =
        requestId != null && RegExp(r'^[a-zA-Z0-9-]{8,64}$').hasMatch(requestId)
        ? requestId
        : 'unavailable';
    final safeStatus =
        httpStatus != null && httpStatus >= 100 && httpStatus <= 599
        ? httpStatus.toString()
        : 'unavailable';
    debugPrint(
      '[BackendRPC] rpc=$safeRpcName http_status=$safeStatus '
      'sqlstate=$safeSqlState message="$safeMessage" '
      'request_id=$safeRequestId',
    );
  }
}
