import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/features/profile/data/repositories/account_deletion_repository.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_menu_tile.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Account deletion belongs with the customer's account details.
class AccountDeletionTile extends StatefulWidget {
  const AccountDeletionTile({super.key});

  @override
  State<AccountDeletionTile> createState() => _AccountDeletionTileState();
}

class _AccountDeletionTileState extends State<AccountDeletionTile> {
  final _repository = const AccountDeletionRepository();
  Map<String, dynamic>? _request;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final request = await _repository.currentRequest();
      if (mounted) setState(() => _request = request);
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
      await _repository.requestDeletion();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.deleteAccountRequested)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(S.deleteAccountRequestFailed)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
      onTap:
          status == 'pending' || status == 'processing' || status == 'completed'
          ? () => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(subtitle ?? S.deleteAccountPending)),
            )
          : _requestDeletion,
    );
  }
}
