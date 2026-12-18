import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

Future<bool?> chooseSubscriptionRenewal(
  BuildContext context,
  SubscriptionPlan plan,
) {
  if (!plan.autoRenewSupported) return Future.value(false);

  var enabled = plan.renewalPolicy == 'auto';
  return showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(S.renewalLabel),
        content: SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(S.autoRenew),
          value: enabled,
          onChanged: (value) => setState(() => enabled = value),
        ),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: Text(S.cancel),
          ),
          CustomFilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(enabled),
            child: Text(S.continueToPayment),
          ),
        ],
      ),
    ),
  );
}
