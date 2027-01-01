import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/manager/checkout/checkout_cubit.dart';
import 'package:new_coffee/features/checkout/presentation/views/payment_success_page.dart';
import 'package:new_coffee/features/checkout/presentation/views/e_receipt_page.dart';
import 'package:new_coffee/features/checkout/data/model/order_model.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_state.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/moyasar_recovery_banner.dart';
import 'package:new_coffee/features/payment/presentation/views/card_payment_page.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_recovery_repository.dart';
import 'package:new_coffee/core/services/supabase_service.dart';

import 'dart:async';

import 'package:new_coffee/shared/widgets/primary_bottom_bar.dart';

class PaymentMethodBottomBar extends StatefulWidget {
  const PaymentMethodBottomBar({super.key});

  @override
  State<PaymentMethodBottomBar> createState() => _PaymentMethodBottomBarState();
}

class _PaymentMethodBottomBarState extends State<PaymentMethodBottomBar> {
  bool _confirming = false;

  Future<void> _confirm(BuildContext context) async {
    if (_confirming) return;
    final checkout = context.read<CheckoutCubit>();
    checkout.lockPaymentSelectionForConfirmation();
    setState(() => _confirming = true);
    try {
      await _runCheckout(context);
    } finally {
      checkout.releasePaymentSelectionConfirmation();
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _runCheckout(BuildContext context) async {
    final cart = context.read<CartCubit>();
    final checkout = context.read<CheckoutCubit>();
    final loyalty = context.read<LoyaltyCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final selectedMethod = checkout.state.selectedPaymentMethod;
    final selectedCard = checkout.state.selectedSavedCard;
    final savedCard =
        selectedMethod?.isCardMethod == true &&
            selectedCard != null &&
            selectedCard.provider == 'moyasar'
        ? selectedCard
        : null;
    if (selectedMethod == null) {
      messenger.showAppToast(SnackBar(content: Text(S.noPaymentMethods)));
      return;
    }
    if (checkout.state.demoModeAuthorized) {
      final code = selectedMethod.code;
      if (code != 'demo_cash' && code != 'demo_sandbox') {
        messenger.showAppToast(SnackBar(content: Text(S.noPaymentMethods)));
        return;
      }
      final result = await checkout.completeDemoCheckout(
        items: cart.state.items,
        paymentMethodCode: code!,
      );
      if (!context.mounted) return;
      if (result == null) {
        messenger.showAppToast(
          SnackBar(
            content: Text(checkout.state.orderErrorCopy ?? S.orderFailed),
          ),
        );
        return;
      }
      navigator.pushNamedAndRemoveUntil(
        PaymentSuccessPage.routeName,
        (route) => route.isFirst,
        arguments: {
          'demo': true,
          'reference': result['reference']?.toString() ?? '',
        },
      );
      cart.clear();
      unawaited(cart.flushServerSync().catchError((_) {}));
      return;
    }
    final unavailableReason = selectedMethod.unavailableReason;
    if (unavailableReason != null) {
      messenger.showAppToast(SnackBar(content: Text(unavailableReason)));
      return;
    }
    if (!selectedMethod.isOnline && selectedMethod.code != 'cash') {
      messenger.showAppToast(SnackBar(content: Text(S.noPaymentMethods)));
      return;
    }
    // An online card method cannot be treated like cash when the app was
    // built without Moyasar configuration.
    // Check before placing the order so a misconfigured build cannot create an
    // order that looks like a successful online checkout.
    if (selectedMethod.isOnline &&
        selectedMethod.isCardMethod &&
        !MoyasarCheckoutConfig.isConfigured) {
      messenger.showAppToast(
        SnackBar(content: Text(S.onlinePaymentsBuildDisabled)),
      );
      return;
    }
    if (selectedMethod.isOnline &&
        !const {
          'card',
          'mada',
          'stc_pay',
          'apple_pay',
          'samsung_pay',
        }.contains(selectedMethod.code)) {
      messenger.showAppToast(SnackBar(content: Text(S.noPaymentMethods)));
      return;
    }

    final items = cart.state.items;
    final purchaseBranch = cart.branchId;
    final isOnline = selectedMethod.isOnline;
    final chargeCubit = context.read<CardPaymentCubit>();
    OrderModel? order;
    if (isOnline) {
      late final Map<String, dynamic> checkoutDraft;
      try {
        checkoutDraft = await checkout.createMoyasarCheckoutDraft(items);
      } catch (_) {
        messenger.showAppToast(
          SnackBar(
            content: Text(
              checkout.state.quoteErrorReason?.copy ??
                  checkout.state.orderErrorCopy ??
                  S.paymentRetryLater,
            ),
          ),
        );
        return;
      }
      if (!context.mounted) return;

      if (SupabaseService.isReady) {
        try {
          final recovery = MoyasarRecoveryRepository();
          final attempts = await recovery.recover();
          if (!context.mounted) return;
          final checkoutKey = checkoutDraft['idempotency_key']?.toString();
          final conflicting = attempts
              .where(
                (attempt) =>
                    attempt.isUnresolved &&
                    (attempt.status != 'pending' ||
                        attempt.kind != 'checkout' ||
                        attempt.checkoutKey != checkoutKey),
              )
              .toList();
          if (conflicting.isNotEmpty) {
            await MoyasarRecoveryBanner.showBlocked(
              context,
              recovery,
              conflicting,
            );
            return;
          }
        } catch (_) {
          if (!context.mounted) return;
          messenger.showAppToast(
            SnackBar(content: Text(S.paymentRecoveryUnavailable)),
          );
          return;
        }
      }

      // No order is inserted here. The payment screen finalizes the checkout
      // on the server only after Moyasar confirms a captured payment.
      if (savedCard != null) {
        chargeCubit.start(
          savedCardId: savedCard.id,
          checkoutDraft: checkoutDraft,
        );
        await chargeCubit.chargeSavedCard();
        if (!context.mounted) return;
        if (chargeCubit.state.status != CardPaymentStatus.chargeCreated) {
          messenger.showAppToast(
            SnackBar(
              content: Text(
                chargeCubit.state.errorMessageCopy ?? S.paymentRetryLater,
              ),
            ),
          );
          return;
        }
      }
      final paid = await navigator.push<bool>(
        CustomerPageRoute(
          builder: (_) => CardPaymentPage(
            paymentMethod: selectedMethod.code ?? 'card',
            checkoutDraft: checkoutDraft,
            amount: (checkoutDraft['expected_total'] as num).toDouble(),
            currency: checkoutDraft['expected_currency'] as String,
            savedCardId: savedCard?.id,
            onRetryPrepare: () async {
              try {
                final freshDraft = await checkout.createMoyasarCheckoutDraft(
                  cart.state.items,
                );
                if (!context.mounted) return;
                chargeCubit.start(checkoutDraft: freshDraft);
                await chargeCubit.prepareMoyasarPayment();
              } catch (_) {
                // Keep the existing retry state visible if the server quote is
                // still unavailable; the customer can retry without losing the
                // cart or starting an unverified payment.
              }
            },
          ),
        ),
      );
      if (!context.mounted) return;
      if (paid != true) {
        messenger.showAppToast(
          SnackBar(
            content: Text(
              chargeCubit.state.errorMessageCopy ?? S.paymentNotCompleted,
            ),
          ),
        );
        return;
      }
      final verifiedOrder = chargeCubit.state.finalizedOrder;
      if (verifiedOrder == null) {
        messenger.showAppToast(
          SnackBar(content: Text(S.paymentVerificationFailed)),
        );
        return;
      }
      try {
        checkout.acceptVerifiedMoyasarOrder(order: verifiedOrder, items: items);
      } catch (_) {
        messenger.showAppToast(
          SnackBar(content: Text(S.paymentVerificationFailed)),
        );
        return;
      }
      order = checkout.state.lastOrder;
    } else {
      final placed = await checkout.placeOrder(items: items);
      if (!context.mounted) return;
      if (!placed) {
        final message = checkout.state.orderErrorCopy ?? S.orderFailed;
        messenger.showAppToast(SnackBar(content: Text(message)));
        return;
      }
      order = checkout.state.lastOrder;
      final warning = checkout.state.orderWarningCopy;
      if (warning != null && warning.isNotEmpty) {
        messenger.showAppToast(SnackBar(content: Text(warning)));
      }
    }

    // The attempt is over: the money was taken, or the order is a cash one the
    // kitchen already received. Only now may the idempotency key be retired, so
    // a payment that failed left the retap on the same unpaid order instead of
    // creating a second one.
    unawaited(checkout.settleOrderAttempt());
    unawaited(
      Future<void>.sync(
        () => loyalty.earnForOrder(
          checkout.pointsBase(cart.state.total),
          serverPointsEarned: order?.pointsEarned,
        ),
      ).timeout(const Duration(seconds: 8)).catchError((_) {}),
    );
    navigator.pushNamedAndRemoveUntil(
      EReceiptPage.routeName,
      (route) => route.isFirst,
      arguments: isOnline,
    );
    // Show the verified result before clearing the cart. Otherwise the old
    // payment page briefly reprices an empty cart and flashes an order error.
    if (cart.branchId == purchaseBranch) {
      cart.completePurchase(
        items,
        reconciled:
            isOnline &&
            chargeCubit.state.finalizedOrder?['cart_reconciled'] == true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CartCubit, CartState>(
      builder: (context, cart) => BlocBuilder<CheckoutCubit, CheckoutState>(
        buildWhen: (previous, current) =>
            previous.isPlacingOrder != current.isPlacingOrder ||
            previous.checkoutQuote != current.checkoutQuote ||
            previous.quoteLoading != current.quoteLoading ||
            previous.addressOutOfZone != current.addressOutOfZone ||
            previous.isResolvingZone != current.isResolvingZone ||
            previous.selectedPaymentMethod != current.selectedPaymentMethod ||
            previous.deliveryBlocked != current.deliveryBlocked ||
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
          final quoteCurrent = checkout.hasCurrentQuote(
            cart.items,
            requireAuthoritative: !state.demoModeAuthorized,
          );
          final scheduledPickupIsValid = checkout.hasConfirmedPickupSchedule;
          return PrimaryBottomBar(
            text: S.confirmPayment,
            loadingText: S.confirmingOrder,
            isLoading: _confirming || state.isPlacingOrder,
            enabled:
                !_confirming &&
                !state.isPlacingOrder &&
                !state.addressOutOfZone &&
                !state.isResolvingZone &&
                !state.deliveryZonesLoading &&
                !state.isApplyingCoupon &&
                scheduledPickupIsValid &&
                state.selectedPaymentMethod?.canStartNewPayment == true &&
                (state.selectedPaymentMethod?.requiresSavedCard != true ||
                    state.selectedSavedCard != null) &&
                !state.deliveryBlocked &&
                quoteCurrent,
            onPressed: () => _confirm(context),
          );
        },
      ),
    );
  }
}
