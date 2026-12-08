import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_event_request.dart';
import 'package:new_coffee/features/customer_reservations/data/model/customer_reservation.dart';
import 'package:new_coffee/features/customer_reservations/data/repositories/customer_reservation_repository.dart';
import 'package:new_coffee/features/customer_reservations/presentation/manager/customer_reservations_cubit.dart';

class _FailingReservationRepository extends CustomerReservationRepository {
  _FailingReservationRepository()
    : super(client: SupabaseClient('https://project.test', 'test-anon-key'));

  @override
  Future<List<CustomerReservation>> listMine() async =>
      throw StateError('SENTINEL_PRIVATE_DATABASE_DETAIL');

  @override
  Future<List<CustomerEventRequest>> listMyEventRequests() async => [];
}

class _DeferredReservationRepository extends _FailingReservationRepository {
  final reservations = Completer<List<CustomerReservation>>();

  @override
  Future<List<CustomerReservation>> listMine() => reservations.future;
}

void main() {
  test('reservation read completing after close is ignored', () async {
    final repository = _DeferredReservationRepository();
    final cubit = CustomerReservationsCubit(repository);
    final load = cubit.load();
    await cubit.close();
    final closedState = cubit.state;

    repository.reservations.complete(const <CustomerReservation>[]);
    await load;

    expect(identical(cubit.state, closedState), isTrue);
  });

  test(
    'reservation load errors are mapped before reaching customer state',
    () async {
      final cubit = CustomerReservationsCubit(_FailingReservationRepository());
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state.error, S.issueRetry);
      expect(
        cubit.state.error!.contains('SENTINEL_PRIVATE_DATABASE_DETAIL'),
        isFalse,
      );
    },
  );
}
