import 'package:admin_app/features/websites/domain/customer_website.dart';

enum CustomerWebsitesStatus { initial, loading, ready, failure }

class CustomerWebsitesState {
  const CustomerWebsitesState({
    this.status = CustomerWebsitesStatus.initial,
    this.records = const <CustomerWebsite>[],
    this.totalCount = 0,
    this.page = 0,
    this.pageSize = 20,
    this.search = '',
    this.errorMessage,
  });

  final CustomerWebsitesStatus status;
  final List<CustomerWebsite> records;
  final int totalCount;
  final int page;
  final int pageSize;
  final String search;
  final String? errorMessage;

  int get pageCount => totalCount == 0 ? 1 : (totalCount / pageSize).ceil();

  CustomerWebsitesState copyWith({
    CustomerWebsitesStatus? status,
    List<CustomerWebsite>? records,
    int? totalCount,
    int? page,
    int? pageSize,
    String? search,
    String? errorMessage,
    bool clearError = false,
  }) => CustomerWebsitesState(
    status: status ?? this.status,
    records: records ?? this.records,
    totalCount: totalCount ?? this.totalCount,
    page: page ?? this.page,
    pageSize: pageSize ?? this.pageSize,
    search: search ?? this.search,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}
