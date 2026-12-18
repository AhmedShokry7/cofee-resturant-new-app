import 'package:admin_app/features/payments/presentation/widgets/refund_review_panel.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_issue_panel.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/presentation/manager/admin_order_detail_controller.dart';
import 'package:admin_app/features/orders/presentation/widgets/customer_previous_orders.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_actions.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_customer_section.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_delivery_map.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_detail_header.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_detail_navigation.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_detail_stats.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_fulfillment_section.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_items_list.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_payment_section.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_subscription_preorder_section.dart';
import 'package:admin_app/features/delivery/presentation/delivery_handover_panel.dart';

class OrderDetailBody extends StatelessWidget {
  const OrderDetailBody({
    super.key,
    required this.controller,
    required this.onStatusChanged,
    required this.onRefundAndCancel,
    required this.onPartialRefund,
    required this.onRemoveItem,
    required this.onAddProduct,
    required this.navigationOrders,
    required this.onSelectOrder,
    this.canManageDelivery = false,
  });

  final OrderDetailController controller;
  final ValueChanged<String> onStatusChanged, onRemoveItem;
  final VoidCallback onRefundAndCancel;
  final VoidCallback onPartialRefund;
  final VoidCallback onAddProduct;
  final List<AdminOrder> navigationOrders;
  final ValueChanged<String> onSelectOrder;
  final bool canManageDelivery;

  @override
  Widget build(BuildContext context) {
    final order = controller.order;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1080;

    final items = OrderItemsList(
      order: order,
      canEdit: controller.canManage,
      onRemoveItem: onRemoveItem,
      onAddProduct: onAddProduct,
    );
    final payment = OrderPaymentSection(
      order: order,
      paymentMethodLabel: AppLocale.instance.isArabic
          ? order.paymentMethodLabelAr
          : order.paymentMethodLabelEn,
      saving: controller.saving,
      onPaymentStatusChanged: controller.canManage
          ? (value) => changePaymentStatus(context, controller, value)
          : null,
    );
    final customer = OrderCustomerSection(
      order: order,
      customerDetails: controller.customerDetails,
    );
    final previousOrders = CustomerPreviousOrders(
      orders: controller.previousOrders,
      loading: controller.customerDetailsLoading,
      failed: controller.customerDetailsFailed,
      onOpen: (value) => onSelectOrder(value.id),
    );
    final fulfillment = OrderFulfillmentSection(order: order);
    final subscriptionPreorder = order.subscriptionPreorder == null
        ? null
        : OrderSubscriptionPreorderSection(order: order);
    final map =
        controller.deliveryLatitude != null &&
            controller.deliveryLongitude != null
        ? OrderDeliveryMap(
            latitude: controller.deliveryLatitude!,
            longitude: controller.deliveryLongitude!,
            branchLatitude: controller.branchLatitude,
            branchLongitude: controller.branchLongitude,
          )
        : null;

    final main = <Widget>[
      items,
      if (subscriptionPreorder != null) ...[
        const SizedBox(height: AppSizes.px12),
        subscriptionPreorder,
      ],
      OrderIssuePanel(
        key: ValueKey(order.id),
        order: order.id,
        canManage: controller.canManage,
      ),
      const SizedBox(height: AppSizes.px12),
      payment,
      if (refundReviewEnabled && controller.canManage && order.branchId != null)
        TextButton(
          onPressed: () => editRefundPolicy(context, order.branchId!),
          child: Text(
            AppLocale.instance.isArabic
                ? 'سياسة استرداد الفرع'
                : 'Branch refund policy',
          ),
        ),
      if (refundAllocationUiEnabled &&
          controller.canManage &&
          order.branchId != null)
        TextButton(
          onPressed: () => editRefundAllocationPolicy(context, order.branchId!),
          child: Text(
            AppLocale.instance.isArabic
                ? 'سياسة توزيع الاسترداد'
                : 'Refund allocation policy',
          ),
        ),
      if (controller.canManage &&
          order.refundMethod == 'moyasar' &&
          order.paymentStatus == 'paid')
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: controller.saving ? null : onPartialRefund,
            icon: const Icon(Icons.currency_exchange),
            label: Text(S.orderPartialRefund),
          ),
        ),
    ];
    final side = <Widget>[
      customer,
      const SizedBox(height: AppSizes.px12),
      previousOrders,
      const SizedBox(height: AppSizes.px12),
      fulfillment,
      if (canManageDelivery && order.fulfillmentType == 'delivery') ...[
        const SizedBox(height: AppSizes.px12),
        DeliveryHandoverPanel(orderId: order.id),
      ],
      if (map != null) ...[const SizedBox(height: AppSizes.px12), map],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderDetailNavigation(
          orders: navigationOrders,
          orderId: order.id,
          onSelect: onSelectOrder,
        ),
        const SizedBox(height: AppSpacing.md),
        OrderDetailHeader(
          order: order,
          saving: controller.saving,
          canChangeStatus: controller.canManage,
          allowedStatuses: controller.statusRules?.allowedFor(order.status),
          onStatusChanged: onStatusChanged,
          onRefundAndCancel:
              controller.canManage &&
                  controller.statusRules?.canCancel == true &&
                  controller.statusRules!
                      .allowedFor(order.status)
                      .contains('cancelled') &&
                  order.paymentStatus == 'paid' &&
                  order.refundMethod != null
              ? onRefundAndCancel
              : null,
          refundActionLabel: order.refundMethod == 'counter'
              ? S.orderCounterRefund
              : S.orderMoyasarRefund,
        ),
        const SizedBox(height: AppSpacing.md),
        OrderDetailStats(order: order),
        const SizedBox(height: AppSpacing.lg),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: main,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: side,
                ),
              ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              items,
              if (subscriptionPreorder != null) ...[
                const SizedBox(height: AppSizes.px12),
                subscriptionPreorder,
              ],
              const SizedBox(height: AppSizes.px12),
              payment,
              const SizedBox(height: AppSizes.px12),
              customer,
              const SizedBox(height: AppSizes.px12),
              previousOrders,
              const SizedBox(height: AppSizes.px12),
              fulfillment,
              if (canManageDelivery && order.fulfillmentType == 'delivery') ...[
                const SizedBox(height: AppSizes.px12),
                DeliveryHandoverPanel(orderId: order.id),
              ],
              if (map != null) ...[const SizedBox(height: AppSizes.px12), map],
            ],
          ),
      ],
    );
  }
}
