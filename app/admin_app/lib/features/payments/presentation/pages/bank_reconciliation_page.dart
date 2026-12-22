import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/models/admin_branch.dart';
import 'package:admin_app/core/services/excel_report_saver.dart';
import 'package:admin_app/features/branches/data/repositories/admin_branch_repository.dart';
import 'package:admin_app/features/payments/data/bank_statement_parser.dart';
import 'package:admin_app/features/payments/data/repositories/bank_reconciliation_repository.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/features/payments/data/settlement_csv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

String _bankText(String en, String ar) => AppLocale.instance.isArabic ? ar : en;

class BankReconciliationPage extends StatefulWidget {
  const BankReconciliationPage({super.key, this.repository});
  final BankReconciliationRepository? repository;

  @override
  State<BankReconciliationPage> createState() => _BankReconciliationPageState();
}

class _BankReconciliationPageState extends State<BankReconciliationPage> {
  late final BankReconciliationRepository _repository =
      widget.repository ?? BankReconciliationRepository();
  final _accountKey = TextEditingController();
  final _reportScroll = ScrollController();
  BankStatementPreview? _preview;
  List<AdminBranch> _branches = const [];
  Map<String, dynamic> _report = const {};
  DateTimeRange? _dateRange;
  String? _branchId;
  String _defaultCurrency = 'SAR';
  bool _busy = false;
  bool _actionBusy = false;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadBranches();
    _loadReport();
  }

  @override
  void dispose() {
    _accountKey.dispose();
    _reportScroll.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    try {
      final branches = await AdminBranchRepository().loadBranches();
      if (mounted) setState(() => _branches = branches);
    } catch (_) {
      // Branch filtering remains optional when the branch directory is unavailable.
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await _repository.loadReport(
        from: _dateRange?.start,
        toExclusive: _dateRange == null
            ? null
            : DateTime(
                _dateRange!.end.year,
                _dateRange!.end.month,
                _dateRange!.end.day + 1,
              ),
        branchId: _branchId,
      );
      if (mounted) setState(() => _report = data);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _bankText(
            'Could not load bank reconciliation. Check your global reconciliation permission.',
            'تعذر تحميل المطابقة البنكية. تحقق من صلاحية المطابقة العامة.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFile() async {
    if (_busy) return;
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: _bankText('Choose a bank statement', 'اختر كشفًا بنكيًا'),
        // ignore: deprecated_member_use
        type: FileType.custom,
        // ignore: deprecated_member_use
        allowedExtensions: const ['csv', 'xlsx'],
      );
      if (file == null) return;
      final decoded = BankStatementPreview.decode(
        fileName: file.name,
        bytes: await file.readAsBytes(),
        defaultCurrency: _defaultCurrency,
      );
      if (mounted) {
        setState(() {
          _preview = decoded;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    }
  }

  void _remap(String field, int? value) {
    final current = _preview;
    if (current == null) return;
    final old = current.mapping;
    final mapping = switch (field) {
      'date' => old.copyWith(date: value, clearDate: value == null),
      'reference' => old.copyWith(
        reference: value,
        clearReference: value == null,
      ),
      'description' => old.copyWith(
        description: value,
        clearDescription: value == null,
      ),
      'amount' => old.copyWith(amount: value, clearAmount: value == null),
      'credit' => old.copyWith(credit: value, clearCredit: value == null),
      'debit' => old.copyWith(debit: value, clearDebit: value == null),
      'currency' => old.copyWith(currency: value, clearCurrency: value == null),
      _ => old.copyWith(balance: value, clearBalance: value == null),
    };
    setState(() => _preview = current.remap(mapping, _defaultCurrency));
  }

  Future<void> _import() async {
    final preview = _preview;
    final account = _accountKey.text.trim();
    if (_busy || preview == null || !preview.canImport || account.length < 2) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _repository.importStatement(
        accountKey: account,
        fileName: preview.fileName,
        sha256: preview.sha256,
        rows: preview.rows
            .map((row) => row.toRpcJson())
            .toList(growable: false),
      );
      if (!mounted) return;
      final duplicateFile = result['duplicate_file'] == true;
      ScaffoldMessenger.of(context).showAppToast(
        SnackBar(
          content: Text(
            duplicateFile
                ? _bankText(
                    'This exact statement file was already imported.',
                    'سبق استيراد ملف الكشف نفسه.',
                  )
                : _bankText(
                    'Imported ${result['rows']} rows; ${result['duplicate_rows']} duplicate rows were flagged.',
                    'تم استيراد ${result['rows']} صفًا ووُسم ${result['duplicate_rows']} صف مكرر.',
                  ),
          ),
        ),
      );
      await _loadReport();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _bankText(
            'Import was rejected. Recheck the statement preview and permissions.',
            'رُفض الاستيراد. راجع معاينة الكشف والصلاحيات.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: _dateRange ?? DateTimeRange(start: now, end: now),
    );
    if (range == null || !mounted) return;
    setState(() => _dateRange = range);
    await _loadReport();
  }

  Future<void> _export(bool csv) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final rows = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (var page = 0; page < 100; page++) {
        final data = await _repository.loadReport(
          from: _dateRange?.start,
          toExclusive: _dateRange == null
              ? null
              : DateTime(
                  _dateRange!.end.year,
                  _dateRange!.end.month,
                  _dateRange!.end.day + 1,
                ),
          branchId: _branchId,
          limit: 500,
          offset: page * 500,
        );
        if (!mounted) return;
        final batch = data['rows'];
        if (batch is! List) throw StateError('Invalid bank export page');
        for (final row in batch.whereType<Map>()) {
          final value = Map<String, dynamic>.from(row);
          final id = value['id']?.toString() ?? '';
          if (id.isEmpty || !seen.add(id)) {
            throw StateError('Bank report changed during export');
          }
          rows.add(value);
        }
        if (batch.length < 500) break;
        if (page == 99) throw StateError('Narrow the export date range');
      }
      final table = <List<String>>[
        [
          'bank_line_id',
          'transaction_at',
          'bank_account',
          'bank_reference',
          'description',
          'currency',
          'bank_amount_minor',
          'approved_match_minor',
          'pending_review_minor',
          'remaining_minor',
          'reconciliation_status',
          'provider_settlements_not_bank_confirmation',
        ],
        for (final row in rows)
          [
            for (final key in [
              'id',
              'transaction_at',
              'bank_account_key',
              'reference',
              'description',
              'currency_code',
              'amount_minor',
              'approved_minor',
              'pending_minor',
              'remaining_minor',
              'reconciliation_status',
            ])
              row[key]?.toString() ?? '',
            (row['provider_allocations'] is List
                ? (row['provider_allocations'] as List)
                      .map(
                        (x) => x is Map
                            ? '${x['settlement_id']}:${x['allocated_minor']}'
                            : '',
                      )
                      .join(';')
                : ''),
          ],
      ];
      if (csv) {
        await SettlementCsv.save(
          table,
          _bankText('Bank reconciliation', 'مطابقة البنك'),
        );
      } else {
        await ExcelReportSaver.save(
          rows: table,
          dialogTitle: _bankText('Bank reconciliation', 'مطابقة البنك'),
          baseName: 'bank-reconciliation',
          sheetName: 'Bank Reconciliation',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = _bankText(
            'Export failed; refresh and narrow the date range.',
            'تعذر التصدير؛ حدّث التقرير وقلّص الفترة.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _propose(Map<String, dynamic> line) async {
    if (_actionBusy) return;
    final id = line['id']?.toString() ?? '';
    if (id.isEmpty) return;
    final candidates = await _repository.loadCandidates(id);
    if (!mounted) return;
    if (candidates.isEmpty) {
      _snack(
        _bankText(
          'No eligible provider settlements were found.',
          'لا توجد تسويات مزود مؤهلة للمطابقة.',
        ),
      );
      return;
    }
    final selected = <String>{};
    final amounts = <String, TextEditingController>{
      for (final candidate in candidates)
        candidate['settlement_id'].toString(): TextEditingController(),
    };
    final reason = TextEditingController();
    try {
      final allocations = await showDialog<List<Map<String, Object?>>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(
              _bankText('Propose settlement match', 'اقتراح مطابقة تسوية'),
            ),
            content: SizedBox(
              width: AppDimensions.dialogSheetWidth,
              height: 500,
              child: Column(
                children: [
                  Text(
                    _bankText(
                      'Bank deposit: ${formatMoyasarMinor((line['amount_minor'] as num).toInt(), line['currency_code'].toString())} ${line['currency_code']}. Provider settlement rows are not independent bank confirmation.',
                      'الإيداع البنكي: ${formatMoyasarMinor((line['amount_minor'] as num).toInt(), line['currency_code'].toString())} ${line['currency_code']}. سجلات تسوية المزود ليست تأكيدًا بنكيًا مستقلًا.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final candidate in candidates)
                          CheckboxListTile(
                            value: selected.contains(
                              candidate['settlement_id'],
                            ),
                            onChanged: (checked) => setDialogState(() {
                              final settlementId = candidate['settlement_id']
                                  .toString();
                              if (checked == true) {
                                selected.add(settlementId);
                              } else {
                                selected.remove(settlementId);
                              }
                            }),
                            title: Text(
                              '${candidate['provider_created_at']} · ${formatMoyasarMinor((candidate['amount_minor'] as num).toInt(), candidate['currency_code'].toString())} ${candidate['currency_code']}',
                            ),
                            subtitle: Text(
                              _bankText(
                                'Provider settlement · fee ${formatMoyasarMinor((candidate['fee_minor'] as num).toInt(), candidate['currency_code'].toString())} · VAT ${formatMoyasarMinor((candidate['tax_minor'] as num).toInt(), candidate['currency_code'].toString())} · available ${formatMoyasarMinor((candidate['available_minor'] as num).toInt(), candidate['currency_code'].toString())}',
                                'تسوية المزود · الرسوم ${formatMoyasarMinor((candidate['fee_minor'] as num).toInt(), candidate['currency_code'].toString())} · الضريبة ${formatMoyasarMinor((candidate['tax_minor'] as num).toInt(), candidate['currency_code'].toString())} · المتاح ${formatMoyasarMinor((candidate['available_minor'] as num).toInt(), candidate['currency_code'].toString())}',
                              ),
                            ),
                            secondary: SizedBox(
                              width: 135,
                              child: TextField(
                                controller:
                                    amounts[candidate['settlement_id']
                                        .toString()],
                                enabled: selected.contains(
                                  candidate['settlement_id'],
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: false,
                                    ),
                                decoration: InputDecoration(
                                  labelText: _bankText('Amount', 'المبلغ'),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  TextField(
                    controller: reason,
                    maxLength: 500,
                    decoration: InputDecoration(
                      labelText: _bankText(
                        'Reason (required)',
                        'السبب (إلزامي)',
                      ),
                    ),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_bankText('Cancel', 'إلغاء')),
              ),
              FilledButton(
                onPressed: selected.isEmpty || reason.text.trim().length < 10
                    ? null
                    : () {
                        final currency = line['currency_code'].toString();
                        try {
                          final values = <Map<String, Object?>>[];
                          for (final settlementId in selected) {
                            values.add({
                              'settlement_id': settlementId,
                              'allocated_minor': parseMinorUnits(
                                amounts[settlementId]!.text,
                                currency,
                              ),
                            });
                          }
                          Navigator.pop(dialogContext, values);
                        } on FormatException {
                          _snack(
                            _bankText(
                              'Enter valid amounts in the statement currency.',
                              'أدخل مبالغ صحيحة بعملة الكشف.',
                            ),
                          );
                        }
                      },
                child: Text(_bankText('Send for approval', 'إرسال للاعتماد')),
              ),
            ],
          ),
        ),
      );
      if (allocations == null || !mounted) return;
      if (_actionBusy) return;
      final reasonText = reason.text.trim();
      setState(() => _actionBusy = true);
      await _repository.proposeMatch(
        bankLineId: id,
        expectedVersion: (line['version'] as num).toInt(),
        allocations: allocations,
        reason: reasonText,
      );
      _snack(
        _bankText(
          'Match proposal sent for approval.',
          'أُرسل اقتراح المطابقة للاعتماد.',
        ),
      );
      await _loadReport();
    } catch (_) {
      _snack(
        _bankText(
          'The proposal is stale or exceeds a settlement/deposit balance. Reload and review it.',
          'الاقتراح قديم أو يتجاوز رصيد التسوية/الإيداع. حدّث البيانات وراجعها.',
        ),
      );
    } finally {
      reason.dispose();
      for (final controller in amounts.values) {
        controller.dispose();
      }
      if (mounted && _actionBusy) setState(() => _actionBusy = false);
    }
  }

  Future<void> _reviewMatch(String matchId, bool approve) async {
    if (_actionBusy) return;
    final reason = await _reasonDialog(
      _bankText(
        approve ? 'Approve bank match' : 'Reject bank match',
        approve ? 'اعتماد المطابقة' : 'رفض المطابقة',
      ),
    );
    if (reason == null) return;
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await _repository.reviewMatch(
        matchId: matchId,
        approve: approve,
        reason: reason,
      );
      _snack(_bankText('Review recorded.', 'تم تسجيل المراجعة.'));
      await _loadReport();
    } catch (_) {
      _snack(
        _bankText(
          'Only a different authorized reviewer may approve this proposal.',
          'يجب أن يعتمد الاقتراح مراجع مخول مختلف عن مقدمه.',
        ),
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _markDiscrepancy(Map<String, dynamic> row) async {
    if (_actionBusy) return;
    final reason = await _reasonDialog(
      _bankText('Flag bank discrepancy', 'تسجيل اختلاف بنكي'),
    );
    if (reason == null) return;
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await _repository.markDiscrepancy(
        bankLineId: row['id'].toString(),
        expectedVersion: (row['version'] as num).toInt(),
        reason: reason,
      );
      await _loadReport();
    } catch (_) {
      _snack(
        _bankText(
          'The bank row changed or is not eligible.',
          'تغير صف البنك أو لم يعد مؤهلًا.',
        ),
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<String?> _reasonDialog(String title) async {
    final controller = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: adminDialogFormContent(
            child: StatefulBuilder(
              builder: (context, setDialogState) => TextField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: _bankText(
                    'Reason (10–500 characters)',
                    'السبب (10 إلى 500 حرف)',
                  ),
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_bankText('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: controller.text.trim().length < 10
                  ? null
                  : () => Navigator.pop(context, controller.text.trim()),
              child: Text(_bankText('Confirm', 'تأكيد')),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _showAudit(String bankLineId) async {
    try {
      final rows = await _repository.loadAudit(bankLineId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            _bankText(
              'Immutable reconciliation history',
              'سجل المطابقة غير القابل للتعديل',
            ),
          ),
          content: SizedBox(
            width: 650,
            height: 420,
            child: rows.isEmpty
                ? Center(
                    child: Text(
                      _bankText('No audit entries.', 'لا توجد أحداث مسجلة.'),
                    ),
                  )
                : ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      return ListTile(
                        title: Text('${row['action']}'),
                        subtitle: Text(
                          '${row['reason']} · ${row['actor_name'] ?? row['actor_id']} · ${row['recorded_at']}',
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_bankText('Close', 'إغلاق')),
            ),
          ],
        ),
      );
    } catch (_) {
      _snack(
        _bankText(
          'Could not load reconciliation history.',
          'تعذر تحميل سجل المطابقة.',
        ),
      );
    }
  }

  void _snack(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(value)));
    }
  }

  String _friendlyError(Object error) {
    if (error is FormatException) {
      return switch (error.message) {
        'statement_file_too_large' => _bankText(
          'Files are limited to 10 MB.',
          'حجم الملف الأقصى 10 ميغابايت.',
        ),
        'statement_file_type' => _bankText(
          'Choose a CSV or XLSX file.',
          'اختر ملف CSV أو XLSX.',
        ),
        'statement_row_count' => _bankText(
          'A statement must contain 1–5,000 data rows.',
          'يجب أن يحتوي الكشف من صف إلى 5000 صف بيانات.',
        ),
        _ => _bankText(
          'The statement could not be parsed. Review its headers and rows.',
          'تعذر تحليل الكشف. راجع العناوين والصفوف.',
        ),
      };
    }
    return _bankText(
      'Could not read this statement file.',
      'تعذرت قراءة ملف الكشف.',
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_bankText('Bank reconciliation', 'مطابقة كشوف البنك')),
        bottom: TabBar(
          tabs: [
            Tab(text: _bankText('Import statement', 'استيراد كشف')),
            Tab(text: _bankText('Reconciliation', 'المطابقة')),
          ],
        ),
      ),
      body: TabBarView(children: [_buildImport(), _buildReport()]),
    ),
  );

  Widget _buildImport() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text(
        _bankText(
          'Upload a bank statement as independent evidence. Moyasar settlement records are provider records and are never treated as bank deposits.',
          'ارفع كشف البنك بوصفه دليلًا مستقلًا. سجلات تسوية مويسر بيانات مزود ولا تُعرض كإيداعات بنكية.',
        ),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 300,
            child: TextField(
              controller: _accountKey,
              maxLength: 100,
              decoration: InputDecoration(
                labelText: _bankText(
                  'Bank account label (no account number)',
                  'اسم الحساب البنكي (دون رقم الحساب)',
                ),
              ),
            ),
          ),
          DropdownButton<String>(
            value: _defaultCurrency,
            items: const ['SAR', 'AED', 'BHD', 'KWD', 'OMR', 'USD', 'EUR']
                .map((code) => DropdownMenuItem(value: code, child: Text(code)))
                .toList(),
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _defaultCurrency = value;
                if (_preview != null) {
                  _preview = _preview!.remap(_preview!.mapping, value);
                }
              });
            },
          ),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _pickFile,
            icon: const Icon(Icons.upload_file),
            label: Text(
              _preview?.fileName ??
                  _bankText('Choose CSV / XLSX', 'اختر CSV / XLSX'),
            ),
          ),
        ],
      ),
      if (_preview case final preview?) ...[
        const SizedBox(height: 8),
        Text(
          _bankText(
            '${preview.rows.length} rows · ${preview.invalidCount} invalid · ${preview.duplicateCount} duplicate · SHA-256 ${preview.sha256}',
            '${preview.rows.length} صف · ${preview.invalidCount} غير صالح · ${preview.duplicateCount} مكرر · بصمة SHA-256 ${preview.sha256}',
          ),
        ),
        const SizedBox(height: 8),
        _buildMapping(preview),
        const SizedBox(height: 8),
        for (final row in preview.rows.take(100))
          Card(
            child: ListTile(
              leading: Icon(
                row.duplicate
                    ? Icons.copy_all_outlined
                    : row.valid
                    ? Icons.receipt_outlined
                    : Icons.error_outline,
                color: row.valid ? null : Theme.of(context).colorScheme.error,
              ),
              title: Text(
                '${row.rowNumber} · ${row.transactionAt?.toLocal() ?? _bankText('Invalid date', 'تاريخ غير صالح')} · ${row.amountMinor == null ? '—' : formatMoyasarMinor(row.amountMinor!, row.currency)} ${row.currency}',
              ),
              subtitle: Text(
                [
                  if (row.reference != null) row.reference!,
                  if (row.description != null) row.description!,
                  if (row.duplicate)
                    _bankText(
                      'Duplicate row; retained as ineligible evidence.',
                      'صف مكرر وسيُحفظ كدليل غير مؤهل.',
                    ),
                  ...row.errors,
                ].join(' · '),
              ),
            ),
          ),
        if (preview.rows.length > 100)
          Text(
            _bankText(
              'Preview limited to the first 100 rows; all rows will be validated before import.',
              'المعاينة لأول 100 صف؛ ستُفحص جميع الصفوف قبل الاستيراد.',
            ),
          ),
        FilledButton.icon(
          onPressed:
              _busy || !preview.canImport || _accountKey.text.trim().length < 2
              ? null
              : _import,
          icon: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_alt),
          label: Text(
            _bankText('Import validated statement', 'استيراد الكشف بعد التحقق'),
          ),
        ),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
    ],
  );

  Widget _buildMapping(BankStatementPreview preview) {
    final mapping = preview.mapping;
    final compact = MediaQuery.sizeOf(context).width < 680;
    Widget choice(String field, String label, int? selected) => SizedBox(
      width: compact ? double.infinity : 220,
      child: DropdownButtonFormField<int?>(
        initialValue: selected,
        decoration: InputDecoration(labelText: label),
        items: [
          DropdownMenuItem<int?>(
            value: null,
            child: Text(_bankText('Not mapped', 'غير محدد')),
          ),
          for (var i = 0; i < preview.headers.length; i++)
            DropdownMenuItem<int?>(
              value: i,
              child: Text(preview.headers[i], overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) => _remap(field, value),
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            choice(
              'date',
              _bankText('Transaction date', 'تاريخ العملية'),
              mapping.date,
            ),
            choice(
              'reference',
              _bankText('Reference', 'المرجع'),
              mapping.reference,
            ),
            choice(
              'description',
              _bankText('Description', 'الوصف'),
              mapping.description,
            ),
            choice(
              'amount',
              _bankText('Signed amount', 'المبلغ بإشارة'),
              mapping.amount,
            ),
            choice(
              'credit',
              _bankText('Credit / deposit', 'دائن / إيداع'),
              mapping.credit,
            ),
            choice(
              'debit',
              _bankText('Debit / withdrawal', 'مدين / سحب'),
              mapping.debit,
            ),
            choice(
              'currency',
              _bankText('Currency', 'العملة'),
              mapping.currency,
            ),
            choice(
              'balance',
              _bankText('Running balance', 'الرصيد الجاري'),
              mapping.balance,
            ),
            SizedBox(
              width: compact ? double.infinity : 220,
              child: DropdownButtonFormField<BankDateOrder>(
                initialValue: mapping.dateOrder,
                decoration: InputDecoration(
                  labelText: _bankText('Date order', 'ترتيب التاريخ'),
                ),
                items: [
                  DropdownMenuItem(
                    value: BankDateOrder.automatic,
                    child: Text(
                      _bankText('ISO / unambiguous', 'ISO / غير ملتبس'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: BankDateOrder.dayFirst,
                    child: Text(
                      _bankText('Day / month / year', 'يوم / شهر / سنة'),
                    ),
                  ),
                  DropdownMenuItem(
                    value: BankDateOrder.monthFirst,
                    child: Text(
                      _bankText('Month / day / year', 'شهر / يوم / سنة'),
                    ),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(
                      () => _preview = preview.remap(
                        mapping.copyWith(dateOrder: value),
                        _defaultCurrency,
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReport() {
    final rows = (_report['rows'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final summaries = (_report['summary_by_currency'] as List? ?? const [])
        .whereType<Map>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _chooseDates,
                icon: const Icon(Icons.date_range),
                label: Text(
                  _dateRange == null
                      ? _bankText('All dates', 'كل التواريخ')
                      : '${_dateRange!.start.toIso8601String().split('T').first} – ${_dateRange!.end.toIso8601String().split('T').first}',
                ),
              ),
              if (_dateRange != null)
                IconButton(
                  onPressed: () {
                    setState(() => _dateRange = null);
                    _loadReport();
                  },
                  icon: const Icon(Icons.clear),
                  tooltip: _bankText('Clear dates', 'مسح التاريخ'),
                ),
              DropdownButton<String?>(
                value: _branchId,
                hint: Text(_bankText('All branches', 'كل الفروع')),
                items: [
                  DropdownMenuItem<String?>(
                    value: null,
                    child: Text(_bankText('All branches', 'كل الفروع')),
                  ),
                  for (final branch in _branches)
                    DropdownMenuItem<String?>(
                      value: branch.id,
                      child: Text(
                        '${branch.code} · ${branch.nameFor(AppLocale.instance.language)}',
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _branchId = value);
                  _loadReport();
                },
              ),
              OutlinedButton(
                onPressed: _exporting ? null : () => _export(true),
                child: const Text('CSV'),
              ),
              OutlinedButton.icon(
                onPressed: _exporting ? null : () => _export(false),
                icon: const Icon(Icons.download),
                label: const Text('XLSX'),
              ),
              IconButton(
                onPressed: _loadReport,
                icon: const Icon(Icons.refresh),
                tooltip: _bankText('Refresh', 'تحديث'),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (summaries.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final summary in summaries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Chip(
                      label: Text(
                        '${summary['currency_code']}: ${_bankText('bank', 'البنك')} ${formatMoyasarMinor((summary['bank_amount_minor'] as num).toInt(), summary['currency_code'].toString())} · ${_bankText('matched', 'مطابق')} ${formatMoyasarMinor((summary['approved_minor'] as num).toInt(), summary['currency_code'].toString())} · ${_bankText('unmatched', 'غير مطابق')} ${formatMoyasarMinor((summary['remaining_minor'] as num).toInt(), summary['currency_code'].toString())}',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: _busy
              ? const Center(child: CircularProgressIndicator())
              : rows.isEmpty
              ? Center(
                  child: Text(
                    _bankText(
                      'No bank statement rows in this date and branch filter.',
                      'لا توجد صفوف كشوف ضمن هذا التاريخ والفرع.',
                    ),
                  ),
                )
              : ListView.separated(
                  controller: _reportScroll,
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) => _buildBankLine(rows[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildBankLine(Map<String, dynamic> row) {
    final currency = row['currency_code'].toString();
    final amount = (row['amount_minor'] as num).toInt();
    final approved = (row['approved_minor'] as num?)?.toInt() ?? 0;
    final pending = (row['pending_minor'] as num?)?.toInt() ?? 0;
    final allocations = (row['provider_allocations'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final groups = <String, Map<String, dynamic>>{};
    for (final allocation in allocations) {
      final id = allocation['match_id'].toString();
      final group = groups.putIfAbsent(
        id,
        () => {...allocation, 'allocated_minor': 0},
      );
      group['allocated_minor'] =
          (group['allocated_minor'] as int) +
          (allocation['allocated_minor'] as num).toInt();
    }
    final currentUser = Supabase.instance.client.auth.currentUser?.id;
    final canPropose =
        ![
          'duplicate',
          'matched',
          'pending_review',
        ].contains(row['reconciliation_status']) &&
        amount > 0;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                label: Text(
                  _statusLabel(row['reconciliation_status'].toString()),
                ),
              ),
              Text('${row['transaction_at']} · ${row['bank_account_key']}'),
              Text(
                '${formatMoyasarMinor(amount, currency)} $currency',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (row['reference'] != null)
                Text(
                  '${_bankText('Reference', 'المرجع')}: ${row['reference']}',
                ),
              if (row['balance_minor'] != null)
                Text(
                  '${_bankText('Balance', 'الرصيد')}: ${formatMoyasarMinor((row['balance_minor'] as num).toInt(), currency)} $currency',
                ),
              Text(
                '${_bankText('Matched', 'مطابق')}: ${formatMoyasarMinor(approved, currency)} · ${_bankText('Pending', 'معلق')}: ${formatMoyasarMinor(pending, currency)} · ${_bankText('Remaining', 'متبقي')}: ${formatMoyasarMinor(amount - approved, currency)}',
              ),
              IconButton(
                onPressed: () => _showAudit(row['id'].toString()),
                icon: const Icon(Icons.history),
                tooltip: _bankText('Audit history', 'سجل التدقيق'),
              ),
              if (canPropose)
                OutlinedButton.icon(
                  onPressed: _actionBusy ? null : () => _propose(row),
                  icon: const Icon(Icons.compare_arrows),
                  label: Text(_bankText('Match', 'مطابقة')),
                ),
              if (![
                    'duplicate',
                    'matched',
                    'pending_review',
                    'discrepancy',
                  ].contains(row['reconciliation_status']) &&
                  (amount < 0 || approved < amount))
                TextButton(
                  onPressed: _actionBusy ? null : () => _markDiscrepancy(row),
                  child: Text(_bankText('Flag discrepancy', 'تسجيل اختلاف')),
                ),
            ],
          ),
          if (row['description'] != null) Text(row['description'].toString()),
          for (final match in groups.values)
            Card(
              child: ListTile(
                leading: const Icon(Icons.account_balance_outlined),
                title: Text(
                  '${_bankText('Provider settlement (not independent bank confirmation)', 'تسوية المزود (ليست تأكيدًا بنكيًا مستقلًا)')} · ${formatMoyasarMinor((match['allocated_minor'] as int), currency)} $currency',
                ),
                subtitle: Text(
                  '${match['provider_created_at']} · ${_bankText('provider fee', 'رسوم المزود')} ${formatMoyasarMinor((match['provider_fee_minor'] as num).toInt(), currency)} · VAT ${formatMoyasarMinor((match['provider_tax_minor'] as num).toInt(), currency)} · ${_bankText('match', 'المطابقة')} ${match['match_status']}',
                ),
                trailing:
                    match['match_status'] == 'pending_approval' &&
                        match['match_created_by'] != currentUser
                    ? Wrap(
                        children: [
                          IconButton(
                            onPressed: _actionBusy
                                ? null
                                : () => _reviewMatch(
                                    match['match_id'].toString(),
                                    false,
                                  ),
                            icon: const Icon(Icons.close),
                            tooltip: _bankText('Reject', 'رفض'),
                          ),
                          IconButton(
                            onPressed: _actionBusy
                                ? null
                                : () => _reviewMatch(
                                    match['match_id'].toString(),
                                    true,
                                  ),
                            icon: const Icon(Icons.check),
                            tooltip: _bankText('Approve', 'اعتماد'),
                          ),
                        ],
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }

  String _statusLabel(String value) => switch (value) {
    'matched' => _bankText('Matched', 'مطابق'),
    'partial' => _bankText('Partial', 'جزئي'),
    'pending_review' => _bankText('Awaiting approval', 'بانتظار الاعتماد'),
    'discrepancy' => _bankText('Discrepancy', 'اختلاف'),
    'duplicate' => _bankText('Duplicate', 'مكرر'),
    _ => _bankText('Unmatched', 'غير مطابق'),
  };
}
