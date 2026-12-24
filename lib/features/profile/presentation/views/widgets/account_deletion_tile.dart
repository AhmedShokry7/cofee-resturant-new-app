import 'package:new_coffee/core/feedback/app_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/identity_linking_repository.dart';
import 'package:new_coffee/features/profile/data/repositories/account_deletion_repository.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_menu_tile.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Account deletion belongs with the customer's account details.
class AccountDeletionTile extends StatefulWidget {
  const AccountDeletionTile({
    super.key,
    this.repository = const AccountDeletionRepository(),
    this.identityRepository,
    this.onDeleted,
  });

  final AccountDeletionRepository repository;
  final IdentityLinkingRepository? identityRepository;
  final Future<void> Function()? onDeleted;

  @override
  State<AccountDeletionTile> createState() => _AccountDeletionTileState();
}

class _AccountDeletionTileState extends State<AccountDeletionTile>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _request;
  bool _loading = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    try {
      final request = await widget.repository.currentRequest();
      if (mounted && generation == _loadGeneration) {
        setState(() => _request = request);
      }
    } catch (_) {
      // A status read failure must not hide the account form.
    }
  }

  Future<void> _requestDeletion() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.deleteAccountTitle),
        content: Text(S.deleteAccountConfirmation),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(S.cancel),
          ),
          CustomTextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(S.deleteAccountTitle),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted || _loading) return;
    setState(() => _loading = true);
    try {
      final identity = widget.identityRepository ?? _identityRepository();
      await identity.requestIdentityReauthentication();
      if (!mounted) return;
      final code = await _requestReauthenticationCode();
      if (code == null || code.trim().isEmpty) return;
      await identity.verifyIdentityReauthentication(code: code.trim());
      await widget.repository.deleteAccountImmediately();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(S.deleteAccountDeleted)));
      await widget.onDeleted?.call();
    } catch (error) {
      if (!mounted) return;
      final errorText = error.toString().toLowerCase();
      final message = errorText.contains('reauthentication_unavailable')
          ? S.identityMethodsProofUnavailable
          : errorText.contains('invalid otp') ||
                errorText.contains('otp_expired')
          ? S.identityMethodsCodeInvalid
          : S.deleteAccountRequestFailed;
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  IdentityLinkingRepository _identityRepository() {
    final auth = context.read<AuthRepository>();
    if (auth is IdentityLinkingRepository) {
      return auth as IdentityLinkingRepository;
    }
    throw StateError('recent_customer_reauthentication_unavailable');
  }

  Future<String?> _requestReauthenticationCode() {
    var code = '';
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(S.deleteAccountTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(S.identityMethodsProofNote),
              SizedBox(height: AppSpacing.md),
              TextField(
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                onChanged: (value) => setDialogState(() => code = value),
                decoration: InputDecoration(
                  labelText: S.identityMethodsEnterCode,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      AppDimensions.buttonRadius,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            CustomTextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(S.cancel),
            ),
            CustomFilledButton(
              onPressed: code.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, code),
              child: Text(S.identityMethodsContinue),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _request?['status']?.toString();
    final subtitle = switch (status) {
      'pending' => S.deleteAccountPending,
      'processing' => S.deleteAccountProcessing,
      'completed' => S.deleteAccountCompleted,
      'rejected' => S.deleteAccountRejected,
      _ => null,
    };
    return ProfileMenuTile(
      icon: AppIcons.delete,
      label: S.deleteAccountTitle,
      subtitle: _loading ? S.deleteAccountSubmitting : subtitle,
      opensPage: false,
      onTap: status == 'completed'
          ? () => ScaffoldMessenger.of(context).showAppToast(
              SnackBar(content: Text(subtitle ?? S.deleteAccountPending)),
            )
          : _requestDeletion,
    );
  }
}
