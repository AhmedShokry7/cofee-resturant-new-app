import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/carts/data/models/admin_cart.dart';
import 'package:admin_app/features/carts/domain/repositories/cart_repository.dart';
import 'package:admin_app/features/carts/presentation/manager/admin_cart_cubit.dart';

class _DeferredCartRepository implements CartRepository {
  final requests = <Completer<List<AdminCart>>>[];

  @override
  Future<List<AdminCart>> loadCarts() {
    final request = Completer<List<AdminCart>>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  test('cart reads completing after close are ignored', () async {
    final repository = _DeferredCartRepository();
    final cubit = AdminCartCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();
    final closedState = cubit.state;

    repository.requests.single.complete(const <AdminCart>[]);
    await load;

    expect(identical(cubit.state, closedState), isTrue);
  });

  test('only the latest cart read publishes its result', () async {
    final repository = _DeferredCartRepository();
    final cubit = AdminCartCubit(repository: repository);
    final older = cubit.load();
    final newer = cubit.load();
    const latest = AdminCart(id: 'latest', status: 'abandoned', total: 2);
    repository.requests[1].complete(const <AdminCart>[latest]);
    await newer;
    repository.requests[0].complete(const <AdminCart>[]);
    await older;

    expect(cubit.state.carts.single.id, 'latest');
    await cubit.close();
  });
}
