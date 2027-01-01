import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

import '../domain/hr_schedule.dart';

class HrRecurringScheduleDraft {
  const HrRecurringScheduleDraft({
    required this.templateId,
    required this.staffIds,
    required this.branchId,
    required this.from,
    required this.to,
    required this.status,
    required this.note,
    required this.applyRamadanLimit,
    required this.ramadanWorkHourStandard,
  });

  final String templateId;
  final List<String> staffIds;
  final String branchId;
  final DateTime from;
  final DateTime to;
  final String status;
  final String note;
  final bool applyRamadanLimit;
  final String ramadanWorkHourStandard;
}

Future<HrRecurringScheduleDraft?> showHrRecurringScheduleDialog({
  required BuildContext context,
  required List<HrScheduleBranch> branches,
  required List<HrScheduleEmployee> employees,
  required List<HrShiftTemplate> templates,
  required String? initialBranchId,
  required DateTime initialFrom,
  required DateTime initialTo,
}) => showDialog<HrRecurringScheduleDraft>(
  context: context,
  builder: (context) => _HrRecurringScheduleDialog(
    branches: branches,
    employees: employees,
    templates: templates,
    initialBranchId: initialBranchId,
    initialFrom: initialFrom,
    initialTo: initialTo,
  ),
);

class _HrRecurringScheduleDialog extends StatefulWidget {
  const _HrRecurringScheduleDialog({
    required this.branches,
    required this.employees,
    required this.templates,
    required this.initialBranchId,
    required this.initialFrom,
    required this.initialTo,
  });

  final List<HrScheduleBranch> branches;
  final List<HrScheduleEmployee> employees;
  final List<HrShiftTemplate> templates;
  final String? initialBranchId;
  final DateTime initialFrom;
  final DateTime initialTo;

  @override
  State<_HrRecurringScheduleDialog> createState() =>
      _HrRecurringScheduleDialogState();
}

