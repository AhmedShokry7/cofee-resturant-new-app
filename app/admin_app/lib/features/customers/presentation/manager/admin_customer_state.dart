import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';

enum AdminCustomerStatus { initial, loading, ready, failure }

class AdminCustomerState {
  const AdminCustomerState({
    this.status = AdminCustomerStatus.initial,
    this.customers = const <AdminCustomer>[],
    this.total = 0,
    this.page = 0,
    this.search = '',
    this.filter = 'all',
    this.metrics = AdminCustomerMetrics.empty,
    this.metricsLoaded = false,
    this.errorMessage,
  });

  final AdminCustomerStatus status;
  final List<AdminCustomer> customers;
  final int total;
  final int page;
  final String search;
  final String filter;
  final AdminCustomerMetrics metrics;
  final bool metricsLoaded;
  final String? errorMessage;

  bool get isLoading => status == AdminCustomerStatus.loading;
  bool get hasCustomers => customers.isNotEmpty;

  AdminCustomerState copyWith({
    AdminCustomerStatus? status,
    List<AdminCustomer>? customers,
    int? total,
    int? page,
    String? search,
    String? filter,
    AdminCustomerMetrics? metrics,
    bool? metricsLoaded,
    String? errorMessage,
    bool clearError = false,
    bool clearCustomers = false,
  }) {
    return AdminCustomerState(
      status: status ?? this.status,
      customers: clearCustomers ? const [] : (customers ?? this.customers),
      total: total ?? this.total,
      page: page ?? this.page,
      search: search ?? this.search,
      filter: filter ?? this.filter,
      metrics: metrics ?? this.metrics,
      metricsLoaded: metricsLoaded ?? this.metricsLoaded,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
