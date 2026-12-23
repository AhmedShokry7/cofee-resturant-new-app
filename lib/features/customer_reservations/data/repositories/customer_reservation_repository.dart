import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/observability/safe_diagnostics.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_reservation.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/auth/data/repositories/demo_mode_repository.dart';
import 'package:new_coffee/shared/utils/idempotency_key.dart';

class CustomerReservationRepository {
  CustomerReservationRepository({SupabaseClient? client})
    : _client =
          client ?? (SupabaseService.isReady ? SupabaseService.client : null);
  final SupabaseClient? _client;
  SupabaseClient get _db {
    final c = _client;
    if (c == null) throw StateError('Supabase client unavailable');
    return c;
  }

  Future<List<CustomerReservation>> listMine() async {
    final res = await _db.rpc('list_my_reservations');
    final list = (res as List?) ?? const [];
    return list
        .whereType<Map>()
        .map((e) => CustomerReservation.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<bool> create({
    required String branchId,
    required DateTime reservedFor,
    DateTime? requestedEndAt,
    int? partySize,
    String? note,
    required String contactPhone,
    String? tableId,
    String reservationType = 'table',
  }) async {
    final durationMinutes = requestedEndAt?.difference(reservedFor).inMinutes;
    if (durationMinutes != null &&
        (durationMinutes < 30 || durationMinutes > 480)) {
      throw ArgumentError(
        'Reservation duration must be between 30 and 480 minutes.',
      );
    }
    final normalizedPhone = AuthFormRules.e164Of(contactPhone);
    if (normalizedPhone == null) {
      throw ArgumentError.value(
        contactPhone,
        'contactPhone',
        'invalid phone number',
      );
    }
    final demoMode = DemoModeRepository(client: _client);
    if (await demoMode.isCurrentCustomerAuthorized()) {
      await demoMode.createWorkflow(
        workflowType: 'reservation',
        idempotencyKey: IdempotencyKey.create(),
        payload: {
          'branch_id': branchId,
          'reserved_for': reservedFor.toUtc().toIso8601String(),
          'duration_minutes': ?durationMinutes,
          'party_size': partySize,
          'contact_phone': normalizedPhone,
          'reservation_type': reservationType,
          'table_id': tableId,
        },
      );
      return true;
    }
    await _db.rpc(
      'create_customer_reservation',
      params: {
        'p_payload': {
          'branch_id': branchId,
          'reserved_for': reservedFor.toUtc().toIso8601String(),
          'duration_minutes': ?durationMinutes,
          'party_size': partySize,
          'contact_phone': normalizedPhone,
          'note': note,
          'table_id': tableId,
          'reservation_type': reservationType,
        },
      },
    );
    return false;
  }

  Future<void> cancel(String id) async {
    final cancelled = await _db.rpc(
      'cancel_my_reservation',
      params: {'p_id': id},
    );
    if (cancelled != true) {
      throw StateError(S.reservationCancellationWindowClosed);
    }
  }

  Future<List<CustomerEventRequest>> listMyEventRequests() async {
    final result = await _db.rpc('list_my_customer_event_requests');
    return (result as List? ?? const [])
        .whereType<Map>()
        .map(
          (row) =>
              CustomerEventRequest.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  Future<bool> createEventRequest({
    required String branchId,
    required String occasionType,
    String? occasionName,
    required DateTime startAt,
    required DateTime endAt,
    required int guestCount,
    required String spaceType,
    String? services,
    String? note,
    double? estimatedBudget,
    required String contactPhone,
    int reminderMinutes = 1440,
  }) async {
    final normalizedPhone = AuthFormRules.e164Of(contactPhone);
    if (normalizedPhone == null) {
      throw ArgumentError.value(
        contactPhone,
        'contactPhone',
        'invalid phone number',
      );
    }
    final demoMode = DemoModeRepository(client: _client);
    if (await demoMode.isCurrentCustomerAuthorized()) {
      await demoMode.createWorkflow(
        workflowType: 'event',
        idempotencyKey: IdempotencyKey.create(),
        payload: {
          'branch_id': branchId,
          'contact_phone': normalizedPhone,
          'occasion_type': occasionType,
          if (occasionName != null && occasionName.trim().isNotEmpty)
            'occasion_name': occasionName.trim(),
          'preferred_start_at': startAt.toUtc().toIso8601String(),
          'preferred_end_at': endAt.toUtc().toIso8601String(),
          'guest_count': guestCount,
          'requested_space_type': spaceType,
          'reminder_minutes': reminderMinutes,
          if (services != null && services.trim().isNotEmpty)
            'requested_services': services.trim(),
          if (note != null && note.trim().isNotEmpty)
            'customer_note': note.trim(),
          'estimated_budget': ?estimatedBudget,
        },
      );
      return true;
    }
    await _db.rpc(
      'create_my_customer_event_request',
      params: {
        'p_payload': {
          'branch_id': branchId,
          'contact_phone': normalizedPhone,
          'occasion_type': occasionType,
          if (occasionName != null && occasionName.trim().isNotEmpty)
            'occasion_name': occasionName.trim(),
          'preferred_start_at': startAt.toUtc().toIso8601String(),
          'preferred_end_at': endAt.toUtc().toIso8601String(),
          'guest_count': guestCount,
          'requested_space_type': spaceType,
          'reminder_minutes': reminderMinutes,
          if (services != null && services.trim().isNotEmpty)
            'requested_services': services.trim(),
          if (note != null && note.trim().isNotEmpty)
            'customer_note': note.trim(),
          'estimated_budget': ?estimatedBudget,
        },
      },
    );
    return false;
  }

  Future<List<CustomerEventRequest>> listMyUpcomingEventReminders() async {
    try {
      final result = await _db.rpc('list_my_event_reminders');
      return (result as List? ?? const [])
          .whereType<Map>()
          .map(
            (row) =>
                CustomerEventRequest.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(growable: false);
    } catch (error) {
      // Event reminders are an optional home section. A missing RPC during a
      // backend rollout must not escape the home loader and close the app.
      SafeDiagnostics.recordFailure(
        operation: 'customer_event_reminders.list',
        error: error,
      );
      return const <CustomerEventRequest>[];
    }
  }

  Future<bool> cancelEventRequest(String id) async =>
      await _db.rpc('cancel_my_customer_event_request', params: {'p_id': id}) ==
      true;

  Future<Map<String, dynamic>> respondToEventQuote(
    String id, {
    required bool accept,
    String? spaceId,
  }) async {
    final result = await _db.rpc(
      'respond_my_customer_event_quote',
      params: {'p_id': id, 'p_accept': accept, 'p_space_id': spaceId},
    );
    return result is Map ? Map<String, dynamic>.from(result) : const {};
  }
}
