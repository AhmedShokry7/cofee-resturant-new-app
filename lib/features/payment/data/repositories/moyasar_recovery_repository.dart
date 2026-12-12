import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MoyasarRecoverableAttempt {
  const MoyasarRecoverableAttempt({
    required this.paymentId,
    required this.status,
    required this.kind,
    this.checkoutKey,
    this.orderId,
  });

  final String paymentId;
  final String status;
  final String kind;
  final String? checkoutKey;
  final String? orderId;

  bool get isUnresolved => const {
    'pending', 'captured', 'authorized', 'refunding',
  }.contains(status);

  factory MoyasarRecoverableAttempt.fromJson(Map<String, dynamic> json) =>
      MoyasarRecoverableAttempt(
        paymentId: (json['payment_id'] ?? '').toString(),
        status: (json['status'] ?? '').toString(),
        kind: (json['kind'] ?? '').toString(),
        checkoutKey: json['checkout_key']?.toString(),
        orderId: json['order_id']?.toString(),
      );
}

class MoyasarRecoveryRepository {
  MoyasarRecoveryRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;
  final Map<String, String> _transactionUrls = {};

  String? transactionUrlFor(String paymentId) => _transactionUrls[paymentId];

  Future<List<MoyasarRecoverableAttempt>> attempts() async {
    final response = await _client.rpc('customer_moyasar_attempts');
    if (response is! List) throw StateError('Invalid payment recovery response');
    return [
      for (final row in response)
        if (row is Map)
          MoyasarRecoverableAttempt.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<MoyasarRecoverableAttempt>> recover() async {
    final pending = (await attempts()).where((item) => item.isUnresolved);
    for (final attempt in pending.take(10)) {
      try {
        final response = await _client.functions.invoke(
          'moyasar-verify-payment',
          body: {'paymentId': attempt.paymentId},
        );
        final data = response.data;
        if (data is Map && data['transactionUrl'] is String) {
          _transactionUrls[attempt.paymentId] = data['transactionUrl'] as String;
        }
      } catch (_) {
        // The provider or network is unavailable; keep the financial result
        // unknown and let the server's scheduled reconciler continue.
      }
    }
    return attempts();
  }
}
