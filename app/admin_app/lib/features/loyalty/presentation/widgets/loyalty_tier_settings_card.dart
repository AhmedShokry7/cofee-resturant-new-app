import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_tier_threshold.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

class LoyaltyTierSettingsCard extends StatelessWidget {
  const LoyaltyTierSettingsCard({
    super.key,
    required this.tiers,
    required this.canManage,
    required this.onEdit,
  });

  final List<AdminLoyaltyTierThreshold> tiers;
  final bool canManage;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ordered = [...tiers]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppIcon(
                AppIcons.star,
                size: AppSizes.px18,
                color: AppColor.adminAccent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  S.loyaltyTierSettingsTitle,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size12,
                    fontWeight: AppFontWeights.bold,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ),
              if (canManage)
                TextButton.icon(
                  onPressed: onEdit,
                  icon: AppIcon(AppIcons.edit01, size: AppSizes.px16),
                  label: Text(S.loyaltyTierSettingsEdit),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            S.loyaltyTierSettingsDescription,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size9_5,
              height: AppTextHeights.line1_5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [for (final item in ordered) _TierChip(tier: item)],
          ),
        ],
      ),
    );
  }
}

class _TierChip extends StatelessWidget {
  const _TierChip({required this.tier});

  final AdminLoyaltyTierThreshold tier;

  String get _label => switch (tier.tier) {
    'bronze' => S.loyaltyTierBronze,
    'silver' => S.loyaltyTierSilver,
    'gold' => S.loyaltyTierGold,
    'platinum' => S.loyaltyTierPlatinum,
    _ => tier.tier,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minimum = tier.minimumLifetimePoints;
    final value = tier.tier == 'bronze'
        ? S.loyaltyTierBronzeStartsAtZero
        : minimum == null
        ? S.loyaltyTierNotConfigured
        : S.loyaltyPoints(minimum);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: adminCardBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _label,
            style: TextStyle(
              color: adminBodyColor(theme),
              fontSize: AppFontSizes.size10,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          Text(
            localizeDigits(value),
            style: TextStyle(
              color: minimum == null && tier.tier != 'bronze'
                  ? adminMutedColor(theme)
                  : adminHeadingColor(theme),
              fontSize: AppFontSizes.size9,
            ),
          ),
        ],
      ),
    );
  }
}
