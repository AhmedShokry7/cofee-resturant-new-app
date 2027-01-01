import 'package:new_coffee/core/navigation/customer_page_route.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:new_coffee/core/feedback/app_toastification.dart';

import 'dart:async';

import 'package:moyasar/moyasar.dart';
import 'package:material_ui/material_ui.dart';
// Moyasar 3.x still uses legacy Material fields; keep matching ancestors.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as sdk_material;
import 'package:flutter/services.dart' as sdk_services;
import 'package:flutter_localizations/flutter_localizations.dart'
    as sdk_localizations;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/features/payment/data/moyasar_checkout_config.dart';
import 'package:new_coffee/features/payment/data/payment_redirect_policy.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';
import 'package:new_coffee/features/payment/data/repositories/payment_repository.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_cubit.dart';
import 'package:new_coffee/features/payment/presentation/manager/card_payment/card_payment_state.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/checkout/data/repositories/payment_method_repository.dart';
import 'package:new_coffee/features/payment/presentation/views/subscription_payment_method_page.dart';
import 'package:new_coffee/features/subscriptions/presentation/views/subscription_details_page.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/presentation/formatters/card_input_formatters.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/card_preview.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/payment_screen_header.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/saved_card_payment_notice.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The card form, 3DS redirect, and payment result handling for this page.
///
/// The page is the route entry only: tokenizing, charging and verifying all
/// belong to [CardPaymentCubit].
class CardPaymentPage extends StatefulWidget {
  const CardPaymentPage({
    super.key,
    this.orderId = '',
    this.subscriptionId,
    this.checkoutDraft,
    this.savedCardId,
    this.amount = 0,
    this.currency = 'SAR',
    this.paymentMethod = 'card',
    this.onRetryPrepare,
  });

  /// The server id of the order being paid (a uuid), never the order number.
  final String orderId;
  final String? subscriptionId;
  final Map<String, dynamic>? checkoutDraft;

  /// Opens the form for a subscription the customer just started or renewed.
  ///
  /// [amount] has to be the price of the plan being paid for, because the form
  /// shows the figure the server is going to charge.
  static Future<void> pushForSubscription(
    BuildContext context, {
    required String subscriptionId,
    required double amount,
    required String currency,
  }) {
    final repository = context.read<PaymentRepository>();
    final savedCards = context.read<SavedCardsCubit>();
    final methodRepository = context.read<PaymentMethodRepository>();
    final messenger = ScaffoldMessenger.of(context);
    late final List<PaymentMethodModel> methods;
    return Future.wait<void>([
          methodRepository.activeMethods().then<void>((value) {
            methods = value;
          }),
          savedCards.load(),
        ])
        .then((_) async {
          if (!context.mounted) return;
          final selection = await Navigator.of(context)
              .push<SubscriptionPaymentSelection>(
                CustomerPageRoute(
                  builder: (_) => SubscriptionPaymentMethodPage(
                    amount: amount,
                    currency: currency,
                    paymentMethods: methods,
                    savedCardsCubit: savedCards,
                  ),
                ),
              );
          if (!context.mounted || selection == null) return;
          await Navigator.of(context).push<void>(
            CustomerPageRoute(
              builder: (_) => BlocProvider(
                create: (_) => CardPaymentCubit(repository: repository),
                child: CardPaymentPage(
                  subscriptionId: subscriptionId,
                  amount: amount,
                  currency: currency,
                  paymentMethod: selection.methodCode,
                  savedCardId: selection.savedCardId,
                ),
              ),
            ),
          );
        })
        .catchError((_) {
          if (!context.mounted) return;
          messenger.showAppToast(
            SnackBar(content: Text(S.paymentPreparationUnavailable)),
          );
        });
  }

  /// When set, the page charges this saved card instead of showing the hosted
  /// form. The bottom bar sets it after placing the order.
  final String? savedCardId;

  /// The amount the customer is charged, in [currency].
  ///
  /// The card form shows this figure, so it has to be the real one: the server
  /// charges `orders.grand_total` (or the plan price for a subscription), and a
  /// form that shows anything else is a lie.
  final double amount;
  final String currency;
  final String paymentMethod;
  final Future<void> Function()? onRetryPrepare;

  @override
  State<CardPaymentPage> createState() => _CardPaymentPageState();
}

