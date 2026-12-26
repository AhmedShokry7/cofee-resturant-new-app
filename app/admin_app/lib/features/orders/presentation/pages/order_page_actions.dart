part of 'order_page.dart';

extension _OrderPageActions on _OrderPageState {
  Future<void> _refundAndCancel(AdminOrder order) async {
    final refundMethod = order.refundMethod;
    if (refundMethod == null) return;
    final refundLabel = refundMethod == 'counter'
        ? S.orderCounterRefund
        : S.orderMoyasarRefund;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(refundLabel),
        content: Text(
          refundMethod == 'counter'
              ? S.orderCounterRefundConfirm
              : S.orderMoyasarRefundConfirm,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(S.orderRefundConfirmAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final applied = await _cubit.refundAndCancelOrder(order.id, refundMethod);
      if (applied || !mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.orderRefundFailed)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showAppToast(SnackBar(content: Text(orderRefundErrorMessage(error))));
    }
  }

  Future<void> _changeStatus(AdminOrder order, String status) async {
    if (order.subscriptionPickup case final request?) {
      if (status == 'cancelled') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            content: Text(S.subscriptionPickupCancelConfirm),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(S.ordersCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(S.subscriptionPickupConfirm),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }
      String? code;
      if (status == 'completed') {
        code = await showSubscriptionPickupCollectionCodeDialog(context);
        if (code == null || !mounted) return;
      }
      final applied = await _pickupCubit.update(request, status, code: code);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            applied
                ? S.subscriptionPickupStatus(status)
                : _pickupCubit.state.error ?? S.subscriptionPickupError,
          ),
        ),
      );
      return;
    }
    // A paid order has to go through the refund confirmation in its detail
    // page; sending this quick action straight to the status RPC only shows a
    // refusal and leaves the staff member without the refund action.
    if (status == 'cancelled' && order.paymentStatus == 'paid') {
      await _openOrder(order);
      return;
    }
    try {
      final applied = await _cubit.updateOrderStatus(order.id, status);
      if (applied || !mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.orderActionFailed)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            adminErrorMessage(
              error,
              fallback: S.orderActionFailed,
              reasons: orderRefusalReasons(),
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openOrder(AdminOrder order) async {
    if (order.subscriptionPickup case final request?) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('${S.orders} #${request.number}'),
          content: SizedBox(
            width: AppDimensions.dialogPanelWidth,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(S.orderPaidBySubscription),
                  const SizedBox(height: AppSpacing.md),
                  Text('${S.customer}: ${request.customerName}'),
                  if (request.customerPhone.isNotEmpty)
                    Text('${S.customerPhoneLabel}: ${request.customerPhone}'),
                  Text('${S.fulfillmentType}: ${request.branchName}'),
                  Text(S.subscriptionPickupStatus(request.status)),
                  const SizedBox(height: AppSpacing.md),
                  for (final line in request.lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text(
                        '${line.quantity} × ${AppLocale.instance.isArabic ? line.nameAr : line.nameEn}',
                      ),
                    ),
                  if (request.note.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text('${S.orderDetails}: ${request.note}'),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(S.close),
            ),
          ],
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => OrderDetailsPage(
          order: order,
          cubit: _cubit,
          canManage: widget.canManage,
          canManageDelivery: widget.canManageDelivery,
          navigationOrders: _cubit.state.orders,
        ),
      ),
    );
    if (!mounted) return;
    _cubit.load();
  }
}
