import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/checkout/presentation/views/e_receipt_page.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

class PaymentSuccessPage extends StatelessWidget {
  const PaymentSuccessPage({super.key});

  static const routeName = "paymentSuccessRoute";

  @override
  Widget build(BuildContext context) {
    final arguments = ModalRoute.of(context)?.settings.arguments;
    final isDemo = arguments is Map && arguments['demo'] == true;
    final demoReference = isDemo
        ? arguments['reference']?.toString() ?? ''
        : '';
    final paymentConfirmed = arguments == true;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(S.payment, page: 'payment_success', label: 'payment'),
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PaymentSuccessMark(animated: paymentConfirmed && !isDemo),
                  SizedBox(height: AppSpacing.xl),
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
                  SizedBox(height: AppSpacing.sm),
                  Text(
                    isDemo
                        ? '${S.demoCompletionReference(demoReference)}\n${S.demoCompletionIsolation}'
                        : S.thankYouPurchase,
                    textAlign: TextAlign.center,
                    style: AppFonts.regular14(context)
                        .copyWith(color: AppColor.greyColor),
                  ),
                  BlocBuilder<LoyaltyCubit, LoyaltyState>(
                    builder: (context, state) {
                      if (isDemo || state.lastEarned <= 0) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          S.loyaltyPointsEarned(state.lastEarned),
                          textAlign: TextAlign.center,
                          style: AppFonts.medium14(context)
                              .copyWith(color: AppColor.primaryColor),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColor.cardSurface,
              border: Border(top: BorderSide(color: AppColor.borderColor)),
            ),
            child: Column(
              children: [
                CustomBtn(
                  text: S.goToMain,
                  onPressed: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil(
                        MainPage.routeName,
                        (route) => false,
                      ),
                ),
                if (!isDemo) ...[
                  SizedBox(height: AppSpacing.md),
                  GestureDetector(
                    onTap: () =>
                        Navigator.of(context).pushNamed(EReceiptPage.routeName),
                    child: Text(
                      S.viewEReceipt,
                      style: AppFonts.medium16(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentSuccessMark extends StatelessWidget {
  const _PaymentSuccessMark({required this.animated});

  final bool animated;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      key: const ValueKey('payment-success-mark'),
      height: AppDimensions.paymentSuccessMark,
      width: AppDimensions.paymentSuccessMark,
      decoration: BoxDecoration(
        color: AppColor.primaryColor,
        shape: BoxShape.circle,
      ),
      child: Icon(
        AppIcons.checkmark,
        size: AppSizes.px56,
        color: AppColor.whiteColor,
      ),
    );

    if (!animated || DesignMotionScope.isReduced(context)) return mark;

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
      child: mark,
    );
  }
}