class _CardPaymentPageState extends State<CardPaymentPage>
    with WidgetsBindingObserver {
  /// True while the in-app 3DS page is open, so its callback can verify this
  /// charge before the payment page closes.
  bool _redirectLaunched = false;
  bool _redirectLaunchInProgress = false;
  bool _redirectLaunchFailed = false;
  bool _saveCardForFuture = false;
  bool _finished = false;

  /// The order or subscription the form is opened for.

  /// Whether a stored card pays this order, so the card form is not shown.
  bool get _chargesSavedCard {
    final savedCardId = widget.savedCardId;
    return savedCardId != null && savedCardId.isNotEmpty;
  }

  // Opening a data-entry form must not reserve a payment. The quote is
  // display-only. Only a server reservation can supply the SDK configuration.
  int? get _previewMinor {
    final total = widget.checkoutDraft?['expected_total'];
    if (_chargesSavedCard ||
        total is! num ||
        !total.isFinite ||
        total <= 0 ||
        !const {'card', 'mada', 'stc_pay'}.contains(widget.paymentMethod)) {
      return null;
    }
    return (total * 100).round();
  }

  @override
  void initState() {
    super.initState();
    PaymentConfig.callbackUrl =
        '${AppConfig.supabaseUrl}/functions/v1/moyasar-token-callback';
    WidgetsBinding.instance.addObserver(this);
    final cubit = context.read<CardPaymentCubit>();
    // The saved-card flow creates the charge before this page is opened. That
    // charge belongs to this order, so it is kept: resetting it would lose the
    // charge id and the redirect URL the customer still has to follow.
    // Only preserve a pre-created saved-card charge when it belongs to this
    // exact checkout. This cubit is app-wide; a previous order can otherwise
    // leave a stale successful charge here and make a new payment look paid
    // before the customer enters a card.
    final alreadyCharged =
        _chargesSavedCard &&
        cubit.hasChargeCreatedFor(
          orderId: widget.orderId.isEmpty ? null : widget.orderId,
          subscriptionId: widget.subscriptionId,
          savedCardId: widget.savedCardId,
          checkoutKey: widget.checkoutDraft?['idempotency_key']?.toString(),
        );
    cubit.start(
      orderId: widget.orderId.isEmpty ? null : widget.orderId,
      subscriptionId: widget.subscriptionId,
      expectedTotal: widget.checkoutDraft == null && widget.amount > 0
          ? widget.amount
          : null,
      expectedCurrency: widget.checkoutDraft == null && widget.amount > 0
          ? widget.currency
          : null,
      savedCardId: widget.savedCardId,
      checkoutDraft: widget.checkoutDraft,
      reset: !alreadyCharged,
    );
    if (!alreadyCharged && MoyasarCheckoutConfig.isConfigured) {
      if (_chargesSavedCard) {
        unawaited(
          cubit.chargeSavedCard().then((_) {
            if (mounted &&
                cubit.state.status == CardPaymentStatus.chargeCreated &&
                (cubit.state.transactionUrl ?? '').isEmpty) {
              unawaited(_verifySavedCardAfterCreate());
            }
          }),
        );
      } else if (_previewMinor == null) {
        unawaited(cubit.prepareMoyasarPayment());
      }
    }
    if (alreadyCharged) {
      // The charge was created before this page was opened (the saved-card
      // flow), so its redirect URL is never announced by a state change: it
      // has to be followed from here.
      final url = cubit.state.transactionUrl;
      if (url != null && url.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _launch3DS(url));
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          unawaited(_verifySavedCardAfterCreate());
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The in-app challenge owns verification while it is visible. Resume
    // verification remains available for a pending charge if the page was
    // opened externally by an older app version.
    if (state == AppLifecycleState.resumed && !_redirectLaunched) {
      unawaited(_verifyAfterRedirect());
    }
  }

  Future<void> _launch3DS(String url) async {
    if (_redirectLaunchInProgress || _redirectLaunched) return;
    final uri = PaymentRedirectPolicy.parseMoyasarTransaction(url);
    if (uri == null) {
      if (!mounted) return;
      setState(() => _redirectLaunchFailed = true);
      _showMessage(S.paymentRetryLater);
      return;
    }
    setState(() {
      _redirectLaunchInProgress = true;
      _redirectLaunchFailed = false;
    });
    var callbackReceived = false;
    try {
      setState(() {
        _redirectLaunchInProgress = false;
        _redirectLaunched = true;
      });
      await Navigator.of(context).push<void>(
        CustomerPageRoute(
          fullscreenDialog: true,
          builder: (_) => _CardThreeDsPage(
            transactionUrl: uri.toString(),
            onComplete: (status, message) async {
              callbackReceived = true;
              await _verifyAfterRedirect();
            },
          ),
        ),
      );
    } catch (_) {
      // Keep the existing charge recoverable when the in-app challenge fails.
    }
    if (!mounted) return;
    if (!callbackReceived) await _verifyAfterRedirect();
    if (!mounted) return;
    setState(() {
      _redirectLaunchInProgress = false;
      _redirectLaunched = false;
      _redirectLaunchFailed = false;
    });
  }

  /// Verifies the charge after the bank redirects the in-app challenge.
  ///
  /// A verified charge ends the payment: the order is paid, the cart is
  /// emptied and the customer is shown the confirmation. An unverified one
  /// leaves the order unpaid and the cart intact, so nothing is lost.
  Future<void> _verifyAfterRedirect() async {
    if (!mounted || !_redirectLaunched) return;
    final cubit = context.read<CardPaymentCubit>();
    if ((cubit.state.chargeId ?? '').isEmpty) return;
    if (cubit.state.status == CardPaymentStatus.paymentSucceeded) {
      _finish();
      return;
    }
    final outcome = await cubit.verifyCharge();
    if (!mounted) return;
    switch (outcome) {
      case PaymentOutcome.succeeded:
        if (_saveCardForFuture) {
          unawaited(context.read<SavedCardsCubit>().load());
        }
        _finish();
      case PaymentOutcome.pending:
        _showMessage(S.paymentProcessing);
      case PaymentOutcome.failed:
        _showMessage(cubit.state.errorMessageCopy ?? S.paymentFailed);
      case null:
        break;
    }
  }

  Future<void> _verifySavedCardAfterCreate() async {
    if (!mounted) return;
    final outcome = await context.read<CardPaymentCubit>().verifyCharge();
    if (!mounted) return;
    switch (outcome) {
      case PaymentOutcome.succeeded:
        _finish();
      case PaymentOutcome.pending:
        _showMessage(S.paymentProcessing);
      case PaymentOutcome.failed:
        _showMessage(
          context.read<CardPaymentCubit>().state.errorMessageCopy ??
              S.paymentFailed,
        );
      case null:
        break;
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(message)));
  }

  /// Leaves the payment screen.
  ///
  /// A subscription goes to its own details page. An order returns `true` to
  /// the checkout, which then empties the cart and awards the loyalty points.
  void _finish() {
    if (!mounted ||
        _finished ||
        context.read<CardPaymentCubit>().state.status !=
            CardPaymentStatus.paymentSucceeded) {
      return;
    }
    _finished = true;
    if (_saveCardForFuture &&
        context.read<CardPaymentCubit>().state.savedCardStatus != 'saved') {
      _showMessage(S.paymentSucceededCardNotSaved);
    }
    final subscriptionId = widget.subscriptionId;
    if (subscriptionId != null && subscriptionId.isNotEmpty) {
      Navigator.of(context).pushNamedAndRemoveUntil(
        SubscriptionDetailsPage.routeName,
        (route) => route.isFirst,
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: context.read<CardPaymentCubit>(),
      child: _CardPaymentView(
        previewMinor: _previewMinor,
        paymentMethod: widget.paymentMethod,
        chargesSavedCard: _chargesSavedCard,
        saveCard: _saveCardForFuture,
        onSaveCardChanged: (value) =>
            setState(() => _saveCardForFuture = value),
        on3DSLaunch: _launch3DS,
        redirectLaunchFailed: _redirectLaunchFailed,
        onMoyasarResult: _handleMoyasarResult,
        onRetryVerification: _verifySavedCardAfterCreate,
        onVerified: _finish,
        onRetryPrepare: widget.onRetryPrepare,
      ),
    );
  }

  Future<void> _handleMoyasarResult(dynamic result) async {
    if (!mounted) return;
    final source = result is PaymentResponse ? result.source : null;
    final outcome = await context.read<CardPaymentCubit>().verifyCharge(
      providerFailureMessage: source is CardPaymentResponseSource
          ? source.message
          : null,
    );
    if (!mounted) return;
    switch (outcome) {
      case PaymentOutcome.succeeded:
        if (_saveCardForFuture) {
          unawaited(context.read<SavedCardsCubit>().load());
        }
        _finish();
      case PaymentOutcome.pending:
        _showMessage(S.paymentProcessing);
      case PaymentOutcome.failed:
        // STC's form already presents a localized inline failure. The SDK
        // provider message is untrusted and may contain diagnostics, so never
        // echo it into a snackbar or expose a duplicate notice here.
        if (widget.paymentMethod != 'stc_pay') {
          _showMessage(
            context.read<CardPaymentCubit>().state.errorMessageCopy ??
                S.paymentFailed,
          );
        }
      case null:
        if (result is PaymentResponse &&
            result.status == PaymentStatus.initiated) {
          _showMessage(S.paymentProcessing);
        }
    }
  }
}

class _CardPaymentView extends StatelessWidget {
  const _CardPaymentView({
    required this.previewMinor,
    required this.chargesSavedCard,
    required this.saveCard,
    required this.onSaveCardChanged,
    required this.on3DSLaunch,
    required this.redirectLaunchFailed,
    required this.onMoyasarResult,
    required this.paymentMethod,
    required this.onRetryVerification,
    required this.onVerified,
    this.onRetryPrepare,
  });

  final String paymentMethod;
  final int? previewMinor;
  final VoidCallback onRetryVerification;
  final VoidCallback onVerified;
  final Future<void> Function()? onRetryPrepare;
  final Function(String) on3DSLaunch;
  final bool redirectLaunchFailed;
  final Function(dynamic) onMoyasarResult;

  /// A stored card is charged without the card form: there is nothing for the
  /// customer to type.
  final bool chargesSavedCard;
  final bool saveCard;
  final ValueChanged<bool> onSaveCardChanged;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeClass.payment(base: Theme.of(context)),
      child: BlocConsumer<CardPaymentCubit, CardPaymentState>(
        listener: (context, state) {
          if (state.status == CardPaymentStatus.paymentSucceeded) {
            onVerified();
          }
          if (state.status == CardPaymentStatus.chargeCreated ||
              state.status == CardPaymentStatus.paymentPending) {
            final url = state.transactionUrl;
            if (url != null && url.isNotEmpty) on3DSLaunch(url);
          }
        },
        builder: (context, state) {
          final preparationFailed =
              !chargesSavedCard &&
              state.status == CardPaymentStatus.paymentFailed &&
              state.chargeId == null;
          final inlinePaymentResult =
              !chargesSavedCard &&
              state.chargeId != null &&
              (state.status == CardPaymentStatus.paymentFailed ||
                  state.status == CardPaymentStatus.paymentPending);
          return Scaffold(
            appBar: AppBar(
              leading: const AppBackButton(),
              title: Text(S.payment),
            ),
            body: Column(
              children: [
                Expanded(
                  child: chargesSavedCard
                      ? SavedCardPaymentNotice(
                          state: state,
                          redirectLaunchFailed: redirectLaunchFailed,
                          onRetry3DS: on3DSLaunch,
                        )
                      : MoyasarCheckoutConfig.isConfigured
                      ? _buildMoyasarForm(
                          context,
                          state,
                          onMoyasarResult,
                          saveCard,
                          onSaveCardChanged,
                        )
                      : Center(child: Text(S.onlinePaymentUnavailable)),
                ),
                if (state.errorMessage != null &&
                    paymentMethod != 'stc_pay' &&
                    !preparationFailed &&
                    !inlinePaymentResult)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      state.errorMessageCopy!,
                      style: AppFonts.base(context)
                          .copyWith(color: AppColor.errorColor),
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (paymentMethod != 'stc_pay' &&
                    (state.chargeId ?? '').isNotEmpty &&
                    (state.status == CardPaymentStatus.paymentPending ||
                        (chargesSavedCard &&
                            state.status == CardPaymentStatus.paymentFailed)))
                  CustomTextButton(
                    onPressed: onRetryVerification,
                    child: Text(S.retry),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMoyasarForm(
    BuildContext context,
    CardPaymentState state,
    Function(dynamic) onResult,
    bool saveCard,
    ValueChanged<bool> onSaveCardChanged,
  ) {
    if (!MoyasarCheckoutConfig.isConfigured) {
      return Center(child: Text(S.onlinePaymentUnavailable));
    }
    if (state.status == CardPaymentStatus.verifying ||
        state.status == CardPaymentStatus.paymentSucceeded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.chargeId != null &&
        (state.status == CardPaymentStatus.paymentPending ||
            state.status == CardPaymentStatus.paymentFailed)) {
      // Never re-mount a submission form with an already submitted givenID.
      // A declined attempt must go through a fresh server reservation.
      final failed = state.status == CardPaymentStatus.paymentFailed;
      return EmptyState(
        icon: AppIcons.creditCard,
        title: state.errorMessageCopy ?? S.paymentProcessing,
        actionLabel: failed || paymentMethod == 'stc_pay' ? S.retry : null,
        onAction: failed
            ? onRetryPrepare ??
                  context.read<CardPaymentCubit>().prepareMoyasarPayment
            : onRetryVerification,
      );
    }
    if (state.chargeId == null || state.paymentAmountMinor == null) {
      if (state.status == CardPaymentStatus.paymentFailed) {
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    state.errorMessageCopy ?? S.paymentPreparationUnavailable,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                CustomTextButton(
                  onPressed: () async {
                    final retry = onRetryPrepare;
                    if (retry != null) {
                      await retry();
                    } else {
                      await context
                          .read<CardPaymentCubit>()
                          .prepareMoyasarPayment();
                    }
                  },
                  child: Text(S.retry),
                ),
              ],
            ),
          ),
        );
      }
      if (previewMinor == null ||
          (state.status != CardPaymentStatus.initial &&
              state.status != CardPaymentStatus.creatingCharge)) {
        return const Center(child: CircularProgressIndicator());
      }
    }
    PaymentConfig configuration(CardPaymentState state) => PaymentConfig(
      publishableApiKey: MoyasarCheckoutConfig.publishableKey,
      amount: state.paymentAmountMinor!,
      currency: state.paymentCurrency ?? 'SAR',
      description: '${MoyasarCheckoutConfig.merchantName} payment',
      // These are card schemes within the single card method. Amex is not in
      // the SDK's default allowlist, so opt in explicitly alongside the other
      // Moyasar-supported schemes.
      supportedNetworks: paymentMethod == 'mada'
          ? const [PaymentNetwork.mada]
          : const [
              PaymentNetwork.mada,
              PaymentNetwork.visa,
              PaymentNetwork.masterCard,
              PaymentNetwork.amex,
              PaymentNetwork.unionPay,
            ],
      metadata: {
        'payment_id': state.chargeId!,
        'save_card_requested': saveCard ? 'true' : 'false',
      },
      givenID: state.chargeId,
      creditCard: CreditCardConfig(saveCard: saveCard, manual: false),
      applePay: MoyasarCheckoutConfig.applePayMerchantId.isEmpty
          ? null
          : ApplePayConfig(
              merchantId: MoyasarCheckoutConfig.applePayMerchantId,
              label: MoyasarCheckoutConfig.merchantName,
              manual: false,
              saveCard: false,
            ),
      samsungPay: MoyasarCheckoutConfig.samsungPayServiceId.isEmpty
          ? null
          : SamsungPayConfig(
              serviceId: MoyasarCheckoutConfig.samsungPayServiceId,
              merchantName: MoyasarCheckoutConfig.merchantName,
              orderNumber: state.chargeId,
            ),
    );
    final config = state.chargeId != null && state.paymentAmountMinor != null
        ? configuration(state)
        : null;
    Future<PaymentConfig?> prepare() async {
      final cubit = context.read<CardPaymentCubit>();
      if (cubit.state != state) return null;
      if (config != null) return config;
      if (state.status != CardPaymentStatus.initial) return null;
      final ready = await cubit.prepareForSubmission();
      if (!context.mounted ||
          ModalRoute.of(context)?.isCurrent == false ||
          ready == null ||
          ready.chargeId == null ||
          ready.paymentAmountMinor != previewMinor) {
        return null;
      }
      return configuration(ready);
    }

    final paymentForm = switch (paymentMethod) {
      'stc_pay' when MoyasarCheckoutConfig.stcPayEnabled => _StcPayCheckout(
        key: ValueKey('stc-pay-${previewMinor ?? state.chargeId}'),
        prepare: prepare,
        amountMinor: state.paymentAmountMinor ?? previewMinor!,
        onPaymentResult: onResult,
        onNewPayment: () =>
            context.read<CardPaymentCubit>().prepareMoyasarPayment(),
      ),
      'apple_pay' when config?.applePay != null => ApplePay(
        config: config!,
        onPaymentResult: onResult,
      ),
      'samsung_pay' when config?.samsungPay != null => SamsungPay(
        config: config!,
        onPaymentResult: onResult,
      ),
      'card' || 'mada' => _MoyasarCardEntry(
        prepare: prepare,
        amountMinor: state.paymentAmountMinor ?? previewMinor!,
        paymentMethod: paymentMethod,
        onPaymentResult: onResult,
        saveCard: saveCard,
        onSaveCardChanged: onSaveCardChanged,
      ),
      _ => Center(child: Text(S.noPaymentMethods)),
    };

    return sdk_material.Material(
      color: AppColor.paymentIvory,
      textStyle: Theme.of(context).textTheme.bodyMedium,
      child: Localizations.override(
        context: context,
        delegates: const [
          // ignore: deprecated_member_use
          sdk_localizations.GlobalMaterialLocalizations.delegate,
        ],
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PaymentScreenHeader(kind: PaymentHeaderKind.payment),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: paymentForm,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card form that shares the exact preview and entry fields used by AddCardPage.
/// Card data is sent to Moyasar once for this payment; it is never stored in
/// the app. 3DS stays inside the payment flow.
class _MoyasarCardEntry extends StatefulWidget {
  const _MoyasarCardEntry({
    required this.prepare,
    required this.amountMinor,
    required this.paymentMethod,
    required this.onPaymentResult,
    required this.saveCard,
    required this.onSaveCardChanged,
  });

  final Future<PaymentConfig?> Function() prepare;
  final int amountMinor;
  final String paymentMethod;
  final Function(dynamic) onPaymentResult;
  final bool saveCard;
  final ValueChanged<bool> onSaveCardChanged;

  @override
  State<_MoyasarCardEntry> createState() => _MoyasarCardEntryState();
}

class _MoyasarCardEntryState extends State<_MoyasarCardEntry> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = NoComposingUnderlineController();
  final _numberController = NoComposingUnderlineController();
  final _expiryController = NoComposingUnderlineController();
  final _cvvController = NoComposingUnderlineController();
  final _cvvFocusNode = FocusNode();
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cvvFocusNode.addListener(_handleCvvFocusChange);
  }

  void _handleCvvFocusChange() {
    if (mounted) setState(() {});
  }

  String get _digits => _numberController.text.replaceAll(RegExp(r'\D'), '');
  String get _month => _expiryController.text.split('/').first;
  String get _year => _expiryController.text.split('/').last;
  int get _cvvLength =>
      _digits.isNotEmpty && detectCardBrand(_digits) == CardBrand.amex ? 4 : 3;
  bool get _isExpectedNetwork =>
      widget.paymentMethod != 'mada' ||
      detectCardBrand(_digits) == CardBrand.mada;

  @override
  void dispose() {
    _nameController.clear();
    _numberController.clear();
    _expiryController.clear();
    _cvvController.clear();
    _nameController.dispose();
    _numberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _cvvFocusNode
      ..removeListener(_handleCvvFocusChange)
      ..dispose();
    super.dispose();
  }

  bool _isExpired() {
    final month = int.tryParse(_month);
    final year = int.tryParse(_year);
    if (month == null || year == null) return false;
    final fullYear = year < 100 ? 2000 + year : year;
    final now = DateTime.now();
    return fullYear < now.year || (fullYear == now.year && month < now.month);
  }

  Future<void> _pay() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final card = CardFormModel(
      name: _nameController.text.trim(),
      number: _digits,
      month: _month,
      year: _year,
      cvc: _cvvController.text,
    );
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final config = await widget.prepare();
      if (!mounted || config == null) {
        if (mounted) setState(() => _submitting = false);
        return;
      }
      final result = await _submitCardToMoyasar(
        config,
        card,
      ).timeout(const Duration(seconds: 45));
      if (mounted) _clearCardFields();
      if (!mounted) return;
      if (result is PaymentResponse &&
          result.status == PaymentStatus.initiated &&
          result.source is CardPaymentResponseSource) {
        final url = (result.source as CardPaymentResponseSource).transactionUrl;
        if (url != null && url.isNotEmpty) {
          setState(() => _submitting = false);
          var callbackReceived = false;
          await Navigator.of(context).push<void>(
            CustomerPageRoute(
              fullscreenDialog: true,
              builder: (_) => _CardThreeDsPage(
                transactionUrl: url,
                onComplete: (status, message) async {
                  callbackReceived = true;
                  if (status == PaymentStatus.paid.name) {
                    result.status = PaymentStatus.paid;
                  } else if (status == PaymentStatus.authorized.name) {
                    result.status = PaymentStatus.authorized;
                  } else {
                    result.status = PaymentStatus.failed;
                    (result.source as CardPaymentResponseSource).message =
                        message;
                  }
                  if (mounted) await widget.onPaymentResult(result);
                },
              ),
            ),
          );
          if (mounted && !callbackReceived) {
            await widget.onPaymentResult(result);
          }
          return;
        }
      }
      if (!mounted) return;
      setState(() => _submitting = false);
      await widget.onPaymentResult(result);
    } on TimeoutException {
      if (mounted) {
        _clearCardFields();
        await widget.onPaymentResult(null);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _clearCardFields();
          _submitting = false;
          _error = S.paymentRetryLater;
        });
        await widget.onPaymentResult(null);
      }
    }
  }

  Future<dynamic> _submitCardToMoyasar(
    PaymentConfig config,
    CardFormModel card,
  ) {
    return Moyasar.pay(
      apiKey: config.publishableApiKey,
      paymentRequest: PaymentRequest(
        config,
        CardPaymentRequestSource(
          creditCardData: card,
          tokenizeCard: widget.saveCard,
          manualPayment: false,
        ),
      ),
    );
  }

  void _clearCardFields() {
    _nameController.clear();
    _numberController.clear();
    _expiryController.clear();
    _cvvController.clear();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardPreview(
          cardData: CardPreviewData.fromNumber(_numberController.text),
          name: _nameController.text,
          expiry: _expiryController.text,
          showBackView: _cvvFocusNode.hasFocus,
          enableFloatingCard: !_submitting,
        ),
        const SizedBox(height: AppSpacing.paymentCompactSectionGap),
        CustomTextFormField(
          controller: _nameController,
          premiumPaymentStyle: true,
          visualFieldHeight: AppDimensions.paymentFieldHeight,
          bottomPadding: AppSpacing.sm,
          focusTransitionDuration: MotionTokens.paymentFocus,
          label: S.cardHolderName,
          hint: S.cardHolderName,
          icon: AppIcons.user,
          keyboardType: TextInputType.name,
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          validator: (value) => (value == null || value.trim().isEmpty)
              ? S.cardHolderRequired
              : null,
        ),
        CustomTextFormField(
          controller: _numberController,
          premiumPaymentStyle: true,
          visualFieldHeight: AppDimensions.paymentFieldHeight,
          bottomPadding: AppSpacing.sm,
          focusTransitionDuration: MotionTokens.paymentFocus,
          textDirection: TextDirection.ltr,
          label: S.cardNumber,
          hint: S.cardNumber,
          icon: AppIcons.creditCard,
          keyboardType: TextInputType.number,
          inputFormatters: [CardNumberInputFormatter()],
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
          validator: (value) =>
              value == null ||
                  !hasSupportedCardNumberLength(value) ||
                  !passesCardNumberChecksum(value) ||
                  !_isExpectedNetwork
              ? (widget.paymentMethod == 'mada'
                    ? S.madaCardRequired
                    : S.validCardNumber)
              : null,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CustomTextFormField(
                controller: _expiryController,
                premiumPaymentStyle: true,
                visualFieldHeight: AppDimensions.paymentFieldHeight,
                bottomPadding: AppSpacing.sm,
                focusTransitionDuration: MotionTokens.paymentFocus,
                textDirection: TextDirection.ltr,
                label: S.expires,
                hint: S.expiryFormatHint,
                icon: AppIcons.calendar,
                keyboardType: TextInputType.number,
                inputFormatters: [ExpiryDateInputFormatter()],
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  if (value == null || value.length < 5) return S.invalidDate;
                  final month = int.tryParse(_month);
                  if (month == null || month < 1 || month > 12) {
                    return S.invalidDate;
                  }
                  if (_isExpired()) return S.cardExpired;
                  return null;
                },
              ),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: CustomTextFormField(
                controller: _cvvController,
                premiumPaymentStyle: true,
                visualFieldHeight: AppDimensions.paymentFieldHeight,
                bottomPadding: AppSpacing.sm,
                focusTransitionDuration: MotionTokens.paymentFocus,
                textDirection: TextDirection.ltr,
                focusNode: _cvvFocusNode,
                label: S.shortCvvLabel,
                hint: S.shortCvvLabel,
                icon: AppIcons.password,
                keyboardType: TextInputType.number,
                obscureText: true,
                inputFormatters: [
                  PaymentDigitsOnlyInputFormatter(),
                  sdk_services.LengthLimitingTextInputFormatter(_cvvLength),
                ],
                textInputAction: TextInputAction.done,
                validator: (value) =>
                    value == null || value.length != _cvvLength
                    ? S.invalidCvvLength(_cvvLength)
                    : null,
              ),
            ),
          ],
        ),
        SizedBox(height: AppSpacing.sm),
        AnimatedContainer(
          duration: MotionTokens.stateChange,
          decoration: BoxDecoration(
            color: widget.saveCard
                ? AppColor.primaryColor.withValues(alpha: 0.055)
                : AppColor.cardSurface,
            borderRadius: BorderRadius.circular(AppRadius.r12),
            border: Border.all(
              color: widget.saveCard
                  ? AppColor.primaryColor.withValues(alpha: 0.42)
                  : AppColor.borderColor,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(AppRadius.r12),
            clipBehavior: Clip.antiAlias,
            child: CheckboxListTile(
              value: widget.saveCard,
              onChanged: _submitting
                  ? null
                  : (value) => widget.onSaveCardChanged(value ?? false),
              title: Text(
                S.saveCardForFuture,
                style: AppFonts.medium14(context)
                    .copyWith(color: AppColor.inputTextColor),
              ),
              controlAffinity: ListTileControlAffinity.trailing,
              contentPadding: EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.sm,
              ),
              dense: true,
              activeColor: AppColor.primaryColor,
            ),
          ),
        ),
        if (_error != null) ...[
          SizedBox(height: AppSpacing.md),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppFonts.base(context).copyWith(color: AppColor.errorColor),
          ),
        ],
        SizedBox(height: AppSpacing.lg),
        CustomBtn(
          width: double.infinity,
          text: S.totalToPay,
          onPressed: _pay,
          isLoading: _submitting,
          loadingText: S.paymentProcessing,
          trailingIcon: Text(
            Formatters.price(widget.amountMinor / 100),
            style: AppFonts.semiBold14(context)
                .copyWith(color: AppColor.whiteColor),
          ),
        ),
      ],
    ),
  );
}

