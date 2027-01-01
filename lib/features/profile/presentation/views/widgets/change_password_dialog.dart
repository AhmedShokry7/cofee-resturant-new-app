import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';

/// The two entries the customer confirmed, or null when the dialog was
/// dismissed or the fields failed validation.
typedef PasswordChange = ({String newPassword, String oldPassword});

/// Asks for the three password fields and hands back what to send.
///
/// It only collects and validates: the write belongs to whoever opened it, so a
/// dialog that reached the cubit itself could not be reused or tested without
/// one. The two new entries are compared against each other here because a
/// mismatch is a typing mistake, not a server answer.
Future<PasswordChange?> showChangePasswordDialog(BuildContext context) async {
  return showDialog<PasswordChange>(
    context: context,
    builder: (dialogContext) => _ChangePasswordDialog(
      onSubmit: (value) {
        Navigator.of(dialogContext).pop(value);
      },
    ),
  );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.onSubmit});

  /// Closes the dialog with the collected pair. Left to the caller's navigator
  /// so the dialog never assumes how it was pushed.
  final void Function(PasswordChange change) onSubmit;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _oldPasswordController = NoComposingUnderlineController();
  final _newPasswordController = NoComposingUnderlineController();
  final _confirmPasswordController = NoComposingUnderlineController();

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.onSubmit((
      oldPassword: _oldPasswordController.text.trim(),
      newPassword: _newPasswordController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColor.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.r24),
      ),
      title: Row(
        children: [
          Container(
            width: AppSizes.px36,
            height: AppSizes.px36,
            decoration: BoxDecoration(
              color: AppColor.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.r10),
            ),
            child: Center(
              child: AppIcon(
                AppIcons.password,
                size: AppIconSize.lg,
                color: AppColor.isDarkMode
                    ? AppColor.textPrimary
                    : AppColor.primaryColorDeep,
              ),
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              S.changePassword,
              style: AppFonts.bold18(context),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomTextFormField(
                controller: _oldPasswordController,
                hint: S.currentPasswordHint,
                icon: AppIcons.password,
                obscureText: true,
                validator: AuthFormRules.password,
                bottomPadding: AppSpacing.md,
              ),
              CustomTextFormField(
                controller: _newPasswordController,
                hint: S.newPasswordHint,
                icon: AppIcons.password,
                obscureText: true,
                validator: AuthFormRules.newPassword,
                bottomPadding: AppSpacing.md,
              ),
              CustomTextFormField(
                controller: _confirmPasswordController,
                hint: S.confirmPasswordHint,
                icon: AppIcons.password,
                obscureText: true,
                validator: (value) => AuthFormRules.confirmPassword(
                  value,
                  _newPasswordController.text,
                ),
                bottomPadding: AppSpacing.none,
              ),
            ],
          ),
        ),
      ),
      actions: [
        CustomTextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(S.cancel),
        ),
        CustomFilledButton(onPressed: _submit, child: Text(S.save)),
      ],
    );
  }
}
