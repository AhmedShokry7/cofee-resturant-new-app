import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer_metrics.dart';
import 'package:admin_app/features/customers/presentation/models/customer_filter.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_directory.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_metrics_cards.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_page_header.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';

class CustomerPageBody extends StatelessWidget {
  const CustomerPageBody({
    super.key,
    required this.customers,
    this.total,
    this.page = 0,
    required this.metrics,
    required this.search,
    this.filter = CustomerFilter.all,
    required this.onSearchChanged,
    this.onFilterChanged = _ignoreFilter,
    this.onPageChanged = _ignorePage,
    required this.onOpen,
    required this.onExport,
    required this.exporting,
    this.errorMessage,
    this.onRefresh,
  });

  final List<AdminCustomer> customers;
  final int? total;
  final int page;
  final AdminCustomerMetrics metrics;
  final String search;
  final CustomerFilter filter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<CustomerFilter> onFilterChanged;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<AdminCustomer> onOpen;
  final ValueChanged<CustomerExportRequest> onExport;
  final ValueListenable<bool> exporting;
  final String? errorMessage;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CustomerPageHeader(),
          if (errorMessage != null)
            AdminInlineError(message: errorMessage!, onRetry: onRefresh),
          const SizedBox(height: AppSizes.px8),
          CustomerMetricsCards(metrics: metrics),
          const SizedBox(height: AppSizes.px16),
          Expanded(
            child: CustomerDirectory(
              customers: customers,
              total: total ?? customers.length,
              page: page,
              search: search,
              filter: filter,
              onSearchChanged: onSearchChanged,
              onFilterChanged: onFilterChanged,
              onPageChanged: onPageChanged,
              onOpen: onOpen,
              onExport: onExport,
              exporting: exporting,
            ),
          ),
        ],
      ),
    );
  }
}

void _ignoreFilter(CustomerFilter filter) {}

void _ignorePage(int page) {}
