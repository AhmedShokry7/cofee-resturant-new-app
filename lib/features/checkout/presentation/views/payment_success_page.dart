import 'dart:async';

import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_confetti/flutter_confetti.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/e_receipt_page.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/home/presentation/manager/home/home_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/shared/widgets/price_label.dart';

class PaymentSuccessPage extends StatefulWidget {
  const PaymentSuccessPage({super.key});

  static const routeName = "paymentSuccessRoute";

  @override
  State<PaymentSuccessPage> createState() => _PaymentSuccessPageState();
}

class _PaymentSuccessPageState extends State<PaymentSuccessPage> {
  final _confettiController = ConfettiController();
  bool _successEffectsScheduled = false;
  bool _showCelebration = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_successEffectsScheduled) return;

    final arguments = ModalRoute.of(context)?.settings.arguments;
    // This route is also used by an isolated demo preview. Only a boolean
    // argument is passed after the checkout has really created an order.
    if (arguments is! bool) return;

    _successEffectsScheduled = true;
    // An order-status push can arrive between order creation and navigation,
    // leaving its toast over the success screen. The screen itself is the
    // confirmation, so clear any already-visible message before celebrating.
    AppToastification.dismissAll();

    if (DesignMotionScope.isReduced(context)) return;
    _showCelebration = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _confettiController.launch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final isDemo = arguments is Map && arguments['demo'] == true;
    final demoReference = isDemo
        ? arguments['reference']?.toString() ?? ''
        : '';
    final paymentConfirmed = arguments == true;
    final order = isDemo
        ? null
        : context.maybeRead<CheckoutCubit>()?.state.lastOrder;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(S.payment, page: 'payment_success', label: 'payment'),
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppBreakpoints.contentMaxWidth,
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _PaymentSuccessMark(
                                success: paymentConfirmed || isDemo,
                                animated: paymentConfirmed && !isDemo,
                              ),
                              SizedBox(height: AppSpacing.lg),
                              Text(
                                isDemo
                                    ? S.demoCompletionTitle
                                    : paymentConfirmed
                                    ? S.paymentSuccess
                                    : S.orderReceivedAwaitingPayment,
                                textAlign: TextAlign.center,
                                style: AppFonts.semiBold24(context)
                                    .copyWith(color: AppColor.secondryColor),
                              ),
                              SizedBox(height: AppSpacing.xs),
                              Text(
                                isDemo
                                    ? '${S.demoCompletionReference(demoReference)}\n${S.demoCompletionIsolation}'
                                    : S.thankYouPurchase,
                                textAlign: TextAlign.center,
                                style: AppFonts.regular14(context)
                                    .copyWith(color: AppColor.greyColor),
                              ),
                              if (order != null) ...[
                                SizedBox(height: AppSpacing.xl),
                                _PaymentOrderSummary(order: order),
                              ],
                              BlocBuilder<LoyaltyCubit, LoyaltyState>(
                                builder: (context, state) {
                                  if (isDemo || state.lastEarned <= 0) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: EdgeInsets.only(
                                      top: AppSpacing.md,
                                    ),
                                    child: _LoyaltyEarnedNote(
                                      points: state.lastEarned,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          if (_showCelebration)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Confetti(
                                  controller: _confettiController,
                                  options: ConfettiOptions(
                                    colors: [
                                      AppColor.primaryColor,
                                      AppColor.successColorDeep,
                                      AppColor.brandGold,
                                      AppColor.whiteColor,
                                    ],
                                    particleCount: 72,
                                    spread: 110,
                                    startVelocity: 30,
                                    gravity: 0.9,
                                    decay: 0.91,
                                    scalar: 0.9,
                                    randomX: true,
                                    y: 0.38,
                                    ticks: 160,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColor.whiteColor,
                border: Border(top: BorderSide(color: AppColor.borderColor)),
              ),
              child: Column(
                children: [
                  CustomBtn(
                    text: S.goToMain,
                    leadingIcon: const Icon(AppIcons.home),
                    height: AppSizes.px52,
                    onPressed: () {
                      // A successful checkout can change best sellers and other
                      // purchase driven home sections. HomeCubit is app scoped,
                      // so returning to a fresh MainPage alone would reuse its
                      // previous state and the five minute catalogue cache.
                      if (!isDemo) {
                        final homeCubit = context.maybeRead<HomeCubit>();
                        if (homeCubit != null) {
                          unawaited(homeCubit.load(forceRefresh: true));
                        }
                      }
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        MainPage.routeName,
                        (route) => false,
                      );
                    },
                  ),
                  if (!isDemo) ...[
                    SizedBox(height: AppSpacing.sm),
                    CustomBtn(
                      text: S.viewEReceipt,
                      variant: BtnVariant.outlined,
                      leadingIcon: const Icon(AppIcons.receipt),
                      height: AppSizes.px48,
                      onPressed: () => Navigator.of(context).pushNamed(
                        EReceiptPage.routeName,
                        arguments: paymentConfirmed,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentSuccessMark extends StatelessWidget {
  const _PaymentSuccessMark({required this.success, required this.animated});

  final bool success;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      key: const ValueKey('payment-success-mark'),
      height: AppDimensions.paymentSuccessMark,
      width: AppDimensions.paymentSuccessMark,
      decoration: BoxDecoration(
        color: success ? AppColor.primaryColor : AppColor.brandGold,
        shape: BoxShape.circle,
      ),
      child: Icon(
        success ? AppIcons.checkmark : AppIcons.clock,
        size: AppSizes.px56,
        color: AppColor.whiteColor,
      ),
    );
    final badge = Container(
      width: AppSizes.px150,
      height: AppSizes.px150,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: success
            ? AppColor.primarySoft
            : AppColor.brandGold.withAlpha(24),
        shape: BoxShape.circle,
      ),
      child: mark,
    );

    if (!animated || DesignMotionScope.isReduced(context)) return badge;

    final motionPreset = DesignMotionScope.presetOf(context);

    return TweenAnimationBuilder<double>(
      key: const ValueKey('payment-success-reveal'),
      tween: Tween<double>(begin: 0.82, end: 1),
      duration: MotionTokens.forPreset(
        MotionTokens.successReveal,
        motionPreset,
      ),
      curve: motionPreset == DesignMotionPreset.expressive
          ? MotionTokens.overshootCurve
          : MotionTokens.entranceCurve,
      builder: (context, value, child) => Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.scale(
          key: const ValueKey('payment-success-scale'),
          scale: value,
          child: child,
        ),
      ),
      child: badge,
    );
  }
}

class _PaymentOrderSummary extends StatelessWidget {
  const _PaymentOrderSummary({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(AppSpacing.lg),
    decoration: BoxDecoration(
      color: AppColor.cardSurface,
      borderRadius: BorderRadius.circular(AppRadius.r16),
      border: Border.all(color: AppColor.borderColor),
    ),
    child: Column(
      children: [
        Row(
          children: [
            Container(
              width: AppSizes.px40,
              height: AppSizes.px40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColor.primarySoft,
                borderRadius: BorderRadius.circular(AppRadius.r12),
              ),
              child: Icon(
                AppIcons.receipt,
                size: AppSizes.px20,
                color: AppColor.primaryColor,
              ),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    S.orderNumber(order.id),
                    style: AppFonts.semiBold14(context),
                    textDirection: Directionality.of(context),
                  ),
                  if (order.isDelivery)
                    Padding(
                      padding: EdgeInsets.only(top: AppSpacing.xxs),
                      child: Text(
                        S.deliveryMethod,
                        style: AppFonts.regular12(context)
                            .copyWith(color: AppColor.greyColor),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Divider(height: AppSizes.px1, color: AppColor.borderColor),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(S.total, style: AppFonts.medium14(context)),
            PriceLabel(
              amount: order.total,
              style: AppFonts.semiBold18(context)
                  .copyWith(color: AppColor.primaryColor),
              iconSize: AppFontSizes.size16,
              iconColor: AppColor.primaryColor,
            ),
          ],
        ),
      ],
    ),
  );
}

class _LoyaltyEarnedNote extends StatelessWidget {
  const _LoyaltyEarnedNote({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: AppColor.primarySoft,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(AppIcons.gift, size: AppSizes.px16, color: AppColor.primaryColor),
        SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            S.loyaltyPointsEarned(points),
            textAlign: TextAlign.center,
            style: AppFonts.medium12(context)
                .copyWith(color: AppColor.primaryColor),
          ),
        ),
      ],
    ),
  );
}
