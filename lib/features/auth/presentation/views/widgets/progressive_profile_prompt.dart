import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart'
    show AuthRepository, ProgressiveProfileRepository;

/// Reusable, optional profile completion for any provider. It asks only for a
/// missing name at sign-in; fulfillment contact remains optional until the
/// customer starts an operation that needs it.
abstract final class ProgressiveProfilePrompt {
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
  const _ProgressiveProfileSheet({required this.user});
  final AuthUser user;

  @override
  State<_ProgressiveProfileSheet> createState() =>
      _ProgressiveProfileSheetState();
}

class _ProgressiveProfileSheetState extends State<_ProgressiveProfileSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.user.name ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.user.contactPhone ?? '',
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
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.completeProfileTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(S.completeProfileSubtitle),
            const SizedBox(height: 16),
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
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: S.phoneHint),
            ),
            const SizedBox(height: 6),
            Text(
              S.profileContactUnverified,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(S.profileCompletionSave),
            ),
            TextButton(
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
