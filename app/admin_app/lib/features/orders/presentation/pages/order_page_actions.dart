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
          .showSnackBar(SnackBar(content: Text(S.orderRefundFailed)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(orderRefundErrorMessage(error))));
    }
  }

  Future<void> _changeStatus(AdminOrder order, String status) async {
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
          .showSnackBar(SnackBar(content: Text(S.orderActionFailed)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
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
