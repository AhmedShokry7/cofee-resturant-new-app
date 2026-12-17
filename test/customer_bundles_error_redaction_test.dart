import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/customer_bundles/data/model/customer_bundle.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:new_coffee/features/customer_bundles/presentation/manager/customer_bundles_cubit.dart';

class _FailingBundleRepository extends CustomerBundleRepository {
  _FailingBundleRepository()
    : super(client: SupabaseClient('https://project.test', 'test-anon-key'));

  @override
  Future<List<CustomerBundle>> listMyBundles() async =>
      throw StateError('SENTINEL_PRIVATE_DATABASE_DETAIL');
}

class _DeferredBundleRepository extends _FailingBundleRepository {
  final bundles = Completer<List<CustomerBundle>>();

  @override
  Future<List<CustomerBundle>> listMyBundles() => bundles.future;
}

void main() {
  test('bundle read completing after close is ignored', () async {
    final repository = _DeferredBundleRepository();
    final cubit = CustomerBundlesCubit(repository);
    final load = cubit.load();
    await cubit.close();
    final closedState = cubit.state;

    repository.bundles.complete(const <CustomerBundle>[]);
    await load;

    expect(identical(cubit.state, closedState), isTrue);
  });

  test(
    'bundle load errors are mapped before reaching customer state',
    () async {
      final cubit = CustomerBundlesCubit(_FailingBundleRepository());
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
