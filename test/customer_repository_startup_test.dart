import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:new_coffee/features/customer_reservations/data/repositories/customer_reservation_repository.dart';
import 'package:new_coffee/features/customer_reservations/presentation/manager/customer_reservations_cubit.dart';
import 'package:new_coffee/features/customer_reservations/presentation/manager/customer_reservations_state.dart';

void main() {
  setUp(SupabaseService.debugReset);
  tearDown(SupabaseService.debugReset);

  test('customer repositories compose safely before Supabase is ready', () {
    expect(() => CustomerBundleRepository(), returnsNormally);
    expect(() => CustomerReservationRepository(), returnsNormally);
  });

  test(
    'backend reads still fail explicitly when Supabase is unavailable',
    () async {
      await expectLater(
        CustomerBundleRepository().listMyBundles(),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        CustomerReservationRepository().listMine(),
        throwsA(isA<StateError>()),
      );
    },
  );

  test(
    'parallel reservation failures settle into one recoverable state',
    () async {
      final cubit = CustomerReservationsCubit(CustomerReservationRepository());
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state.status, CustomerReservationsStatus.failure);
      expect(cubit.state.error, isNotNull);
    },
  );
}
