import 'package:new_coffee/core/observability/safe_diagnostics.dart';

/// Emits authentication failures without writing provider messages, credentials,
/// or request details to device logs.
abstract final class AuthDiagnostics {
  static void recordFailure({
    required String operation,
    required Object error,
  }) {
    SafeDiagnostics.recordFailure(operation: 'auth.$operation', error: error);
  }
}
