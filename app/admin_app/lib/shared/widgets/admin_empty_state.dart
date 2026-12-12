import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';

/// The quiet icon and message an admin list shows when it has nothing to list.
class AdminEmptyState extends StatelessWidget {
  const AdminEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.hint,
    this.action,
    this.compact = false,
  });

  final IconData icon;
  final String message;

  /// فراغ مدمج داخل بطاقة: بلا حد أدنى نصف ارتفاع الشاشة، فيأخذ
  /// حجم محتواه الطبيعي فقط ويتمركز في مساحة بطاقته إن وُجدت.
  /// الافتراضي (صفحات كاملة) يبقي التمركز تحت الترويسة كما هو.
  final bool compact;

  /// A quieter second line that explains what the empty list is for.
  final String? hint;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    return LayoutBuilder(
      builder: (context, constraints) {
        final content = SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 38, color: muted.withValues(alpha: .6)),
              const SizedBox(height: AppSizes.px10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: muted,
                  fontSize: AppFontSizes.size12,
                  height: AppTextHeights.line1_5,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: AppSizes.px4),
                Text(
                  hint!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: muted.withValues(alpha: .8),
                    fontSize: AppFontSizes.size10,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: AppSizes.px4),
                action!,
              ],
            ],
          ),
        );

        // مساحة محددة (بطاقة أو نافذة أو لوحة): المحتوى يملؤها ويتمركز
        // وسطها. والمدمج لا يتمدد حين تكون المساحة مرنة (قياس صف البطاقات)
        // حتى لا يُقاس بارتفاع الصفحة كلها فتتضخم البطاقة.
        if (constraints.hasBoundedHeight) {
          return compact
              ? Align(heightFactor: 1, child: content)
              : Center(child: content);
        }

        // بطاقة مدمجة داخل عمود غير محدود: بطول محتواها فقط.
        if (compact) return content;

        // صفحة تمرّر عموديًا: يُحجز نصف شاشة ويتمركز المحتوى وسطها، بدل
        // أن يجلس في أعلاها ويترك فراغها كله أسفله.
        return Center(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .5,
            child: Center(child: content),
          ),
        );
      },
    );
  }
}
