import 'package:flutter/foundation.dart';

/// Writes only a stable operation name and exception type to local logs.
/// Provider messages, details, hints, and exception text may contain business
/// data, so this helper deliberately never serializes the exception itself.
void logAdminError({
  required String operation,
  required Object error,
  StackTrace? stackTrace,
}) {
  debugPrint(
    '[AdminError] operation=$operation exception_type=${error.runtimeType}',
  );
  if (stackTrace != null) {
    debugPrintStack(stackTrace: stackTrace, maxFrames: 12);
  }
}
