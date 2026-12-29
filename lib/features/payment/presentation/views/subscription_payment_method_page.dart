import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/checkout/data/model/payment_method_model.dart';
import 'package:new_coffee/features/checkout/presentation/views/widgets/payment_option_tile.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/data/model/saved_card_model.dart';
import 'package:new_coffee/features/payment/presentation/manager/saved_cards/saved_cards_cubit.dart';
import 'package:new_coffee/shared/utils/formatters.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/selection_radio.dart';

/// A selected, online payment route for a subscription payment.
///
/// A saved-card choice contains only the vault row id and safe display data;
/// card numbers and verification codes never enter this page.
class SubscriptionPaymentSelection {
  const SubscriptionPaymentSelection({
    required this.methodCode,
    this.savedCardId,
  });

  final String methodCode;
  final String? savedCardId;
}

/// Lets the customer choose a live electronic method or one of their saved
/// cards before opening the subscription payment form.
class SubscriptionPaymentMethodPage extends StatefulWidget {
  const SubscriptionPaymentMethodPage({
    super.key,
    required this.amount,
    required this.currency,
    required this.paymentMethods,
    required this.savedCardsCubit,
  });

  final double amount;
  final String currency;
  final List<PaymentMethodModel> paymentMethods;
  final SavedCardsCubit savedCardsCubit;

  @override
  State<SubscriptionPaymentMethodPage> createState() =>
      _SubscriptionPaymentMethodPageState();
}

class _SubscriptionPaymentMethodPageState
    extends State<SubscriptionPaymentMethodPage> {
  PaymentMethodModel? _selectedMethod;
  SavedCardModel? _selectedCard;

  PaymentMethodModel? _methodForCard(SavedCardModel card) {
    if (!card.isActive || card.provider != 'moyasar') return null;
    final code = card.brand == CardBrand.mada ? 'mada' : 'card';
    for (final method in widget.paymentMethods) {
      if (method.isOnline &&
          method.isCardMethod &&
          method.code == code &&
          method.isAvailableOnThisDevice) {
        return method;
      }
    }
    return null;
  }

  void _selectMethod(PaymentMethodModel method) {
    if (!method.canStartNewPayment) return;
    setState(() {
      _selectedMethod = method;
      _selectedCard = null;
    });
  }

  void _selectCard(SavedCardModel card) {
    final method = _methodForCard(card);
    if (method == null) return;
    setState(() {
      _selectedMethod = method;
      _selectedCard = card;
    });
  }

  void _continue() {
    final method = _selectedMethod;
    if (method == null || !mounted) return;
    Navigator.of(context).pop(
      SubscriptionPaymentSelection(
        methodCode: method.code ?? 'card',
        savedCardId: _selectedCard?.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final methods = widget.paymentMethods.where((method) => method.isOnline);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(S.paymentMethod),
      ),
      body: BlocBuilder<SavedCardsCubit, SavedCardsState>(
        bloc: widget.savedCardsCubit,
        builder: (context, savedState) {
          final savedCards = savedState.cards
              .where((card) => _methodForCard(card) != null)
              .toList(growable: false);
          return ListView(
            padding: AppLayout.pageBody,
            children: [
              Container(
                padding: EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColor.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.r16),
                  border: Border.all(color: AppColor.primaryColor),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        S.paymentAmountDue,
                        style: AppFonts.medium14(context)
                            .copyWith(color: AppColor.textSecondary),
                      ),
                    ),
                    Text(
                      Formatters.price(widget.amount, widget.currency),
                      style: AppFonts.bold20(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ],
                ),
              ),
              if (savedState.loadErrorCopy != null) ...[
                SizedBox(height: AppSpacing.md),
                _SavedCardsReadError(
                  message: savedState.loadErrorCopy!,
                  onRetry: widget.savedCardsCubit.load,
                ),
              ],
              if (savedCards.isNotEmpty) ...[
                SizedBox(height: AppSpacing.lg),
                Text(S.payWithSavedCard, style: AppFonts.semiBold16(context)),
                SizedBox(height: AppSpacing.sm),
                for (final card in savedCards)
                  _SavedCardChoiceTile(
                    card: card,
                    selected: _selectedCard?.id == card.id,
                    onTap: () => _selectCard(card),
                  ),
              ],
              SizedBox(height: AppSpacing.lg),
              Text(S.morePaymentOptions, style: AppFonts.semiBold16(context)),
              SizedBox(height: AppSpacing.md),
              for (final method in methods)
                PaymentOptionTile(
                  method: method,
                  selected:
                      _selectedCard == null && _selectedMethod?.id == method.id,
                  onTap: () => _selectMethod(method),
                ),
              if (methods.isEmpty && savedCards.isEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  child: Text(
                    S.noPaymentMethods,
                    style: AppFonts.medium14(context)
                        .copyWith(color: AppColor.errorColor),
                  ),
                ),
              SizedBox(height: AppSpacing.md),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: AppLayout.pageBody,
          child: CustomFilledButton(
            onPressed: _selectedMethod == null ? null : _continue,
            child: Text(S.continueToPayment),
          ),
        ),
      ),
    );
  }
}

class _SavedCardsReadError extends StatelessWidget {
  const _SavedCardsReadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.r12),
        border: Border.all(color: AppColor.borderColor),
      ),
      child: Row(
        children: [
          Icon(AppIcons.information, color: AppColor.greyColor),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: AppFonts.regular12(context)
                  .copyWith(color: AppColor.textSecondary),
            ),
          ),
          CustomTextButton(onPressed: onRetry, child: Text(S.retry)),
        ],
      ),
    );
  }
}

class _SavedCardChoiceTile extends StatelessWidget {
  const _SavedCardChoiceTile({
    required this.card,
    required this.selected,
    required this.onTap,
  });

  final SavedCardModel card;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${card.displayBrand} ${card.maskedNumber}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: MotionTokens.stateChange,
          margin: EdgeInsets.only(bottom: AppSpacing.sm),
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.r8),
            color: selected ? AppColor.primarySoft : AppColor.transparent,
            border: Border.all(
              color: selected ? AppColor.primaryColor : AppColor.borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.creditCard,
                color: selected ? AppColor.primaryColor : AppColor.greyColor,
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${card.displayBrand}  ${card.maskedNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.medium14(context).copyWith(
                        color: selected
                            ? AppColor.primaryColor
                            : AppColor.textPrimary,
                      ),
                    ),
                    SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${S.cardExpires} ${card.expiry}',
                      style: AppFonts.regular12(context)
                          .copyWith(color: AppColor.greyColor),
                    ),
                  ],
                ),
              ),
              SizedBox(width: AppSpacing.sm),
              SelectionRadio(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}
