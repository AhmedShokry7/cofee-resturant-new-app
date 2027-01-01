import 'package:material_ui/material_ui.dart';

import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_format.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

/// Presentation for a tender workflow. Cashier input and confirmation are
/// callbacks so payment validation remains owned by the POS state layer.
class PosCheckoutSurface extends StatelessWidget {
  const PosCheckoutSurface({
    super.key,
    required this.state,
    required this.amountText,
    required this.onClose,
    this.onCompany,
    this.companyName,
    required this.onModeChanged,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onClear,
    required this.onExact,
    required this.onQuickAmount,
    required this.onSubmit,
    this.error,
  });

  final PosState state;
  final String amountText;
  final String? error;
  final VoidCallback? onClose;
  final VoidCallback? onCompany;
  final String? companyName;
  final ValueChanged<PosPaymentMode> onModeChanged;
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onExact;
  final ValueChanged<double> onQuickAmount;
  final VoidCallback onSubmit;

  String? get _notice {
    if (error != null) return error;
    final blocker = state.checkoutBlocker;
    if (blocker == null || state.isPlacingOrder) return null;
    return posCheckoutBlockerMessage(blocker);
  }

  bool get _noticeIsError {
    if (error != null) return true;
    return state.checkoutBlocker == PosCheckoutBlocker.tableUnavailable ||
        state.checkoutBlocker == PosCheckoutBlocker.paymentInvalid;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                constraints.maxWidth >=
                AppDimensions.posCheckoutTwoColumnMinWidth;
            final content = wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: _CheckoutSummaryPane(
                          state: state,
                          amountText: amountText,
                          notice: _notice,
                          noticeIsError: _noticeIsError,
                          showAction: true,
                          onModeChanged: onModeChanged,
                          onSubmit: onSubmit,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        flex: 6,
                        child: _CheckoutEntryPane(
                          state: state,
                          amountText: amountText,
                          onDigit: onDigit,
                          onDecimal: onDecimal,
                          onBackspace: onBackspace,
                          onClear: onClear,
                          onExact: onExact,
                          onQuickAmount: onQuickAmount,
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CheckoutSummaryPane(
                        state: state,
                        amountText: amountText,
                        notice: null,
                        noticeIsError: false,
                        showAction: false,
                        onModeChanged: onModeChanged,
                        onSubmit: onSubmit,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _CheckoutEntryPane(
                        state: state,
                        amountText: amountText,
                        onDigit: onDigit,
                        onDecimal: onDecimal,
                        onBackspace: onBackspace,
                        onClear: onClear,
                        onExact: onExact,
                        onQuickAmount: onQuickAmount,
                      ),
                    ],
                  );

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CheckoutHeader(onClose: onClose),
                if (onCompany != null)
                  TextButton(
                    key: const Key('pos-company'),
                    onPressed: state.isPlacingOrder ? null : onCompany,
                    child: Text(
                      companyName == null
                          ? S.companyInvoice
                          : '${S.companyInvoice} · $companyName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                Flexible(
                  fit: FlexFit.loose,
                  child: SingleChildScrollView(
                    key: const Key('pos-checkout-content-scroll'),
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? AppSpacing.lg : AppSpacing.sm,
                      vertical: wide ? AppSpacing.lg : AppSpacing.xs,
                    ),
                    child: content,
                  ),
                ),
                if (!wide)
                  _CheckoutFooter(
                    state: state,
                    notice: _notice,
                    noticeIsError: _noticeIsError,
                    onSubmit: onSubmit,
                  ),
                if (state.isPlacingOrder)
                  LinearProgressIndicator(
                    color: AppColor.adminAccent,
                    backgroundColor: adminControlBorderColor(theme),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CheckoutHeader extends StatelessWidget {
  const _CheckoutHeader({required this.onClose});

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: adminRowBorderColor(theme))),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  S.posPayment,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size16,
                    fontWeight: AppFontWeights.bold,
                    height: AppTextHeights.line1_3,
                  ),
                ),
                Text(
                  S.posCheckoutSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    height: AppTextHeights.line1_4,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: S.close,
            onPressed: onClose,
            constraints: const BoxConstraints.tightFor(
              width: AppSizes.px48,
              height: AppSizes.px48,
            ),
            padding: EdgeInsets.zero,
            icon: AppIcon(
              AppIcons.cancel01,
              size: AppSizes.px18,
              color: adminMutedColor(theme),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutSummaryPane extends StatelessWidget {
  const _CheckoutSummaryPane({
    required this.state,
    required this.amountText,
    required this.notice,
    required this.noticeIsError,
    required this.showAction,
    required this.onModeChanged,
    required this.onSubmit,
  });

  final PosState state;
  final String amountText;
  final String? notice;
  final bool noticeIsError;
  final bool showAction;
  final ValueChanged<PosPaymentMode> onModeChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final isCash = state.paymentMode == PosPaymentMode.cash;
    final isSplit = state.paymentMode == PosPaymentMode.split;
    final usesCash = isCash || isSplit;
    final outstanding = isSplit
        ? state.splitCardAmount
        : state.cashRemainingDue;
    final change = isSplit ? 0.0 : state.cashChangeDue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _OrderSummaryPanel(state: state),
        const SizedBox(height: AppSpacing.md),
        Text(
          S.posPayment,
          style: TextStyle(
            color: adminHeadingColor(Theme.of(context)),
            fontSize: AppFontSizes.size12,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            if (state.cashMethod != null)
              _PaymentMethodChip(
                label: S.posPayCash,
                icon: AppIcons.coins01,
                selected: isCash,
                enabled: !state.isPlacingOrder,
                onTap: () => onModeChanged(PosPaymentMode.cash),
              ),
            if (state.cardMethod != null)
              _PaymentMethodChip(
                label: S.posPayCard,
                icon: AppIcons.creditCard,
                selected: state.paymentMode == PosPaymentMode.card,
                enabled: !state.isPlacingOrder,
                onTap: () => onModeChanged(PosPaymentMode.card),
              ),
            if (state.canSplitPayment)
              _PaymentMethodChip(
                label: S.posPaySplit,
                icon: AppIcons.invoice01,
                selected: isSplit,
                enabled: !state.isPlacingOrder,
                onTap: () => onModeChanged(PosPaymentMode.split),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (usesCash)
          _TenderAmountPanel(
            state: state,
            amountText: amountText,
            outstanding: outstanding,
            change: change,
            split: isSplit,
          )
        else
          _CardTenderSummary(total: state.cartTotal),
        if (showAction && notice != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _CheckoutMessage(message: notice!, error: noticeIsError),
        ],
        if (showAction) ...[
          const SizedBox(height: AppSpacing.md),
          _ConfirmPaymentButton(state: state, onSubmit: onSubmit),
        ],
      ],
    );
  }
}

class _OrderSummaryPanel extends StatelessWidget {
  const _OrderSummaryPanel({required this.state});

  final PosState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = state.cartSummary;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  S.posOrderSummary,
                  style: TextStyle(
                    color: adminHeadingColor(theme),
                    fontSize: AppFontSizes.size12,
                    fontWeight: AppFontWeights.bold,
                  ),
                ),
              ),
              AppIcon(
                AppIcons.shoppingBag01,
                size: AppSizes.px16,
                color: adminMutedColor(theme),
              ),
              const SizedBox(width: AppSizes.px4),
              Text(
                localizeDigits('${summary.quantity}'),
                style: TextStyle(
                  color: adminMutedColor(theme),
                  fontSize: AppFontSizes.size10_5,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ],
          ),
          if (summary.hasDiscount) ...[
            const SizedBox(height: AppSpacing.sm),
            _SummaryRow(
              label: S.posBeforeDiscount,
              value: summary.beforeDiscount,
            ),
            const SizedBox(height: AppSizes.px4),
            _SummaryRow(
              label: S.posDiscount,
              value: summary.discount,
              negative: true,
              valueColor: AppColor.trendPositive,
            ),
          ],
          const SizedBox(height: AppSizes.px6),
          _SummaryRow(label: S.posSubtotal, value: summary.subtotal),
          if (summary.tax > 0 || summary.vat > 0) ...[
            const SizedBox(height: AppSizes.px4),
            _SummaryRow(
              label: summary.tax > 0 ? S.posTax : S.posVatIncluded,
              value: summary.tax > 0 ? summary.tax : summary.vat,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, color: adminRowBorderColor(theme)),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                S.posTotal,
                style: TextStyle(
                  color: adminHeadingColor(theme),
                  fontSize: AppFontSizes.size14,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
              const Spacer(),
              _CurrencyAmount(
                value: summary.total,
                prominent: true,
                color: adminFlagForeground(theme, AppColor.adminAccent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TenderAmountPanel extends StatelessWidget {
  const _TenderAmountPanel({
    required this.state,
    required this.amountText,
    required this.outstanding,
    required this.change,
    required this.split,
  });

  final PosState state;
  final String amountText;
  final double outstanding;
  final double change;
  final bool split;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final receivedLabel = split ? S.posSplitCashLabel : S.posCashReceivedLabel;
    final remainderLabel = split
        ? S.posSplitCardLabel
        : outstanding > 0
        ? S.posCashRemainingLabel
        : S.posCashChangeLabel;
    final remainder = split
        ? state.splitCardAmount
        : change > 0
        ? change
        : outstanding;
    final remainderAccent = split
        ? null
        : change > 0
        ? AppColor.trendPositive
        : outstanding > 0
        ? AppColor.adminWarning
        : null;
    final remainderColor = remainderAccent == null
        ? adminHeadingColor(theme)
        : adminFlagForeground(theme, remainderAccent);
    final remainderSurface = change > 0
        ? AppColor.trendPositiveSurface
        : AppColor.adminWarningSurface;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TenderMetric(
              label: receivedLabel,
              value: amountText.isEmpty ? localizeDigits('0') : amountText,
              valueColor: adminHeadingColor(theme),
              prominent: false,
            ),
          ),
          Container(
            width: AppSizes.px1,
            height: AppSizes.px42,
            color: adminRowBorderColor(theme),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: remainderAccent == null
                    ? null
                    : adminFlagBackground(
                        theme,
                        remainderAccent,
                        remainderSurface,
                      ),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: remainderAccent == null
                    ? null
                    : Border.all(color: remainderColor.withValues(alpha: .24)),
              ),
              child: _TenderMetric(
                label: remainderLabel,
                value: posAmount(remainder),
                valueColor: remainderColor,
                labelColor: remainderAccent,
                prominent: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TenderMetric extends StatelessWidget {
  const _TenderMetric({
    required this.label,
    required this.value,
    required this.valueColor,
    this.labelColor,
    required this.prominent,
  });

  final String label;
  final String value;
  final Color valueColor;
  final Color? labelColor;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: labelColor ?? adminMutedColor(Theme.of(context)),
              fontSize: AppFontSizes.size11_5,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          const SizedBox(height: AppSizes.px4),
          Semantics(
            label: label,
            value: value,
            child: Text(
              value,
              textDirection: TextDirection.ltr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor,
                fontSize: prominent ? AppFontSizes.size18 : AppFontSizes.size16,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutEntryPane extends StatelessWidget {
  const _CheckoutEntryPane({
    required this.state,
    required this.amountText,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onClear,
    required this.onExact,
    required this.onQuickAmount,
  });

  final PosState state;
  final String amountText;
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onExact;
  final ValueChanged<double> onQuickAmount;

  static const _denominations = <double>[5, 10, 20, 50, 100, 200, 500];

  @override
  Widget build(BuildContext context) {
    final isCard = state.paymentMode == PosPaymentMode.card;
    final cashValue = state.paymentMode == PosPaymentMode.split
        ? state.splitCashAmount
        : state.cashReceivedAmount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isCard)
          _CardEntryPanel(total: state.cartTotal)
        else ...[
          _AmountEntryDisplay(
            amountText: amountText,
            label: state.paymentMode == PosPaymentMode.split
                ? S.posSplitCashLabel
                : S.posCashReceivedLabel,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final denomination in _denominations)
                _DenominationButton(
                  key: Key('pos-denomination-${denomination.toInt()}'),
                  value: denomination,
                  selected: cashValue == denomination,
                  onTap: state.isPlacingOrder
                      ? null
                      : () => onQuickAmount(denomination),
                ),
              if (state.paymentMode == PosPaymentMode.cash)
                _DenominationButton(
                  key: const Key('pos-exact-amount'),
                  label: S.posExactAmount,
                  selected: cashValue == state.cartTotal,
                  onTap: state.isPlacingOrder ? null : onExact,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _NumericKeypad(
            enabled: !state.isPlacingOrder,
            onDigit: onDigit,
            onDecimal: onDecimal,
            onBackspace: onBackspace,
            onClear: onClear,
          ),
        ],
      ],
    );
  }
}

class _AmountEntryDisplay extends StatelessWidget {
  const _AmountEntryDisplay({required this.amountText, required this.label});

  final String amountText;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size10,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          const SizedBox(height: AppSizes.px4),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: label,
                  value: amountText,
                  child: Text(
                    amountText.isEmpty ? localizeDigits('0') : amountText,
                    key: const Key('pos-checkout-amount-display'),
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminHeadingColor(theme),
                      fontSize: AppFontSizes.size32,
                      fontWeight: AppFontWeights.bold,
                      height: AppTextHeights.line1_2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              CurrencyIcon(
                size: AppSizes.px24,
                color: adminFlagForeground(theme, AppColor.adminAccent),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardEntryPanel extends StatelessWidget {
  const _CardEntryPanel({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(
        minHeight: AppDimensions.posCheckoutKeyHeight,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.px48,
            height: AppSizes.px48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: AppIcon(
              AppIcons.creditCard,
              size: AppSizes.px24,
              color: adminFlagForeground(theme, AppColor.adminAccent),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  S.posPayCard,
                  style: TextStyle(
                    color: adminMutedColor(theme),
                    fontSize: AppFontSizes.size10_5,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const SizedBox(height: AppSizes.px4),
                _CurrencyAmount(value: total, prominent: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  const _NumericKeypad({
    required this.enabled,
    required this.onDigit,
    required this.onDecimal,
    required this.onBackspace,
    required this.onClear,
  });

  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onDecimal;
  final VoidCallback onBackspace;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            key: const Key('pos-keypad-clear'),
            onPressed: enabled ? onClear : null,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, AppSizes.px48),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            ),
            icon: const AppIcon(AppIcons.delete01, size: AppSizes.px16),
            label: Text(S.posClearAmount),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              _KeypadRow(
                values: const ['7', '8', '9'],
                enabled: enabled,
                onDigit: onDigit,
              ),
              const SizedBox(height: AppSpacing.xs),
              _KeypadRow(
                values: const ['4', '5', '6'],
                enabled: enabled,
                onDigit: onDigit,
              ),
              const SizedBox(height: AppSpacing.xs),
              _KeypadRow(
                values: const ['1', '2', '3'],
                enabled: enabled,
                onDigit: onDigit,
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _KeypadButton(
                      key: const Key('pos-keypad-decimal'),
                      label: '.',
                      enabled: enabled,
                      onTap: onDecimal,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _KeypadButton(
                      key: const Key('pos-keypad-0'),
                      // Keep physical calculator glyphs Latin in RTL too, so
                      // the zero cannot be mistaken for the decimal point.
                      label: '0',
                      enabled: enabled,
                      onTap: () => onDigit('0'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _KeypadButton(
                      key: const Key('pos-keypad-backspace'),
                      icon: AppIcons.arrowLeft01,
                      semanticLabel: S.posBackspaceAmount,
                      enabled: enabled,
                      onTap: onBackspace,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KeypadRow extends StatelessWidget {
  const _KeypadRow({
    required this.values,
    required this.enabled,
    required this.onDigit,
  });

  final List<String> values;
  final bool enabled;
  final ValueChanged<String> onDigit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < values.length; index++) ...[
          Expanded(
            child: _KeypadButton(
              key: Key('pos-keypad-${values[index]}'),
              label: values[index],
              enabled: enabled,
              onTap: () => onDigit(values[index]),
            ),
          ),
          if (index != values.length - 1) const SizedBox(width: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _KeypadButton extends StatelessWidget {
  const _KeypadButton({
    super.key,
    required this.enabled,
    required this.onTap,
    this.label,
    this.icon,
    this.semanticLabel,
  });

  final String? label;
  final IconData? icon;
  final String? semanticLabel;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final child = label != null
        ? Text(
            label!,
            style: TextStyle(
              color: adminHeadingColor(theme),
              fontSize: AppFontSizes.size24,
              fontWeight: AppFontWeights.semiBold,
            ),
          )
        : Semantics(
            label: semanticLabel,
            child: AppIcon(
              icon!,
              size: AppSizes.px22,
              color: adminBodyColor(theme),
            ),
          );
    return SizedBox(
      height: AppDimensions.posCheckoutKeyHeight,
      child: OutlinedButton(
        onPressed: enabled ? onTap : null,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          side: BorderSide(color: adminControlBorderColor(theme)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _DenominationButton extends StatelessWidget {
  const _DenominationButton({
    super.key,
    required this.selected,
    required this.onTap,
    this.value,
    this.label,
  });

  final double? value;
  final String? label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? adminFlagForeground(theme, AppColor.adminAccent)
        : adminBodyColor(theme);
    final text = label ?? posMoneyInput(value ?? 0);
    return Semantics(
      button: true,
      selected: selected,
      label: text,
      child: Material(
        color: selected
            ? adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              )
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: BoxConstraints(
              minWidth: value == null
                  ? AppDimensions.posCheckoutExactAmountMinWidth
                  : AppDimensions.posCheckoutQuickAmountMinWidth,
              minHeight: AppDimensions.posCheckoutQuickAmountHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? AppColor.adminAccent.withValues(alpha: .45)
                    : adminControlBorderColor(theme),
              ),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                text,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppFontSizes.size12,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodChip extends StatelessWidget {
  const _PaymentMethodChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? adminFlagForeground(theme, AppColor.adminAccent)
        : adminBodyColor(theme);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? adminFlagBackground(
                theme,
                AppColor.adminAccent,
                AppColor.adminAccentSurface,
              )
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppDimensions.posCheckoutMethodHeight,
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? AppColor.adminAccent.withValues(alpha: .45)
                    : adminControlBorderColor(theme),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(icon, size: AppSizes.px18, color: foreground),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: AppFontSizes.size11_5,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckoutFooter extends StatelessWidget {
  const _CheckoutFooter({
    required this.state,
    required this.notice,
    required this.noticeIsError,
    required this.onSubmit,
  });

  final PosState state;
  final String? notice;
  final bool noticeIsError;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: adminRowBorderColor(theme))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (notice != null) ...[
            _CheckoutMessage(message: notice!, error: noticeIsError),
            const SizedBox(height: AppSpacing.sm),
          ],
          _ConfirmPaymentButton(state: state, onSubmit: onSubmit),
        ],
      ),
    );
  }
}

class _ConfirmPaymentButton extends StatelessWidget {
  const _ConfirmPaymentButton({required this.state, required this.onSubmit});

  final PosState state;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.px56,
      child: FilledButton(
        key: const Key('pos-checkout-confirm-payment'),
        onPressed: state.canCheckout ? onSubmit : null,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        child: state.isPlacingOrder
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox.square(
                    dimension: AppSizes.px18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColor.whiteColor,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(S.posPlacingOrder),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const AppIcon(
                    AppIcons.tick02,
                    size: AppSizes.px18,
                    color: AppColor.whiteColor,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    S.posPlaceOrder,
                    style: const TextStyle(
                      fontSize: AppFontSizes.size12,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _CurrencyAmount(
                    value: state.cartTotal,
                    inverse: true,
                    prominent: true,
                  ),
                ],
              ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.negative = false,
    this.valueColor,
  });

  final String label;
  final double value;
  final bool negative;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: adminMutedColor(theme),
              fontSize: AppFontSizes.size11,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        _CurrencyAmount(
          value: value,
          negative: negative,
          color: valueColor ?? adminBodyColor(theme),
        ),
      ],
    );
  }
}

class _CardTenderSummary extends StatelessWidget {
  const _CardTenderSummary({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(theme),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: adminControlBorderColor(theme)),
      ),
      child: Row(
        children: [
          AppIcon(
            AppIcons.creditCard,
            size: AppSizes.px20,
            color: adminFlagForeground(theme, AppColor.adminAccent),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              S.posPayCard,
              style: TextStyle(
                color: adminMutedColor(theme),
                fontSize: AppFontSizes.size10_5,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
          _CurrencyAmount(value: total, prominent: true),
        ],
      ),
    );
  }
}

class _CheckoutMessage extends StatelessWidget {
  const _CheckoutMessage({required this.message, required this.error});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = error ? AppColor.errorColor : AppColor.adminWarning;
    final surface = error
        ? AppColor.trendNegativeSurface
        : AppColor.adminWarningSurface;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: adminFlagBackground(theme, color, surface),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(AppIcons.alert, size: AppSizes.px16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: adminFlagForeground(theme, color),
                fontSize: AppFontSizes.size10,
                height: AppTextHeights.line1_45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyAmount extends StatelessWidget {
  const _CurrencyAmount({
    required this.value,
    this.color,
    this.prominent = false,
    this.inverse = false,
    this.negative = false,
  });

  final double value;
  final Color? color;
  final bool prominent;
  final bool inverse;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground =
        color ?? (inverse ? AppColor.whiteColor : adminHeadingColor(theme));
    final fontSize = prominent ? AppFontSizes.size20 : AppFontSizes.size11;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '${negative ? '- ' : ''}${posAmount(value)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: foreground,
              fontSize: fontSize,
              fontWeight: prominent
                  ? AppFontWeights.bold
                  : AppFontWeights.semiBold,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.px4),
        CurrencyIcon(
          size: prominent ? AppSizes.px18 : AppSizes.px12,
          color: foreground,
        ),
      ],
    );
  }
}
