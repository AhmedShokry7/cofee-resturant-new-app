import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/loyalty/data/model/reward_model.dart';
import 'package:new_coffee/features/menu/presentation/views/widgets/product_image.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';

class RewardCard extends StatelessWidget {
  const RewardCard({
    super.key,
    required this.reward,
    required this.locked,
    this.busy = false,
    this.redeeming = false,
    this.onRedeem,
  });

  final RewardModel reward;
  final bool locked;

  /// Another reward is being spent, so this card cannot start a second spend.
  final bool busy;
  final bool redeeming;
  final VoidCallback? onRedeem;

  @override
  Widget build(BuildContext context) {
    // A reward that cannot be redeemed yet is set below the redeemable ones by
    // its own surface, never by an Opacity over the subtree: dimming the whole
    // card to 55% takes the title and the points cost below the contrast a
    // customer needs to read them.
    final theme = context.maybeRead<DesignCubit>()?.state.theme;
    final radiusFactor = theme?.radiusScale.factor ?? 1;
    final spacingFactor = theme?.spacingScale.factor ?? 1;
    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.md * spacingFactor),
      padding: EdgeInsets.all(AppSpacing.md * spacingFactor),
      decoration: BoxDecoration(
        color: locked ? AppColor.lightGreyColor : AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r16 * radiusFactor),
        border: Border.all(color: AppColor.borderColor),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(
              AppDimensions.cardRadius * radiusFactor,
            ),
            child: SizedBox(
              height: AppSizes.px56,
              width: AppSizes.px56,
              child: _RewardThumb(reward: reward, muted: locked),
            ),
          ),
          SizedBox(width: AppSpacing.md * spacingFactor),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reward.name,
                  style: AppFonts.semiBold16(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: AppSpacing.xs * spacingFactor),
                Row(
                  children: [
                    if (reward.type != RewardTargetType.product) ...[
                      _RewardTypeBadge(type: reward.type, muted: locked),
                      SizedBox(width: AppSpacing.xs * spacingFactor),
                    ],
                    Flexible(
                      child: Text(
                        S.points(reward.pointsCost),
                        style: AppFonts.medium14(context)
                            .copyWith(color: context.customerPrimary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: AppSpacing.sm * spacingFactor),
          if (locked)
            Text(
              S.locked,
              style: AppFonts.medium14(context)
                  .copyWith(color: context.customerOnSurfaceVariant),
            )
          else
            Semantics(
              button: true,
              enabled: !busy,
              liveRegion: redeeming,
              // Naming the reward as well as the action, because several of
              // these cards sit one under another.
              label:
                  '${redeeming ? S.redeemingReward : S.redeem}: ${reward.name}',
              child: Material(
                color: context.customerPrimary,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: InkWell(
                  // The spend this tap starts is already in flight.
                  onTap: busy ? null : onRedeem,
                  // Ink that stops at the pill instead of splashing a
                  // rectangle behind rounded ends.
                  customBorder: const StadiumBorder(),
                  child: Container(
                    alignment: Alignment.center,
                    // The pill is the only way to spend this reward, so it is a
                    // full target rather than a line of text.
                    constraints: const BoxConstraints(
                      minHeight: AppDimensions.tapTargetMin,
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal:
                          (redeeming ? AppSpacing.sm : AppSpacing.lg) *
                          spacingFactor,
                    ),
                    child: AnimatedSwitcher(
                      duration: DesignMotionScope.isReduced(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                      child: redeeming
                          ? DesignMotionScope.isReduced(context)
                                ? Text(
                                    S.redeemingReward,
                                    key: const ValueKey('processing'),
                                    style: AppFonts.medium14(context).copyWith(
                                      color: context.customerOnPrimary,
                                    ),
                                  )
                                : SizedBox(
                                    key: const ValueKey('redeeming'),
                                    width: AppSizes.px18,
                                    height: AppSizes.px18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.customerOnPrimary,
                                      semanticsLabel: S.redeemingReward,
                                    ),
                                  )
                          : Text(
                              S.redeem,
                              key: const ValueKey('redeem'),
                              style: AppFonts.medium14(context)
                                  .copyWith(color: context.customerOnPrimary),
                            ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RewardThumb extends StatelessWidget {
  const _RewardThumb({required this.reward, required this.muted});

  final RewardModel reward;

  /// A reward that is not available yet has its picture pushed back; its words
  /// stay at full strength.
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final iconColor = muted
        ? context.customerOnSurfaceVariant
        : context.customerPrimary;
    final product = reward.product;
    if (product != null) return ProductImageView(product: product);
    final image = reward.image;
    if (image != null) return DbImage(image: image, iconSize: AppSizes.px22);
    return ColoredBox(
      color: context.customerPrimary.withValues(
        alpha: AppOpacity.subtleSurface,
      ),
      child: Center(
        child: Icon(
          _rewardTypeIcon(reward.type),
          color: iconColor,
          size: AppIconSize.xxl,
        ),
      ),
    );
  }
}

class _RewardTypeBadge extends StatelessWidget {
  const _RewardTypeBadge({required this.type, required this.muted});

  final RewardTargetType type;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final tint = muted
        ? context.customerOnSurfaceVariant
        : context.customerPrimary;
    final theme = context.maybeRead<DesignCubit>()?.state.theme;
    final radiusFactor = theme?.radiusScale.factor ?? 1;
    final spacingFactor = theme?.spacingScale.factor ?? 1;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: (AppSpacing.xs + AppSpacing.xxs) * spacingFactor,
        vertical: AppSizes.px1,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: AppOpacity.subtleSurface),
        borderRadius: BorderRadius.circular(AppRadius.r6 * radiusFactor),
      ),
      child: Text(
        switch (type) {
          RewardTargetType.bundle => S.bundleLabel,
          RewardTargetType.plan => S.subscriptionLabel,
          RewardTargetType.product => '',
        },
        style: AppFonts.regular12(context)
            .copyWith(color: tint, fontWeight: AppFontWeights.semiBold),
      ),
    );
  }
}

IconData _rewardTypeIcon(RewardTargetType type) => switch (type) {
  RewardTargetType.product => AppIcons.coffee,
  RewardTargetType.bundle => AppIcons.gift,
  RewardTargetType.plan => AppIcons.refresh,
};
