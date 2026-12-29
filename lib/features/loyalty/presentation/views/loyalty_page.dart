import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/loyalty/data/model/reward_model.dart';
import 'package:new_coffee/features/loyalty/data/model/loyalty_tier_threshold.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_history_page.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_rewards_page.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/loyalty/presentation/views/widgets/reward_card.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/shared/widgets/shimmer/page_skeletons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';

class LoyaltyPage extends StatefulWidget {
  const LoyaltyPage({super.key});

  static const routeName = "loyaltyRoute";

  @override
  State<LoyaltyPage> createState() => _LoyaltyPageState();
}

class _LoyaltyPageState extends State<LoyaltyPage> {
  static const _previewCount = 3;

  void _openRewards(BuildContext context, List<RewardModel> rewards) {
    Navigator.of(context).push(
      CustomerPageRoute<void>(
        builder: (_) =>
            LoyaltyRewardsPage(onRedeem: (reward) => _redeem(context, reward)),
      ),
    );
  }

  Future<void> _redeem(BuildContext context, RewardModel reward) async {
    final loyalty = context.read<LoyaltyCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final wasGuest = loyalty.state.isGuest;
    // Read before the wait, and only for the path that uses it: a guest spend
    // puts the product in the device cart, while a signed-in spend is fulfilled
    // by the server and needs no cart at all.
    final cart = wasGuest ? context.read<CartCubit>() : null;
    final outcome = await loyalty.redeem(reward);
    // The tap that is still in flight answers this reward with its own
    // message, so a second one says nothing rather than repeating it.
    if (outcome == RedeemOutcome.inProgress) return;

    if (outcome == RedeemOutcome.redeemed && wasGuest) {
      // Signed-in redemption is fulfilled by the server: a product or bundle
      // becomes a free pickup order and a plan starts a subscription. Guests
      // only have the device cart and can redeem product rewards.
      final product = reward.product;
      if (product != null) {
        cart?.add(product, unitPrice: 0, note: S.loyaltyRewardNote);
      }
    }
    messenger.showAppToast(
      SnackBar(content: Text(_redeemMessage(outcome, reward, wasGuest))),
    );
  }

  /// One sentence per outcome, in the customer's language.
  ///
  /// The backend's own words are never printed, and a failure of the network is
  /// never described as a shortage of points.
  static String _redeemMessage(
    RedeemOutcome outcome,
    RewardModel reward,
    bool wasGuest,
  ) => switch (outcome) {
    // Unreachable: the caller returns before building a message for it.
    RedeemOutcome.inProgress => '',
    RedeemOutcome.redeemed =>
      wasGuest ? S.enjoyReward(reward.name) : _successMessage(reward),
    RedeemOutcome.notEnoughPoints => S.notEnoughPoints,
    RedeemOutcome.needsBranch => S.selectBranchBeforeRedeeming,
    RedeemOutcome.requiresAccount => S.rewardRequiresAccount,
    RedeemOutcome.refused => S.couldNotRedeemReward,
  };