class _HrRecurringScheduleDialogState
    extends State<_HrRecurringScheduleDialog> {
  final _searchController = TextEditingController();
  final _noteController = TextEditingController();
  final Set<String> _staffIds = <String>{};
  late DateTime _from;
  late DateTime _to;
  String? _branchId;
  String? _templateId;
  String _status = 'draft';
  bool _applyRamadanLimit = false;
  String _ramadanWorkHourStandard = 'daily';
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    _from = DateUtils.dateOnly(widget.initialFrom);
    _to = DateUtils.dateOnly(widget.initialTo);
    final firstPatternBranchId = widget.templates
        .map((template) => template.branchId)
        .whereType<String>()
        .firstOrNull;
    _branchId =
        widget.initialBranchId ??
        firstPatternBranchId ??
        (widget.branches.isEmpty ? null : widget.branches.first.id);
    _templateId = _templatesForBranch
        .where((template) => template.id.isNotEmpty)
        .firstOrNull
        ?.id;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  List<HrShiftTemplate> get _templatesForBranch => widget.templates
      .where(
        (template) =>
            template.branchId == null || template.branchId == _branchId,
      )
      .toList(growable: false);

  HrShiftTemplate? get _selectedTemplate => _templatesForBranch
      .where((template) => template.id == _templateId)
      .firstOrNull;

  List<HrScheduleEmployee> get _filteredEmployees {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return widget.employees;
    return widget.employees
        .where((employee) => employee.name.toLowerCase().contains(query))
        .toList(growable: false);
  }

  int get _plannedShiftCount {
    final template = _selectedTemplate;
    if (template == null) return 0;
    var matchingDays = 0;
    for (
      var day = _from;
      !day.isAfter(_to);
      day = day.add(const Duration(days: 1))
    ) {
      if (template.weekdays.contains(day.weekday)) matchingDays++;
    }
    return matchingDays * _staffIds.length;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEmployees;
    final template = _selectedTemplate;
    final templateChoices = _templatesForBranch;
    return AlertDialog(
      title: Text(S.hrAssignSchedulePatternTitle),
      content: SizedBox(
        width: MediaQuery.sizeOf(context).width < 900
            ? MediaQuery.sizeOf(context).width - 80
            : 680,
        height: (MediaQuery.sizeOf(context).height - 260).clamp(220.0, 600.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                S.hrAssignPatternHelp,
                style: TextStyle(
                  color: adminBodyColor(Theme.of(context)),
                  fontSize: AppFontSizes.size12,
                  height: AppTextHeights.line1_5,
                ),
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
                      child: Text(_branchLabel(branch)),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _branchId = value;
                  _templateId = _templatesForBranch.firstOrNull?.id;
                }),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                S.hrScheduleBranchHelp,
                style: TextStyle(
                  color: adminMutedColor(Theme.of(context)),
                  fontSize: AppFontSizes.size11,
                  height: AppTextHeights.line1_5,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (templateChoices.isEmpty)
                _InfoPanel(message: S.hrNoSchedulePatternsForBranch)
              else
                DropdownButtonFormField<String>(
                  initialValue:
                      templateChoices.any((item) => item.id == _templateId)
                      ? _templateId
                      : templateChoices.first.id,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: S.hrSchedulePattern),
                  items: [
                    for (final item in templateChoices)
                      DropdownMenuItem(value: item.id, child: Text(item.name)),
                  ],
                  onChanged: (value) => setState(() => _templateId = value),
                ),
              if (template != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: adminTintedSurfaceColor(Theme.of(context)),
                    border: Border.all(
                      color: adminCardBorderColor(Theme.of(context)),
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TemplateAssignmentDetail(
                          label: S.hrPatternShiftTime,
                          value:
                              '${_time(template.startMinute)} – ${_time(template.endMinute)}',
                          forceLtr: true,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _TemplateAssignmentDetail(
                          label: S.hrBreakDuration,
                          value: S.hrMinutesValue(template.breakMinutes),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  S.hrScheduleBreakPlanAutoHelp,
                  style: TextStyle(
                    color: adminMutedColor(Theme.of(context)),
                    fontSize: AppFontSizes.size11,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                S.hrScheduleEmployees,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: S.searchStaffHint,
                  prefixIcon: const AppIcon(AppIcons.search01, size: 18),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const AppIcon(AppIcons.cancel01, size: 16),
                        ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      S.hrScheduleSelectedEmployees(_staffIds.length),
                    ),
                  ),
                  TextButton(
                    onPressed: filtered.isEmpty
                        ? null
                        : () => setState(() {
                            if (filtered.every(
                              (employee) => _staffIds.contains(employee.id),
                            )) {
                              _staffIds.removeAll(
                                filtered.map((employee) => employee.id),
                              );
                            } else {
                              for (final employee in filtered) {
                                if (_staffIds.length < 50) {
                                  _staffIds.add(employee.id);
                                }
                              }
                            }
                          }),
                    child: Text(S.hrScheduleSelectVisible),
                  ),
                ],
              ),
              Container(
                constraints: const BoxConstraints(maxHeight: 190),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: adminCardBorderColor(Theme.of(context)),
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: filtered.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Text(S.hrScheduleNoEmployees),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final employee = filtered[index];
                          final selected = _staffIds.contains(employee.id);
                          return CheckboxListTile(
                            dense: true,
                            value: selected,
                            title: Text(employee.name),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (value) => setState(() {
                              if (value == true && _staffIds.length < 50) {
                                _staffIds.add(employee.id);
                              } else {
                                _staffIds.remove(employee.id);
                              }
                            }),
                          );
                        },
                      ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                S.hrEffectivePeriod,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                S.hrEffectivePeriodHelp,
                style: TextStyle(
                  color: adminMutedColor(Theme.of(context)),
                  fontSize: AppFontSizes.size10_5,
                  height: AppTextHeights.line1_5,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: _DateButton(
                      label: S.hrEffectiveFrom,
                      value: _from,
                      onPressed: () => _pickDate(start: true),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _DateButton(
                      label: S.hrEffectiveTo,
                      value: _to,
                      onPressed: () => _pickDate(start: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String>(
                initialValue: _status,
                isExpanded: true,
                decoration: InputDecoration(labelText: S.status),
                items: [
                  DropdownMenuItem(
                    value: 'draft',
                    child: Text(S.hrScheduleDraft),
                  ),
                  DropdownMenuItem(
                    value: 'published',
                    child: Text(S.hrSchedulePublished),
                  ),
                ],
                onChanged: (value) =>
                    setState(() => _status = value ?? 'draft'),
              ),
              const SizedBox(height: AppSpacing.sm),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: _applyRamadanLimit,
                title: Text(S.hrApplyRamadanLimit),
                subtitle: Text(S.hrApplyRamadanLimitHelp),
                onChanged: (value) =>
                    setState(() => _applyRamadanLimit = value ?? false),
              ),
              if (_applyRamadanLimit)
                DropdownButtonFormField<String>(
                  initialValue: _ramadanWorkHourStandard,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: S.hrScheduleStandard),
                  items: [
                    DropdownMenuItem(
                      value: 'daily',
                      child: Text(S.hrRamadanDailyStandard),
                    ),
                    DropdownMenuItem(
                      value: 'weekly',
                      child: Text(S.hrRamadanWeeklyStandard),
                    ),
                  ],
                  onChanged: (value) => setState(
                    () => _ramadanWorkHourStandard = value ?? 'daily',
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _noteController,
                maxLength: 500,
                decoration: InputDecoration(labelText: S.hrScheduleNote),
              ),
              _InfoPanel(
                message: template == null
                    ? S.hrNoSchedulePatternsForBranch
                    : '${S.hrSchedulePatternDays(_weekdaySummary(template.weekdays))}\n${S.hrSchedulePlannedCount(_plannedShiftCount)}',
              ),
              if (_validationMessage != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _validationMessage!,
                  style: TextStyle(
                    color: AppColor.trendNegative,
                    fontSize: AppFontSizes.size10_5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(S.cancel),
        ),
        FilledButton.icon(
          onPressed: templateChoices.isEmpty ? null : _submit,
          icon: const AppIcon(AppIcons.calendar01, size: 16),
          label: Text(S.hrAssignSchedulePattern),
        ),
      ],
    );
  }

  String _branchLabel(HrScheduleBranch branch) => AppLocale.instance.isArabic
      ? (branch.nameAr.isEmpty ? branch.nameEn : branch.nameAr)
      : (branch.nameEn.isEmpty ? branch.nameAr : branch.nameEn);

  String _weekdaySummary(List<int> weekdays) {
    final ordered = [...weekdays]..sort((a, b) => (a % 7).compareTo(b % 7));
    final labels = <String>[for (final day in ordered) _weekdayLabel(day)];
    return labels.join('، ');
  }

  String _weekdayLabel(int weekday) => switch (weekday) {
    DateTime.monday => S.hrWeekdayMonday,
    DateTime.tuesday => S.hrWeekdayTuesday,
    DateTime.wednesday => S.hrWeekdayWednesday,
    DateTime.thursday => S.hrWeekdayThursday,
    DateTime.friday => S.hrWeekdayFriday,
    DateTime.saturday => S.hrWeekdaySaturday,
    _ => S.hrWeekdaySunday,
  };

  String _time(int minute) =>
      '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

  Future<void> _pickDate({required bool start}) async {
    final value = await showDatePicker(
      context: context,
      initialDate: start ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (start) {
        _from = DateUtils.dateOnly(value);
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = DateUtils.dateOnly(value);
        if (_to.isBefore(_from)) _from = _to;
      }
      _validationMessage = null;
    });
  }

  void _submit() {
    final template = _selectedTemplate;
    if (_branchId == null || _staffIds.isEmpty || template == null) {
      setState(() => _validationMessage = S.hrScheduleRequiredSelections);
      return;
    }
    final shiftMinutes = template.endMinute > template.startMinute
        ? template.endMinute - template.startMinute
        : template.endMinute + 1440 - template.startMinute;
    final workMinutes = shiftMinutes - template.breakMinutes;
    final requiredBreakMinutes =
        (((workMinutes + 299) ~/ 300) - 1).clamp(0, 2) * 30;
    if (shiftMinutes > 720 || template.breakMinutes < requiredBreakMinutes) {
      setState(() => _validationMessage = S.hrScheduleBreakRule);
      return;
    }
    if (_to.isBefore(_from) || _to.difference(_from).inDays > 62) {
      setState(() => _validationMessage = S.hrScheduleInvalidRange);
      return;
    }
    if (_plannedShiftCount == 0 || _plannedShiftCount > 500) {
      setState(() => _validationMessage = S.hrScheduleBatchLimit);
      return;
    }
    Navigator.of(context).pop(
      HrRecurringScheduleDraft(
        templateId: template.id,
        staffIds: _staffIds.toList(growable: false),
        branchId: _branchId!,
        from: _from,
        to: _to,
        status: _status,
        note: _noteController.text.trim(),
        applyRamadanLimit: _applyRamadanLimit,
        ramadanWorkHourStandard: _ramadanWorkHourStandard,
      ),
    );
  }
}

class _TemplateAssignmentDetail extends StatelessWidget {
  const _TemplateAssignmentDetail({
    required this.label,
    required this.value,
    this.forceLtr = false,
  });

  final String label;
  final String value;
  final bool forceLtr;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: adminMutedColor(Theme.of(context)),
          fontSize: AppFontSizes.size10_5,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        localizeDigits(value),
        textDirection: forceLtr ? TextDirection.ltr : null,
        style: TextStyle(
          color: adminBodyColor(Theme.of(context)),
          fontSize: AppFontSizes.size12,
          fontWeight: AppFontWeights.medium,
        ),
      ),
    ],
  );
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onPressed,
  });

  final String label;
  final DateTime value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      alignment: AlignmentDirectional.centerStart,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: AppFontSizes.size10)),
        Text(
          localizeDigits(
            MaterialLocalizations.of(context).formatMediumDate(value),
          ),
        ),
      ],
    ),
  );
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      color: adminTintedSurfaceColor(Theme.of(context)),
      border: Border.all(color: adminCardBorderColor(Theme.of(context))),
      borderRadius: BorderRadius.circular(AppRadius.md),
    ),
    child: Text(
      message,
      style: TextStyle(
        color: adminHeadingColor(Theme.of(context)),
        fontSize: AppFontSizes.size12,
        height: AppTextHeights.line1_5,
      ),
    ),
  );
}
