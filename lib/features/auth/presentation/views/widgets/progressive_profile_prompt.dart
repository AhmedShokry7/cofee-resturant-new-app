import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart'
    show AuthRepository, ProgressiveProfileRepository;
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Reusable, optional profile completion for any provider. It asks only for a
/// missing name at sign-in; fulfillment contact remains optional until the
/// customer starts an operation that needs it.
abstract final class ProgressiveProfilePrompt {
  /// Collects the unverified contact number required by checkout policy.
  /// This does not use the phone identity or OTP flow.
  static Future<bool> requireContactPhone(BuildContext context) async {
    final repository = context.read<AuthRepository>();
    final user = await repository.currentUser();
    if (!context.mounted || user == null) return false;
    return await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (_) =>
              _ProgressiveProfileSheet(user: user, contactPhoneRequired: true),
        ) ??
        false;
  }

  static Future<void> maybeShow(BuildContext context, AuthUser user) async {
    if (!user.needsOptionalNameCompletion) return;
    final key = 'profile_completion_skipped_${user.id}';
    if (await SharedPref.getValue(key: key) == 'true' || !context.mounted) {
      return;
    }
    final completed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProgressiveProfileSheet(user: user),
    );
    if (completed != true) {
      await SharedPref.setValue(key: key, value: 'true');
    } else {
      await SharedPref.setValue(key: key, value: '');
    }
  }
}

class _ProgressiveProfileSheet extends StatefulWidget {
  const _ProgressiveProfileSheet({
    required this.user,
    this.contactPhoneRequired = false,
  });
  final AuthUser user;
  final bool contactPhoneRequired;

  @override
  State<_ProgressiveProfileSheet> createState() =>
      _ProgressiveProfileSheetState();
}

class _ProgressiveProfileSheetState extends State<_ProgressiveProfileSheet> {
  late final TextEditingController _name = NoComposingUnderlineController(
    text: widget.user.name ?? '',
  );
  late final TextEditingController _phone = NoComposingUnderlineController(
    text: AuthFormRules.localInputOf(widget.user.contactPhone),
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rawPhone = _phone.text.trim();
    final phone = rawPhone.isEmpty ? null : AuthFormRules.e164Of(rawPhone);
    if (widget.contactPhoneRequired && rawPhone.isEmpty) {
      setState(() => _error = S.checkoutContactPhoneRequired);
      return;
    }
    if (rawPhone.isNotEmpty && phone == null) {
      setState(() => _error = S.validPhoneNumber);
      return;
    }
    final repository = context.read<AuthRepository>();
    if (repository is! ProgressiveProfileRepository) {
      Navigator.of(context).pop(false);
      return;
    }
    final profileRepository = repository as ProgressiveProfileRepository;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await profileRepository.saveProgressiveProfile(
        fullName: _name.text.trim().isEmpty ? null : _name.text.trim(),
        contactPhone: phone,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = S.profileUpdateFailed;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl + bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.contactPhoneRequired
                  ? S.checkoutAddContactPhone
                  : S.completeProfileTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: AppSpacing.sm),
            Text(
              widget.contactPhoneRequired
                  ? S.checkoutContactPhoneRequired
                  : S.completeProfileSubtitle,
            ),
            SizedBox(height: AppSpacing.lg),
            if (widget.user.email?.isNotEmpty == true)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.email_outlined),
                title: Text(widget.user.email!),
                subtitle: Text(
                  widget.user.emailVerified
                      ? S.emailVerifiedLabel
                      : S.emailUnverifiedLabel,
                ),
              ),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: S.fullNameHint),
            ),
            SizedBox(height: AppSpacing.md),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: S.phoneHint,
                hintText: S.phoneHint,
              ),
            ),
            SizedBox(height: AppSpacing.px6),
            Text(
              S.profileContactUnverified,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null) ...[
              SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: AppFonts.regular14(context)
                    .copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ],
            SizedBox(height: AppSpacing.lg),
            CustomFilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? SizedBox(
                      width: AppSizes.px18,
                      height: AppSizes.px18,
                      child: CircularProgressIndicator(
                        strokeWidth: AppSizes.px2,
                      ),
                    )
                  : Text(S.profileCompletionSave),
            ),
            if (!widget.contactPhoneRequired)
              CustomTextButton(
                onPressed: _saving
                    ? null
                    : () => Navigator.of(context).pop(false),
                child: Text(S.profileCompletionSkip),
              ),
          ],
        ),
      ),
    );
  }
}
