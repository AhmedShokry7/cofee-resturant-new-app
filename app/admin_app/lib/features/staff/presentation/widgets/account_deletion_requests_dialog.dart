import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/staff/data/repositories/account_deletion_requests_repository.dart';

Future<void> showAccountDeletionRequestsDialog(
  BuildContext context, {
  AccountDeletionRequestsRepository? repository,
}) => showDialog<void>(
  context: context,
  builder: (_) => _AccountDeletionRequestsDialog(
    repository:
        repository ??
        SupabaseAccountDeletionRequestsRepository(SupabaseService.client),
  ),
);

class _AccountDeletionRequestsDialog extends StatefulWidget {
  const _AccountDeletionRequestsDialog({required this.repository});

  final AccountDeletionRequestsRepository repository;

  @override
  State<_AccountDeletionRequestsDialog> createState() =>
      _AccountDeletionRequestsDialogState();
}

class _AccountDeletionRequestsDialogState
    extends State<_AccountDeletionRequestsDialog> {
  List<Map<String, dynamic>> requests = [];
  bool loading = true;
  String? error;
  final Map<String, String> _busyActions = <String, String>{};
  int _loadGeneration = 0;

  Future<void> load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final nextRequests = await widget.repository.load();
      if (!mounted || generation != _loadGeneration) return;
      requests = nextRequests;
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      error = S.couldNotLoadDashboard;
    }
    if (mounted && generation == _loadGeneration) {
      setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> process(String id) async {
    if (!_beginAction(id, 'process')) return;
    try {
      await widget.repository.process(id);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.deletionCompleted)));
      }
      await load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.deletionFailed)));
      }
      await load();
    } finally {
      _endAction(id);
    }
  }

  Future<void> reject(String id) async {
    if (!_beginAction(id, 'reject')) return;
    try {
      await widget.repository.reject(id);
      await load();
    } catch (_) {
      if (mounted) setState(() => error = S.pickupSaveFailed);
    } finally {
      _endAction(id);
    }
  }

  bool _beginAction(String id, String action) {
    if (!mounted || _busyActions.containsKey(id)) return false;
    _busyActions[id] = action;
    setState(() {});
    return true;
  }

  void _endAction(String id) {
    if (!mounted || _busyActions.remove(id) == null) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.accountDeletionRequests),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Text(error!)
          : requests.isEmpty
          ? Text(S.noAccountDeletionRequests)
          : ListView(
              shrinkWrap: true,
              children: [
                for (final row in requests)
                  ListTile(
                    title: Text('${row['user_id']}'),
                    subtitle: Text(
                      '${row['status']} • ${row['created_at']} • attempts ${row['attempt_count']}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: S.rejectDeletion,
                          onPressed: _busyActions.containsKey('${row['id']}')
                              ? null
                              : () => reject('${row['id']}'),
                          icon: _busyActions['${row['id']}'] == 'reject'
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.close),
                        ),
                        IconButton(
                          tooltip: S.processDeletion,
                          onPressed: _busyActions.containsKey('${row['id']}')
                              ? null
                              : () => process('${row['id']}'),
                          icon: _busyActions['${row['id']}'] == 'process'
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.delete_forever_outlined),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    ),
    actions: [
      TextButton(onPressed: load, child: Text(S.retry)),
      TextButton(onPressed: () => Navigator.pop(context), child: Text(S.close)),
    ],
  );
}
