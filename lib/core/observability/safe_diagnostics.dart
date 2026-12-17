import 'package:flutter/foundation.dart';

/// Writes an operational failure label without emitting its message or data.
abstract final class SafeDiagnostics {
  static void recordFailure({
    required String operation,
    required Object error,
  }) {
    debugPrint('[Failure] $operation failed (${error.runtimeType}).');
  }
}
