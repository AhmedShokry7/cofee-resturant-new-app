import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/shared/utils/idempotency_key.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Best-effort, first-party event recording for customer-app activity.
///
/// A tracking outage must never interrupt cart editing or checkout. Events
/// carry only business identifiers and small counters; verified revenue is
/// recorded separately by the trusted server after order completion.
abstract interface class MarketingEventRecorder {
  Future<void> record({
    required String eventType,
    String? branchId,
    String? eventId,
    Map<String, Object?> properties = const {},
  });
}

class SupabaseMarketingEventRecorder implements MarketingEventRecorder {
  const SupabaseMarketingEventRecorder({
    SupabaseClient? client,
    Future<dynamic> Function(String, Map<String, dynamic>)? rpc,
    bool Function()? isAuthenticated,
    String Function()? eventIdFactory,
    bool enabled = !const bool.fromEnvironment(
      'NEW_COFFEE_READ_ONLY_PROFILE',
    ),
  }) : _client = client,
       _rpc = rpc,
       _isAuthenticatedOverride = isAuthenticated,
       _eventIdFactory = eventIdFactory,
       _enabled = enabled;

  final SupabaseClient? _client;
  final Future<dynamic> Function(String, Map<String, dynamic>)? _rpc;
  final bool Function()? _isAuthenticatedOverride;
  final String Function()? _eventIdFactory;
  final bool _enabled;

  @override
  Future<void> record({
    required String eventType,
    String? branchId,
    String? eventId,
    Map<String, Object?> properties = const {},
  }) async {
    if (!_enabled) return;
    final client =
        _client ?? (SupabaseService.isReady ? SupabaseService.client : null);
    final authenticated =
        _isAuthenticatedOverride?.call() ??
        (client?.auth.currentSession != null);
    if (!authenticated || (client == null && _rpc == null)) return;

    final rawId = eventId ?? (_eventIdFactory ?? IdempotencyKey.create)();
    final uuid = _asUuid(rawId);
    final safeProperties = <String, dynamic>{
      for (final entry in properties.entries)
        if (entry.key.length <= 64) entry.key: entry.value,
    };

    try {
      final params = <String, dynamic>{
        'p_event_id': uuid,
        'p_event_type': eventType,
        'p_branch_id': _nonEmpty(branchId),
        'p_campaign_id': null,
        'p_channel': null,
        'p_properties': safeProperties,
        'p_occurred_at': DateTime.now().toUtc().toIso8601String(),
      };
      final rpc = _rpc;
      if (rpc != null) {
        await rpc('record_customer_event', params);
      } else {
        await client!
            .schema('marketing')
            .rpc('record_customer_event', params: params);
      }
    } catch (_) {
      // Tracking is intentionally isolated from shopping and payment flows.
    }
  }

  static String _asUuid(String value) {
    final compact = value.replaceAll('-', '').toLowerCase();
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(compact)) {
      return _asUuid(IdempotencyKey.create());
    }
    final v4 = '${compact.substring(0, 12)}4${compact.substring(13)}';
    final variant = int.parse(v4[16], radix: 16) & 0x3 | 0x8;
    final canonical =
        '${v4.substring(0, 16)}${variant.toRadixString(16)}${v4.substring(17)}';
    return '${canonical.substring(0, 8)}-${canonical.substring(8, 12)}-'
        '${canonical.substring(12, 16)}-${canonical.substring(16, 20)}-'
        '${canonical.substring(20)}';
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
