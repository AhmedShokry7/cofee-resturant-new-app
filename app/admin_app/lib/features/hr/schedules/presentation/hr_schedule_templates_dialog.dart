import 'package:admin_app/core/feedback/admin_toastification.dart';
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

class HrShiftTemplateDraft {
  const HrShiftTemplateDraft({
    this.id,
    required this.name,
    required this.branchId,
    required this.weekdays,
    required this.startTime,
    required this.endTime,
    required this.breakMinutes,
  });

  final String? id;
  final String name;
  final String branchId;
  final List<int> weekdays;
  final DateTime startTime;
  final DateTime endTime;
  final int breakMinutes;
}

typedef HrSaveShiftTemplate = Future<List<HrShiftTemplate>?> Function(
  HrShiftTemplateDraft draft,
);
typedef HrArchiveShiftTemplate = Future<List<HrShiftTemplate>?> Function(
  String id,
);

Future<void> showHrScheduleTemplatesDialog({
  required BuildContext context,
  required List<HrScheduleBranch> branches,
  required List<HrShiftTemplate> templates,
  required HrSaveShiftTemplate onSave,
  required HrArchiveShiftTemplate onArchive,
}) => showDialog<void>(
  context: context,
  builder: (context) => _HrScheduleTemplatesDialog(
    branches: branches,
    templates: templates,
    onSave: onSave,
    onArchive: onArchive,
  ),
);

class _HrScheduleTemplatesDialog extends StatefulWidget {
  const _HrScheduleTemplatesDialog({
    required this.branches,
    required this.templates,
    required this.onSave,
    required this.onArchive,
  });

  final List<HrScheduleBranch> branches;
  final List<HrShiftTemplate> templates;
  final HrSaveShiftTemplate onSave;
  final HrArchiveShiftTemplate onArchive;

  @override
  State<_HrScheduleTemplatesDialog> createState() =>
      _HrScheduleTemplatesDialogState();
}

class _HrScheduleTemplatesDialogState
    extends State<_HrScheduleTemplatesDialog> {
  late List<HrShiftTemplate> _templates;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _templates = [...widget.templates];
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(S.hrSchedulePatterns),
    content: SizedBox(
      width: 620,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.hrSchedulePatternsHelp,
              style: TextStyle(
                color: adminBodyColor(Theme.of(context)),
                fontSize: AppFontSizes.size12,
                height: AppTextHeights.line1_5,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _edit(),
                icon: const AppIcon(AppIcons.add01, size: 16),
                label: Text(S.hrCreateSchedulePattern),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              fit: FlexFit.loose,
              child: _templates.isEmpty
                  ? SizedBox(
                      height: 88,
                      child: Center(child: Text(S.hrNoSchedulePatterns)),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _templates.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) =>
                            _templateCard(_templates[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: Text(S.close),
      ),
    ],
  );

  Widget _templateCard(HrShiftTemplate template) {
    final branch = widget.branches
        .where((item) => item.id == template.branchId)
        .firstOrNull;
    final branchLabel = branch == null
        ? S.hrAllBranches
        : AppLocale.instance.isArabic
        ? (branch.nameAr.isEmpty ? branch.nameEn : branch.nameAr)
        : (branch.nameEn.isEmpty ? branch.nameAr : branch.nameEn);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: adminTintedSurfaceColor(Theme.of(context)),
        border: Border.all(color: adminCardBorderColor(Theme.of(context))),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColor.adminAccentSurface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const AppIcon(
              AppIcons.clock01,
              size: 19,
              color: AppColor.primaryColor,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  template.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: adminHeadingColor(Theme.of(context)),
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _TemplateDetail(
                      label: S.hrPatternShiftTime,
                      value:
                          '${_time(template.startMinute)} – ${_time(template.endMinute)}',
                      forceLtr: true,
                    ),
                    _TemplateDetail(
                      label: S.hrBreakDuration,
                      value: S.hrMinutesValue(template.breakMinutes),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${S.hrBranch}: $branchLabel',
                  style: TextStyle(
                    color: adminBodyColor(Theme.of(context)),
                    fontSize: AppFontSizes.size12,
                  ),
                ),
                Text(
                  '${S.hrScheduleWeekdays}: ${_weekdaySummary(template.weekdays)}',
                  style: TextStyle(
                    color: adminBodyColor(Theme.of(context)),
                    fontSize: AppFontSizes.size12,
                    height: AppTextHeights.line1_5,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: S.edit,
            onPressed: _busy ? null : () => _edit(template),
            icon: const AppIcon(AppIcons.edit01, size: 17),
          ),
          IconButton(
            tooltip: S.archive,
            onPressed: _busy ? null : () => _archive(template),
            icon: const AppIcon(AppIcons.archive, size: 17),
          ),
        ],
      ),
    );
  }

  Future<void> _edit([HrShiftTemplate? template]) async {
    final draft = await showDialog<HrShiftTemplateDraft>(
      context: context,
      builder: (context) => _HrShiftTemplateEditorDialog(
        branches: widget.branches,
        template: template,
      ),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    final updated = await widget.onSave(draft);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) _templates = updated;
    });
    if (updated == null) _showError();
  }

  Future<void> _archive(HrShiftTemplate template) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(S.hrArchiveSchedulePattern),
        content: Text(S.hrArchiveSchedulePatternConfirm(template.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(S.archive),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final updated = await widget.onArchive(template.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (updated != null) _templates = updated;
    });
    if (updated == null) _showError();
  }

  void _showError() {
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.hrScheduleTemplateSaveFailed)));
  }

  String _weekdaySummary(List<int> weekdays) {
    final ordered = [...weekdays]..sort((a, b) => (a % 7).compareTo(b % 7));
    return [for (final day in ordered) _weekdayLabel(day)].join('، ');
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
}

