import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/payments/data/models/admin_payment.dart';
import 'package:admin_app/features/payments/domain/repositories/payment_repository.dart';
import 'package:admin_app/features/payments/presentation/manager/admin_payment_cubit.dart';
import 'package:admin_app/features/payments/presentation/manager/admin_payment_state.dart';

class _ControlledPaymentRepository implements PaymentRepository {
  final requests = <Completer<List<AdminPayment>>>[];

  @override
  Future<List<AdminPayment>> loadPayments() {
    final request = Completer<List<AdminPayment>>();
    requests.add(request);
    return request.future;
  }
}

const _olderPayment = AdminPayment(
  id: 'older',
  orderNumber: 'old-order',
  customerName: 'Older response',
  provider: 'test',
  amount: 1,
  currencyCode: 'SAR',
  status: 'captured',
);

const _newerPayment = AdminPayment(
  id: 'newer',
  orderNumber: 'new-order',
  customerName: 'Newer response',
  provider: 'test',
  amount: 2,
  currencyCode: 'SAR',
  status: 'captured',
);

void main() {
  test(
    'a late earlier refresh cannot replace the newest payment list',
    () async {
      final repository = _ControlledPaymentRepository();
      final cubit = AdminPaymentCubit(repository: repository);
      addTearDown(cubit.close);

      final older = cubit.load();
      final newer = cubit.load();
      repository.requests[1].complete(const [_newerPayment]);
      await newer;
      repository.requests[0].complete(const [_olderPayment]);
      await older;

      expect(cubit.state.status, AdminPaymentStatus.ready);
      expect(cubit.state.payments, const [_newerPayment]);
    },
  );

  test(
    'a pending success after close does not emit into a closed Cubit',
    () async {
      final repository = _ControlledPaymentRepository();
      final cubit = AdminPaymentCubit(repository: repository);
      final pending = cubit.load();
      await cubit.close();
      repository.requests.single.complete(const [_newerPayment]);

      await expectLater(pending, completes);
    },
  );

  test(
    'a pending failure after close does not emit into a closed Cubit',
    () async {
      final repository = _ControlledPaymentRepository();
      final cubit = AdminPaymentCubit(repository: repository);
      final pending = cubit.load();
      await cubit.close();
      repository.requests.single.completeError(StateError('late failure'));

      await expectLater(pending, completes);
    },
  );
}
