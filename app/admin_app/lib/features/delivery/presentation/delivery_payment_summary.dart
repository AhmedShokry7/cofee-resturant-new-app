import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/shared/widgets/admin_stat_tile.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';

/// Localized label for a payment display state derived from authoritative
/// payment records (see [DeliveryOrder.paymentDisplayState]).
String deliveryPaymentLabel(String state) {
  final arabic = AppLocale.instance.isArabic;
  return switch (state) {
    'paid' => arabic ? 'مدفوع بالكامل' : 'Paid in full',
    'unpaid' => S.paymentStatusUnpaid,
    'cash_on_delivery' => arabic ? 'الدفع عند الاستلام' : 'Cash on delivery',
    'partially_paid' => arabic ? 'مدفوع جزئيًا' : 'Partially paid',
    'pending' => S.paymentStatusPending,
    'failed' => S.paymentStatusFailed,
    'refunded' => S.paymentStatusRefunded,
    'partially_refunded' => arabic ? 'مسترد جزئيًا' : 'Partially refunded',
    _ => S.unknownPaymentStatus,
  };
}

/// Badge color for a payment display state.
Color deliveryPaymentColor(String state) => switch (state) {
  'paid' => AppColor.primaryColor,
  'pending' => AppColor.statusAmber,
  'failed' => AppColor.errorColor,
  'refunded' || 'partially_refunded' => AppColor.statusViolet,
  'cash_on_delivery' || 'unpaid' || 'partially_paid' => AppColor.adminWarning,
  _ => AppColor.greyColor,
};

/// Payment badge, method, and confirmed/outstanding amounts for one order.
/// Every amount is rendered with the localized digits and the SAR symbol.
class DeliveryPaymentSummary extends StatelessWidget {
  const DeliveryPaymentSummary({
    super.key,
    required this.order,
    this.compact = false,
  });

  final DeliveryOrder order;

  /// Table cells use the compact layout; cards and dialogs use the full one.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = order.paymentDisplayState;
    final style = AppFonts.regular12(context);
    final arabic = AppLocale.instance.isArabic;
    final paidLabel = arabic ? 'مؤكد' : 'Confirmed';
    final dueLabel = arabic ? 'المتبقي' : 'Outstanding';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AdminStatusBadge(
          label: deliveryPaymentLabel(state),
          color: deliveryPaymentColor(state),
        ),
        Text(
          order.paymentMethod,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        _AmountRow(
          label: arabic ? 'الإجمالي' : 'Total',
          value: order.totalAmount,
          style: style,
        ),
        _AmountRow(label: paidLabel, value: order.verifiedPaid, style: style),
        _AmountRow(label: dueLabel, value: order.outstanding, style: style),
        if (!compact && order.verifiedRefunded > 0)
          _AmountRow(
            label: arabic ? 'المسترد' : 'Refunded',
            value: order.verifiedRefunded,
            style: style,
          ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.value,
    required this.style,
  });

  final String label;
  final double value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '$label: ',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        AdminMoneyText(value: value, fontSize: AppSizes.px12),
      ],
    ),
  );
}

/// A money amount in the active numerals with the currency symbol, for
/// plain-text contexts such as metric cards. Use [AdminMoneyText] where the
/// symbol can be drawn as an icon.
String deliveryAmountText(double value) => localizeDigits(formatAmount(value));
