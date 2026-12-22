import 'package:admin_app/core/feedback/admin_toastification.dart';

import 'dart:math';

import 'package:admin_app/features/payments/presentation/widgets/refund_review_panel.dart';

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/features/orders/presentation/manager/admin_order_detail_controller.dart';
import 'package:admin_app/features/orders/data/repositories/admin_order_repository.dart';
import 'package:admin_app/features/orders/presentation/order_refusal_reasons.dart';
import 'package:admin_app/features/orders/presentation/order_refund_errors.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_product_picker.dart';
import 'package:admin_app/shared/widgets/admin_feedback.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

String _refundRequestId() {
  final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((value) => value.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

const refundAllocationEnabled = bool.fromEnvironment(
  'MOYASAR_REFUND_ALLOCATION',
  defaultValue: false,
);

Future<bool> _partialRefundFromAllocation(
  BuildContext context,
  OrderDetailController controller,
) async {
  final repository = AdminOrderRepository();
  Map<String, dynamic> preview;
  try {
    preview = await repository.previewMoyasarRefundAllocation(
      controller.order.id,
    );
  } catch (error) {
    if (context.mounted) {
      showErrorSnackBar(context, orderRefundErrorMessage(error));
    }
    return true;
  }
  if (preview['compatibility'] == 'legacy_manual_review') {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            AppLocale.instance.isArabic
                ? 'لا تتوفر بيانات مالية تاريخية موثوقة لتوزيع الاسترداد على المنتجات. استخدم مراجعة المبلغ اليدوية.'
                : 'This historical order has no reliable item allocation. Use the manual amount review path.',
          ),
        ),
      );
    }
    return false;
  }
  if (preview['compatibility'] != 'snapshot_v1') {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            AppLocale.instance.isArabic
                ? 'لا يتوفر سجل دفع مؤهل لهذا الاسترداد.'
                : 'A captured payment with an eligible refund snapshot is required.',
          ),
        ),
      );
    }
    return true;
  }
  final policy = Map<String, dynamic>.from(preview['policy'] as Map? ?? {});
  if (policy['configured'] != true || policy['enabled'] != true) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            AppLocale.instance.isArabic
                ? 'سياسة توزيع الاسترداد غير معتمدة لهذا الفرع. لم يُرسل أي طلب.'
                : 'Refund allocation policy is not configured and enabled for this branch. No request was sent.',
          ),
        ),
      );
    }
    return true;
  }
  final approved = preview['approved_request'] as Map?;
  if (approved != null) {
    if (approved['decision'] == 'pending') {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              AppLocale.instance.isArabic
                  ? 'طلبك ما زال بانتظار اعتماد موظف آخر.'
                  : 'This request is still waiting for a separate reviewer.',
            ),
          ),
        );
      }
      return true;
    }
    final proceed =
        context.mounted &&
        await showDialog<bool>(
              context: context,
              builder: (dialog) => AlertDialog(
                title: Text(
                  AppLocale.instance.isArabic
                      ? 'متابعة الاسترداد المعتمد'
                      : 'Continue approved refund',
                ),
                content: Text(
                  AppLocale.instance.isArabic
                      ? 'تم اعتماد مبلغ ${approved['amount_minor']} ${preview['currency_code']}. هل تريد متابعة طلب الاسترداد الحالي؟'
                      : 'The existing request for ${approved['amount_minor']} ${preview['currency_code']} is approved. Continue this refund?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: Text(S.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: Text(S.orderRefundConfirmAction),
                  ),
                ],
              ),
            ) ==
            true;
    if (!proceed || !context.mounted) return true;
    try {
      final amount = (approved['amount_minor'] as num).toInt();
      late final String refundId;
      if (approved['is_full'] == true) {
        refundId = await repository.fullMoyasarRefund(
          controller.order.id,
          approved['reason']?.toString() ?? 'Approved refund',
        );
      } else {
        refundId = await repository.partialMoyasarRefund(
          controller.order.id,
          amount,
          approved['review_id'].toString(),
        );
      }
      final effects = await repository.applyMoyasarRefundEffects(refundId);
      await controller.reload();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              effects['status'] == 'review_required'
                  ? (AppLocale.instance.isArabic
                        ? 'تم تأكيد الاسترداد. يلزم تدقيق تعديلات النقاط.'
                        : 'Refund confirmed. Loyalty adjustment needs review.')
                  : S.orderPartialRefundSuccess,
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        showErrorSnackBar(context, orderRefundErrorMessage(error));
      }
    }
    return true;
  }
  if (preview['unresolved_provider_refund'] == true) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            AppLocale.instance.isArabic
                ? 'يوجد استرداد قيد التحقق. استعد النتيجة قبل طلب استرداد آخر.'
                : 'A refund outcome is unresolved. Recover it before requesting another refund.',
          ),
        ),
      );
    }
    return true;
  }
  final effects = (preview['pending_effects'] as List? ?? const [])
      .whereType<Map>()
      .toList();
  if (effects.isNotEmpty) {
    final refundId = effects.first['refund_id'].toString();
    try {
      final result = await repository.applyMoyasarRefundEffects(refundId);
      await controller.reload();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              result['status'] == 'review_required'
                  ? (AppLocale.instance.isArabic
                        ? 'تم حفظ الاسترداد. يلزم تدقيق النقاط قبل استردادات إضافية.'
                        : 'Refund is confirmed. Review the loyalty adjustment before another refund.')
                  : (AppLocale.instance.isArabic
                        ? 'اكتملت تعديلات الاسترداد السابق.'
                        : 'The previous refund adjustments are complete.'),
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        showErrorSnackBar(context, orderRefundErrorMessage(error));
      }
    }
    return true;
  }
  final lines = (preview['lines'] as List? ?? const [])
      .whereType<Map>()
      .map((line) => Map<String, dynamic>.from(line))
      .toList();
  final selected = <String, int>{};
  final returned = <String, bool>{};
  bool includeDelivery = false;
  String reason = '';
  final needsReturn =
      policy['inventory_restoration'] == 'after_return_confirmation';
  final canRefundDelivery =
      policy['delivery_refundable'] == true &&
      (preview['delivery'] is Map) &&
      (((preview['delivery'] as Map)['paid_minor'] as num?)?.toInt() ?? 0) > 0;
  if (!context.mounted) return true;
  final selection = await showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, update) {
        var total = 0;
        for (final line in lines) {
          final id = line['order_item_id']?.toString() ?? '';
          final units = (line['units'] as List? ?? const []).whereType<Map>();
          total += units
              .take(selected[id] ?? 0)
              .fold<int>(
                0,
                (sum, unit) =>
                    sum + ((unit['paid_minor'] as num?)?.toInt() ?? 0),
              );
        }
        final delivery = (preview['delivery'] as Map?)?['paid_minor'];
        if (includeDelivery) total += (delivery as num?)?.toInt() ?? 0;
        return AlertDialog(
          title: Text(
            AppLocale.instance.isArabic
                ? 'توزيع الاسترداد'
                : 'Refund allocation',
          ),
          content: SizedBox(
            width: AppDimensions.dialogPanelWidth,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocale.instance.isArabic
                        ? 'المتبقي ${preview['remaining_minor']} هللة · الخصومات ${preview['product_discount_minor']} · القسيمة ${preview['coupon_discount_minor']} · الضريبة ${preview['vat_minor']}'
                        : 'Remaining ${preview['remaining_minor']} minor units · product discounts ${preview['product_discount_minor']} · coupon ${preview['coupon_discount_minor']} · VAT ${preview['vat_minor']}',
                  ),
                  const SizedBox(height: 8),
                  for (final line in lines)
                    Builder(
                      builder: (context) {
                        final id = line['order_item_id']?.toString() ?? '';
                        final matches = controller.order.items.where(
                          (item) => item.id == id,
                        );
                        final orderLine = matches.isEmpty
                            ? null
                            : matches.first;
                        final optionNames =
                            (line['options'] as List? ?? const [])
                                .whereType<Map>()
                                .map(
                                  (option) => AppLocale.instance.isArabic
                                      ? option['name_ar']?.toString()
                                      : option['name_en']?.toString(),
                                )
                                .whereType<String>()
                                .where((name) => name.trim().isNotEmpty)
                                .join(', ');
                        final bundleNames =
                            (line['bundle_components'] as List? ?? const [])
                                .whereType<Map>()
                                .map(
                                  (component) => AppLocale.instance.isArabic
                                      ? component['name_ar']?.toString()
                                      : component['name_en']?.toString(),
                                )
                                .whereType<String>()
                                .where((name) => name.trim().isNotEmpty)
                                .join(', ');
                        final available =
                            (line['available_units'] as num?)?.toInt() ?? 0;
                        final max = policy['allow_quantity'] == true
                            ? available
                            : (available > 0 ? available : 0);
                        if (selected[id] != null && selected[id]! > max) {
                          selected[id] = max;
                        }
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  orderLine?.productNameFor(
                                        AppLocale.instance.language,
                                      ) ??
                                      id,
                                ),
                                Text(
                                  AppLocale.instance.isArabic
                                      ? 'مدفوع ${line['paid_minor']} · مسترد سابقاً ${line['previously_refunded_units']}'
                                      : 'Paid ${line['paid_minor']} · previously refunded units ${line['previously_refunded_units']}',
                                ),
                                Text(
                                  AppLocale.instance.isArabic
                                      ? 'خصم ${line['product_discount_minor']} · قسيمة ${line['coupon_discount_minor']} · ضريبة ${line['vat_minor']}'
                                      : 'Product discount ${line['product_discount_minor']} · coupon ${line['coupon_discount_minor']} · VAT ${line['vat_minor']}',
                                ),
                                if (optionNames.isNotEmpty)
                                  Text(
                                    AppLocale.instance.isArabic
                                        ? 'الخيارات: $optionNames'
                                        : 'Options: $optionNames',
                                  ),
                                if (bundleNames.isNotEmpty)
                                  Text(
                                    AppLocale.instance.isArabic
                                        ? 'مكونات الباقة: $bundleNames'
                                        : 'Bundle components: $bundleNames',
                                  ),
                                DropdownButton<int>(
                                  value: selected[id] ?? 0,
                                  items: [
                                    for (var n = 0; n <= max; n++)
                                      DropdownMenuItem(
                                        value: n,
                                        child: Text('$n'),
                                      ),
                                  ],
                                  onChanged: max == 0
                                      ? null
                                      : (value) => update(
                                          () => selected[id] = value ?? 0,
                                        ),
                                ),
                                if (needsReturn && (selected[id] ?? 0) > 0)
                                  CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      AppLocale.instance.isArabic
                                          ? 'تم استلام المنتج المرتجع'
                                          : 'Returned item received',
                                    ),
                                    value: returned[id] ?? false,
                                    onChanged: (value) => update(
                                      () => returned[id] = value ?? false,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  if (canRefundDelivery)
                    CheckboxListTile(
                      title: Text(
                        AppLocale.instance.isArabic
                            ? 'استرداد التوصيل'
                            : 'Refund delivery',
                      ),
                      value: includeDelivery,
                      onChanged: (value) =>
                          update(() => includeDelivery = value ?? false),
                    ),
                  TextField(
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: AppLocale.instance.isArabic
                          ? 'سبب الاسترداد (مطلوب)'
                          : 'Refund reason (required)',
                    ),
                    onChanged: (value) {
                      reason = value.trim();
                      update(() {});
                    },
                  ),
                  Text(
                    AppLocale.instance.isArabic
                        ? 'إجمالي الاسترداد: $total ${preview['currency_code']}'
                        : 'Refund total: $total ${preview['currency_code']}',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(S.cancel),
            ),
            FilledButton(
              onPressed: total > 0 && reason.trim().isNotEmpty
                  ? () => Navigator.pop(dialog, {'amount': total})
                  : null,
              child: Text(S.orderRefundConfirmAction),
            ),
          ],
        );
      },
    ),
  );
  if (selection == null || !context.mounted) return true;
  final selections = <Map<String, dynamic>>[];
  for (final line in lines) {
    final id = line['order_item_id']?.toString() ?? '';
    final quantity = selected[id] ?? 0;
    if (quantity <= 0) continue;
    if (needsReturn && returned[id] != true) {
      showErrorSnackBar(
        context,
        orderRefundErrorMessage(
          StateError('refund_return_confirmation_required'),
        ),
      );
      return true;
    }
    selections.add({
      'order_item_id': id,
      'quantity': quantity,
      'return_confirmed': returned[id] ?? false,
    });
  }
  try {
    final result = await repository.requestMoyasarRefundAllocation(
      orderId: controller.order.id,
      selections: selections,
      includeDelivery: includeDelivery,
      reason: reason,
      requestKey: _refundRequestId(),
      policyVersion: (policy['version'] as num).toInt(),
    );
    if (!context.mounted) return true;
    if (result['decision'] == 'pending') {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            AppLocale.instance.isArabic
                ? 'تم إرسال الطلب للاعتماد. لم يبدأ تحصيل الاسترداد.'
                : 'Refund is awaiting a separate reviewer. No provider request was sent.',
          ),
        ),
      );
      return true;
    }
    if (!{'automatic', 'approved'}.contains(result['decision'])) {
      throw StateError(
        'refund_request:${result['decision'] ?? 'not_approved'}',
      );
    }
    final amount = (result['amount_minor'] as num).toInt();
    final reviewId = result['review_id'].toString();
    late final String refundId;
    if (result['is_full'] == true) {
      refundId = await repository.fullMoyasarRefund(
        controller.order.id,
        reason,
      );
    } else {
      refundId = await repository.partialMoyasarRefund(
        controller.order.id,
        amount,
        reviewId,
      );
    }
    final adjustment = await repository.applyMoyasarRefundEffects(refundId);
    await controller.reload();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            adjustment['status'] == 'review_required'
                ? (AppLocale.instance.isArabic
                      ? 'تم تأكيد الاسترداد. يلزم تدقيق تعديلات النقاط.'
                      : 'Refund confirmed. Loyalty adjustment needs review.')
                : S.orderPartialRefundSuccess,
          ),
        ),
      );
    }
  } catch (error) {
    if (context.mounted) {
      showErrorSnackBar(context, orderRefundErrorMessage(error));
    }
  }
  return true;
}

Future<void> partialRefundOrder(
  BuildContext context,
  OrderDetailController controller,
) async {
  if (refundAllocationEnabled &&
      await _partialRefundFromAllocation(context, controller)) {
    return;
  }
  if (!context.mounted) return;
  final amountController = TextEditingController();
  final input = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(S.orderPartialRefund),
      content: adminDialogFormContent(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(S.orderPartialRefundConfirm),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: S.orderPartialRefundAmount,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(S.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(dialogContext, amountController.text.trim()),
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
  final amountMinor =
      whole * 100 +
      (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  if (amountMinor <= 0) {
    showErrorSnackBar(context, S.orderPartialRefundInvalid);
    return;
  }
  try {
    final review = await requestRefundReview(
      context,
      controller.order.id,
      amountMinor,
      _refundRequestId(),
    );
    if (review == null || !context.mounted) return;
    await AdminOrderRepository().partialMoyasarRefund(
      controller.order.id,
      amountMinor,
      review,
    );
    await controller.reload();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.orderPartialRefundSuccess)));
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
    if (refundMethod == 'moyasar') {
      final review = await requestRefundReview(
        context,
        controller.order.id,
        null,
        controller.order.id,
      );
      if (review == null || !context.mounted) return;
    }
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
