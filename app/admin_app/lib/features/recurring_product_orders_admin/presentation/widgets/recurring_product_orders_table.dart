import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/recurring_product_orders_admin/domain/entities/admin_recurring_product_schedule.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class RecurringProductOrdersTable extends StatelessWidget {
  const RecurringProductOrdersTable({
    super.key,
    required this.schedules,
    required this.customerLabel,
    required this.scheduleLabel,
    required this.productsLabel,
    required this.branchLabel,
    required this.nextOccurrenceLabel,
    required this.estimatedValueLabel,
    required this.statusLabel,
    required this.statusColor,
    required this.onOpen,
  });

  final List<AdminRecurringProductSchedule> schedules;
  final String Function(AdminRecurringProductSchedule) customerLabel;
  final String Function(AdminRecurringProductSchedule) scheduleLabel;
  final String Function(AdminRecurringProductSchedule) productsLabel;
  final String Function(AdminRecurringProductSchedule) branchLabel;
  final String Function(AdminRecurringProductSchedule) nextOccurrenceLabel;
  final String Function(AdminRecurringProductSchedule) estimatedValueLabel;
  final String Function(String) statusLabel;
  final Color Function(String) statusColor;
  final ValueChanged<AdminRecurringProductSchedule> onOpen;

  static const _actionWidth = AppSizes.px40;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = math
          .min(math.max(constraints.maxWidth, 1120), 1600)
          .toDouble();
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width,
          child: SingleChildScrollView(
            child: Column(
              children: [
                const _Header(),
                for (final schedule in schedules)
                  _Row(
                    schedule: schedule,
                    customer: customerLabel(schedule),
                    plan: scheduleLabel(schedule),
                    products: productsLabel(schedule),
                    branch: branchLabel(schedule),
                    nextOccurrence: nextOccurrenceLabel(schedule),
                    estimate: estimatedValueLabel(schedule),
                    status: statusLabel(schedule.status),
                    statusColor: statusColor(schedule.status),
                    onTap: () => onOpen(schedule),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  static Widget _headerCell(String value, bool dark) => Text(
    value,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
      fontSize: AppFontSizes.size10,
      fontWeight: AppFontWeights.medium,
      height: AppTextHeights.line1_5,
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.px38),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      decoration: BoxDecoration(
        color: dark ? AppColor.darkSurfaceContainer : AppColor.adminTableHeader,
        border: Border.all(
          color: dark ? AppColor.darkBorder : AppColor.adminTableBorder,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: RecurringProductOrdersTable._headerCell(
              S.recurringCustomer,
              dark,
            ),
          ),
          Expanded(
            flex: 3,
            child: RecurringProductOrdersTable._headerCell(
              S.recurringFrequency,
              dark,
            ),
          ),
          Expanded(
            flex: 4,
            child: RecurringProductOrdersTable._headerCell(
              S.recurringProducts,
              dark,
            ),
          ),
          Expanded(
            flex: 2,
            child: RecurringProductOrdersTable._headerCell(
              S.recurringBranch,
              dark,
            ),
          ),
          Expanded(
            flex: 3,
            child: RecurringProductOrdersTable._headerCell(
              S.recurringNextOccurrence,
              dark,
            ),
          ),
          Expanded(
            flex: 2,
            child: RecurringProductOrdersTable._headerCell(
              S.recurringEstimatedOrderValue,
              dark,
            ),
          ),
          Expanded(
            flex: 2,
            child: RecurringProductOrdersTable._headerCell(S.status, dark),
          ),
          const SizedBox(width: RecurringProductOrdersTable._actionWidth),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.schedule,
    required this.customer,
    required this.plan,
    required this.products,
    required this.branch,
    required this.nextOccurrence,
    required this.estimate,
    required this.status,
    required this.statusColor,
    required this.onTap,
  });

  final AdminRecurringProductSchedule schedule;
  final String customer;
  final String plan;
  final String products;
  final String branch;
  final String nextOccurrence;
  final String estimate;
  final String status;
  final Color statusColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    final subtle = dark ? AppColor.darkTextSecondary : AppColor.adminSubtle;
    final date = dark ? AppColor.darkTextSecondary : AppColor.adminDate;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return Material(
      color: AppColor.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSizes.px64),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: dark ? AppColor.darkBorder : AppColor.adminRowBorder,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: body,
                        fontSize: AppFontSizes.size11,
                        fontWeight: AppFontWeights.bold,
                        height: AppTextHeights.line1_5,
                      ),
                    ),
                    if (schedule.customerPhone?.isNotEmpty == true)
                      Text(
                        schedule.customerPhone!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subtle,
                          fontSize: AppFontSizes.size9,
                          height: AppTextHeights.line1_5,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      schedule.name?.trim().isNotEmpty == true
                          ? schedule.name!
                          : plan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: body,
                        fontSize: AppFontSizes.size11,
                        fontWeight: AppFontWeights.semiBold,
                        height: AppTextHeights.line1_5,
                      ),
                    ),
                    Text(
                      plan,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: subtle,
                        fontSize: AppFontSizes.size9,
                        height: AppTextHeights.line1_5,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: Text(
                  products,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: body,
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  branch,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: body,
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Text(
                  nextOccurrence,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: date,
                    fontSize: AppFontSizes.size9_5,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  estimate,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: body,
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.semiBold,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AdminStatusBadge(label: status, color: statusColor),
                ),
              ),
              SizedBox(
                width: RecurringProductOrdersTable._actionWidth,
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Tooltip(
                    message: S.recurringDetails,
                    child: AppIcon(
                      rtl ? AppIcons.arrowLeft01 : AppIcons.arrowRight01,
                      size: AppSizes.px16,
                      color: AppColor.adminMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