class _CardThreeDsPage extends StatefulWidget {
  const _CardThreeDsPage({
    required this.transactionUrl,
    required this.onComplete,
  });

  final String transactionUrl;
  final Future<void> Function(String status, String message) onComplete;

  @override
  State<_CardThreeDsPage> createState() => _CardThreeDsPageState();
}

class _CardThreeDsPageState extends State<_CardThreeDsPage> {
  late final WebViewController? _controller;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    final transactionUri = PaymentRedirectPolicy.parseMoyasarTransaction(
      widget.transactionUrl,
    );
    if (transactionUri == null) {
      _controller = null;
      return;
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_completed) return NavigationDecision.prevent;
            final appReturn = PaymentRedirectPolicy.parseMoyasarAppReturn(
              request.url,
            );
            if (appReturn != null) {
              _completed = true;
              Navigator.of(context).pop();
              unawaited(
                widget.onComplete(
                  appReturn.queryParameters['status'] ?? '',
                  appReturn.queryParameters['message'] ?? '',
                ),
              );
              return NavigationDecision.prevent;
            }
            return PaymentRedirectPolicy.parseHttps(request.url) == null
                ? NavigationDecision.prevent
                : NavigationDecision.navigate;
          },
          onPageFinished: (pageUrl) {
            if (_completed) return;
            final page = PaymentRedirectPolicy.parseHttps(pageUrl);
            final callback = PaymentRedirectPolicy.parseHttps(
              PaymentConfig.callbackUrl,
            );
            if (page == null ||
                callback == null ||
                !PaymentRedirectPolicy.isCallback(page, callback)) {
              return;
            }
            _completed = true;
            final result = page.queryParameters;
            Navigator.of(context).pop();
            unawaited(
              widget.onComplete(
                result['status'] ?? '',
                result['message'] ?? '',
              ),
            );
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.transactionUrl));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.payment)),
    body: SafeArea(
      child: _controller == null
          ? Center(child: Text(S.paymentRetryLater))
          : WebViewWidget(controller: _controller),
    ),
  );
}