class _TemplateDetail extends StatelessWidget {
  const _TemplateDetail({
    required this.label,
    required this.value,
    this.forceLtr = false,
  });

  final String label;
  final String value;
  final bool forceLtr;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 118),
    child: Column(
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
            color: adminHeadingColor(Theme.of(context)),
            fontSize: AppFontSizes.size12_5,
            fontWeight: AppFontWeights.medium,
          ),
        ),
      ],
    ),
  );
}

class _HrShiftTemplateEditorDialog extends StatefulWidget {
  const _HrShiftTemplateEditorDialog({required this.branches, this.template});

  final List<HrScheduleBranch> branches;
  final HrShiftTemplate? template;

  @override
  State<_HrShiftTemplateEditorDialog> createState() =>
      _HrShiftTemplateEditorDialogState();
}

class _HrShiftTemplateEditorDialogState
    extends State<_HrShiftTemplateEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _breakController;
  final Set<int> _weekdays = <int>{};
  late DateTime _start;
  late DateTime _end;
  String? _branchId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final template = widget.template;
    _nameController = TextEditingController(text: template?.name ?? '');
    _breakController = TextEditingController(
      text: '${template?.breakMinutes ?? 0}',
    );
    _branchId =
        template?.branchId ??
        (widget.branches.isEmpty ? null : widget.branches.first.id);
    _weekdays.addAll(template?.weekdays ?? const [7, 1, 2, 3, 4]);
    _start = _fromMinute(template?.startMinute ?? 8 * 60);
    _end = _fromMinute(template?.endMinute ?? 16 * 60);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _breakController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.template == null
          ? S.hrCreateSchedulePattern
          : S.hrEditSchedulePattern,
    ),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              maxLength: 80,
              decoration: InputDecoration(labelText: S.hrSchedulePatternName),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _branchId,
              isExpanded: true,
              decoration: InputDecoration(labelText: S.hrBranch),
              items: [
                for (final branch in widget.branches)
                  DropdownMenuItem(
                    value: branch.id,
                    child: Text(
                      AppLocale.instance.isArabic
                          ? (branch.nameAr.isEmpty
                                ? branch.nameEn
                                : branch.nameAr)
                          : (branch.nameEn.isEmpty
                                ? branch.nameAr
                                : branch.nameEn),
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _branchId = value),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(S.hrScheduleWeekdays),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (var weekday = 1; weekday <= 7; weekday++)
                  FilterChip(
                    label: Text(_weekdayLabel(weekday)),
                    selected: _weekdays.contains(weekday),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _weekdays.add(weekday);
                      } else {
                        _weekdays.remove(weekday);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _TimeButton(
                    label: S.hrShiftStart,
                    value: _start,
                    onPressed: () => _pickTime(start: true),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _TimeButton(
                    label: S.hrShiftEnd,
                    value: _end,
                    onPressed: () => _pickTime(start: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _breakController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: S.hrBreakMinutes),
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
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: const TextStyle(color: AppColor.trendNegative),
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
        onPressed: _submit,
        icon: const AppIcon(AppIcons.checkmarkCircle01, size: 16),
        label: Text(S.save),
      ),
    ],
  );

  DateTime _fromMinute(int minute) =>
      DateTime(2000, 1, 1, minute ~/ 60, minute % 60);

  String _weekdayLabel(int weekday) => switch (weekday) {
    DateTime.monday => S.hrWeekdayMonday,
    DateTime.tuesday => S.hrWeekdayTuesday,
    DateTime.wednesday => S.hrWeekdayWednesday,
    DateTime.thursday => S.hrWeekdayThursday,
    DateTime.friday => S.hrWeekdayFriday,
    DateTime.saturday => S.hrWeekdaySaturday,
    _ => S.hrWeekdaySunday,
  };

  Future<void> _pickTime({required bool start}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start ? _start : _end),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (start) {
        _start = DateTime(2000, 1, 1, value.hour, value.minute);
      } else {
        _end = DateTime(2000, 1, 1, value.hour, value.minute);
      }
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    final breakMinutes = int.tryParse(_breakController.text);
    final duration = _end.isAfter(_start)
        ? _end.difference(_start).inMinutes
        : _end.add(const Duration(days: 1)).difference(_start).inMinutes;
    if (name.isEmpty || _branchId == null || _weekdays.isEmpty) {
      setState(() => _error = S.hrScheduleTemplateRequired);
      return;
    }
    if (_start.hour == _end.hour && _start.minute == _end.minute) {
      setState(() => _error = S.hrScheduleInvalidTimes);
      return;
    }
    if (breakMinutes == null ||
        breakMinutes < 0 ||
        breakMinutes > 240 ||
        breakMinutes >= duration ||
        duration == 0) {
      setState(() => _error = S.hrBreakInvalid);
      return;
    }
    final workMinutes = duration - breakMinutes;
    final requiredBreak = (workMinutes / 300).ceil().clamp(1, 3) - 1;
    if (duration > 720 || breakMinutes < requiredBreak * 30) {
      setState(() => _error = S.hrScheduleBreakRule);
      return;
    }
    Navigator.of(context).pop(
      HrShiftTemplateDraft(
        id: widget.template?.id,
        name: name,
        branchId: _branchId!,
        weekdays: _weekdays.toList(growable: false),
        startTime: _start,
        endTime: _end,
        breakMinutes: breakMinutes,
      ),
    );
  }
}

class _TimeButton extends StatelessWidget {
  const _TimeButton({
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
            MaterialLocalizations.of(context)
                .formatTimeOfDay(TimeOfDay.fromDateTime(value)),
          ),
        ),
      ],
    ),
  );
}
