import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/payment_method_page.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/shared/widgets/primary_bottom_bar.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/branch/presentation/views/widgets/branch_selector.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/progressive_profile_prompt.dart';

class CheckoutBottomBar extends StatelessWidget {
  const CheckoutBottomBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) => BlocBuilder<CheckoutCubit, CheckoutState>(
        buildWhen: (previous, current) =>
            previous.addressOutOfZone != current.addressOutOfZone ||
            previous.isResolvingZone != current.isResolvingZone ||
            previous.checkoutQuote != current.checkoutQuote ||
            previous.quoteLoading != current.quoteLoading ||
            previous.quoteError != current.quoteError ||
            previous.quoteErrorReason != current.quoteErrorReason ||
            previous.deliveryBlocked != current.deliveryBlocked ||
            previous.selectedDeliveryZone != current.selectedDeliveryZone ||
            previous.deliveryZonesLoading != current.deliveryZonesLoading ||
            previous.isApplyingCoupon != current.isApplyingCoupon ||
            previous.pickupScheduleSelected != current.pickupScheduleSelected ||
            previous.scheduledPickup != current.scheduledPickup ||
            previous.pickupDaysLoading != current.pickupDaysLoading ||
            previous.pickupDaysLoadFailed != current.pickupDaysLoadFailed ||
            previous.pickupSlotsLoading != current.pickupSlotsLoading ||
            previous.pickupSlotsLoadFailed != current.pickupSlotsLoadFailed,
        builder: (context, state) {
          final checkout = context.read<CheckoutCubit>();
          final cartCubit = context.read<CartCubit>();
          final cartLoading =
              cart.isLoading ||
              cartCubit.isRefreshingSnapshot ||
              cartCubit.isBranchChanging;
          final branchMissing = checkout.branchId?.trim().isEmpty ?? true;
          final branchPickerAvailable =
              context.maybeRead<BranchCubit>() != null;
          final quoteCurrent = checkout.hasCurrentQuote(
            cart.items,
            requireAuthoritative: !state.demoModeAuthorized,
          );
          final scheduledPickupIsValid = checkout.hasConfirmedPickupSchedule;
          final canContinue =
              !cartLoading &&
              !state.addressOutOfZone &&
              !state.isResolvingZone &&
              !state.deliveryBlocked &&
              !state.deliveryZonesLoading &&
              !state.isApplyingCoupon &&
              scheduledPickupIsValid &&
              quoteCurrent &&
              (!state.fulfillment.isDelivery ||
                  state.selectedDeliveryZone != null);
          final canRetryQuote =
              !cartLoading &&
              state.quoteError != null &&
              state.quoteErrorReason == null &&
              !state.quoteLoading &&
              !state.isResolvingZone &&
              !state.addressOutOfZone &&
              !state.deliveryBlocked &&
              !state.deliveryZonesLoading &&
              !state.isApplyingCoupon &&
              (!state.fulfillment.isDelivery ||
                  state.selectedDeliveryZone != null) &&
              cart.items.isNotEmpty &&
              (context.read<CheckoutCubit>().branchId?.trim().isNotEmpty ??
                  false);
          final canAddContactPhone =
              !cartLoading &&
              state.quoteErrorReason == AppCopy.checkoutContactPhoneRequired &&
              !state.quoteLoading &&
              !state.isResolvingZone &&
              !state.addressOutOfZone &&
              !state.deliveryBlocked &&
              !state.deliveryZonesLoading &&
              !state.isApplyingCoupon &&
              (!state.fulfillment.isDelivery ||
                  state.selectedDeliveryZone != null) &&
              cart.items.isNotEmpty &&
              (checkout.branchId?.trim().isNotEmpty ?? false);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!branchMissing &&
                  !cartLoading &&
                  state.quoteError != null &&
                  (state.quoteErrorReason == null ||
                      state.quoteErrorReason ==
                          AppCopy.checkoutContactPhoneRequired)) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.paymentCompactSectionGap,
                    AppSpacing.sm,
                    AppSpacing.paymentCompactSectionGap,
                    0,
                  ),
                  child: Text(
                    S.checkoutQuoteUnavailable,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
              PrimaryBottomBar(
                text: branchMissing
                    ? S.chooseBranch
                    : state.quoteErrorReason ==
                          AppCopy.checkoutContactPhoneRequired
                    ? S.checkoutAddContactPhone
                    : canRetryQuote
                    ? S.retry
                    : S.continueToPayment,
                isLoading:
                    state.quoteLoading ||
                    state.isResolvingZone ||
                    (cartLoading && !branchMissing),
                enabled: branchMissing
                    ? branchPickerAvailable
                    : canContinue || canRetryQuote || canAddContactPhone,
                onPressed: () {
                  if (branchMissing) {
                    BranchSelector.choose(context);
                    return;
                  }
                  if (state.quoteError != null) {
                    if (state.quoteErrorReason ==
                        AppCopy.checkoutContactPhoneRequired) {
                      ProgressiveProfilePrompt.requireContactPhone(
                        context,
                      ).then((saved) {
                        if (saved && context.mounted) {
                          context.read<CheckoutCubit>().refreshCheckoutQuote(
                            context.read<CartCubit>().state.items,
                            forceRetry: true,
                          );
                        }
                      });
                      return;
                    }
                    if (state.quoteErrorReason != null) return;
                    context.read<CheckoutCubit>().refreshCheckoutQuote(
                      context.read<CartCubit>().state.items,
                      forceRetry: true,
                    );
                    return;
                  }
                  Navigator.of(context).pushNamed(PaymentMethodPage.routeName);
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
