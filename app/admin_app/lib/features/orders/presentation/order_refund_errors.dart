import 'dart:convert';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns the safe refund stage codes returned by the Edge Function into a
/// useful next step. Raw database/provider errors stay in server logs.
String orderRefundErrorMessage(Object error) {
  final code = _refundErrorCode(error);
  if (code == null) {
    return adminErrorMessage(error, fallback: S.orderRefundFailed);
  }
  return switch (code) {
    'refund_setup_failed' => S.orderRefundSetupFailed,
    'refund_not_eligible' => S.orderRefundNotEligible,
    'counter_refund_record_failed' => S.orderCounterRefundFailed,
    'refund_reservation_failed' => S.orderRefundReservationFailed,
    'provider_refund_record_failed' => S.orderProviderRefundRecordFailed,
    'refund_recorded_cancel_failed' => S.orderRefundRecordedCancelFailed,
    'refund_confirmation_pending' => S.orderRefundPending,
    'invalid_partial_refund' => S.orderPartialRefundInvalid,
    'unsupported_currency' => S.orderPartialRefundInvalid,
    'refund_not_pending' => S.orderRefundReservationFailed,
    'refund_or_cancellation_failed' => S.orderRefundServiceNotUpdated,
    'refund_method_mismatch' => S.orderRefundMethodMismatch,
    'unauthorized' => S.errorSignInRequired,
    _ => S.orderRefundFailed,
  };
}

String? _refundErrorCode(Object error) {
  if (error is StateError) {
    const prefix = 'order_refund:';
    final message = error.message.toString();
    return message.startsWith(prefix) ? message.substring(prefix.length) : null;
  }
  if (error is! FunctionException) return null;

  final details = error.details;
  if (details is Map) return details['error']?.toString();
  if (details is String) {
    try {
      final decoded = jsonDecode(details);
      if (decoded is Map) return decoded['error']?.toString();
    } on FormatException {
      return error.status == 401 ? 'unauthorized' : null;
    }
  }
  return error.status == 401 ? 'unauthorized' : null;
}
