import 'package:new_coffee/core/services/supabase_service.dart';

class PickupSlot {
  const PickupSlot(this.startsAt, this.remaining, {this.localStart});
  final DateTime startsAt;
  final int remaining;
  final DateTime? localStart;
  factory PickupSlot.fromJson(Map<String, dynamic> row) => PickupSlot(
    DateTime.parse(row['slot_start'].toString()).toLocal(),
    (row['remaining'] as num).toInt(),
    localStart: DateTime.tryParse(row['local_start']?.toString() ?? ''),
  );
}

class PickupToday {
  const PickupToday({
    required this.serviceDate,
    required this.startsAt,
    required this.endsAt,
    required this.slots,
  });
  final DateTime serviceDate;
  final DateTime startsAt;
  final DateTime endsAt;
  final List<PickupSlot> slots;
  bool isCurrent(DateTime now) =>
      !now.isBefore(startsAt) && now.isBefore(endsAt);
  DateTime displayTime(DateTime instant) =>
      slots
          .where((s) => s.startsAt.isAtSameMomentAs(instant))
          .firstOrNull
          ?.localStart ??
      instant;

  factory PickupToday.fromJson(Map<String, dynamic> row) => PickupToday(
    serviceDate: DateTime.parse(row['service_date'] as String),
    startsAt: DateTime.parse(row['day_starts_at'] as String),
    endsAt: DateTime.parse(row['day_ends_at'] as String),
    slots: (row['slots'] as List)
        .map((s) => PickupSlot.fromJson(Map<String, dynamic>.from(s as Map)))
        .toList(growable: false),
  );
}

class PickupScheduleRepository {
  const PickupScheduleRepository({
    this.rpc,
    this.requestTimeout = const Duration(seconds: 15),
  });

  final Future<dynamic> Function(String name, Map<String, dynamic> params)? rpc;
  final Duration requestTimeout;

  Future<PickupToday> today(String branchId) async => PickupToday.fromJson(
    Map<String, dynamic>.from(
      await _call('pickup_schedule_today', {'p_branch': branchId}) as Map,
    ),
  );

  Future<dynamic> _call(String name, Map<String, dynamic> params) =>
      (rpc == null
              ? SupabaseService.client.rpc(name, params: params)
              : rpc!(name, params))
          .timeout(requestTimeout);

  Future<List<DateTime>> availableDays(String branchId, DateTime start) async {
    final rows = await _call('available_pickup_days', {
      'p_branch': branchId,
      'p_start': null,
      'p_days': 1,
    });
    return (rows as List)
        .map((row) {
          final parts = '${(row as Map)['service_date']}'.split('-');
          return DateTime(
            int.parse(parts[0]),
            int.parse(parts[1]),
            int.parse(parts[2]),
          );
        })
        .toList(growable: false);
  }

  Future<List<PickupSlot>> available(String branchId, DateTime date) async {
    final rows = await _call('available_pickup_slots', {
      'p_branch': branchId,
      'p_date':
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
    });
    return (rows as List)
        .map(
          (row) => PickupSlot.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList(growable: false);
  }
}
