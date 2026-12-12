import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/features/orders/presentation/manager/admin_order_detail_controller.dart';
import 'package:admin_app/features/orders/data/repositories/admin_order_repository.dart';
import 'package:admin_app/features/orders/presentation/order_refusal_reasons.dart';
import 'package:admin_app/features/orders/presentation/order_refund_errors.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_product_picker.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';

String _refundRequestId() {
  final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

Future<void> partialRefundOrder(
  BuildContext context,
  OrderDetailController controller,
) async {
  final amountController = TextEditingController();
  final input = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(S.orderPartialRefund),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(S.orderPartialRefundConfirm),
          const SizedBox(height: 12),
          TextField(
            controller: amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: S.orderPartialRefundAmount),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(S.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, amountController.text.trim()),
          child: Text(S.orderRefundConfirmAction),
        ),
      ],
    ),
  );
  amountController.dispose();
  if (input == null || !context.mounted) return;
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(input)) {
    showErrorSnackBar(context, S.orderPartialRefundInvalid);
    return;
  }
  final parts = input.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null || whole > 1000000000) {
    showErrorSnackBar(context, S.orderPartialRefundInvalid);
    return;
  }
  final amountMinor = whole * 100 +
      (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  if (amountMinor <= 0) {
    showErrorSnackBar(context, S.orderPartialRefundInvalid);
    return;
  }
  try {
    await AdminOrderRepository().partialMoyasarRefund(
      controller.order.id, amountMinor, _refundRequestId());
    await controller.reload();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.orderPartialRefundSuccess)),
      );
    }
  } catch (error) {
    if (context.mounted) {
      showErrorSnackBar(context, orderRefundErrorMessage(error));
    }
  }
}

Future<void> refundAndCancelOrder(
  BuildContext context,
  OrderDetailController controller,
  String refundMethod,
) async {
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
  if (confirmed != true || !context.mounted) return;
  try {
    final applied = await controller.refundAndCancelOrder(refundMethod);
    if (applied || !context.mounted) return;
    showErrorSnackBar(context, S.orderActionFailed);
  } catch (error) {
    if (!context.mounted) return;
    showErrorSnackBar(context, orderRefundErrorMessage(error));
  }
}

/// Changes the status of the order, and reports a failure to the admin.
///
/// الـ Cubit يرد false حين ترفض القاعدة الكتابة أو كان حفظًا آخر جارياً، فلا
/// يكفي catch وحده: الصمت هنا يعني أن الأدمن ظنّ الحالة تغيّرت.
Future<void> changeOrderStatus(
  BuildContext context,
  OrderDetailController controller,
  String status,
) async {
  try {
    final applied = await controller.changeStatus(status);
    if (applied || !context.mounted) return;
    showErrorSnackBar(context, S.orderActionFailed);
  } catch (error) {
    if (!context.mounted) return;
    showErrorSnackBar(
      context,
      adminErrorMessage(
        error,
        fallback: S.orderActionFailed,
        reasons: orderRefusalReasons(),
      ),
    );
  }
}

/// Changes the payment status of the order, and reports a failure to the admin.
Future<void> changePaymentStatus(
  BuildContext context,
  OrderDetailController controller,
  String paymentStatus,
) async {
  try {
    final applied = await controller.changePaymentStatus(paymentStatus);
    if (applied || !context.mounted) return;
    showErrorSnackBar(context, S.orderActionFailed);
  } catch (error) {
    if (!context.mounted) return;
    showErrorSnackBar(
      context,
      adminErrorMessage(
        error,
        fallback: S.orderActionFailed,
        reasons: orderRefusalReasons(),
      ),
    );
  }
}

/// Asks the admin to pick a product, then adds it as a line of the order.
///
/// قائمة منتجات فشل قراءتها تُعاد مرة واحدة قبل فتح المنتقي، فإن بقيت فارغة
/// مع الفشل تُقال بصيغة الفشل: «لا توجد منتجات» توهم الأدمن أن الفرع فارغ.
Future<void> addProductToOrder(
  BuildContext context,
  OrderDetailController controller,
) async {
  if (controller.productsFailed) {
    await controller.loadProducts();
    if (!context.mounted) return;
  }
  if (controller.products.isEmpty && controller.productsFailed) {
    showErrorSnackBar(context, S.ordersCatalogLoadFailed);
    return;
  }
  final pick = await askProductAndQuantity(
    context: context,
    products: controller.products,
  );
  if (pick == null || !context.mounted) return;
  try {
    final applied = await controller.addProduct(pick.product, pick.quantity);
    if (applied || !context.mounted) return;
    showErrorSnackBar(context, S.orderActionFailed);
  } catch (error) {
    if (!context.mounted) return;
    showErrorSnackBar(
      context,
      adminErrorMessage(
        error,
        fallback: S.orderActionFailed,
        reasons: orderRefusalReasons(),
      ),
    );
  }
}

/// Removes one line of the order, and reports a failure to the admin.
Future<void> removeOrderLine(
  BuildContext context,
  OrderDetailController controller,
  String itemId,
) async {
  try {
    final applied = await controller.removeItem(itemId);
    if (applied || !context.mounted) return;
    showErrorSnackBar(context, S.orderActionFailed);
  } catch (error) {
    if (!context.mounted) return;
    showErrorSnackBar(
      context,
      adminErrorMessage(
        error,
        fallback: S.orderActionFailed,
        reasons: orderRefusalReasons(),
      ),
    );
  }
}