/// App-styled STC Pay flow. The bundled SDK OTP screen pops for every result,
/// including an invalid OTP, so the phone and OTP requests stay in the SDK
/// while this widget owns the retryable, in-place experience.
class _StcPayCheckout extends StatefulWidget {
  const _StcPayCheckout({
    super.key,
    required this.prepare,
    required this.amountMinor,
    required this.onPaymentResult,
    required this.onNewPayment,
  });

  final Future<PaymentConfig?> Function() prepare;
  final int amountMinor;
  final Function(dynamic) onPaymentResult;
  final VoidCallback onNewPayment;

  @override
  State<_StcPayCheckout> createState() => _StcPayCheckoutState();
}

class _StcPayCheckoutState extends State<_StcPayCheckout> {
  final _phoneController = NoComposingUnderlineController();
  final _otpController = NoComposingUnderlineController();
  String? _transactionUrl;
  String? _error;
  bool _submitting = false;

  bool get _awaitingOtp => _transactionUrl != null;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    if (_submitting) return;
    final phone = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    if (!RegExp(r'^05\d{8}$').hasMatch(phone)) {
      setState(() => _error = S.invalidSaudiPhone);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final config = await widget.prepare();
      if (!mounted || config == null) {
        if (mounted) setState(() => _submitting = false);
        return;
      }
      final result = await Moyasar.pay(
        apiKey: config.publishableApiKey,
        paymentRequest: PaymentRequest(config, StcRequestSource(mobile: phone)),
      ).timeout(const Duration(seconds: 45));
      if (!mounted) return;
      if (result is PaymentResponse &&
          result.status == PaymentStatus.initiated &&
          result.source is StcResponseSource) {
        final url = (result.source as StcResponseSource).transactionUrl;
        if (url != null && url.isNotEmpty) {
          setState(() {
            _transactionUrl = url;
            _submitting = false;
            _error = null;
          });
          return;
        }
      }
      if (result is PaymentResponse &&
          {
            PaymentStatus.paid,
            PaymentStatus.captured,
            PaymentStatus.authorized,
          }.contains(result.status)) {
        await widget.onPaymentResult(result);
        if (mounted) setState(() => _submitting = false);
        return;
      }
      setState(() {
        _submitting = false;
        _error = _resultMessage(result, isOtp: false);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = S.stcConnectionFailed;
        });
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (_submitting) return;
    if (_otpController.text.length != 6) {
      setState(() => _error = S.invalidVerificationCode);
      return;
    }
    final transactionUrl = _transactionUrl;
    if (transactionUrl == null ||
        PaymentRedirectPolicy.parseMoyasarTransaction(transactionUrl) == null) {
      setState(() => _error = S.stcOtpVerificationFailed);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await Moyasar.verifyOTP(
        transactionURL: transactionUrl,
        otpRequest: OtpRequestSource(otpValue: _otpController.text),
      ).timeout(const Duration(seconds: 45));
      if (!mounted) return;
      if (result is PaymentResponse &&
          {
            PaymentStatus.paid,
            PaymentStatus.captured,
            PaymentStatus.authorized,
          }.contains(result.status)) {
        await widget.onPaymentResult(result);
        if (mounted) setState(() => _submitting = false);
        return;
      }

      // Keep this screen mounted for rejected/invalid OTP responses. Verify
      // with our server as well so the intent ledger stays in sync, but let
      // this form own the inline retry message.
      final message = _resultMessage(result, isOtp: true);
      setState(() {
        _submitting = false;
        _error = message;
      });
      await widget.onPaymentResult(result);
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = S.stcOtpVerificationFailed;
        });
      }
    }
  }

  String _resultMessage(dynamic result, {required bool isOtp}) {
    String? message;
    if (result is PaymentResponse && result.source is StcResponseSource) {
      message = (result.source as StcResponseSource).message?.trim();
    }
    try {
      final dynamic value = (result as dynamic).message;
      if ((message == null || message.isEmpty) && value is String) {
        message = value.trim();
      }
    } on NoSuchMethodError {
      // Some SDK error types intentionally have no message property.
    }

    final normalized = (message ?? '').toLowerCase();
    if (isOtp &&
        (normalized.contains('invalid otp') ||
            normalized.contains('incorrect otp') ||
            normalized.contains('wrong otp') ||
            normalized.contains('otp is invalid') ||
            normalized.contains('رمز التحقق غير صحيح'))) {
      return S.invalidStcOtp;
    }
    // Payment provider payloads may contain server diagnostics or identifiers;
    // keep those out of the customer UI and return a localized recovery step.
    return isOtp ? S.stcOtpVerificationFailed : S.stcPaymentStartFailed;
  }

  void _changePhone() {
    _otpController.clear();
    setState(() {
      _transactionUrl = null;
      _error = null;
    });
    widget.onNewPayment();
  }

  @override
  Widget build(BuildContext context) {
    final amount = Formatters.price(widget.amountMinor / 100);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.r24),
            gradient: const LinearGradient(
              colors: [AppColor.stcPayStart, AppColor.stcPayEnd],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            boxShadow: AppShadows.providerBanner,
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              PositionedDirectional(
                top: -AppSizes.px28,
                end: -AppSizes.px24,
                child: ExcludeSemantics(
                  child: Container(
                    width: AppSizes.px136,
                    height: AppSizes.px136,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColor.onPrimaryRing,
                        width: AppSizes.px1_5,
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.paymentPanelInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: AppDimensions.paymentProviderIconBox,
                          height: AppDimensions.paymentProviderIconBox,
                          decoration: BoxDecoration(
                            color: AppColor.stcPayMarkSurface,
                            borderRadius: BorderRadius.circular(AppRadius.r14),
                            border: Border.all(color: AppColor.onPrimaryRing),
                          ),
                          child: const Icon(
                            Icons.account_balance_wallet_rounded,
                            color: AppColor.whiteColor,
                            size: AppIconSize.providerMark,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'stc pay',
                                textDirection: TextDirection.ltr,
                                style: AppFonts.of(
                                  context,
                                  size: AppFontSizes.size22,
                                  weight: AppFontWeights.bold,
                                  letterSpacing: AppLetterSpacings.label,
                                ).copyWith(color: AppColor.whiteColor),
                              ),
                              SizedBox(height: AppSpacing.xxs),
                              Text(
                                S.stcPaySecureFast,
                                style: AppFonts.of(
                                  context,
                                  size: AppFontSizes.size14,
                                  lineHeight: AppTextHeights.body,
                                ).copyWith(color: AppColor.stcPaySoft),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          width: AppSizes.px36,
                          height: AppSizes.px36,
                          decoration: BoxDecoration(
                            color: AppColor.onPrimarySurface,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified_user_rounded,
                            color: AppColor.whiteMuted,
                            size: AppIconSize.md,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      S.paymentAmountDue,
                      style: AppFonts.of(
                        context,
                        size: AppFontSizes.size13,
                      ).copyWith(color: AppColor.stcPaySoft),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      amount,
                      textDirection: isRtl
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: AppFonts.bold28(context)
                          .copyWith(color: AppColor.whiteColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColor.paymentField,
            borderRadius: BorderRadius.circular(AppRadius.r22),
            border: Border.all(color: AppColor.modernBorder),
            boxShadow: AppShadows.floatingBottomNavigation,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _awaitingOtp ? S.stcVerifyPhone : S.stcPayWithProvider,
                      textAlign: isRtl ? TextAlign.right : TextAlign.left,
                      style: AppFonts.of(
                        context,
                        size: AppFontSizes.size18,
                        weight: AppFontWeights.bold,
                      ).copyWith(color: AppColor.paymentInk),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColor.stcPayAction.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.r20),
                    ),
                    child: Text(
                      _awaitingOtp ? '2 / 2' : '1 / 2',
                      textDirection: TextDirection.ltr,
                      style: AppFonts.semiBold12(context)
                          .copyWith(color: AppColor.stcPayAction),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _awaitingOtp ? S.stcOtpInstruction : S.stcPhoneInstruction,
                textAlign: isRtl ? TextAlign.right : TextAlign.left,
                style: AppFonts.of(
                  context,
                  size: AppFontSizes.size14,
                  lineHeight: AppTextHeights.body,
                ).copyWith(color: AppColor.paymentMutedInk),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_awaitingOtp) ...[
                TextField(
                  spellCheckConfiguration:
                      const SpellCheckConfiguration.disabled(),
                  controller: _otpController,
                  enabled: !_submitting,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  inputFormatters: [
                    sdk_services.FilteringTextInputFormatter.digitsOnly,
                    sdk_services.LengthLimitingTextInputFormatter(6),
                  ],
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    labelText: S.verificationCode,
                    hintText: '••••••',
                    counterText: '',
                    prefixIcon: const Icon(Icons.sms_outlined),
                    filled: true,
                    fillColor: AppColor.paymentIvory,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                      borderSide: const BorderSide(
                        color: AppColor.modernBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                      borderSide: const BorderSide(
                        color: AppColor.modernBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                      borderSide: const BorderSide(
                        color: AppColor.stcPayAction,
                        width: AppSizes.px1_5,
                      ),
                    ),
                  ),
                  style: AppFonts.of(
                    context,
                    size: AppFontSizes.size24,
                    letterSpacing: AppLetterSpacings.verificationCode,
                  ),
                ),
              ] else ...[
                TextField(
                  spellCheckConfiguration:
                      const SpellCheckConfiguration.disabled(),
                  controller: _phoneController,
                  enabled: !_submitting,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  maxLength: 10,
                  inputFormatters: [
                    sdk_services.FilteringTextInputFormatter.digitsOnly,
                    sdk_services.LengthLimitingTextInputFormatter(10),
                  ],
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    labelText: S.phoneHint,
                    hintText: S.phoneHint,
                    counterText: '',
                    prefixIcon: const Icon(Icons.phone_iphone_rounded),
                    filled: true,
                    fillColor: AppColor.paymentIvory,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                      borderSide: const BorderSide(
                        color: AppColor.modernBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                      borderSide: const BorderSide(
                        color: AppColor.modernBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                      borderSide: const BorderSide(
                        color: AppColor.stcPayAction,
                        width: AppSizes.px1_5,
                      ),
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.px14,
                    vertical: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: AppColor.errorSurface,
                    borderRadius: BorderRadius.circular(AppRadius.r14),
                    border: Border.all(color: AppColor.errorBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: AppColor.errorColor,
                      ),
                      const SizedBox(width: AppSpacing.iconLabelGap),
                      Expanded(
                        child: Text(
                          _error!,
                          textAlign: isRtl ? TextAlign.right : TextAlign.left,
                          style: AppFonts.of(
                            context,
                            size: AppFontSizes.size14,
                            weight: AppFontWeights.semiBold,
                            lineHeight: AppTextHeights.compactBody,
                          ).copyWith(color: AppColor.errorColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              CustomBtn(
                onPressed: _submitting
                    ? null
                    : _awaitingOtp
                    ? _verifyOtp
                    : _requestOtp,
                text: _awaitingOtp
                    ? S.confirmStcPayment(amount)
                    : S.sendVerificationCode,
                loadingText: S.verifyingPaymentCode,
                isLoading: _submitting,
                backgroundColor: AppColor.stcPayAction,
                textColor: AppColor.whiteColor,
                height: AppDimensions.buttonHeight,
                borderRadius: AppDimensions.buttonRadius,
                trailingIcon: Icon(
                  _awaitingOtp
                      ? Icons.lock_open_rounded
                      : isRtl
                      ? Icons.arrow_back_rounded
                      : Icons.arrow_forward_rounded,
                  size: AppIconSize.md,
                ),
              ),
              if (_awaitingOtp) ...[
                const SizedBox(height: AppSpacing.sm),
                CustomTextButton.icon(
                  onPressed: _submitting ? null : _changePhone,
                  icon: const Icon(Icons.edit_rounded, size: AppIconSize.lg),
                  label: Text(S.changePhoneNumber),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: AppIconSize.sm,
              color: AppColor.paymentMutedInk,
            ),
            const SizedBox(width: AppSpacing.px6),
            Flexible(
              child: Text(
                S.securePaymentData,
                textAlign: TextAlign.center,
                style: AppFonts.regular12(context)
                    .copyWith(color: AppColor.paymentMutedInk),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.px10),
      ],
    );
  }
}
