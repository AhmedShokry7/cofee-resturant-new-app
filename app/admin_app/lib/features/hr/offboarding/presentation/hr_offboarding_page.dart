import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/theme/app_color.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../shared/widgets/admin_page_frame.dart';
import '../../../../shared/widgets/admin_page_header.dart';
import '../../../../shared/widgets/admin_status_badge.dart';
import '../../../../shared/widgets/admin_directory_panel.dart';
import '../../../../core/utils/localized_digits.dart';
import '../../../../shared/widgets/admin_metric_card.dart';
import '../../../../shared/widgets/admin_metric_grid.dart';
import '../../../../shared/widgets/admin_inline_error.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/admin_create_button.dart';

import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

import '../../../../shared/widgets/admin_empty_state.dart';
import '../../../../shared/widgets/admin_state_view.dart';
import '../domain/offboarding_models.dart';
import '../domain/offboarding_repository.dart';
import '../../settings/hr_settlement_policy_strings.dart';
import 'hr_offboarding_cubit.dart';
import 'hr_offboarding_strings.dart';

/// Existing server-side employee and branch checks remain authoritative.
/// Callers pass permissions explicitly so shell navigation can be wired later.
class HrOffboardingPage extends StatelessWidget {
  const HrOffboardingPage({
    super.key,
    required this.canRead,
    required this.canWrite,
    this.canPay = false,
    this.repository,
  });

  final bool canRead;
  final bool canWrite;
  final bool canPay;
  final HrOffboardingRepository? repository;

  @override
  Widget build(BuildContext context) {
    if (!canRead) {
      return AdminPageFrame(
        child: AdminFailureView(message: HrOffboardingStrings.accessDenied),
      );
    }
    return BlocProvider(
      create: (_) => HrOffboardingCubit(repository: repository)..load(),
      child: _OffboardingBody(canWrite: canWrite, canPay: canPay),
    );
  }
}

class _OffboardingBody extends StatelessWidget {
  const _OffboardingBody({required this.canWrite, required this.canPay});
  final bool canWrite;
  final bool canPay;

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<HrOffboardingCubit, HrOffboardingState>(
    builder: (context, state) {
      if (state.loading && state.cases.isEmpty) {
        return const AdminLoadingView();
      }
      if (state.error != null && state.cases.isEmpty) {
        return AdminFailureView(
          message: state.error!,
          onRetry: context.read<HrOffboardingCubit>().load,
        );
      }
      final cubit = context.read<HrOffboardingCubit>();
      final largeText = MediaQuery.textScalerOf(context).scale(1) >= 1.8;
      final header = AdminPageHeader(
        title: HrOffboardingStrings.title,
        subtitle: HrOffboardingStrings.subtitle,
        subtitleColor: Theme.of(context).brightness == Brightness.dark
            ? AppColor.darkTextSecondary
            : AppColor.greyColor,
        actions: [
          AdminRefreshAction(
            busy: state.loading || state.saving,
            onRefresh: cubit.load,
          ),
          if (canWrite)
            AdminCreateButton(
              label: HrOffboardingStrings.start,
              minHeight: 48,
              onPressed: state.saving
                  ? null
                  : () => _start(context, state.people, cubit),
            ),
        ],
      );
      final cards = <Widget>[
        for (final item in state.cases) ...[
          _CaseCard(
            item: item,
            people: state.people,
            canWrite: canWrite,
            canPay: canPay,
            saving: state.saving,
          ),
          if (item != state.cases.last) const SizedBox(height: AppSpacing.sm),
        ],
      ];
      if (largeText) {
        return AdminPageFrame(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                if (state.cases.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _summary(state.cases),
                ],
                if (state.error != null)
                  AdminInlineError(message: state.error!),
                const SizedBox(height: AppSpacing.md),
                if (state.cases.isEmpty)
                  AdminEmptyState(
                    icon: AppIcons.user,
                    message: HrOffboardingStrings.empty,
                  )
                else
                  ...cards,
              ],
            ),
          ),
        );
      }
      return AdminPageFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            if (state.cases.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              _summary(state.cases),
            ],
            if (state.error != null) AdminInlineError(message: state.error!),
            const SizedBox(height: AppSpacing.md),
            Expanded(
              child: state.cases.isEmpty
                  ? AdminEmptyState(
                      icon: AppIcons.user,
                      message: HrOffboardingStrings.empty,
                    )
                  : RefreshIndicator(
                      onRefresh: cubit.load,
                      child: ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: state.cases.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) => cards[index * 2],
                      ),
                    ),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _start(
    BuildContext context,
    List<HrOffboardingPerson> people,
    HrOffboardingCubit cubit,
  ) async {
    final activeIds = cubit.state.cases
        .where((item) => item.status != 'cancelled')
        .map((item) => item.staffId)
        .toSet();
    final choices = people
        .where((person) => !activeIds.contains(person.staffId))
        .toList();
    if (choices.isEmpty) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(HrOffboardingStrings.noPeople)));
      return;
    }
    final data = await showDialog<_StartData>(
      context: context,
      builder: (_) => _StartDialog(people: choices),
    );
    if (data == null || !context.mounted) return;
    final success = await cubit.startCase(
      staffId: data.staffId,
      lastWorkingOn: data.lastDay,
      note: data.note,
    );
    if (success && context.mounted) {
      _snack(context, HrOffboardingStrings.created);
    }
  }

  Widget _summary(List<HrOffboardingCase> cases) {
    final open = cases.where((item) => item.status == 'open').length;
    final closed = cases.where((item) => item.status == 'closed').length;
    return AdminMetricGrid(
      children: [
        AdminMetricCard(
          label: HrOffboardingStrings.title,
          value: localizeDigits('${cases.length}'),
          icon: AppIcons.user,
          iconBackground: AppColor.adminAccentSurface,
          iconColor: AppColor.adminAccent,
          labelColor: AppColor.greyColor,
          compact: true,
        ),
        AdminMetricCard(
          label: HrOffboardingStrings.open,
          value: localizeDigits('$open'),
          icon: AppIcons.time01,
          iconBackground: AppColor.adminWarningSurface,
          iconColor: AppColor.adminWarning,
          labelColor: AppColor.greyColor,
          compact: true,
        ),
        AdminMetricCard(
          label: HrOffboardingStrings.closed,
          value: localizeDigits('$closed'),
          icon: AppIcons.checkmarkCircle01,
          iconBackground: AppColor.trendPositiveSurface,
          iconColor: AppColor.trendPositive,
          labelColor: AppColor.greyColor,
          compact: true,
        ),
      ],
    );
  }
}

