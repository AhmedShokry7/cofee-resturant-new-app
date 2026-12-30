import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/recurring_product_orders_admin/domain/entities/admin_recurring_product_schedule.dart';
import 'package:admin_app/shared/widgets/admin_metric_card.dart';

class RecurringProductOrdersMetricsCards extends StatelessWidget {
  const RecurringProductOrdersMetricsCards({
    super.key,
    required this.schedules,
  });

  final List<AdminRecurringProductSchedule> schedules;

  @override
  Widget build(BuildContext context) {
    final active = schedules.where((schedule) => schedule.status == 'active');
    final awaiting = schedules.fold<int>(
      0,
      (total, schedule) => total + schedule.pendingCount,
    );
    final unavailableProducts = schedules.fold<int>(
      0,
      (total, schedule) =>
          total + schedule.items.where((item) => !item.available).length,
    );
    final cards = <_MetricData>[
      _MetricData(
        label: S.recurringMetricSchedules,
        value: schedules.length,
        icon: AppIcons.repeat,
        iconBackground: AppColor.adminInfoSurface,
        iconColor: AppColor.adminInfo,
      ),
      _MetricData(
        label: S.recurringMetricActive,
        value: active.length,
        icon: AppIcons.checkmarkCircle02,
        iconBackground: AppColor.tintGreenSurface,
        iconColor: AppColor.trendPositive,
      ),
      _MetricData(
        label: S.recurringMetricAwaiting,
        value: awaiting,
        icon: AppIcons.alarmClock,
        iconBackground: AppColor.adminWarningSurface,
        iconColor: AppColor.adminWarning,
      ),
      _MetricData(
        label: S.recurringMetricUnavailableProducts,
        value: unavailableProducts,
        icon: AppIcons.alert,
        iconBackground: AppColor.tintRoseSurface,
        iconColor: AppColor.errorColor,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < AppBreakpoints.wideLayout
            ? 2
            : 4;
        final cardWidth =
            (constraints.maxWidth - AppSpacing.sm * (columns - 1)) / columns;
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: AdminMetricCard(
                  label: card.label,
                  value: '${card.value}',
                  icon: card.icon,
                  iconBackground: card.iconBackground,
                  iconColor: card.iconColor,
                  caption: S.recurringMetricsPageScope,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MetricData {
  const _MetricData({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
}
