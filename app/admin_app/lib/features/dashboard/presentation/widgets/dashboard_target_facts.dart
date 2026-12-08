import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/dashboard/domain/entities/admin_dashboard_metrics.dart';
import 'package:admin_app/features/dashboard/domain/entities/dashboard_insights.dart';
import 'package:admin_app/features/dashboard/presentation/widgets/dashboard_target_gap.dart';
import 'package:admin_app/shared/widgets/admin_labeled_value.dart';
import 'package:admin_app/shared/widgets/admin_progress_bar.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

/// رقما الهدف والمُحقَّق أمام بعضهما، وشريطٌ يقيس أحدهما بالآخر.
///
/// النسبة تُقال مرة في الحلقة، وهنا يُطبع أساسها: رقمٌ واحد بلا مقارَنته يترك
/// الأدمن يسأل «من كم؟». والشريط لا يتجاوز آخره، والتخطّي يُقال بنصّ تحته لا
/// بشريط ينساب خارج البطاقة.
class DashboardTargetFacts extends StatelessWidget {
  const DashboardTargetFacts({super.key, required this.metrics});

  final AdminDashboardMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final target = metrics.monthlyRevenueTarget ?? 0;
    final progress = metrics.targetProgress ?? 0;
    final reached = metrics.monthRevenue >= target;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: AdminLabeledValue(
                label: S.dashboardTargetTitle,
                child: _amount(theme, target),
              ),
            ),
            const SizedBox(width: AppSizes.px12),
            // المبيعات الحالية تلتصق بالحافة اليسرى للبطاقة (نهاية السطر في العربية)،
            // فيقرأ الأدمن الرقمين كل واحد على طرف: الهدف يمينًا والمُحقَّق يسارًا.
            Flexible(
              child: AdminLabeledValue(
                label: S.dashboardCurrentSales,
                crossAxisAlignment: CrossAxisAlignment.end,
                child: _amount(theme, metrics.monthRevenue),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.px18),
        AdminProgressBar(
          value: progress,
          height: AppSizes.px8,
          color: reached ? AppColor.trendPositive : AppColor.adminAccent,
        ),
        const SizedBox(height: AppSizes.px12),
        DashboardTargetGap(
          reached: reached,
          remaining: target - metrics.monthRevenue,
        ),
      ],
    );
  }

  Widget _amount(ThemeData theme, double value) {
    final color = adminAmountColor(theme);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            localizeDigits(formatAmount(value)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: AppFontSizes.size13,
              fontWeight: AppFontWeights.semiBold,
              height: AppTextHeights.line1_4,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.px6),
        CurrencyIcon(size: AppSizes.px15, color: color),
      ],
    );
  }
}