class _CaseCard extends StatelessWidget {
  const _CaseCard({
    required this.item,
    required this.people,
    required this.canWrite,
    required this.canPay,
    required this.saving,
  });
  final HrOffboardingCase item;
  final List<HrOffboardingPerson> people;
  final bool canWrite;
  final bool canPay;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HrOffboardingCubit>();
    return AdminDirectoryPanel(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          leading: AppIcon(
            item.isOpen ? AppIcons.clock01 : AppIcons.user,
            color: item.isOpen ? AppColor.adminAccent : null,
            size: 18,
          ),
          title: Text(
            item.staffName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminStatusBadge(
                label: HrOffboardingStrings.status(item.status),
                color: _caseStatusColor(item.status),
              ),
              if (item.lastWorkingOn != null)
                Text(
                  '${HrOffboardingStrings.lastDay}: ${_date(item.lastWorkingOn)}',
                ),
            ],
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                HrOffboardingStrings.checklist,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final step in item.steps)
              _StepTile(
                item: item,
                step: step,
                people: people,
                canWrite:
                    canWrite &&
                    item.isOpen &&
                    step.code != 'access_suspension' &&
                    step.code != 'final_settlement',
                saving: saving,
              ),
            if (item.settlementNote.isNotEmpty)
              ListTile(
                dense: true,
                title: Text(HrOffboardingStrings.finalSettlement),
                subtitle: Text(item.settlementNote),
              ),
            for (final settlement in item.settlements)
              _settlementCard(context, cubit, settlement),
            if (item.finalizedByName != null)
              ListTile(
                dense: true,
                title: Text(HrOffboardingStrings.finalizedBy),
                subtitle: Text(item.finalizedByName!),
              ),
            if (item.isOpen && canWrite) ...[
              const Divider(),
              if (!item.settlements.any(
                (settlement) =>
                    settlement.status == 'draft' ||
                    settlement.status == 'approved' ||
                    settlement.status == 'paid',
              ))
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: ValueKey('prepareSettlement-${item.caseId}'),
                    onPressed: saving
                        ? null
                        : () => _prepareSettlement(context, cubit),
                    icon: const AppIcon(AppIcons.add01, size: 17),
                    label: Text(HrOffboardingStrings.prepareSettlement),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  OutlinedButton.icon(
                    onPressed: saving ? null : () => _cancel(context, cubit),
                    icon: const AppIcon(AppIcons.cancel01, size: 17),
                    label: Text(HrOffboardingStrings.cancelCase),
                  ),
                  FilledButton.icon(
                    onPressed: saving || !_readyToFinalize
                        ? null
                        : () => _finalize(context, cubit),
                    icon: const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                    label: Text(HrOffboardingStrings.finalize),
                  ),
                ],
              ),
            ],
            if (item.isClosed && canWrite && !_accessSuspended)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: saving ? null : () => _suspend(context, cubit),
                    icon: const AppIcon(AppIcons.password, size: 17),
                    label: Text(HrOffboardingStrings.suspendAccess),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  bool get _readyToFinalize =>
      item.settlements.any(
        (settlement) =>
            settlement.status == 'approved' || settlement.status == 'paid',
      ) &&
      item.steps
          .where(
            (step) =>
                step.code != 'access_suspension' &&
                step.code != 'final_settlement',
          )
          .every((step) => step.status != 'pending');
  bool get _accessSuspended => item.step('access_suspension')?.status == 'done';

  Color _caseStatusColor(String status) => switch (status) {
    'closed' => AppColor.trendPositive,
    'cancelled' => AppColor.adminMuted,
    _ => AppColor.adminWarning,
  };

  Future<void> _cancel(BuildContext context, HrOffboardingCubit cubit) async {
    final note = await _noteDialog(context, HrOffboardingStrings.confirmCancel);
    if (note == null || !context.mounted) return;
    final success = await cubit.cancelCase(caseId: item.caseId, note: note);
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }

  Future<void> _finalize(BuildContext context, HrOffboardingCubit cubit) async {
    final data = await showDialog<_FinalizeData>(
      context: context,
      builder: (_) => _FinalizeDialog(item: item),
    );
    if (data == null || !context.mounted) return;
    final success = await cubit.finalizeCase(
      caseId: item.caseId,
      terminatedOn: data.date,
      settlementNote: data.settlementNote,
    );
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }

  Widget _settlementCard(
    BuildContext context,
    HrOffboardingCubit cubit,
    HrEmployeeSettlement settlement,
  ) {
    final canReview =
        item.isOpen &&
        canWrite &&
        settlement.status == 'draft' &&
        settlement.preparedBy != item.viewerStaffId;
    final canPayNow =
        canPay &&
        settlement.status == 'approved' &&
        settlement.preparedBy != item.viewerStaffId &&
        settlement.reviewedBy != item.viewerStaffId;
    return Card(
      key: ValueKey('settlement-${settlement.id}'),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  '${HrOffboardingStrings.settlementVersion} ${settlement.version}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Chip(label: Text(_settlementStatus(settlement.status))),
                Text(settlement.currencyCode),
              ],
            ),
            for (final line in settlement.items)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text('${line['description'] ?? ''}'),
                subtitle: Text(
                  '${line['kind'] == 'credit' ? HrOffboardingStrings.credit : HrOffboardingStrings.deduction}: ${line['amount'] ?? ''} ${settlement.currencyCode}',
                ),
              ),
            Text(
              '${HrOffboardingStrings.totalCredits}: ${settlement.totalCredits} ${settlement.currencyCode}',
            ),
            Text(
              '${HrOffboardingStrings.totalDeductions}: ${settlement.totalDeductions} ${settlement.currencyCode}',
            ),
            Text(
              '${HrOffboardingStrings.netAmount}: ${settlement.netAmount} ${settlement.currencyCode}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              '${HrOffboardingStrings.settlementPreparedBy}: ${settlement.preparedByName ?? settlement.preparedBy ?? HrOffboardingStrings.noOwner}',
            ),
            if (settlement.reviewedByName != null)
              Text(
                '${HrOffboardingStrings.settlementReviewedBy}: ${settlement.reviewedByName}',
              ),
            if (settlement.status == 'rejected' &&
                settlement.reviewNote.isNotEmpty)
              Text(settlement.reviewNote),
            if (settlement.status == 'paid') ...[
              Text(
                '${HrOffboardingStrings.settlementPaidBy}: ${settlement.paidByName ?? HrOffboardingStrings.noOwner}',
              ),
              Text(
                '${HrOffboardingStrings.paymentReference}: ${settlement.paymentReference}',
              ),
              if (settlement.paidOn != null)
                Text(
                  '${HrOffboardingStrings.paidOn}: ${_date(settlement.paidOn)}',
                ),
            ],
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (canReview)
                  OutlinedButton.icon(
                    key: ValueKey('reviewSettlement-${settlement.id}'),
                    onPressed: saving
                        ? null
                        : () => _reviewSettlement(context, cubit, settlement),
                    icon: const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                    label: Text(HrOffboardingStrings.reviewSettlement),
                  ),
                if (canPayNow)
                  OutlinedButton.icon(
                    key: ValueKey('paySettlement-${settlement.id}'),
                    onPressed: saving
                        ? null
                        : () => _recordSettlementPayment(
                            context,
                            cubit,
                            settlement,
                          ),
                    icon: const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                    label: Text(HrOffboardingStrings.recordPayment),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _prepareSettlement(
    BuildContext context,
    HrOffboardingCubit cubit,
  ) async {
    final policies = await cubit.settlementPolicies(item.caseId);
    if (!context.mounted) return;
    if (policies.isEmpty) {
      _snack(context, HrOffboardingStrings.noSettlementPolicy);
      return;
    }
    final draft = await showDialog<_SettlementDraft>(
      context: context,
      builder: (_) => _SettlementPrepareDialog(policies: policies),
    );
    if (draft == null || !context.mounted) return;
    final success = await cubit.prepareSettlement(
      caseId: item.caseId,
      policyId: draft.policyId,
      items: draft.items,
      note: draft.note,
    );
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }

  Future<void> _reviewSettlement(
    BuildContext context,
    HrOffboardingCubit cubit,
    HrEmployeeSettlement settlement,
  ) async {
    final approve = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(HrOffboardingStrings.reviewSettlement),
        content: Text(HrOffboardingStrings.settlementInstruction),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(HrOffboardingStrings.cancel),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(HrOffboardingStrings.rejectSettlement),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(HrOffboardingStrings.approveSettlement),
          ),
        ],
      ),
    );
    if (approve == null || !context.mounted) return;
    var note = '';
    if (!approve) {
      final entered = await _noteDialog(
        context,
        HrOffboardingStrings.settlementOutcome,
      );
      if (entered == null || !context.mounted) return;
      note = entered;
    }
    final success = await cubit.reviewSettlement(
      settlementId: settlement.id,
      approve: approve,
      note: note,
    );
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }

  Future<void> _recordSettlementPayment(
    BuildContext context,
    HrOffboardingCubit cubit,
    HrEmployeeSettlement settlement,
  ) async {
    final paidOn = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (paidOn == null || !context.mounted) return;
    final reference = await _noteDialog(
      context,
      HrOffboardingStrings.paymentReference,
    );
    if (reference == null || !context.mounted) return;
    final success = await cubit.paySettlement(
      settlementId: settlement.id,
      paidOn: paidOn,
      paymentReference: reference,
    );
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }

  String _settlementStatus(String status) => switch (status) {
    'draft' => HrOffboardingStrings.openSettlement,
    'approved' => HrOffboardingStrings.approvedSettlement,
    'rejected' => HrOffboardingStrings.rejectedSettlement,
    'paid' => HrOffboardingStrings.paidSettlement,
    _ => status,
  };

  Future<void> _suspend(BuildContext context, HrOffboardingCubit cubit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(HrOffboardingStrings.suspendAccess),
        content: Text(HrOffboardingStrings.suspendWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(HrOffboardingStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(HrOffboardingStrings.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final note = await _noteDialog(context, HrOffboardingStrings.suspendAccess);
    if (note == null || !context.mounted) return;
    final success = await cubit.suspendAccess(caseId: item.caseId, note: note);
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.item,
    required this.step,
    required this.people,
    required this.canWrite,
    required this.saving,
  });
  final HrOffboardingCase item;
  final HrOffboardingStep step;
  final List<HrOffboardingPerson> people;
  final bool canWrite;
  final bool saving;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(HrOffboardingStrings.step(step.code)),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${HrOffboardingStrings.status(step.status)} · ${step.ownerName ?? HrOffboardingStrings.noOwner}',
        ),
        if (step.dueOn != null)
          Text('${HrOffboardingStrings.dueDate}: ${_date(step.dueOn)}'),
        if (step.note.isNotEmpty) Text(step.note),
      ],
    ),
    trailing: canWrite
        ? IconButton(
            tooltip: HrOffboardingStrings.assign,
            onPressed: saving
                ? null
                : () => _assign(context, context.read<HrOffboardingCubit>()),
            icon: const AppIcon(AppIcons.userSettings01, size: 18),
          )
        : null,
    onTap: canWrite && step.code != 'access_suspension'
        ? () => _setStatus(context, context.read<HrOffboardingCubit>())
        : null,
  );

  Future<void> _assign(BuildContext context, HrOffboardingCubit cubit) async {
    final data = await showDialog<_AssignmentData>(
      context: context,
      builder: (_) => _AssignmentDialog(step: step, people: people),
    );
    if (data == null || !context.mounted) return;
    final success = await cubit.assignStep(
      caseId: item.caseId,
      code: step.code,
      ownerStaffId: data.ownerId,
      dueOn: data.dueOn,
    );
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }

  Future<void> _setStatus(
    BuildContext context,
    HrOffboardingCubit cubit,
  ) async {
    final data = await showDialog<_StepUpdate>(
      context: context,
      builder: (_) => _StepUpdateDialog(step: step),
    );
    if (data == null || !context.mounted) return;
    final success = await cubit.setStep(
      caseId: item.caseId,
      code: step.code,
      status: data.status,
      note: data.note,
    );
    if (success && context.mounted) _snack(context, HrOffboardingStrings.saved);
  }
}

