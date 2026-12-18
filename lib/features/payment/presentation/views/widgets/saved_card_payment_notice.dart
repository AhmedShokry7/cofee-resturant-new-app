import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/payment/data/payment_redirect_policy.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_state.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Shows saved-card charge progress and keeps an existing 3DS charge
/// recoverable if the device could not open its bank challenge.
class SavedCardPaymentNotice extends StatelessWidget {
  const SavedCardPaymentNotice({
    super.key,
    required this.state,
    required this.redirectLaunchFailed,
    required this.onRetry3DS,
  });

  final CardPaymentState state;
  final bool redirectLaunchFailed;
  final ValueChanged<String> onRetry3DS;

  @override
  Widget build(BuildContext context) {
    final waiting =
        !redirectLaunchFailed &&
        (state.isBusy ||
            state.status == CardPaymentStatus.chargeCreated ||
            state.status == CardPaymentStatus.paymentPending);
    final transactionUrl = PaymentRedirectPolicy.parseMoyasarTransaction(
      state.transactionUrl ?? '',
    );

    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (waiting)
              const CircularProgressIndicator()
            else
              Icon(
                AppIcons.creditCard,
                size: AppSpacing.xxxl,
                color: AppColor.primaryColor,
              ),
            SizedBox(height: AppSpacing.md),
            Text(
              redirectLaunchFailed
                  ? S.paymentRetryLater
                  : waiting
                  ? S.paymentProcessing
                  : S.payment,
              style: AppFonts.base(context).copyWith(color: AppColor.greyColor),
              textAlign: TextAlign.center,
            ),
            if (redirectLaunchFailed && transactionUrl != null) ...[
              SizedBox(height: AppSpacing.md),
              CustomTextButton(
                onPressed: () => onRetry3DS(transactionUrl.toString()),
                child: Text(S.paymentContinueAuthentication),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
