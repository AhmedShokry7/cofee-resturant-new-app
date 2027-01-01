import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_metric_counts.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_metric_format.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_summary_metric.dart';

/// يبني بطاقات مؤشرات ملخص الطلب من الطلبات المفلترة على الفرع المختار.
class OrderSummaryMetricDataBuilder {
  static List<OrderSummaryMetric> build(
    List<AdminOrder> orders,
    String branchId,
  ) {
    final (:scoped, :current, :previous) = OrderSummaryMetricCounts.summarize(
      orders,
      branchId,
      DateTime.now(),
    );
    return [
      OrderSummaryMetric(
        label: S.orderRevenue,
        value: OrderSummaryMetricFormat.money(scoped.paid),
        icon: AppIcons.money01,
        iconBackground: AppColor.tintVioletSurface,
        iconColor: AppColor.tintIrisInk,
        changeLabel: OrderSummaryMetricFormat.percent(
          current.paid,
          previous.paid,
        ),
        isPositive: current.paid >= previous.paid,
        isMoney: true,
      ),
      OrderSummaryMetric(
        label: S.orderShipped,
        value: OrderSummaryMetricFormat.count(scoped.shipped),
        icon: AppIcons.deliveryTruck01,
        iconBackground: AppColor.tintSteelSurface,
        iconColor: AppColor.tintSteelInk,
        changeLabel: OrderSummaryMetricFormat.percent(
          current.shipped.toDouble(),
          previous.shipped.toDouble(),
        ),
        isPositive: current.shipped >= previous.shipped,
      ),
      OrderSummaryMetric(
        label: S.orderWaitingPreparation,
        value: OrderSummaryMetricFormat.count(scoped.awaiting),
        icon: AppIcons.clock01,
        iconBackground: AppColor.adminWarningSurface,
        iconColor: AppColor.tintHoneyInk,
        changeLabel:
            '${OrderSummaryMetricFormat.count(scoped.newToday)} ${S.orderNewOrders}',
        isPositive: true,
      ),
      OrderSummaryMetric(
        label: S.allOrders,
        value: OrderSummaryMetricFormat.count(scoped.length),
        icon: AppIcons.shoppingBag01,
        iconBackground: AppColor.tintGreenSurface,
        iconColor: AppColor.adminAccent,
        changeLabel: OrderSummaryMetricFormat.percent(
          current.length.toDouble(),
          previous.length.toDouble(),
        ),
        isPositive: current.length >= previous.length,
      ),
    ];
  }
}
