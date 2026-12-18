import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/domain/entities/order_status_rules.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_directory.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_filter_values.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_page_header.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_cards.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';

class OrderPageBody extends StatefulWidget {
  const OrderPageBody({
    super.key,
    required this.orders,
    this.branches = const [],
    required this.search,
    required this.onSearchChanged,
    required this.onChangeStatus,
    this.onRefundAndCancel,
    required this.onOpen,
    required this.onRefresh,
    this.onExport,
    this.exporting,
    this.errorMessage,
    this.canManage = true,
    this.statusRules,
  });

  final List<AdminOrder> orders;
  final List<AdminBranch> branches;
  final String search;
  final ValueChanged<String> onSearchChanged;
  final void Function(AdminOrder order, String status) onChangeStatus;
  final ValueChanged<AdminOrder>? onRefundAndCancel;
  final ValueChanged<AdminOrder> onOpen;
  final Future<void> Function() onRefresh;
  final ValueChanged<List<AdminOrder>>? onExport;
  final ValueListenable<bool>? exporting;
  final String? errorMessage;

  /// False for a role that may read orders but not move them.
  final bool canManage;

  /// الانتقالات المسموحة كما قرأتها القاعدة؛ `null` قبل القراءة.
  final OrderStatusRules? statusRules;

  @override
  State<OrderPageBody> createState() => _OrderPageBodyState();
}

class _OrderPageBodyState extends State<OrderPageBody> {
  OrderFilterValues _filters = const OrderFilterValues();

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // السكرول على الصفحة كاملة: الترويسة والبطاقات والدليل تتحرك
          // معًا، والدليل يأخذ ارتفاعًا متجاوبًا مع مساحة الشاشة.
          final header = <Widget>[
            const OrderPageHeader(),
            if (widget.errorMessage != null)
              AdminInlineError(
                message: widget.errorMessage!,
                onRetry: widget.onRefresh,
                retryLabel: S.ordersRetry,
              ),
            const SizedBox(height: AppSizes.px8),
            OrderSummaryCards(
              orders: widget.orders,
              branchId: _filters.branchId,
            ),
            const SizedBox(height: AppSizes.px16),
          ];
          final directory = OrderDirectory(
            orders: widget.orders,
            branches: widget.branches,
            search: widget.search,
            canManage: widget.canManage,
            onSearchChanged: widget.onSearchChanged,
            filters: _filters,
            onFiltersChanged: (value) => setState(() => _filters = value),
            onChangeStatus: widget.onChangeStatus,
            onRefundAndCancel: widget.onRefundAndCancel,
            statusRules: widget.statusRules,
            onOpen: widget.onOpen,
            onExport: widget.onExport,
            exporting: widget.exporting,
            scrollablePage:
                constraints.maxWidth < AppBreakpoints.adminDesktopShell,
          );

          // Tablet and mobile keep the complete page in one vertical scroll.
          // Desktop gives the directory its own viewport beside a fixed header.
          if (constraints.maxWidth < AppBreakpoints.adminDesktopShell) {
            return RefreshIndicator(
              onRefresh: widget.onRefresh,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [...header, directory],
                ),
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...header,
              Expanded(
                child: RefreshIndicator(
                  onRefresh: widget.onRefresh,
                  child: directory,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
