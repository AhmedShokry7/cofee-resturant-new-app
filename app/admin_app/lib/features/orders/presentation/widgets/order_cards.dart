import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/domain/entities/order_status_rules.dart';
import 'package:admin_app/core/models/order_status.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_format.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_status_pill.dart';
import 'package:admin_app/shared/widgets/admin_avatar_image.dart';
import 'package:admin_app/shared/widgets/currency_icon.dart';

class OrderCards extends StatelessWidget {
  const OrderCards({
    super.key,
    required this.orders,
    required this.onChangeStatus,
    this.onRefundAndCancel,
    required this.onOpen,
    this.canManage = true,
    this.statusRules,
    this.shrinkWrap = false,
  });

  final List<AdminOrder> orders;
  final void Function(AdminOrder order, String status) onChangeStatus;
  final ValueChanged<AdminOrder>? onRefundAndCancel;
  final ValueChanged<AdminOrder> onOpen;

  /// False for a role that may read orders but not move them.
  final bool canManage;

  /// الانتقالات المسموحة كما قرأتها القاعدة؛ `null` قبل القراءة.
  final OrderStatusRules? statusRules;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) => ListView.separated(
    shrinkWrap: shrinkWrap,
    physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
    padding: EdgeInsets.zero,
    itemCount: orders.length,
    separatorBuilder: (_, _) => const SizedBox(height: AppSizes.px8),
    itemBuilder: (context, index) {
      final order = orders[index];
      return OrderCard(
        order: order,
        onRefundAndCancel:
            canManage &&
                statusRules?.canCancel == true &&
                statusRules!.allowedFor(order.status).contains('cancelled') &&
                onRefundAndCancel != null &&
                order.refundMethod != null &&
                order.paymentStatus == 'paid'
            ? () => onRefundAndCancel!(order)
            : null,
        onChangeStatus: canManage
            ? (status) => onChangeStatus(order, status)
            : null,
        allowedStatuses:
            order.subscriptionPickupAllowedStatuses ??
            statusRules?.allowedFor(order.status),
        onTap: () => onOpen(order),
      );
    },
  );
}

class OrderCard extends StatelessWidget {
  const OrderCard({
    super.key,
    required this.order,
    this.onChangeStatus,
    this.onRefundAndCancel,
    this.allowedStatuses,
    this.onTap,
  });

  final AdminOrder order;
  final ValueChanged<String>? onChangeStatus;
  final VoidCallback? onRefundAndCancel;

