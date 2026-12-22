import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/locale/app_locale.dart';
import '../../../core/theme/app_icons.dart';
import '../../../shared/widgets/admin_inline_error.dart';
import '../../../shared/widgets/admin_state_view.dart';
import '../../../shared/widgets/app_icon.dart';
import 'hr_employee_case.dart';
import 'hr_employee_cases_cubit.dart';

class HrEmployeeCasesPanel extends StatefulWidget {
  const HrEmployeeCasesPanel({
    super.key,
    required this.staffId,
    required this.canWrite,
    this.cubit,
  });

  final String staffId;
  final bool canWrite;
  final HrEmployeeCasesCubit? cubit;

  @override
  State<HrEmployeeCasesPanel> createState() => _HrEmployeeCasesPanelState();
}

class _HrEmployeeCasesPanelState extends State<HrEmployeeCasesPanel> {
  late final HrEmployeeCasesCubit _cubit;
  late final bool _ownsCubit;
  final _title = TextEditingController();
  final _details = TextEditingController();
  final _source = TextEditingController();
  String _type = 'performance';
  DateTime _recordedOn = DateTime.now();

  bool get _ar => AppLocale.instance.isArabic;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? HrEmployeeCasesCubit();
    _cubit.load(widget.staffId);
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    _title.dispose();
    _details.dispose();
    _source.dispose();
    super.dispose();
  }

  String _text(String en, String ar) => _ar ? ar : en;

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _cubit,
    child: BlocBuilder<HrEmployeeCasesCubit, HrEmployeeCasesState>(
      builder: (context, state) {
        if (state.status == HrEmployeeCasesStatus.loading &&
            state.records.isEmpty) {
          return const AdminLoadingView();
        }
        if (state.status == HrEmployeeCasesStatus.failure &&
            state.records.isEmpty) {
          return AdminFailureView(
            message:
                state.errorMessage ??
                _text('Could not load records.', 'تعذر تحميل السجلات.'),
            onRetry: () => _cubit.load(widget.staffId),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              _text(
                'Performance and employee relations',
                'الأداء والعلاقات الوظيفية',
              ),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _text(
                'Record factual reviews with a company source when applicable. Another authorized user must close each record.',
                'سجّل الوقائع ومراجعات الأداء، وأضف مرجع الشركة عند الحاجة. يجب أن يغلق كل سجل مستخدم مخوّل آخر.',
              ),
            ),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              AdminInlineError(message: state.errorMessage!),
            ],
            if (widget.canWrite) ...[
              const SizedBox(height: AppSpacing.md),
              _createForm(state),
            ],
            const Divider(height: AppSpacing.xxl),
            if (state.records.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Text(
                  _text(
                    'No performance or employee-relations records.',
                    'لا توجد سجلات أداء أو علاقات وظيفية.',
                  ),
                  textAlign: TextAlign.center,
                ),
              )
            else
              ...state.records.map((record) => _recordCard(record, state)),
          ],
        );
      },
    ),
  );

  Widget _createForm(HrEmployeeCasesState state) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _text('Add a record', 'إضافة سجل'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 620;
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
                      key: const ValueKey('hrEmployeeCaseType'),
                      initialValue: _type,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _text('Record type', 'نوع السجل'),
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 'performance',
                          child: Text(_text('Performance', 'الأداء')),
                        ),
                        DropdownMenuItem(
                          value: 'disciplinary',
                          child: Text(
                            _text('Employee relations', 'علاقات وظيفية'),
                          ),
                        ),
                      ],
                      onChanged: state.saving
                          ? null
                          : (value) {
                              if (value != null) setState(() => _type = value);
                            },
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: OutlinedButton.icon(
                      key: const ValueKey('hrEmployeeCaseDate'),
                      onPressed: state.saving ? null : _chooseDate,
                      icon: const AppIcon(AppIcons.calendar03, size: 17),
                      label: Text(
                        '${_text('Recorded on', 'تاريخ التسجيل')}: ${_date(_recordedOn)}',
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const ValueKey('hrEmployeeCaseTitle'),
            controller: _title,
            enabled: !state.saving,
            maxLength: 160,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _text('Title', 'العنوان'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const ValueKey('hrEmployeeCaseDetails'),
            controller: _details,
            enabled: !state.saving,
            minLines: 2,
            maxLines: 5,
            maxLength: 4000,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _text('Factual details', 'تفاصيل ووقائع'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const ValueKey('hrEmployeeCaseSource'),
            controller: _source,
            enabled: !state.saving,
            maxLength: 500,
            decoration: InputDecoration(
              labelText: _text(
                'Company source or reference (optional)',
                'مرجع الشركة (اختياري)',
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              key: const ValueKey('hrEmployeeCaseCreate'),
              onPressed:
                  state.saving ||
                      _title.text.trim().isEmpty ||
                      _details.text.trim().isEmpty
                  ? null
                  : _create,
              icon: state.saving
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const AppIcon(AppIcons.add01, size: 17),
              label: Text(_text('Save record', 'حفظ السجل')),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _recordCard(HrEmployeeCaseRecord record, HrEmployeeCasesState state) {
    final canResolve =
        widget.canWrite &&
        record.status == 'open' &&
        record.createdBy != state.requestedBy;
    final waitingForAnother =
        widget.canWrite &&
        record.status == 'open' &&
        record.createdBy == state.requestedBy;
    return Card(
      key: ValueKey('hrEmployeeCase-${record.id}'),
      margin: const EdgeInsets.only(top: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  record.recordType == 'performance'
                      ? _text('Performance', 'الأداء')
                      : _text('Employee relations', 'علاقات وظيفية'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Chip(label: Text(_status(record.status))),
                Text(_date(record.recordedOn)),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(record.title, style: Theme.of(context).textTheme.titleSmall),
            Text(record.details),
            if (record.sourceReference.isNotEmpty)
              Text('${_text('Source', 'المرجع')}: ${record.sourceReference}'),
            Text(
              '${_text('Prepared by', 'أعده')}: ${record.createdByName ?? record.createdBy ?? _text('Unknown', 'غير معروف')}',
            ),
            if (record.status != 'open') ...[
              const Divider(height: AppSpacing.lg),
              Text('${_text('Outcome', 'النتيجة')}: ${record.resolutionNote}'),
              Text(
                '${_text('Closed by', 'أغلقه')}: ${record.closedByName ?? record.closedBy ?? _text('Unknown', 'غير معروف')}',
              ),
            ],
            if (waitingForAnother)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  _text(
                    'A different authorized user must close this record.',
                    'يجب أن يغلق السجل مستخدم مخوّل آخر.',
                  ),
                ),
              ),
            if (canResolve)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: ValueKey('hrEmployeeCaseResolve-${record.id}'),
                  onPressed: state.saving ? null : () => _resolve(record),
                  icon: const AppIcon(AppIcons.checkmarkCircle01, size: 17),
                  label: Text(_text('Review and close', 'مراجعة وإغلاق')),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _create() async {
    final saved = await _cubit.create(
      staffId: widget.staffId,
      recordType: _type,
      recordedOn: _recordedOn,
      title: _title.text,
      details: _details.text,
      sourceReference: _source.text,
    );
    if (!mounted || !saved) return;
    _title.clear();
    _details.clear();
    _source.clear();
    setState(() {});
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _recordedOn,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (picked != null && mounted) setState(() => _recordedOn = picked);
  }

  Future<void> _resolve(HrEmployeeCaseRecord record) async {
    final decision = await showDialog<({String outcome, String note})>(
      context: context,
      builder: (_) => const _EmployeeCaseResolutionDialog(),
    );
    if (decision == null || !mounted) return;
    await _cubit.resolve(
      staffId: widget.staffId,
      recordId: record.id,
      outcome: decision.outcome,
      resolutionNote: decision.note,
    );
  }

  String _status(String value) => switch (value) {
    'open' => _text('Open', 'مفتوح'),
    'resolved' => _text('Resolved', 'تمت المعالجة'),
    'dismissed' => _text('Dismissed', 'مغلق دون إجراء'),
    _ => value,
  };

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class _EmployeeCaseResolutionDialog extends StatefulWidget {
  const _EmployeeCaseResolutionDialog();

  @override
  State<_EmployeeCaseResolutionDialog> createState() =>
      _EmployeeCaseResolutionDialogState();
}

class _EmployeeCaseResolutionDialogState
    extends State<_EmployeeCaseResolutionDialog> {
  final _note = TextEditingController();
  String _outcome = 'resolved';
  bool get _ar => AppLocale.instance.isArabic;

  String _text(String en, String ar) => _ar ? ar : en;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_text('Review employee record', 'مراجعة سجل الموظف')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _outcome,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: _text('Outcome', 'النتيجة'),
            border: const OutlineInputBorder(),
          ),
          items: [
            DropdownMenuItem(
              value: 'resolved',
              child: Text(_text('Resolved', 'تمت المعالجة')),
            ),
            DropdownMenuItem(
              value: 'dismissed',
              child: Text(_text('Dismissed', 'أُغلق دون إجراء')),
            ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _outcome = value);
          },
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: const ValueKey('hrEmployeeCaseResolutionNote'),
          controller: _note,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          maxLength: 2000,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: _text(
              'Resolution note (required)',
              'ملاحظة الإغلاق (مطلوبة)',
            ),
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(_text('Cancel', 'إلغاء')),
      ),
      FilledButton(
        key: const ValueKey('hrEmployeeCaseConfirmResolution'),
        onPressed: _note.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, (
                outcome: _outcome,
                note: _note.text.trim(),
              )),
        child: Text(_text('Save outcome', 'حفظ النتيجة')),
      ),
    ],
  );
}
