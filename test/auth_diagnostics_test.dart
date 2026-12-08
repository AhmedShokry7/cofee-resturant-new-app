import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/observability/safe_diagnostics.dart';
import 'package:new_coffee/features/auth/data/model/auth_diagnostics.dart';
import 'package:new_coffee/features/auth/data/model/auth_exception.dart';

void main() {
  test('authentication logs omit provider messages and raw exception text', () {
    final previousDebugPrint = debugPrint;
    final messages = <String>[];
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };

    try {
      AuthDiagnostics.recordFailure(
        operation: 'email_auth',
        error: const AuthException('sensitive@example.com otp=123456'),
      );
      SafeDiagnostics.recordFailure(
        operation: 'google_credential_cleanup',
        error: StateError(
          'account=private@example.com refresh_token=private-token',
        ),
      );
    } finally {
      debugPrint = previousDebugPrint;
    }

    final output = messages.join('\n');
    expect(output, contains('auth.email_auth failed (AuthException)'));
    expect(output, contains('google_credential_cleanup failed (StateError)'));
    expect(output, isNot(contains('sensitive@example.com')));
    expect(output, isNot(contains('private@example.com')));
    expect(output, isNot(contains('123456')));
    expect(output, isNot(contains('private-token')));
  });
}
