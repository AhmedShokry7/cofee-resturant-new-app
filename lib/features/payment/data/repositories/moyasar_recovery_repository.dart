import 'dart:async';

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

  bool get isUnresolved =>
      const {'pending', 'captured', 'authorized', 'refunding'}.contains(status);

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
  static final _runs =
      Expando<Map<String?, Future<List<MoyasarRecoverableAttempt>>>>();
  static final _urls = Expando<Map<String, String>>();
  String _key(String id) => '${_client.auth.currentUser?.id}:$id';

  String? transactionUrlFor(String paymentId) =>
      _urls[_client]?[_key(paymentId)];

  Future<List<MoyasarRecoverableAttempt>> attempts() async {
    final response = await _client
        .rpc('customer_moyasar_attempts')
        .timeout(const Duration(seconds: 10));
    if (response is! List ||
        response.any(
          (row) =>
              row is! Map ||
              row['payment_id'] is! String ||
              (row['payment_id'] as String).isEmpty ||
              row['status'] is! String ||
              !const {'checkout', 'target'}.contains(row['kind']),
        )) {
      throw StateError('Invalid payment recovery response');
    }
    return [
      for (final row in response)
        if (row is Map)
          MoyasarRecoverableAttempt.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<MoyasarRecoverableAttempt>> recover() {
    final owner = _client.auth.currentUser?.id;
    final runs = _runs[_client] ??= {};
    // A caller timing out must not start a second verification in parallel.
    return runs.putIfAbsent(owner, () {
      final clock = Stopwatch()..start();
      void checkScope() {
        if (_client.auth.currentUser?.id != owner ||
            clock.elapsed >= const Duration(seconds: 20)) {
          throw StateError('Payment recovery scope expired');
        }
      }

      return _recover(checkScope)
          .whenComplete(() {
            runs.remove(owner);
          })
          .timeout(const Duration(seconds: 20));
    });
  }

  Future<List<MoyasarRecoverableAttempt>> _recover(
    void Function() checkScope,
  ) async {
    final initial = await attempts();
    checkScope();
    final seen = <String>{};
    final pending = initial.where(
      (item) => item.isUnresolved && seen.add(item.paymentId),
    );
    final urls = _urls[_client] ??= {};
    urls.clear();
    for (final attempt in pending.take(10)) {
      checkScope();
      try {
        final response = await _client.functions
            .invoke(
              'moyasar-verify-payment',
              body: {'paymentId': attempt.paymentId},
            )
            .timeout(const Duration(seconds: 8));
        checkScope();
        final data = response.data;
        if (data is Map && data['transactionUrl'] is String) {
          urls[_key(attempt.paymentId)] = data['transactionUrl'] as String;
        }
      } catch (_) {
        // The provider or network is unavailable; keep the financial result
        // unknown and let the server's scheduled reconciler continue.
      }
    }
    checkScope();
    if (seen.isEmpty) return initial;
    final latest = await attempts();
    checkScope();
    return latest;
  }
}
