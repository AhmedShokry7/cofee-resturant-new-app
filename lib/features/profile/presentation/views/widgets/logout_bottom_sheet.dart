import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/sheet_handle.dart';
import 'package:new_coffee/core/theme/tokens.dart';

Future<void> showLogoutSheet(
  BuildContext context, {
  required VoidCallback onConfirm,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColor.cardSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.r32)),
    ),
    builder: (context) => _LogoutSheet(onConfirm: onConfirm),
  );
}

class _LogoutSheet extends StatelessWidget {
  const _LogoutSheet({required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            SizedBox(height: AppSpacing.lg),
            Text(S.logOut, style: AppFonts.semiBold18(context)),
            SizedBox(height: AppSpacing.md),
            Text(
              S.logoutConfirm,
              textAlign: TextAlign.center,
              style: AppFonts.regular16(context)
                  .copyWith(color: context.customerOnSurfaceVariant),
            ),
            SizedBox(height: AppSpacing.lg),
            const Divider(),
            SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: CustomBtn(
                    text: S.cancel,
                    variant: BtnVariant.secondary,
                    textColor: context.customerPrimary,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: CustomBtn(
                    text: S.confirmLogout,
                    // Close first, then sign out. The sheet has to go before
                    // the network call so that a failure leaves the customer on
                    // the settings page with an explanation and the option to
                    // try again, rather than stuck behind an open sheet.
                    onPressed: () {
                      Navigator.of(context).pop();
                      onConfirm();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
