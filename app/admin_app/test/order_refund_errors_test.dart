import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/orders/presentation/order_refund_errors.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  test('reads refund error codes from Supabase non-2xx exceptions', () {
    const error = FunctionsHttpException(
      status: 409,
      details: <String, dynamic>{'error': 'refund_method_mismatch'},
    );

    expect(orderRefundErrorMessage(error), S.orderRefundMethodMismatch);
  });

  test('reads refund error codes from raw JSON exception details', () {
    const error = FunctionsHttpException(
      status: 409,
      details: '{"error":"refund_confirmation_pending"}',
    );

    expect(orderRefundErrorMessage(error), S.orderRefundPending);
  });

  test('keeps handling local refund error codes', () {
    expect(
      orderRefundErrorMessage(StateError('order_refund:refund_setup_failed')),
      S.orderRefundSetupFailed,
    );
  });
}
