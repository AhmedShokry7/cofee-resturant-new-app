import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/locale/app_strings.dart';
import '../../../../shared/widgets/admin_dialog_chrome.dart';
import '../domain/hr_schedule.dart';

class HrOvertimeAssignmentDraft {
  const HrOvertimeAssignmentDraft({
    required this.staffId,
    required this.branchId,
    required this.workDate,
    required this.hours,
    required this.reason,
  });

  final String staffId;
  final String branchId;
  final DateTime workDate;
  final double hours;
  final String reason;
}

class HrOvertimeAssignmentDialog extends StatefulWidget {
  const HrOvertimeAssignmentDialog({
    super.key,
    required this.employees,
    required this.branches,
    required this.initialBranchId,
  });

  final List<HrScheduleEmployee> employees;
  final List<HrScheduleBranch> branches;
  final String? initialBranchId;

  @override
  State<HrOvertimeAssignmentDialog> createState() =>
      _HrOvertimeAssignmentDialogState();
}

class _HrOvertimeAssignmentDialogState
    extends State<HrOvertimeAssignmentDialog> {
  final _formKey = GlobalKey<FormState>();
  final _hours = TextEditingController();
  final _reason = TextEditingController();
  String? _staffId;
  String? _branchId;
  DateTime _workDate = DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _branchId =
        widget.branches.any((branch) => branch.id == widget.initialBranchId)
        ? widget.initialBranchId
        : widget.branches.length == 1
        ? widget.branches.single.id
        : null;
  }

  @override
  void dispose() {
    _hours.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrOvertimeAssignmentTitle),
    content: adminDialogFormContent(
      width: AppDimensions.dialogFormWidth,
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(S.hrOvertimeAssignmentHelp),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _staffId,
                isExpanded: true,
                decoration: InputDecoration(labelText: S.hrEmployeeName),
                items: [
                  for (final employee in widget.employees)
                    DropdownMenuItem(
                      value: employee.id,
                      child: Text(
                        employee.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                validator: (value) =>
                    value == null ? S.hrEmployeeRequired : null,
                onChanged: (value) => setState(() => _staffId = value),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: _branchId,
                isExpanded: true,
                decoration: InputDecoration(labelText: S.hrBranch),
                items: [
                  for (final branch in widget.branches)
                    DropdownMenuItem(
                      value: branch.id,
                      child: Text(
                        branch.nameEn.trim().isNotEmpty
                            ? branch.nameEn
                            : branch.nameAr,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                validator: (value) => value == null ? S.requiredField : null,
                onChanged: (value) => setState(() => _branchId = value),
              ),
              const SizedBox(height: AppSpacing.md),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: S.hrSelfOvertimeAssignmentDate,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(_dateLabel(_workDate))),
                    TextButton(
                      onPressed: _chooseDate,
                      child: Text(S.hrFromDate),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _hours,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: S.hrOvertimeAssignmentHours,
                ),
                validator: (value) {
                  final hours = double.tryParse(value?.trim() ?? '');
                  if (hours == null || hours <= 0 || hours > 24) {
                    return S.invalidNumber;
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _reason,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: S.hrOvertimeAssignmentReason,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? S.requiredField
                    : null,
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(S.cancel),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(S.hrOvertimeAssignmentAction),
      ),
    ],
  );

  Future<void> _chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _workDate,
      firstDate: DateUtils.dateOnly(DateTime.now()),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => _workDate = date);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      HrOvertimeAssignmentDraft(
        staffId: _staffId!,
        branchId: _branchId!,
        workDate: _workDate,
        hours: double.parse(_hours.text.trim()),
        reason: _reason.text.trim(),
      ),
    );
  }

  String _dateLabel(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