class _StartData {
  const _StartData(this.staffId, this.lastDay, this.note);
  final String staffId;
  final DateTime? lastDay;
  final String note;
}

class _StartDialog extends StatefulWidget {
  const _StartDialog({required this.people});
  final List<HrOffboardingPerson> people;
  @override
  State<_StartDialog> createState() => _StartDialogState();
}

class _StartDialogState extends State<_StartDialog> {
  String? _staffId;
  DateTime? _lastDay;
  final _note = TextEditingController();
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrOffboardingStrings.start),
    content: SizedBox(
      width: AppDimensions.dialogPickerWidth,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _staffId,
              decoration: InputDecoration(
                labelText: HrOffboardingStrings.employee,
              ),
              items: [
                for (final person in widget.people)
                  DropdownMenuItem(
                    value: person.staffId,
                    child: Text(
                      person.name.isEmpty ? person.email : person.name,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _staffId = value),
            ),
            _DateField(
              label: HrOffboardingStrings.lastDay,
              value: _lastDay,
              onChanged: (value) => setState(() => _lastDay = value),
            ),
            TextField(
              controller: _note,
              maxLines: 3,
              decoration: InputDecoration(labelText: HrOffboardingStrings.note),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrOffboardingStrings.cancel),
      ),
      FilledButton(
        onPressed: _staffId == null
            ? null
            : () => Navigator.pop(
                context,
                _StartData(_staffId!, _lastDay, _note.text.trim()),
              ),
        child: Text(HrOffboardingStrings.start),
      ),
    ],
  );
}

