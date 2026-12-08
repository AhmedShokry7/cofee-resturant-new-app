import 'dart:io';

import 'package:admin_app/core/error/admin_error_log.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('uncaught error diagnostics never serialize exception text', () {
    const sentinel = 'customer@example.com access_token=private-value';
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = originalDebugPrint);

    logAdminError(
      operation: 'FlutterError',
      error: StateError(sentinel),
      stackTrace: StackTrace.current,
    );

    expect(lines.first, contains('operation=FlutterError'));
    expect(lines.first, contains('exception_type=StateError'));
    expect(lines.join('\n'), isNot(contains(sentinel)));
  });

  test('admin error logs keep the operation and exception type only', () {
    const sentinel = 'customer@example.com access_token=private-value';
    final lines = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    addTearDown(() => debugPrint = originalDebugPrint);

    final displayMessage = adminErrorMessage(
      PostgrestException(
        message: sentinel,
        details: 'details=$sentinel',
        hint: 'hint=$sentinel',
        code: 'P0001',
      ),
      fallback: 'Action failed',
    );

    expect(displayMessage, 'Action failed');
    expect(lines, hasLength(1));
    expect(lines.single, contains('operation=map_user_error_message'));
    expect(lines.single, contains('exception_type=PostgrestException'));
    expect(lines.single, isNot(contains(sentinel)));
    expect(lines.single, isNot(contains('details=')));
    expect(lines.single, isNot(contains('hint=')));
  });

  test('all inventoried Admin log sites route through the redaction helper', () {
    const contracts = <String, List<String>>{
      'lib/core/error/admin_error_message.dart': [
        "logAdminError(operation: 'map_user_error_message'",
      ],
      'lib/core/services/admin_avatar_links.dart': [
        "logAdminError(operation: 'sign_customer_avatar_urls'",
      ],
      'lib/features/pos/data/repositories/admin_pos_repository.dart': [
        r"logAdminError(operation: 'pos.$operation'",
      ],
      'lib/features/pos/presentation/manager/pos_cubit.dart': [
        "logAdminError(operation: 'pos.checkout_rejected'",
        "logAdminError(operation: 'pos.checkout'",
      ],
      'lib/features/orders/data/repositories/admin_order_repository.dart': [
        "logAdminError(operation: 'admin.orders.pickup_schedules'",
      ],
      'lib/features/subscriptions_admin/presentation/manager/admin_subscription_cubit.dart':
          ["logAdminError(operation: 'admin.subscriptions.create'"],
    };

    for (final entry in contracts.entries) {
      final source = File(entry.key).readAsStringSync();
      for (final call in entry.value) {
        expect(source, contains(call), reason: entry.key);
      }
      expect(source, isNot(contains(r'${error.message}')), reason: entry.key);
      expect(source, isNot(contains(r'${error.details}')), reason: entry.key);
      expect(source, isNot(contains(r'${error.hint}')), reason: entry.key);
      expect(source, isNot(contains(r': $error')), reason: entry.key);
    }
  });

  test('startup handlers keep raw exception text out of release logs', () {
    final source = File('lib/main.dart').readAsStringSync();

    expect(
      source,
      contains('if (kDebugMode) FlutterError.presentError(details);'),
    );
    expect(
      source,
      contains(
        "_logUncaught('FlutterError', details.exception, details.stack)",
      ),
    );
    expect(
      source,
      contains(
        'logAdminError(operation: label, error: error, stackTrace: stackTrace)',
      ),
    );
    expect(source, isNot(contains('details.exceptionAsString()')));
    expect(source, isNot(contains('error.toString()')));
    expect(source, isNot(contains(r"debugPrint('[$label] $message')")));
  });
}