  static String _successMessage(RewardModel reward) => switch (reward.type) {
    RewardTargetType.plan => S.rewardSubscriptionActivated(reward.name),
    RewardTargetType.product ||
    RewardTargetType.bundle => S.rewardOrderCreated(reward.name),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(
          S.loyaltyPoints,
          page: 'loyalty',
          label: 'loyaltyPoints',
        ),
      ),
      body: BlocListener<LoyaltyCubit, LoyaltyState>(
        // The rewards are public reference rows; when they arrived but the
        // wallet did not, the page has something to show and only the balance
        // needs a word of warning.
        listenWhen: (previous, current) =>
            current.error != null && current.error != previous.error,
        listener: (context, state) {
          if (state.rewards.isEmpty) return;
          // What the server said stays out of the sentence — the customer needs
          // to know the points on screen may be old, not which table refused.
          ScaffoldMessenger.of(context).showAppToast(
            SnackBar(
              content: DesignText(
                S.couldNotRefreshWallet,
                page: 'loyalty',
                label: 'couldNotRefreshWallet',
              ),
            ),
          );
        },
        child: BlocBuilder<LoyaltyCubit, LoyaltyState>(
          builder: (context, state) {
            if (state.isLoading && state.rewards.isEmpty) {
              return const LoyaltyLoadingView();
            }
            // A wallet the server would not answer is not a customer who has
            // no points: showing the empty reward list would tell them to keep
            // collecting when there is nothing to collect from.
            if (state.error != null && state.rewards.isEmpty) {
              return EmptyState(
                icon: AppIcons.gift,
                title: S.couldNotLoadLoyalty,
                actionLabel: S.retry,
                onAction: () => context.read<LoyaltyCubit>().load(),
              );
            }
            final unlocked = state.rewards
                .where((reward) => reward.affordable(state.balance))
                .toList();
            final locked = state.rewards
                .where((reward) => !reward.affordable(state.balance))
                .toList();
            final visibleUnlocked = unlocked.take(_previewCount).toList();
            final visibleLocked = locked.take(_previewCount).toList();
            final visibleHistory = state.transactions
                .take(_previewCount)
                .toList();
            return ListView(
              padding: AppLayout.pageBody,
              children: [
                _BalanceCard(
                  balance: state.balance,
                  earnText: _earnText(state),
                  accountText: state.isGuest
                      ? S.guestWalletDevice
                      : S.lifetimePoints(state.tierLabel, state.lifetimePoints),
                  tierCode: state.tier,
                  lifetimePoints: state.lifetimePoints,
                  tiers: state.tiers,
                ),
                SizedBox(height: AppSpacing.xl),
                _SectionHeading(
                  title: unlocked.isEmpty
                      ? S.keepCollectingToUnlock
                      : S.yourPointsUnlock,
                  subtitle: S.loyaltyProductRewardsCount(
                    unlocked.where((reward) => reward.isProduct).length,
                  ),
                  action: state.rewards.isEmpty
                      ? null
                      : CustomTextButton(
                          onPressed: () => _openRewards(context, state.rewards),
                          child: DesignText(
                            S.loyaltyShowAll,
                            page: 'loyalty',
                            label: 'loyaltyShowAll',
                          ),
                        ),
                ),
                SizedBox(height: AppSpacing.md),
                if (unlocked.isEmpty && state.rewards.isEmpty)
                  _LoyaltyEmptyState(
                    onExplore: () => Navigator.of(context)
                        .pushNamedAndRemoveUntil(
                          MainPage.routeName,
                          (_) => false,
                          arguments: 'categories',
                        ),
                  ),
                for (final reward in visibleUnlocked)
                  RewardCard(
                    reward: reward,
                    locked: false,
                    // One spend at a time: the reward that is being answered
                    // cannot be answered again.
                    busy: state.isRedeeming,
                    redeeming: state.redeemingRewardId == reward.id,
                    onRedeem: () => _redeem(context, reward),
                  ),
                if (locked.isNotEmpty) ...[
                  SizedBox(height: AppSpacing.md),
                  _SectionHeading(
                    title: S.keepCollecting,
                    subtitle: S.loyaltyProductRewardsCount(
                      locked.where((reward) => reward.isProduct).length,
                    ),
                    action: CustomTextButton(
                      onPressed: () => _openRewards(context, state.rewards),
                      child: DesignText(
                        S.loyaltyShowAll,
                        page: 'loyalty',
                        label: 'loyaltyShowAll',
                      ),
                    ),
                  ),
                  SizedBox(height: AppSpacing.md),
                  for (final reward in visibleLocked)
                    RewardCard(reward: reward, locked: true),
                ],
                if (state.transactions.isNotEmpty) ...[
                  SizedBox(height: AppSpacing.md),
                  _SectionHeading(
                    title: S.history,
                    subtitle: S.loyaltyHistoryCount(state.transactions.length),
                    action: CustomTextButton(
                      onPressed: () => Navigator.of(context).push(
                        CustomerPageRoute<void>(
                          builder: (_) => const LoyaltyHistoryPage(),
                        ),
                      ),
                      child: DesignText(
                        S.loyaltyShowAll,
                        page: 'loyalty',
                        label: 'loyaltyShowAll',
                      ),
                    ),
                  ),
                  SizedBox(height: AppSpacing.md),
                  for (final transaction in visibleHistory)
                    _HistoryTile(
                      title: transaction.title,
                      points: transaction.points,
                      date: transaction.date,
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  static String _earnText(LoyaltyState state) {
    final rate = state.pointsPerCurrencyUnit;
    if (rate == null) return S.earnRateUnavailable;
    final formatted = rate == rate.roundToDouble()
        ? rate.toInt().toString()
        : rate.toString();
    return S.earnRate(formatted, state.currencyCode);
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text(title, style: AppFonts.semiBold18(context))),
          ?action,
        ],
      ),
      SizedBox(height: AppSpacing.xs),
      Text(
        subtitle,
        style: AppFonts.regular12(context).copyWith(color: AppColor.greyColor),
      ),
    ],
  );
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balance,
    required this.earnText,
    required this.accountText,
    required this.tierCode,
    required this.lifetimePoints,
    required this.tiers,
  });

  final int balance;
  final String earnText;
  final String accountText;
  final String tierCode;
  final int lifetimePoints;
  final List<LoyaltyTierThreshold> tiers;

  @override
  Widget build(BuildContext context) {
    final theme = context.maybeRead<DesignCubit>()?.state.theme;
    final radiusFactor = theme?.radiusScale.factor ?? 1;
    final spacingFactor = theme?.spacingScale.factor ?? 1;
    final muted = AppColor.whiteColor.withValues(alpha: 0.85);
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // Not const: the brand colours are read from the CMS at start-up, so a
        // const gradient would freeze the values the app shipped with.
        // تدرج قطري ككارت الباقة الداكن: عمقٌ على السطح بدل شريط مسطح.
        gradient: LinearGradient(
          colors: [AppColor.primaryColor, AppColor.primaryColorEnd],
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
        ),
        borderRadius: BorderRadius.circular(AppRadius.r20 * radiusFactor),
      ),
      child: Stack(
        children: [
          // زخارف خافتة بنفس لغة الهيدر وكارد الباقة: دائرة ممتلئة
          // في زاوية النهاية العليا وحلقة في زاوية البداية السفلى،
          // كلتاهما بيضاء بشفافيات بالغة الضعف ومقصوصتان بالحواف.
          PositionedDirectional(
            top: -AppSizes.px28,
            end: -AppSizes.px20,
            child: _BalanceDecorCircle(size: AppSizes.px96, filled: true),
          ),
          PositionedDirectional(
            bottom: -AppSizes.px20,
            start: -AppSizes.px16,
            child: _BalanceDecorCircle(size: AppSizes.px64),
          ),
          // الحشو على المحتوى وحده لا على الكارت كله: الزخارف تصل
          // إلى حواف الكارد وزواياه فلا يبدو بينها وبين الحافة فراغ.
          Padding(
            padding: EdgeInsets.all(AppSpacing.lg * spacingFactor),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      S.yourBalance,
                      style: AppFonts.regular14(context).copyWith(color: muted),
                    ),
                    Container(
                      width: AppSizes.px36,
                      height: AppSizes.px36,
                      decoration: BoxDecoration(
                        color: AppColor.onPrimarySurface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColor.onPrimaryRing,
                          width: AppSizes.px1,
                        ),
                      ),
                      child: Icon(
                        AppIcons.gift,
                        size: AppSizes.px18,
                        color: AppColor.whiteColor,
                      ),
                    ),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$balance',
                      style: AppFonts.semiBold32(context)
                          .copyWith(color: AppColor.whiteColor),
                    ),
                    SizedBox(width: AppSpacing.xs * spacingFactor),
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: AppSpacing.xs * spacingFactor,
                      ),
                      child: Text(
                        S.pointsWord,
                        style: AppFonts.medium16(context)
                            .copyWith(color: muted),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.sm * spacingFactor),
                _BalanceInfoRow(
                  icon: AppIcons.star,
                  text: earnText,
                  color: muted,
                ),
                SizedBox(height: AppSpacing.xxs * spacingFactor),
                _BalanceInfoRow(
                  icon: AppIcons.wallet,
                  text: accountText,
                  color: muted,
                ),
                SizedBox(height: AppSpacing.md * spacingFactor),
                _TierProgress(
                  tier: tierCode,
                  lifetimePoints: lifetimePoints,
                  tiers: tiers,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// سطر معلومة واحدة في كارد الرصيد: أيقونة صغيرة بيضاء خافتة بجانب
/// نصها على سطر واحد.
class _BalanceInfoRow extends StatelessWidget {
  const _BalanceInfoRow({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: AppSizes.px16, color: color),
        SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: AppFonts.regular12(context).copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// دائرة زخرفية خافتة في خلفية كارد الرصيد.
class _BalanceDecorCircle extends StatelessWidget {
  const _BalanceDecorCircle({required this.size, this.filled = false});

  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final faint = AppColor.whiteColor.withValues(alpha: filled ? 0.08 : 0.14);
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? faint : AppColor.transparent,
          border: filled
              ? null
              : Border.all(color: faint, width: AppSizes.px1_5),
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.title,
    required this.points,
    required this.date,
  });

  final String title;
  final int points;
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final earned = points >= 0;
    final theme = context.maybeRead<DesignCubit>()?.state.theme;
    final radiusFactor = theme?.radiusScale.factor ?? 1;
    final spacingFactor = theme?.spacingScale.factor ?? 1;
    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.sm * spacingFactor),
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md * spacingFactor,
        vertical: AppSpacing.sm * spacingFactor,
      ),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(
          AppDimensions.cardRadius * radiusFactor,
        ),
        border: Border.all(color: AppColor.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px44,
            height: AppSizes.px44,
            decoration: BoxDecoration(
              color: AppColor.primaryColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadius.r14),
            ),
            child: Icon(
              earned ? AppIcons.receipt : AppIcons.gift,
              color: AppColor.primaryColor,
              size: AppSizes.px20,
            ),
          ),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.medium14(context),
                ),
                SizedBox(height: AppSpacing.xxs),
                Text(
                  _formatLoyaltyDate(date),
                  style: AppFonts.regular12(context)
                      .copyWith(color: AppColor.greyColor),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: (earned ? AppColor.greenColor : AppColor.primaryColor)
                  .withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(AppRadius.r30),
            ),
            child: Text(
              '${earned ? '+' : ''}$points ${S.pointsWord}',
              style: AppFonts.semiBold14(context).copyWith(
                color: earned ? AppColor.greenColor : AppColor.primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The backend owns tier thresholds and the customer's current lifetime total;
/// both drive the progress rail and remaining points label.
class _TierProgress extends StatelessWidget {
  const _TierProgress({
    required this.tier,
    required this.lifetimePoints,
    required this.tiers,
  });

  final String tier;
  final int lifetimePoints;
  final List<LoyaltyTierThreshold> tiers;

  @override
  Widget build(BuildContext context) {
    final muted = AppColor.whiteColor.withValues(alpha: 0.85);
    final orderedTiers = [...tiers]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final activeIndex = orderedTiers.indexWhere(
      (item) => item.tier == tier.toLowerCase(),
    );
    final currentMinimum = activeIndex >= 0
        ? orderedTiers[activeIndex].minimumLifetimePoints ?? 0
        : 0;
    final nextTier = activeIndex >= 0 && activeIndex + 1 < orderedTiers.length
        ? orderedTiers[activeIndex + 1]
        : null;
    final nextMinimum = nextTier?.minimumLifetimePoints;
    final segmentProgress = nextMinimum == null || nextMinimum <= currentMinimum
        ? 0.0
        : ((lifetimePoints - currentMinimum) / (nextMinimum - currentMinimum))
              .clamp(0.0, 1.0);
    final progress = activeIndex < 0 || orderedTiers.length < 2
        ? 0.0
        : activeIndex == orderedTiers.length - 1
        ? 1.0
        : (activeIndex + segmentProgress) / (orderedTiers.length - 1);
    final reducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final railInset = AppSizes.px22;
            final railWidth = (constraints.maxWidth - railInset * 2).clamp(
              0.0,
              double.infinity,
            );
            return SizedBox(
              height: AppSizes.px40,
              child: Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  PositionedDirectional(
                    start: railInset,
                    end: railInset,
                    child: Container(
                      height: AppSizes.px4,
                      decoration: BoxDecoration(
                        color: AppColor.whiteColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(AppRadius.r4),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    start: railInset,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: progress),
                      duration: reducedMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, child) => Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SizedBox(
                          width: railWidth * value,
                          child: Container(
                            height: AppSizes.px4,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColor.brandGold,
                                  AppColor.paymentCardChampagne,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(AppRadius.r4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var index = 0; index < orderedTiers.length; index++)
                        Expanded(
                          child: Center(
                            child: _TierMarker(
                              tier: orderedTiers[index].tier,
                              configured:
                                  orderedTiers[index].minimumLifetimePoints !=
                                  null,
                              reached: activeIndex >= index,
                              current: activeIndex == index,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            for (var index = 0; index < orderedTiers.length; index++)
              Expanded(
                child: Text(
                  orderedTiers[index].label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.medium12(context).copyWith(
                    color: activeIndex == index
                        ? AppColor.paymentCardChampagne
                        : AppColor.whiteColor.withValues(
                            alpha: activeIndex > index ? 0.92 : 0.62,
                          ),
                  ),
                ),
              ),
          ],
        ),
        if (nextTier != null &&
            nextMinimum != null &&
            lifetimePoints < nextMinimum) ...[
          SizedBox(height: AppSpacing.sm),
          Text(
            S.loyaltyPointsUntilTier(
              nextMinimum - lifetimePoints,
              nextTier.label,
            ),
            textAlign: TextAlign.center,
            style: AppFonts.regular12(context).copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}

class _TierMarker extends StatelessWidget {
  const _TierMarker({
    required this.tier,
    required this.reached,
    required this.current,
    required this.configured,
  });

  final String tier;
  final bool reached;
  final bool current;
  final bool configured;

  Color get _tierColor => switch (tier) {
    'bronze' => AppColor.brandGold,
    'silver' => AppColor.whiteMuted,
    'gold' || 'platinum' => AppColor.paymentCardChampagne,
    _ => AppColor.whiteColor,
  };

  @override
  Widget build(BuildContext context) {
    final color = _tierColor;
    return AnimatedContainer(
      duration: MediaQuery.maybeOf(context)?.disableAnimations == true
          ? Duration.zero
          : const Duration(milliseconds: 250),
      width: current ? AppSizes.px40 : AppSizes.px36,
      height: current ? AppSizes.px40 : AppSizes.px36,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: reached ? color : AppColor.primaryColorEnd,
        border: Border.all(
          color: reached && configured
              ? color
              : AppColor.whiteColor.withValues(alpha: 0.5),
          width: current ? AppSizes.px2 : AppSizes.px1_5,
        ),
      ),
      child: Icon(
        AppIcons.star,
        size: AppSizes.px18,
        color: reached && configured
            ? AppColor.primaryColorEnd
            : AppColor.whiteColor,
      ),
    );
  }
}

class _LoyaltyEmptyState extends StatelessWidget {
  const _LoyaltyEmptyState({required this.onExplore});
  final VoidCallback onExplore;
  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: AppSpacing.lg),
    padding: EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: AppColor.paymentIvory,
      borderRadius: BorderRadius.circular(AppRadius.r22),
      border: Border.all(color: AppColor.paymentGoldEdge),
    ),
    child: Row(
      children: [
        Container(
          width: AppSizes.px64,
          height: AppSizes.px64,
          decoration: BoxDecoration(
            color: AppColor.paymentCardChampagne.withValues(alpha: 0.55),
            shape: BoxShape.circle,
          ),
          child: Icon(
            AppIcons.gift,
            color: AppColor.primaryColor,
            size: AppSizes.px32,
          ),
        ),
        SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(S.loyaltyNoRewards, style: AppFonts.semiBold14(context)),
              SizedBox(height: AppSpacing.xs),
              CustomTextButton(
                onPressed: onExplore,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: DesignText(
                        S.loyaltyBrowseMenu,
                        page: 'loyalty',
                        label: 'loyaltyBrowseMenu',
                      ),
                    ),
                    SizedBox(width: AppSpacing.xs),
                    Icon(AppIcons.forward, size: AppSizes.px16),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

String _formatLoyaltyDate(DateTime date) {
  final local = date.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${local.year}/${two(local.month)}/${two(local.day)}';
}
