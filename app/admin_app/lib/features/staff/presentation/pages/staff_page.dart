import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/domain/entities/staff_edit_outcome.dart';
import 'package:admin_app/features/staff/presentation/manager/admin_staff_cubit.dart';
import 'package:admin_app/features/staff/presentation/manager/admin_staff_state.dart';
import 'package:admin_app/features/staff/presentation/models/staff_filter.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_edit_dialog.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_invite_dialog.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_invitations_dialog.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_messages.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_permissions_dialog.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_page_body.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';
import 'package:admin_app/features/hr/presentation/widgets/hr_employee_file_dialog.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/features/staff/presentation/widgets/account_deletion_requests_dialog.dart';

class StaffPage extends StatefulWidget {
  const StaffPage({
    super.key,
    required this.searchController,
    this.canManagePermissions = false,
    this.cubit,
    this.canReadEmployeeFiles = false,
    this.canWriteEmployeeFiles = false,
    this.canReadEmployeeDocuments,
    this.canManageEmployeeDocuments,
    this.canReadEmployeeHistory = false,
    this.canReadEmployeeOrganization = false,
    this.canReadEmployeeAttendance = false,
    this.canReadEmployeeLeave = false,
    this.canReadEmployeeFinance = false,
    this.canReadEmployeeCases = false,
    this.canReadEmployeeOperations = false,
    this.canManageEmployeeOperations = false,
    this.canApproveEmployeeContracts = false,
  });

  static const String routeName = '/staff';

  final AdminSearchController searchController;
  final bool canManagePermissions;
  final AdminStaffCubit? cubit;
  final bool canReadEmployeeFiles;
  final bool canWriteEmployeeFiles;
  final bool? canReadEmployeeDocuments;
  final bool? canManageEmployeeDocuments;
  final bool canReadEmployeeHistory;
  final bool canReadEmployeeOrganization;
  final bool canReadEmployeeAttendance;
  final bool canReadEmployeeLeave;
  final bool canReadEmployeeFinance;
  final bool canReadEmployeeCases;
  final bool canReadEmployeeOperations;
  final bool canManageEmployeeOperations;
  final bool canApproveEmployeeContracts;

  @override
  State<StaffPage> createState() => _StaffPageState();
}

class _StaffPageState extends State<StaffPage> {
  late final AdminStaffCubit _cubit;
  late final bool _ownsCubit;
  String _searchQuery = '';
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminStaffCubit();
    if (_ownsCubit) _cubit.load();
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(StaffPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    _searchDebounce?.cancel();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) {
    final normalized = query.trim();
    setState(() => _searchQuery = normalized);
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _cubit.load(search: normalized, page: 0);
    });
  }

  void _onFilterChanged(StaffFilter filter) =>
      _cubit.load(search: _searchQuery, status: filter.name, page: 0);

  /// Opens the profile editor and only speaks when the account changed: the
  /// dialog itself reports every refusal it got from the database.
  Future<void> _editMember(
    BuildContext context,
    AdminStaffMember member,
  ) async {
    final changed = await showStaffEditDialog(
      context: context,
      cubit: _cubit,
      member: member,
    );
    if (changed != true || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.staffEdited)));
  }

  /// دعوة موظف جديد: الحوار يعرض الرمز ويحكي كل رفض من القاعدة، فلا تضيف
  /// الصفحة رسالة إلا حين كُتبت الدعوة فعلًا.
  Future<void> _invite() async {
    final invited = await showStaffInviteDialog(
      context: context,
      cubit: _cubit,
    );
    if (invited != true || !mounted) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.staffInvited)));
  }

  Future<void> _showInvitations() async {
    final cancelled = await showStaffInvitationsDialog(
      context: context,
      cubit: _cubit,
      canManage: widget.canManagePermissions,
    );
    if (cancelled != true || !mounted) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.staffInvitationCancelledDone)));
  }

  Future<void> _showAccountDeletionRequests() =>
      showAccountDeletionRequestsDialog(context);

  Future<void> _openEmployeeFile(
    BuildContext context,
    AdminStaffMember member,
  ) async {
    final saved = await showHrEmployeeFileDialog(
      context: context,
      staffId: member.id,
      canWrite: widget.canWriteEmployeeFiles,
      canReadDocuments:
          widget.canReadEmployeeDocuments ?? widget.canReadEmployeeFiles,
      canManageDocuments:
          widget.canManageEmployeeDocuments ?? widget.canWriteEmployeeFiles,
      canReadHistory: widget.canReadEmployeeHistory,
      canReadOrganization: widget.canReadEmployeeOrganization,
      canReadAttendance: widget.canReadEmployeeAttendance,
      canReadLeave: widget.canReadEmployeeLeave,
      canReadFinance: widget.canReadEmployeeFinance,
      canReadCases: widget.canReadEmployeeCases,
      canReadOperations: widget.canReadEmployeeOperations,
      canManageOperations: widget.canManageEmployeeOperations,
      canApproveContracts: widget.canApproveEmployeeContracts,
    );
    if (saved != true || !context.mounted) return;
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(HrEmployeeStrings.saved)));
  }

  Future<void> _removeStaff(AdminStaffMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(S.staffRemove),
        content: Text(S.staffRemoveConfirm(member.displayName())),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(S.staffRemove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final outcome = await _cubit.updateStaff(
      staffId: member.id,
      status: 'suspended',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showAppToast(
      SnackBar(
        content: Text(
          outcome == StaffEditOutcome.success
              ? S.staffRemoved
              : staffEditErrorMessage(outcome),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminStaffCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminStaffCubit, AdminStaffState>(
        builder: (context, state) {
          if (state.isLoading && !state.hasStaff) {
            return const AdminLoadingView();
          }
          if (state.status == AdminStaffStatus.failure && !state.hasStaff) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.load,
            );
          }
          return StaffPageBody(
            staff: state.staff,
            total: state.total,
            page: state.page,
            filter: StaffFilter.values.firstWhere(
              (value) => value.name == state.filter,
              orElse: () => StaffFilter.all,
            ),
            onFilterChanged: _onFilterChanged,
            onPageChanged: (page) => _cubit.load(page: page),
            activeCount: state.activeCount,
            invitedCount: state.invitedCount,
            suspendedCount: state.suspendedCount,
            search: _searchQuery,
            onSearchChanged: widget.searchController.update,
            canManagePermissions: widget.canManagePermissions,
            canReadEmployeeFiles: widget.canReadEmployeeFiles,
            onManage: (member) => showStaffPermissionsDialog(
              context: context,
              cubit: _cubit,
              member: member,
              canManage: widget.canManagePermissions,
            ),
            onEdit: (member) => _editMember(context, member),
            onRemove: _removeStaff,
            onEmployeeFile: (member) => _openEmployeeFile(context, member),
            onInvite: _invite,
            onShowInvitations: _showInvitations,
            onAccountDeletionRequests: widget.canManagePermissions
                ? _showAccountDeletionRequests
                : null,
            errorMessage: state.status == AdminStaffStatus.failure
                ? state.errorMessage
                : null,
            onRefresh: _cubit.load,
          );
        },
      ),
    );
  }
}
