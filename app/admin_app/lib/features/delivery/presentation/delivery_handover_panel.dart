import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/delivery/domain/delivery_handover.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/features/delivery/presentation/delivery_cash_collection_control.dart';
import 'package:admin_app/features/delivery/presentation/delivery_native_share.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

class DeliveryHandoverPanel extends StatefulWidget {
  const DeliveryHandoverPanel({
    super.key,
    required this.orderId,
    this.repository,
  });
  final String orderId;
  final DeliveryRepository? repository;

  @override
  State<DeliveryHandoverPanel> createState() => _DeliveryHandoverPanelState();
}

class _DeliveryHandoverPanelState extends State<DeliveryHandoverPanel> {
  late final DeliveryRepository _repository;
  late Future<DeliveryOrder?> _order;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? DeliveryRepository();
    _order = _load();
  }

  Future<DeliveryOrder?> _load() async {
    final center = await _repository.load();
    for (final item in center.orders) {
      if (item.id == widget.orderId) return item;
    }
    return null;
  }

  Future<void> _assign(DeliveryOrder order) async {
    final center = await _repository.load();
    final branchId = '${order.json['branch_id']}';
    final eligible = center.representatives
        .where(
          (rep) =>
              rep.branchId == branchId &&
              rep.active &&
              rep.availability == 'available' &&
              rep.workload < rep.capacity,
        )
        .toList();
    if (!mounted) return;
    if (eligible.isEmpty) {
      _message(S.deliveryNoEligible);
      return;
    }
    String? selected = eligible.first.staffId;
    final reason = TextEditingController();
    final result = await showDialog<(String, String?)>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(order.assigned ? S.deliveryReassign : S.deliveryAssign),
          content: adminDialogFormContent(
            width: AppDimensions.dialogPanelWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  items: eligible
                      .map(
                        (rep) => DropdownMenuItem(
                          value: rep.staffId,
                          child: Text(
                            '${rep.name} · ${rep.phone.isEmpty ? '—' : rep.phone} · ${S.deliveryAvailability}: ${rep.availability} · ${S.deliveryWorkloadCount(rep.workload, rep.capacity)}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setDialogState(() => selected = value),
                ),
                if (order.assigned)
                  TextField(
                    controller: reason,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: S.deliveryReassignmentReason,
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
              onPressed:
                  selected == null ||
                      (order.assigned && reason.text.trim().isEmpty)
                  ? null
                  : () => Navigator.pop(dialogContext, (
                      selected!,
                      reason.text.trim().isEmpty ? null : reason.text.trim(),
                    )),
              child: Text(S.save),
            ),
          ],
        ),
      ),
    );
    reason.dispose();
    if (result == null) return;
    try {
      await _repository.assign(order.id, result.$1, reason: result.$2);
      if (mounted) setState(() => _order = _load());
    } catch (_) {
      _message(S.deliveryActionFailed);
    }
  }

  Future<void> _changeStatus(DeliveryOrder order, String status) async {
    final reasonRequired = {
      'failed',
      'customer_unavailable',
      'customer_refused',
      'invalid_address',
      'returning_to_branch',
    }.contains(status);
    final reason = TextEditingController();
    final confirmation =
        status == 'delivered' || status == 'returned_to_branch';
    final value = (reasonRequired || confirmation)
        ? await showDialog<String>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(_statusLabel(status)),
              content: adminDialogFormContent(
                width: AppDimensions.dialogFormWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (confirmation)
                      Text(
                        status == 'delivered'
                            ? (AppLocale.instance.isArabic
                                  ? 'سيتم إكمال الطلب. لن يؤكد ذلك تحصيل النقد.'
                                  : 'This completes the order. It does not confirm cash collection.')
                            : (AppLocale.instance.isArabic
                                  ? 'تأكيد استلام المرتجع في الفرع.'
                                  : 'Confirm the returned order reached the branch.'),
                      ),
                    if (reasonRequired)
                      TextField(
                        controller: reason,
                        decoration: InputDecoration(
                          labelText: AppLocale.instance.isArabic
                              ? 'السبب (مطلوب)'
                              : 'Reason (required)',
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
                  onPressed: reasonRequired && reason.text.trim().isEmpty
                      ? null
                      : () => Navigator.pop(dialogContext, reason.text.trim()),
                  child: Text(S.save),
                ),
              ],
            ),
          )
        : '';
    reason.dispose();
    if ((reasonRequired || confirmation) && value == null) return;
    try {
      await _repository.setStatus(order.id, status, reason: value);
      if (mounted) setState(() => _order = _load());
    } catch (_) {
      _message(S.deliveryActionFailed);
    }
  }

  String _statusLabel(String value) => switch (value) {
    'assigned' => S.deliveryStatusAssigned,
    'picked_up' => S.deliveryStatusPickedUp,
    'out_for_delivery' => S.deliveryStatusOutForDelivery,
    'delivered' => S.deliveryStatusDelivered,
    'failed' => S.deliveryStatusFailed,
    'customer_unavailable' => S.deliveryStatusCustomerUnavailable,
    'customer_refused' => S.deliveryStatusCustomerRefused,
    'invalid_address' => S.deliveryStatusInvalidAddress,
    'returning_to_branch' => S.deliveryStatusReturningToBranch,
    'returned_to_branch' => S.deliveryStatusReturnedToBranch,
    _ => value,
  };

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(value)));
    }
  }

  Future<void> _preview(DeliveryOrder order) async {
    final arabic = AppLocale.instance.isArabic;
    final message = deliveryHandoverMessage(order, arabic: arabic);
    await _repository.recordHandover(order.id, 'whatsapp', 'previewed');
    if (!mounted) return;
    final repPhone = normalizeWhatsAppPhone(order.representativePhone);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          arabic ? 'معاينة بيانات التوصيل' : 'Delivery handover preview',
        ),
        content: SizedBox(
          width: AppDimensions.dialogPanelWidth,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (repPhone == null)
                  Text(
                    arabic ? 'لا يوجد رقم واتساب صالح مسجل للمندوب.' : 'The representative has no valid registered WhatsApp number.',
                  ),
                const SizedBox(height: 8),
                SelectableText(message),
                const SizedBox(height: 12),
                Text(
                  arabic ? 'فتح واتساب لا يؤكد إرسال الرسالة أو استلامها.' : 'Opening WhatsApp does not confirm that the message was sent or received.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: message));
              await _repository.recordHandover(order.id, 'clipboard', 'copied');
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              _message(arabic ? 'تم نسخ الرسالة.' : 'Message copied.');
            },
            child: Text(arabic ? 'نسخ الرسالة' : 'Copy message'),
          ),
          TextButton.icon(
            onPressed: () async {
              await _repository.recordHandover(
                order.id,
                'native_share',
                'launch_attempted',
              );
              final shared = await shareDeliveryText(message);
              await _repository.recordHandover(
                order.id,
                'native_share',
                shared ? 'launched' : 'failed',
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              _message(
                shared
                    ? (arabic
                          ? 'تم فتح خيارات المشاركة. لا يوجد تأكيد لاستلام الرسالة.'
                          : 'Share options opened. Message receipt is not confirmed.')
                    : (arabic
                          ? 'المشاركة غير متاحة؛ يمكنك نسخ الرسالة.'
                          : 'Native sharing is unavailable; you can copy the message.'),
              );
            },
            icon: const Icon(Icons.ios_share),
            label: Text(arabic ? 'مشاركة أخرى' : 'More sharing options'),
          ),
          if (normalizeWhatsAppPhone(order.representativePhone) != null)
            TextButton.icon(
              onPressed: () async {
                final phone = normalizeWhatsAppPhone(
                  order.representativePhone,
                )!;
                await _repository.recordHandover(
                  order.id,
                  'phone',
                  'launch_attempted',
                );
                final opened = await launchUrl(
                  Uri(scheme: 'tel', path: '+$phone'),
                );
                await _repository.recordHandover(
                  order.id,
                  'phone',
                  opened ? 'launched' : 'failed',
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                _message(
                  opened
                      ? (arabic
                            ? 'تم فتح الاتصال بالمندوب.'
                            : 'Representative call opened.')
                      : (arabic
                            ? 'تعذر فتح الاتصال.'
                            : 'Could not open the call app.'),
                );
              },
              icon: const Icon(Icons.call_outlined),
              label: Text(arabic ? 'الاتصال بالمندوب' : 'Call representative'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(arabic ? 'إغلاق' : 'Close'),
          ),
          if (repPhone != null)
            FilledButton.icon(
              onPressed: () async {
                await _repository.recordHandover(
                  order.id,
                  'whatsapp',
                  'launch_attempted',
                );
                final uri = Uri.parse(
                  'https://wa.me/$repPhone?text=${Uri.encodeComponent(message)}',
                );
                final opened = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                await _repository.recordHandover(
                  order.id,
                  'whatsapp',
                  opened ? 'launched' : 'failed',
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                _message(
                  opened
                      ? (arabic
                            ? 'تم فتح واتساب. تحقق يدويًا من الإرسال.'
                            : 'WhatsApp opened. Confirm sending manually.')
                      : (arabic
                            ? 'تعذر فتح واتساب. يمكنك نسخ الرسالة.'
                            : 'Could not open WhatsApp. You can copy the message.'),
                );
              },
              icon: const Icon(Icons.send),
              label: Text(arabic ? 'فتح واتساب' : 'Open WhatsApp'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<DeliveryOrder?>(
    future: _order,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      }
      final order = snapshot.data;
      if (snapshot.hasError || order == null) {
        return const SizedBox.shrink();
      }
      final arabic = AppLocale.instance.isArabic;
      final orderClosed =
          order.readiness == 'completed' || order.readiness == 'cancelled';
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                order.assigned
                    ? (arabic ? 'بيانات المندوب' : 'Representative handover')
                    : (arabic ? 'إدارة التوصيل' : 'Delivery assignment'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (order.assigned) ...[
                const SizedBox(height: 6),
                Text(
                  '${order.representativeName} • ${order.representativePhone.isEmpty ? (arabic ? 'رقم الهاتف غير مسجل' : 'Phone not registered') : order.representativePhone}',
                ),
              ] else
                Text(
                  arabic
                      ? 'الطلب بانتظار تعيين مندوب.'
                      : 'This delivery is waiting for a representative.',
                ),
              const SizedBox(height: 8),
              DeliveryCashCollectionControl(
                order: order,
                onSaved: () => setState(() => _order = _load()),
                repository: widget.repository,
              ),
              if (order.deliveryEvents.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  arabic ? 'سجل التوصيل' : 'Delivery history',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                ...order.deliveryEvents
                    .take(4)
                    .map(
                      (event) => Text(
                        '${event['to_status'] ?? event['event_type']}${event['reason'] == null ? '' : ' · ${event['reason']}'}',
                      ),
                    ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!orderClosed)
                    OutlinedButton.icon(
                      onPressed: () => _assign(order),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: Text(
                        order.assigned ? S.deliveryReassign : S.deliveryAssign,
                      ),
                    ),
                  if (order.assigned)
                    FilledButton.icon(
                      onPressed: () => _preview(order),
                      icon: const Icon(Icons.send),
                      label: Text(
                        arabic
                            ? 'إرسال بيانات التوصيل للمندوب'
                            : 'Send delivery details to representative',
                      ),
                    ),
                  if (order.assigned)
                    ...deliveryNextStatuses(order.status).map(
                      (status) => TextButton(
                        onPressed: () => _changeStatus(order, status),
                        child: Text(_statusLabel(status)),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: order.mapsUrl == null
                        ? null
                        : () async {
                            await _repository.recordHandover(
                              order.id,
                              'maps',
                              'launch_attempted',
                            );
                            final opened = await launchUrl(
                              Uri.parse(order.mapsUrl!),
                              mode: LaunchMode.externalApplication,
                            );
                            await _repository.recordHandover(
                              order.id,
                              'maps',
                              opened ? 'launched' : 'failed',
                            );
                          },
                    icon: const Icon(Icons.map_outlined),
                    label: Text(
                      arabic ? 'فتح الموقع' : 'Open customer location',
                    ),
                  ),
                  if (order.phone.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final phone = order.phone.replaceAll(
                          RegExp(r'[^0-9+]'),
                          '',
                        );
                        await _repository.recordHandover(
                          order.id,
                          'phone',
                          'launch_attempted',
                        );
                        final opened = await launchUrl(
                          Uri(scheme: 'tel', path: phone),
                        );
                        await _repository.recordHandover(
                          order.id,
                          'phone',
                          opened ? 'launched' : 'failed',
                        );
                      },
                      icon: const Icon(Icons.call_outlined),
                      label: Text(arabic ? 'الاتصال بالعميل' : 'Call customer'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