class _AssignmentData {
  const _AssignmentData(this.ownerId, this.dueOn);
  final String? ownerId;
  final DateTime? dueOn;
}

class _AssignmentDialog extends StatefulWidget {
  const _AssignmentDialog({required this.step, required this.people});
  final HrOffboardingStep step;
  final List<HrOffboardingPerson> people;
  @override
  State<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends State<_AssignmentDialog> {
  late String? _owner = widget.step.ownerStaffId;
  late DateTime? _due = widget.step.dueOn;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrOffboardingStrings.assign),
    content: SizedBox(
      width: AppDimensions.dialogPickerWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String?>(
            initialValue: _owner,
            decoration: InputDecoration(labelText: HrOffboardingStrings.owner),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(HrOffboardingStrings.noOwner),
              ),
              for (final person in widget.people)
                DropdownMenuItem<String?>(
                  value: person.staffId,
                  child: Text(person.name.isEmpty ? person.email : person.name),
                ),
            ],
            onChanged: (value) => setState(() => _owner = value),
          ),
          _DateField(
            label: HrOffboardingStrings.dueDate,
            value: _due,
            onChanged: (value) => setState(() => _due = value),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrOffboardingStrings.cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _AssignmentData(_owner, _due)),
        child: Text(HrOffboardingStrings.save),
      ),
    ],
  );
}

