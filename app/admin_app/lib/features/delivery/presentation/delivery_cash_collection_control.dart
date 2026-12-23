import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';

class DeliveryCashCollectionControl extends StatefulWidget {
  const DeliveryCashCollectionControl({
    super.key,
    required this.order,
    required this.onSaved,
    this.repository,
  });

  final DeliveryOrder order;
  final VoidCallback onSaved;
  final DeliveryRepository? repository;

  @override
  State<DeliveryCashCollectionControl> createState() =>
      _DeliveryCashCollectionControlState();
}

class _DeliveryCashCollectionControlState
    extends State<DeliveryCashCollectionControl> {
  late final DeliveryRepository _repository;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? DeliveryRepository();
  }

  Future<void> _confirm() async {
    final arabic = AppLocale.instance.isArabic;
    var amount = widget.order.cashDue;
    var reason = '';
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(S.deliveryCashCollection),
          content: SizedBox(
            width: AppDimensions.dialogFormWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${S.deliveryCashExpected}: ${widget.order.cashDue} SAR'),
                const SizedBox(height: 12),
                TextField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: S.deliveryCashActual),
                  onChanged: (value) => setDialogState(() => amount = value),
                ),
                if ((double.tryParse(amount) ?? double.nan) !=
                    (double.tryParse(widget.order.cashDue) ?? 0)) ...[
                  const SizedBox(height: 8),
                  TextField(
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: S.deliveryCashDiscrepancyReason,
                    ),
                    onChanged: (value) => reason = value,
                  ),
                ],
                const SizedBox(height: 8),
                Text(S.deliveryCashExplicitOnly),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(arabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = double.tryParse(amount.trim());
                final expected = double.tryParse(widget.order.cashDue) ?? 0;
                if (value == null ||
                    value < 0 ||
                    (value - expected).abs() > 0.001 && reason.trim().isEmpty) {
                  setDialogState(() {});
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: Text(S.deliveryCashConfirm),
            ),
          ],
        ),
      ),
    );
    if (result != true || !mounted) return;
    final value = double.parse(amount.trim());
    setState(() => _saving = true);
    try {
      await _repository.confirmCashCollection(
        widget.order.id,
        collectedAmount: value,
        discrepancyReason: reason.trim().isEmpty ? null : reason.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.deliveryCashConfirmRecorded)));
      widget.onSaved();
    } catch (_) {
      // The server may have committed before the response timed out or failed
      // validation. Re-read the authoritative receipt before presenting the
      // failure so a retry uses the server's idempotent duplicate path.
      widget.onSaved();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.deliveryCashConfirmFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final arabic = AppLocale.instance.isArabic;
    final collection = widget.order.cashCollection;
    if (collection != null) {
      final status = widget.order.cashCollectionStatus;
      final state = status == 'collected'
          ? S.deliveryCashCollected
          : status == 'short'
          ? S.deliveryCashShort
          : S.deliveryCashOver;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$state · ${widget.order.cashCollected} SAR'),
          if (widget.order.cashCollectionReason.isNotEmpty)
            Text(
              arabic
                  ? 'سبب الفرق: ${widget.order.cashCollectionReason}'
                  : 'Reason: ${widget.order.cashCollectionReason}',
            ),
          if (collection['representative_name'] != null)
            Text(
              arabic
                  ? 'المندوب: ${collection['representative_name']}'
                  : 'Representative: ${collection['representative_name']}',
            ),
          if (collection['confirmed_by_name'] != null)
            Text(
              arabic
                  ? 'أكده: ${collection['confirmed_by_name']}'
                  : 'Confirmed by: ${collection['confirmed_by_name']}',
            ),
          if (collection['confirmed_at'] != null)
            Text('${collection['confirmed_at']}'),
        ],
      );
    }
    if (!widget.order.cashCollectionRequired ||
        widget.order.status != 'delivered' ||
        !widget.order.hasCashDue) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      onPressed: _saving ? null : _confirm,
      icon: _saving
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.payments_outlined),
      label: Text('${S.deliveryCashConfirm} · ${widget.order.cashDue} SAR'),
    );
  }
}
