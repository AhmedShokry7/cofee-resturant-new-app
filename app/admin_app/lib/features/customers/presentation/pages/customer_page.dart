import 'dart:async';

import 'package:admin_app/core/feedback/admin_toastification.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/customers/presentation/export/customer_excel_exporter.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/presentation/manager/admin_customer_cubit.dart';
import 'package:admin_app/features/customers/presentation/manager/admin_customer_state.dart';
import 'package:admin_app/features/customers/presentation/models/customer_filter.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_detail_dialog.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_directory.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_page_body.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

part 'customer_page_export.dart';

class CustomerPage extends StatefulWidget {
  const CustomerPage({
    super.key,
    required this.searchController,
    this.canManage = false,
    this.cubit,
  });

  static const String routeName = '/customers';

  final AdminSearchController searchController;

  /// customers.write وحدها تفتح لوحة الأوسمة والملاحظات: القراءة تعرض السجل.
  final bool canManage;
  final AdminCustomerCubit? cubit;

  @override
  State<CustomerPage> createState() => _CustomerPageState();
}

class _CustomerPageState extends State<CustomerPage> {
  late final AdminCustomerCubit _cubit;
  late final bool _ownsCubit;
  String _searchQuery = '';
  final ValueNotifier<bool> _exporting = ValueNotifier(false);
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminCustomerCubit();
    if (_ownsCubit) _cubit.load();
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(CustomerPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    _searchDebounce?.cancel();
    _exporting.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) {
    final normalized = query.trim();
    setState(() => _searchQuery = normalized);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _cubit.load(search: normalized, page: 0);
    });
  }

  void _onFilterChanged(CustomerFilter filter) {
    _searchDebounce?.cancel();
    _cubit.load(search: _searchQuery, filter: filter.name, page: 0);
  }

  void _openCustomer(AdminCustomer customer) {
    showCustomerDetailDialog(
      context: context,
      cubit: _cubit,
      customer: customer,
      canManage: widget.canManage,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminCustomerCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminCustomerCubit, AdminCustomerState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasCustomers) {
            return const AdminLoadingView();
          }
          if (state.status == AdminCustomerStatus.failure &&
              !state.hasCustomers) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          return CustomerPageBody(
            customers: state.customers,
            total: state.total,
            page: state.page,
            metrics: state.metrics,
            search: _searchQuery,
            filter: CustomerFilter.values.firstWhere(
              (filter) => filter.name == state.filter,
              orElse: () => CustomerFilter.all,
            ),
            onSearchChanged: widget.searchController.update,
            onFilterChanged: _onFilterChanged,
            onPageChanged: (page) => _cubit.load(page: page),
            onOpen: _openCustomer,
            onExport: _exportCustomers,
            exporting: _exporting,
            errorMessage: state.status == AdminCustomerStatus.failure
                ? state.errorMessage
                : null,
            onRefresh: _cubit.load,
          );
        },
      ),
    );
  }
}
