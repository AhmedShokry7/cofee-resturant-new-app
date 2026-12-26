import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';

Future<String?> showSubscriptionPickupCollectionCodeDialog(
  BuildContext context,
) => showDialog<String>(
  context: context,
  builder: (_) => const _CollectionCodeDialog(),
);

class _CollectionCodeDialog extends StatefulWidget {
  const _CollectionCodeDialog();

  @override
  State<_CollectionCodeDialog> createState() => _CollectionCodeDialogState();
}

class _CollectionCodeDialogState extends State<_CollectionCodeDialog> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    constraints: const BoxConstraints(maxWidth: AppDimensions.dialogFormWidth),
    title: Text(S.subscriptionPickupCollect),
    content: TextField(
      controller: _input,
      autofocus: true,
      maxLength: 10,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: S.subscriptionPickupCode),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.ordersCancel),
      ),
      FilledButton(
        key: const ValueKey('confirm-subscription-collection'),
        onPressed:
            _input.text.trim().length == 8 ||
                (_input.text.trim().length == 10 &&
                    (int.tryParse(_input.text.trim()) ?? 0) <= 0xffffffff)
            ? () => Navigator.pop(context, _input.text.trim())
            : null,
        child: Text(S.subscriptionPickupCollect),
      ),
    ],
  );
}
