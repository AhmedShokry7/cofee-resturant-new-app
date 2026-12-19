import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_overview.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_rule.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_tier_threshold.dart';
import 'package:admin_app/features/loyalty/presentation/widgets/loyalty_directory.dart';
import 'package:admin_app/features/loyalty/presentation/widgets/loyalty_metrics_cards.dart';
import 'package:admin_app/features/loyalty/presentation/widgets/loyalty_program_card.dart';
import 'package:admin_app/features/loyalty/presentation/widgets/loyalty_tier_settings_card.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_directory_page_layout.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';

class LoyaltyPageBody extends StatelessWidget {
  const LoyaltyPageBody({
    super.key,
    required this.overview,
    required this.directory,
    required this.canManage,
    required this.onAdd,
    required this.onEditRule,
    required this.tierThresholds,
    required this.onEditTiers,
    this.errorMessage,
    this.onRefresh,
    this.importProgress,
    this.exportProgress,
  });

  final AdminLoyaltyOverview overview;
  final LoyaltyDirectory directory;
  final bool canManage;
  final VoidCallback onAdd;
  final VoidCallback onEditRule;
  final List<AdminLoyaltyTierThreshold> tierThresholds;
  final VoidCallback onEditTiers;
  final String? errorMessage;
  final VoidCallback? onRefresh;
  final double? importProgress;
  final double? exportProgress;

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      child: LayoutBuilder(
        builder: (context, _) {
          // Phones cannot fit the header, metrics, rule card and a usable
          // directory at once, so the whole page scrolls and the directory
          // keeps a bounded height for its own lists.
          // السكرول على الصفحة كاملة: الترويسة والبطاقات والقائمة تتحرك
          // معًا، والقائمة تأخذ ارتفاعًا متجاوبًا مع مساحة الشاشة.

          final sections = <Widget>[
            AdminPageHeader(
              title: S.loyalty,
              subtitle: S.loyaltyDescription,
              actions: [
                if (canManage)
                  AdminCreateButton(
                    label: S.loyaltyAddReward,
                    onPressed: onAdd,
                  ),
              ],
              progress: importProgress ?? exportProgress,
              progressLabel: importProgress != null
                  ? S.importing
                  : S.exporting,
              footer: canManage ? null : const _ReadOnlyHint(),
            ),
            if (errorMessage != null)
              AdminInlineError(message: errorMessage!, onRetry: onRefresh),
            const SizedBox(height: AppSizes.px8),
            LoyaltyMetricsCards(overview: overview),
            const SizedBox(height: AppSpacing.md),
            _LoyaltySettingsCards(
              rule: overview.rule,
              tiers: tierThresholds,
              canManage: canManage,
              onEditRule: onEditRule,
              onEdit: onEditTiers,
            ),
            const SizedBox(height: AppSpacing.lg),
          ];
          return AdminDirectoryPageLayout(
            sections: sections,
            directory: directory,
            scrollOnNarrowWidth: true,
          );
        },
      ),
    );
  }
}

class _LoyaltySettingsCards extends StatelessWidget {
  static const double _sideBySideBreakpoint = 800;

  const _LoyaltySettingsCards({
    required this.rule,
    required this.tiers,
    required this.canManage,
    required this.onEditRule,
    required this.onEdit,
  });

  final AdminLoyaltyRule? rule;
  final List<AdminLoyaltyTierThreshold> tiers;
  final bool canManage;
  final VoidCallback onEditRule;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final program = LoyaltyProgramCard(
        rule: rule,
        canManage: canManage,
        onEdit: onEditRule,
        compactHeader: _programContentWidth(constraints.maxWidth) < 400,
        stackStats: _programContentWidth(constraints.maxWidth) < 640,
      );
      final membership = LoyaltyTierSettingsCard(
        tiers: tiers,
        canManage: canManage,
        onEdit: onEdit,
      );

      if (constraints.maxWidth < _sideBySideBreakpoint) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            program,
            const SizedBox(height: AppSpacing.md),
            membership,
          ],
        );
      }

      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 11, child: program),
            const SizedBox(width: AppSpacing.md),
            Expanded(flex: 9, child: membership),
          ],
        ),
      );
    },
  );

  double _programContentWidth(double availableWidth) {
    final cardWidth = availableWidth >= _sideBySideBreakpoint
        ? (availableWidth - AppSpacing.md) * 11 / 20
        : availableWidth;
    return cardWidth - (AppSpacing.lg * 2);
  }
}

class _ReadOnlyHint extends StatelessWidget {
  const _ReadOnlyHint();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          AppIcon(AppIcons.password, size: 14, color: adminMutedColor(theme)),
          const SizedBox(width: AppSizes.px6),
          Expanded(
            child: Text(
              S.loyaltyReadOnly,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size9_5,
                height: AppTextHeights.line1_5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
