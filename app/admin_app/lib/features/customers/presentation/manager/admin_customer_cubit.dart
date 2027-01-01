import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/features/customers/di/customers_dependencies.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_page.dart';
import 'package:admin_app/features/customers/domain/repositories/customer_repository.dart';
import 'package:admin_app/features/customers/domain/usecases/load_customer_details.dart';
import 'package:admin_app/features/customers/domain/usecases/load_customer_metrics.dart';
import 'package:admin_app/features/customers/domain/usecases/update_customer.dart';
import 'package:admin_app/features/customers/presentation/manager/admin_customer_state.dart';

class AdminCustomerCubit extends Cubit<AdminCustomerState> {
  AdminCustomerCubit({CustomerRepository? repository})
    : this._withUseCases(repository ?? CustomersDependencies.repository);

  AdminCustomerCubit._withUseCases(CustomerRepository repository)
    : _loadCustomerMetrics = LoadCustomerMetricsUseCase(repository),
      _loadCustomerDetails = LoadCustomerDetailsUseCase(repository),
      _updateCustomer = UpdateCustomerUseCase(repository),
      _repository = repository,
      super(const AdminCustomerState());

  final LoadCustomerMetricsUseCase _loadCustomerMetrics;
  final LoadCustomerDetailsUseCase _loadCustomerDetails;
  final UpdateCustomerUseCase _updateCustomer;
  final CustomerRepository _repository;
  static const int pageSize = 9;
  (String, String, int)? _activePage;
  final Map<(String, String, int), Future<void>> _pageRequests = {};
  Future<AdminCustomerMetrics>? _metricsInFlight;

  Future<void> load({String? search, String? filter, int? page}) {
    if (isClosed) return Future<void>.value();
    final requestedSearch = (search ?? state.search).trim();
    final requestedFilter = filter ?? state.filter;
    final requestedPage = (page ?? state.page).clamp(0, 1 << 30).toInt();
    final offset = requestedPage * pageSize;
    final key = (requestedSearch, requestedFilter, offset);
    _activePage = key;
    emit(
      state.copyWith(
        status: AdminCustomerStatus.loading,
        search: requestedSearch,
        filter: requestedFilter,
        page: requestedPage,
        clearError: true,
      ),
    );
    // Re-select an in-flight page without starting a duplicate read.
    final pending = _pageRequests[key];
    if (pending != null) return pending;
    late final Future<void> request;
    request =
        _performLoad(
          search: requestedSearch,
          filter: requestedFilter,
          page: requestedPage,
          offset: offset,
        ).whenComplete(() {
          if (identical(_pageRequests[key], request)) _pageRequests.remove(key);
        });
    _pageRequests[key] = request;
    return request;
  }

  Future<void> _performLoad({
    required String search,
    required String filter,
    required int page,
    required int offset,
  }) async {
    try {
      final results = await Future.wait<Object>([
        _repository.loadCustomerPage(
          search: search,
          filter: filter,
          limit: pageSize,
          offset: offset,
        ),
        state.metricsLoaded ? Future.value(state.metrics) : _metrics(),
      ]);
      if (isClosed || _activePage != (search, filter, offset)) return;
      final customerPage = results[0] as AdminCustomerPage;
      emit(
        state.copyWith(
          status: AdminCustomerStatus.ready,
          customers: customerPage.rows,
          total: customerPage.total,
          page: page,
          search: search,
          filter: filter,
          metrics: results[1] as AdminCustomerMetrics,
          metricsLoaded: true,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || _activePage != (search, filter, offset)) return;
      emit(
        state.copyWith(
          status: AdminCustomerStatus.failure,
          errorMessage: adminErrorMessage(error),
        ),
      );
    }
  }

  Future<AdminCustomerMetrics> _metrics() {
    final pending = _metricsInFlight;
    if (pending != null) return pending;
    late final Future<AdminCustomerMetrics> request;
    request = _loadCustomerMetrics().whenComplete(() {
      if (identical(_metricsInFlight, request)) _metricsInFlight = null;
    });
    _metricsInFlight = request;
    return request;
  }

  Future<Map<String, dynamic>> loadCustomerDetails(String customerId) =>
      _loadCustomerDetails(customerId);

  Future<List<AdminCustomer>> loadCustomersForExport({
    required String search,
    required String filter,
  }) => _repository.loadCustomersForExport(search: search, filter: filter);

  Future<void> updateCustomer(
    String customerId, {
    bool? isVip,
    bool? isBlacklisted,
    String? adminNotes,
  }) => _updateCustomer(
    customerId,
    isVip: isVip,
    isBlacklisted: isBlacklisted,
    adminNotes: adminNotes,
  );
}
