import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/websites/data/supabase_customer_website_repository.dart';
import 'package:admin_app/features/websites/domain/customer_website_repository.dart';
import 'package:admin_app/features/websites/presentation/manager/customer_websites_state.dart';

class CustomerWebsitesCubit extends Cubit<CustomerWebsitesState> {
  CustomerWebsitesCubit({CustomerWebsiteRepository? repository})
    : _repository = repository ?? SupabaseCustomerWebsiteRepository(),
      super(const CustomerWebsitesState());

  final CustomerWebsiteRepository _repository;
  int _generation = 0;

  Future<void> load({int? page, String? search}) async {
    if (isClosed) return;
    final generation = ++_generation;
    final requestedPage = page ?? state.page;
    final requestedSearch = search ?? state.search;
    emit(
      state.copyWith(
        status: CustomerWebsitesStatus.loading,
        page: requestedPage,
        search: requestedSearch,
        clearError: true,
      ),
    );
    try {
      final result = await _repository.loadPage(
        page: requestedPage,
        pageSize: state.pageSize,
        search: requestedSearch,
      );
      if (isClosed || generation != _generation) return;
      final lastPage = result.totalCount == 0
          ? 0
          : (result.totalCount / state.pageSize).ceil() - 1;
      if (requestedPage > lastPage) {
        await load(page: lastPage, search: requestedSearch);
        return;
      }
      emit(
        state.copyWith(
          status: CustomerWebsitesStatus.ready,
          records: result.records,
          totalCount: result.totalCount,
          page: requestedPage,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          status: CustomerWebsitesStatus.failure,
          errorMessage: adminErrorMessage(
            error,
            fallback: S.websitesLoadFailed,
          ),
        ),
      );
    }
  }
}
