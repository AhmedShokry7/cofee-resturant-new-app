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
      MaterialPageRoute<void>(
        builder: (_) =>
            LoyaltyRewardsPage(onRedeem: (reward) => _redeem(context, reward)),
      ),
    );
    context.read<LoyaltyCubit>().load();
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
    messenger.showSnackBar(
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
          ScaffoldMessenger.of(context).showSnackBar(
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
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          S.loyaltyNoRewards,
                          style: AppFonts.regular14(context),
                        ),
                        SizedBox(height: AppSpacing.sm),
                        CustomTextButton(
                          onPressed: () => Navigator.of(context)
                              .pushNamedAndRemoveUntil(
                                MainPage.routeName,
                                (_) => false,
                                arguments: 'categories',
                              ),
                          child: DesignText(
                            S.loyaltyBrowseMenu,
                            page: 'loyalty',
                            label: 'loyaltyBrowseMenu',
                          ),
                        ),
                      ],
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
                        MaterialPageRoute<void>(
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
  });

  final int balance;
  final String earnText;
  final String accountText;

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
            padding: EdgeInsets.all(AppSpacing.xl * spacingFactor),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        S.yourBalance,
                        style: AppFonts.regular14(context)
                            .copyWith(color: muted),
                      ),
                    ),
                    // شارة هدية دائرية كزرّي الولاء والجرس في الهيدر:
                    // سطح أبيض مخفف وحدّ حلقي وأيقونة بيضاء.
                    Container(
                      width: AppSizes.px44,
                      height: AppSizes.px44,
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
                        size: AppSizes.px22,
                        color: AppColor.whiteColor,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.xs * spacingFactor),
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
  const _HistoryTile({required this.title, required this.points});

  final String title;
  final int points;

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
          Expanded(child: Text(title, style: AppFonts.medium14(context))),
          Text(
            '${earned ? '+' : ''}$points',
            style: AppFonts.semiBold14(context).copyWith(
              color: earned ? AppColor.greenColor : AppColor.primaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
