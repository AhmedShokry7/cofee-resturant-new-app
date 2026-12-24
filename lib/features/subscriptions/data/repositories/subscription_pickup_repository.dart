import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/shared/utils/idempotency_key.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_pickup_request.dart';

class SubscriptionPickupRepository {
  SubscriptionPickupRepository({this.rpc, this.customerIdProvider});
  static final Map<String, Future<SubscriptionPickupRequest>> _inFlight = {};
  final Future<dynamic> Function(String, Map<String, dynamic>)? rpc;
  final String? Function()? customerIdProvider;
  String get _owner {
    final id = customerIdProvider != null
        ? customerIdProvider!()
        : (SupabaseService.isReady
              ? SupabaseService.client.auth.currentUser?.id
              : null);
    if (id == null) throw StateError('Sign in required');
    return id;
  }

  Future<dynamic> _call(String name, Map<String, dynamic> body) =>
      (rpc?.call(name, body) ?? SupabaseService.client.rpc(name, params: body))
          .timeout(const Duration(seconds: 20));
  Future<List<Map<String, dynamic>>> branches(String id) async => [
    for (final r in await _call('subscription_pickup_branches', {
      'p_subscription_id': id,
    }) as List)
      Map<String, dynamic>.from(r as Map),
  ];
  Future<List<Map<String, dynamic>>> products(String id, String branch) async =>
      [
        for (final r in await _call('subscription_pickup_products', {
          'p_subscription_id': id,
          'p_branch_id': branch,
        }) as List)
          Map<String, dynamic>.from(r as Map),
      ];
  Future<List<SubscriptionPickupRequest>> history(String id) async => [
    for (final r in await _call('my_subscription_pickup_requests', {
      'p_subscription_id': id,
      'p_limit': 50,
    }) as List)
      SubscriptionPickupRequest.fromJson(Map<String, dynamic>.from(r as Map)),
  ];
  String _storageKey(String owner, String subscription) =>
      'subscription.pickup.pending.v1.$owner.$subscription';
  Future<PendingSubscriptionPickup?> pending(String subscription) async {
    final owner = _owner;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey(owner, subscription));
    if (raw == null) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final body = Map<String, dynamic>.from(data['body'] as Map);
    if (body['p_subscription_id'] != subscription ||
        body['p_idempotency_key'] != data['key']) {
      throw const FormatException('Pending subscription mismatch');
    }
    return PendingSubscriptionPickup(data['key'] as String, body);
  }

  Future<SubscriptionPickupRequest?> resolve(
    PendingSubscriptionPickup pending,
  ) async {
    final data = await _call('my_subscription_pickup_request', {
      'p_idempotency_key': pending.key,
    });
    return data == null
        ? null
        : SubscriptionPickupRequest.fromJson(
            Map<String, dynamic>.from(data as Map),
          );
  }

  Future<SubscriptionPickupRequest> _run(
    String subscriptionId,
    Future<SubscriptionPickupRequest> Function() action,
  ) {
    final owner = _owner, scope = _storageKey(_owner, subscriptionId);
    final running = _inFlight[scope];
    if (running != null) return running;
    final task = action().then((value) {
      if (_owner != owner) throw StateError('Customer changed');
      return value;
    });
    _inFlight[scope] = task;
    return task.whenComplete(() {
      if (identical(_inFlight[scope], task)) _inFlight.remove(scope);
    });
  }

  Future<SubscriptionPickupRequest> submit({
    required String subscriptionId,
    required String branchId,
    required String pickupDate,
    required List<Map<String, dynamic>> lines,
    String note = '',
  }) => _run(
    subscriptionId,
    () => _submit(subscriptionId, branchId, pickupDate, [
      for (final line in lines) Map<String, dynamic>.from(line),
    ], note),
  );
  Future<SubscriptionPickupRequest> _submit(
    String subscriptionId,
    String branchId,
    String pickupDate,
    List<Map<String, dynamic>> lines,
    String note,
  ) async {
    final owner = _owner;
    final previous = await pending(subscriptionId);
    if (previous != null) return _resume(owner, subscriptionId, previous);
    final key = IdempotencyKey.create();
    final command = PendingSubscriptionPickup(key, {
      'p_subscription_id': subscriptionId,
      'p_branch_id': branchId,
      'p_lines': [for (final line in lines) Map<String, dynamic>.from(line)],
      'p_pickup_date': pickupDate,
      'p_idempotency_key': key,
      'p_customer_note': note.trim(),
    });
    final prefs = await SharedPreferences.getInstance();
    if (_owner != owner) throw StateError('Customer changed');
    final saved = await prefs.setString(
      _storageKey(owner, subscriptionId),
      jsonEncode({'key': key, 'body': command.body}),
    );
    if (!saved) throw StateError('Could not persist request intent');
    return _send(owner, subscriptionId, command);
  }

  Future<SubscriptionPickupRequest> resume(String subscriptionId) =>
      _run(subscriptionId, () async {
        final owner = _owner;
        final command = await pending(subscriptionId);
        if (command == null) throw StateError('No pending request');
        return _resume(owner, subscriptionId, command);
      });
  Future<SubscriptionPickupRequest> _resume(
    String owner,
    String subscriptionId,
    PendingSubscriptionPickup command,
  ) async {
    final found = await resolve(command);
    if (_owner != owner) throw StateError('Customer changed');
    if (found != null) {
      await _clear(owner, subscriptionId);
      return found;
    }
    return _send(owner, subscriptionId, command);
  }

  Future<void> _clear(String owner, String subscriptionId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey(owner, subscriptionId));
  }

  Future<SubscriptionPickupRequest> _send(
    String owner,
    String subscriptionId,
    PendingSubscriptionPickup command,
  ) async {
    if (_owner != owner) throw StateError('Customer changed');
    try {
      final data = await _call(
        'place_subscription_pickup_request',
        command.body,
      );
      if (_owner != owner) throw StateError('Customer changed');
      final request = SubscriptionPickupRequest.fromJson(
        Map<String, dynamic>.from(data as Map),
      );
      await _clear(owner, subscriptionId);
      return request;
    } on PostgrestException catch (error) {
      // These are definitive transaction rejections. Transport/unknown results
      // keep the exact durable key/body across retries and app restarts.
      if ({'22023', '23514', '42501'}.contains(error.code)) {
        await _clear(owner, subscriptionId);
      }
      rethrow;
    }
  }

  Future<SubscriptionPickupRequest> cancel(String id) async =>
      SubscriptionPickupRequest.fromJson(
        Map<String, dynamic>.from(
          await _call('update_subscription_pickup_request', {
            'p_request_id': id,
            'p_status': 'cancelled',
          }) as Map,
        ),
      );
}