  /// الحالات التي يقبلها الخادم من حالة هذا الطلب. `null` يعني أن المصفوفة لم
  /// تُقرأ بعد، فتعود القائمة إلى عرض كل الحالات.
  final List<String>? allowedStatuses;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppRadius.lg);
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    final subtle = dark ? AppColor.darkTextSecondary : AppColor.adminSubtle;
    final date = dark ? AppColor.darkTextSecondary : AppColor.adminDate;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final contact = orderContactLine(order);
    final fulfillment = OrderFulfillmentView.of(order.fulfillmentType);
    final branch = order.branchNameFor(AppLocale.instance.language);
    final method = fulfillment.isDelivery || branch.isEmpty
        ? fulfillment.label
        : '${fulfillment.label} • $branch';
    final payment = OrderPaymentStatusView.of(order.paymentStatus);
    final menuStatuses = allowedStatuses ?? OrderStatusView.allCodes;

    return Material(
      color: theme.colorScheme.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '#${order.orderNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColor.adminAccent,
                      fontSize: AppFontSizes.size12,
                      fontWeight: AppFontWeights.bold,
                      height: AppTextHeights.line1_5,
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: OrderStatusPill(status: order.status),
                    ),
                  ),
                  if (onChangeStatus != null && menuStatuses.isNotEmpty)
                    PopupMenuButton<String>(
                      tooltip: S.changeStatus,
                      onSelected: onChangeStatus,
                      itemBuilder: (_) => [
                        for (final code in menuStatuses)
                          PopupMenuItem(
                            value: code,
                            child: Text(OrderStatusView.of(code).label),
                          ),
                      ],
                      icon: AppIcon(
                        AppIcons.moreHorizontalCircle01,
                        size: 18,
                        color: dark
                            ? AppColor.darkTextSecondary
                            : AppColor.adminMuted,
                      ),
                    ),
                  AppIcon(
                    rtl ? AppIcons.arrowLeft01 : AppIcons.arrowRight01,
                    size: 16,
                    color: AppColor.adminMuted,
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.px10),
              if (order.subscriptionPreorder != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.px8),
                  child: Text(
                    S.orderSubscriptionPreorder,
                    style: const TextStyle(
                      color: AppColor.adminAccent,
                      fontSize: AppFontSizes.size10_5,
                      fontWeight: AppFontWeights.semiBold,
                      height: AppTextHeights.line1_5,
                    ),
                  ),
                ),
              if (order.isSubscriptionPickup)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.px8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColor.adminAccentSurface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      S.orderSubscriptionRequest,
                      style: const TextStyle(
                        color: AppColor.adminAccent,
                        fontSize: AppFontSizes.size10_5,
                        fontWeight: AppFontWeights.semiBold,
                        height: AppTextHeights.line1_5,
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  AdminAvatarImage(url: order.customerAvatarUrl, size: 38),
                  const SizedBox(width: AppSizes.px10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.customerName ?? S.ordersUnknownCustomer,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: body,
                            fontSize: AppFontSizes.size12,
                            fontWeight: AppFontWeights.bold,
                            height: AppTextHeights.line1_5,
                          ),
                        ),
                        if (contact != null)
                          Text(
                            contact,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: subtle,
                              fontSize: AppFontSizes.size10,
                              height: AppTextHeights.line1_5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.px10),
              Row(
                children: [
                  Expanded(
                    child: _Info(
                      label: S.orderPlacedAt,
                      child: Text(
                        orderPlacedLabel(order.placedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: date,
                          fontSize: AppFontSizes.size10_5,
                          height: AppTextHeights.line1_5,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _Info(
                      alignToEnd: true,
                      label: S.total,
                      child: order.isSubscriptionPickup
                          ? Text(
                              S.orderPaidBySubscriptionShort,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColor.adminAccent,
                                fontSize: AppFontSizes.size10_5,
                                fontWeight: AppFontWeights.semiBold,
                                height: AppTextHeights.line1_5,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Flexible(
                                  child: Text(
                                    orderMoney(order.grandTotal),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: dark
                                          ? AppColor.darkText
                                          : AppColor.adminAmount,
                                      fontSize: AppFontSizes.size11,
                                      fontWeight: AppFontWeights.semiBold,
                                      height: AppTextHeights.line1_5,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSizes.px4),
                                const CurrencyIcon(size: 13),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.px8),
              Row(
                children: [
                  Expanded(
                    child: _Info(
                      label: S.fulfillmentType,
                      child: Text(
                        method,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: body,
                          fontSize: AppFontSizes.size10_5,
                          height: AppTextHeights.line1_5,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _Info(
                      alignToEnd: true,
                      label: S.paymentStatusLabelTitle,
                      child: Text(
                        payment.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: dark
                              ? Color.lerp(
                                  payment.color,
                                  AppColor.whiteColor,
                                  .25,
                                )
                              : payment.color,
                          fontSize: AppFontSizes.size10_5,
                          fontWeight: AppFontWeights.semiBold,
                          height: AppTextHeights.line1_5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (onRefundAndCancel != null) ...[
                const SizedBox(height: AppSizes.px8),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: OutlinedButton.icon(
                    onPressed: onRefundAndCancel,
                    icon: const Icon(AppIcons.payment01, size: 16),
                    label: Text(
                      order.refundMethod == 'counter'
                          ? S.orderCounterRefund
                          : S.orderMoyasarRefund,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({
    required this.label,
    required this.child,
    this.alignToEnd = false,
  });

  final String label;
  final Widget child;

  /// العمود الأيسر (الإجمالي وحالة الدفع) يلتصق بالطرف البعيد من البطاقة
  /// بدل أن يقف عند منتصفها، في الاتجاهين معًا.
  final bool alignToEnd;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: alignToEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
            fontSize: AppFontSizes.size9,
            height: AppTextHeights.line1_5,
          ),
        ),
        child,
      ],
    );
  }
}