class _StepUpdate {
  const _StepUpdate(this.status, this.note);
  final String status;
  final String note;
}

class _StepUpdateDialog extends StatefulWidget {
  const _StepUpdateDialog({required this.step});
  final HrOffboardingStep step;
  @override
  State<_StepUpdateDialog> createState() => _StepUpdateDialogState();
}

class _StepUpdateDialogState extends State<_StepUpdateDialog> {
  late String _status = widget.step.status;
  late final TextEditingController _note = TextEditingController(
    text: widget.step.note,
  );
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrOffboardingStrings.step(widget.step.code)),
    content: SizedBox(
      width: AppDimensions.dialogPickerWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _status,
            items: [
              for (final status in ['pending', 'done', 'skipped'])
                DropdownMenuItem(
                  value: status,
                  child: Text(HrOffboardingStrings.status(status)),
                ),
            ],
            onChanged: (value) => setState(() => _status = value ?? _status),
          ),
          TextField(
            controller: _note,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: HrOffboardingStrings.note,
              helperText: _status == 'done'
                  ? HrOffboardingStrings.requiredNote
                  : null,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrOffboardingStrings.cancel),
      ),
      FilledButton(
        onPressed: _status == 'done' && _note.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                _StepUpdate(_status, _note.text.trim()),
              ),
        child: Text(HrOffboardingStrings.save),
      ),
    ],
  );
}

