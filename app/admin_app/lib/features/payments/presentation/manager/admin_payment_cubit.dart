import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/features/payments/di/payments_dependencies.dart';
import 'package:admin_app/features/payments/domain/repositories/payment_repository.dart';
import 'package:admin_app/features/payments/domain/usecases/load_payments.dart';
import 'package:admin_app/features/payments/presentation/manager/admin_payment_state.dart';

class AdminPaymentCubit extends Cubit<AdminPaymentState> {
  AdminPaymentCubit({PaymentRepository? repository})
    : this._withUseCases(repository ?? PaymentsDependencies.repository);

  AdminPaymentCubit._withUseCases(PaymentRepository repository)
    : _loadPayments = LoadPaymentsUseCase(repository),
      super(const AdminPaymentState());

  final LoadPaymentsUseCase _loadPayments;
  int _loadGeneration = 0;

  Future<void> load() async {
    final generation = ++_loadGeneration;
    emit(state.copyWith(status: AdminPaymentStatus.loading, clearError: true));
    try {
      final payments = await _loadPayments();
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: AdminPaymentStatus.ready,
          payments: payments,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _loadGeneration) return;
      emit(
        state.copyWith(
          status: AdminPaymentStatus.failure,
          errorMessage: adminErrorMessage(error),
        ),
      );
    }
  }
}
