import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/order_status.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:admin_app/core/utils/localized_date.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/core/navigation/admin_navigator.dart';
import 'package:admin_app/features/dashboard/domain/entities/admin_dashboard_recent_order.dart';
import 'package:admin_app/features/dashboard/presentation/utils/dashboard_display.dart';
import 'package:admin_app/shared/widgets/admin_status_badge.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

/// سطر طلب واحد في جدول اللوحة: من طلب، وكم دفع، وأين صار.
///
/// الأعمدة الخمسة تُقرأ من الأرقام نفسها التي تُطبع في شاشة الطلبات، فاللوحة
/// صورة مصغّرة لا مصدر ثانٍ للحقيقة. ورقم الطلب يبقى لاتينيًا لأنه مُعرَّف
/// يُفتَّش به لا مقدار يُقرأ، والحالة شارة بلونها واسمها لأن اللون وحده لا يُقال.
class DashboardOrderRow extends StatelessWidget {
  const DashboardOrderRow({super.key, required this.order, this.onOpen});

  final AdminDashboardRecentOrder order;
  final ValueChanged<String>? onOpen;

  String get _customer {
    final name = (order.customerName ?? '').trim();
    return name.isEmpty ? S.dashboardAnonymousCustomer : name;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final openOrder = onOpen ?? AdminNavigator.maybeOpenOrder(context);
    final status = OrderStatusView.of(order.status);
    final cells = <Widget>[
      _cellText(
        order.orderNumber,
        AppColor.adminAccent,
        AppFontWeights.semiBold,
      ),
      _cellText(_customer, adminBodyColor(theme), AppFontWeights.regular),
      _cellText(
        localizedDateTime(order.placedAt),
        adminDateColor(theme),
        AppFontWeights.regular,
      ),
      _cellMoney(order.grandTotal, adminAmountColor(theme)),
      AdminStatusBadge(label: status.label, color: status.color),
    ];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('dashboard-order-${order.id}'),
        onTap: openOrder == null ? null : () => openOrder(order.orderNumber),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.px8,
            vertical: AppSizes.px10,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: adminRowBorderColor(theme)),
            ),
          ),
          child: Row(
            children: [
              for (final (index, cell) in cells.indexed) ...[
                Expanded(flex: dashboardOrderColumnFlexes[index], child: cell),
                if (index < cells.length - 1)
                  const SizedBox(width: AppSizes.px6),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _cellText(String text, Color color, FontWeight weight) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: color,
      fontSize: AppFontSizes.size10,
      fontWeight: weight,
      height: AppTextHeights.line1_4,
    ),
  );

  /// خانة المال: رقم بلا كلمة عملة وعلامة الريال بجانبه، ولونهما واحد.
  Widget _cellMoney(double value, Color color) => Row(
    children: [
      Flexible(
        child: Text(
          localizeDigits(formatAmount(value)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: AppFontSizes.size10,
            fontWeight: AppFontWeights.semiBold,
            height: AppTextHeights.line1_4,
          ),
        ),
      ),
      const SizedBox(width: AppSizes.px4),
      CurrencyIcon(size: AppSizes.px13, color: color),
    ],
  );
}