class _SettlementDraft {
  const _SettlementDraft({
    required this.policyId,
    required this.items,
    required this.note,
  });
  final String policyId;
  final List<Map<String, dynamic>> items;
  final String note;
}

class _SettlementLineEditor {
  String kind = 'credit';
  final description = TextEditingController();
  final amount = TextEditingController();

  void dispose() {
    description.dispose();
    amount.dispose();
  }
}

class _SettlementPrepareDialog extends StatefulWidget {
  const _SettlementPrepareDialog({required this.policies});
  final List<HrSettlementPolicyOption> policies;

  @override
  State<_SettlementPrepareDialog> createState() =>
      _SettlementPrepareDialogState();
}

class _SettlementPrepareDialogState extends State<_SettlementPrepareDialog> {
  final _note = TextEditingController();
  final _lines = <_SettlementLineEditor>[_SettlementLineEditor()];
  late String? _policyId;

  @override
  void initState() {
    super.initState();
    _policyId = widget.policies.isEmpty ? null : widget.policies.first.id;
  }

  @override
  void dispose() {
    _note.dispose();
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  bool get _valid =>
      _policyId != null &&
      _lines.isNotEmpty &&
      _lines.every((line) {
        final amount = double.tryParse(line.amount.text.trim());
        return line.description.text.trim().isNotEmpty &&
            amount != null &&
            amount > 0 &&
            amount <= 9999999999.99 &&
            RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(line.amount.text.trim());
      });

  HrSettlementPolicyOption? get _policy {
    for (final policy in widget.policies) {
      if (policy.id == _policyId) return policy;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrOffboardingStrings.prepareSettlement),
    content: SizedBox(
      width: AppDimensions.dialogWideWidth,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(HrOffboardingStrings.settlementInstruction),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _policyId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: HrSettlementPolicyStrings.source,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final policy in widget.policies)
                  DropdownMenuItem(
                    value: policy.id,
                    child: Text(
                      '${HrOffboardingStrings.settlementVersion} ${policy.version} · ${policy.currencyCode} · ${policy.sourceReference}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _policyId = value),
            ),
            if (_policy != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(_policy!.ruleDescription),
              Text(
                '${HrSettlementPolicyStrings.source}: ${_policy!.sourceReference}',
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            for (var index = 0; index < _lines.length; index++)
              _lineEditor(index),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('addSettlementItem'),
                onPressed: _lines.length >= 100
                    ? null
                    : () => setState(() => _lines.add(_SettlementLineEditor())),
                icon: const AppIcon(AppIcons.add01, size: 17),
                label: Text(HrOffboardingStrings.addItem),
              ),
            ),
            TextField(
              key: const ValueKey('settlementPreparationNote'),
              controller: _note,
              maxLength: 1000,
              decoration: InputDecoration(
                labelText: HrOffboardingStrings.note,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrOffboardingStrings.cancel),
      ),
      FilledButton(
        key: const ValueKey('saveSettlementDraft'),
        onPressed: !_valid
            ? null
            : () => Navigator.pop(
                context,
                _SettlementDraft(
                  policyId: _policyId!,
                  items: [
                    for (final line in _lines)
                      <String, dynamic>{
                        'kind': line.kind,
                        'description': line.description.text.trim(),
                        'amount': double.parse(line.amount.text.trim()),
                      },
                  ],
                  note: _note.text.trim(),
                ),
              ),
        child: Text(HrOffboardingStrings.prepareSettlement),
      ),
    ],
  );

  Widget _lineEditor(int index) {
    final line = _lines[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 520;
          final width = wide
              ? (constraints.maxWidth - AppSpacing.sm) / 2
              : constraints.maxWidth;
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              SizedBox(
                width: width,
                child: DropdownButtonFormField<String>(
                  initialValue: line.kind,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: HrOffboardingStrings.lineType,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'credit',
                      child: Text(HrOffboardingStrings.credit),
                    ),
                    DropdownMenuItem(
                      value: 'deduction',
                      child: Text(HrOffboardingStrings.deduction),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => line.kind = value);
                  },
                ),
              ),
              SizedBox(
                width: width,
                child: TextField(
                  key: ValueKey('settlementDescription-$index'),
                  controller: line.description,
                  maxLength: 160,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: HrOffboardingStrings.description,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              SizedBox(
                width: width,
                child: TextField(
                  key: ValueKey('settlementAmount-$index'),
                  controller: line.amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: HrOffboardingStrings.amount,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              if (_lines.length > 1)
                IconButton(
                  key: ValueKey('removeSettlementItem-$index'),
                  tooltip: HrOffboardingStrings.removeItem,
                  onPressed: () {
                    final removed = _lines.removeAt(index);
                    setState(() {});
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      removed.dispose();
                    });
                  },
                  icon: const AppIcon(AppIcons.cancel01, size: 17),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FinalizeData {
  const _FinalizeData(this.date, this.settlementNote);
  final DateTime date;
  final String settlementNote;
}

class _FinalizeDialog extends StatefulWidget {
  const _FinalizeDialog({required this.item});
  final HrOffboardingCase item;
  @override
  State<_FinalizeDialog> createState() => _FinalizeDialogState();
}

class _FinalizeDialogState extends State<_FinalizeDialog> {
  DateTime? _date;
  late final TextEditingController _note = TextEditingController(
    text: widget.item.settlementNote,
  );
  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(HrOffboardingStrings.finalize),
    content: SizedBox(
      width: AppDimensions.dialogPickerWidth,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DateField(
            label: HrOffboardingStrings.terminatedOn,
            value: _date,
            onChanged: (value) => setState(() => _date = value),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(HrOffboardingStrings.settlementInstruction),
            ),
          ),
          TextField(
            controller: _note,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: HrOffboardingStrings.finalSettlement,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(HrOffboardingStrings.cancel),
      ),
      FilledButton(
        onPressed: _date == null || _note.text.trim().isEmpty
            ? null
            : () => Navigator.pop(
                context,
                _FinalizeData(_date!, _note.text.trim()),
              ),
        child: Text(HrOffboardingStrings.finalize),
      ),
    ],
  );
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(_date(value) ?? '—'),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null)
          IconButton(
            tooltip: HrOffboardingStrings.cancel,
            onPressed: () => onChanged(null),
            icon: const AppIcon(AppIcons.cancel01, size: 16),
          ),
        IconButton(
          tooltip: label,
          icon: const AppIcon(AppIcons.calendar01, size: 18),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: value ?? DateTime.now(),
              firstDate: DateTime(1950),
              lastDate: DateTime(2100),
            );
            if (picked != null) onChanged(picked);
          },
        ),
      ],
    ),
  );
}

Future<String?> _noteDialog(BuildContext context, String title) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: adminDialogFormContent(
        child: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(labelText: HrOffboardingStrings.note),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(HrOffboardingStrings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text.trim()),
          child: Text(HrOffboardingStrings.confirm),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

String? _date(DateTime? value) => value == null
    ? null
    : '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showAppToast(SnackBar(content: Text(message)));
}
