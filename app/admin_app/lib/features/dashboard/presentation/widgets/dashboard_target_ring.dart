import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/shared/widgets/admin_progress_ring.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// حلقة نسبة الشهر المنقضية من هدفه.
///
/// النسبة من رقمي القاعدة قسمةً، وهي تُقصّ عند تمام الحلقة: منجاوزٌ هدفه تُقال
/// بتمام الحلقة لا بحلقة تخرج من البطاقة. والـ١٠٠٪ تُطبع كما تحسبها `formatPercent`
/// لا كما تُقرَّب للعين، فلا تُقرأ نسبةٌ رقمين.
///
/// الرقم يعدّ مع القوس في المدة والمنحنى نفسيهما، فيصل الاثنان معًا إلى النسبة
/// ولا يسبق أحدهما الآخر.
class DashboardTargetRing extends StatelessWidget {
  const DashboardTargetRing({
    super.key,
    required this.progress,
    required this.reached,
  });

  /// نسبة المحقَّق من الهدف، بين ٠ و١ كما حسبها العرض من رقمين.
  final double progress;

  /// بلوغ الهدف يقلب لون الحلقة: الأخضر خبرٌ، والانتظار بعده ضجيج.
  final bool reached;

  static const double _size = 184;
  static const double _stroke = AppSizes.px10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = reached ? AppColor.trendPositive : AppColor.adminAccent;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AdminProgressRing(
      value: progress,
      size: _size,
      strokeWidth: _stroke,
      color: ink,
      duration: AppDimensions.targetRingRevealDuration,
      child: Container(
        width: _size - (_stroke + AppSizes.px10) * 2,
        height: _size - (_stroke + AppSizes.px10) * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: adminTintedSurfaceColor(theme),
        ),
        alignment: Alignment.center,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: progress),
          duration: reduceMotion
              ? Duration.zero
              : AppDimensions.targetRingRevealDuration,
          curve: AppMotion.emphasized,
          builder: (context, animated, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatPercent(animated * 100),
                maxLines: 1,
                style: TextStyle(
                  color: adminHeadingColor(theme),
                  fontSize: AppFontSizes.size31,
                  fontWeight: AppFontWeights.bold,
                  height: AppTextHeights.line1_2,
                ),
              ),
              Text(
                S.dashboardOfTarget,
                maxLines: 1,
                style: TextStyle(
                  color: adminMutedColor(theme),
                  fontSize: AppFontSizes.size11,
                  height: AppTextHeights.line1_3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
