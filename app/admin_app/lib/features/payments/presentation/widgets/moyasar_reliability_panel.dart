import 'package:admin_app/core/feedback/admin_toastification.dart';

import 'payment_report_page.dart';
import 'refund_review_panel.dart';

import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/services/excel_report_saver.dart';
import 'package:admin_app/features/payments/data/settlement_csv.dart';
import 'package:admin_app/features/payments/data/models/moyasar_control_status.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_dialog_chrome.dart';

enum MoyasarControlSection {
  overview,
  methods,
  merchant,
  operations,
  settings,
  audit,
}

enum MoyasarReliabilitySubpage { recovery, settlements, unsettled }

class MoyasarReliabilityPanel extends StatefulWidget {
  const MoyasarReliabilityPanel({
    super.key,
    this.repository,
    this.initialControlSection,
    this.initialSubpage,
  });

  final MoyasarReliabilityRepository? repository;
  final MoyasarControlSection? initialControlSection;
  final MoyasarReliabilitySubpage? initialSubpage;

  @override
  State<MoyasarReliabilityPanel> createState() =>
      _MoyasarReliabilityPanelState();
}

class _MoyasarReliabilityPanelState extends State<MoyasarReliabilityPanel> {
  late Future<List<MoyasarReliabilityItem>> _items;
  late Future<List<MoyasarSettlementRow>> _settlements;
  late Future<List<MoyasarUnsettledPayment>> _unsettled;
  late Future<MoyasarControlStatus> _controlStatus;
  String? _kind;
  bool _showSettlements = false;
  bool _showUnsettled = false;
  bool _showControl = false;
  late MoyasarControlSection _controlSection;
  bool _exporting = false;
  bool _controlMutationBusy = false;
  String? _busyPaymentId;
  DateTimeRange? _settlementDateRange;
  String? _settlementBranchId;
  final Set<String> _settlementBranchIds = <String>{};
  final Map<String, MoyasarSettlementRow> _settlementBranchExamples = {};

  @override
  void initState() {
    super.initState();
    _controlSection =
        widget.initialControlSection ?? MoyasarControlSection.overview;
    _showControl = widget.initialControlSection != null;
    _showSettlements =
        widget.initialSubpage == MoyasarReliabilitySubpage.settlements;
    _showUnsettled =
        widget.initialSubpage == MoyasarReliabilitySubpage.unsettled;
    _load();
  }

  @override
  void didUpdateWidget(covariant MoyasarReliabilityPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialControlSection != widget.initialControlSection ||
        oldWidget.initialSubpage != widget.initialSubpage ||
        oldWidget.repository != widget.repository) {
      _controlSection =
          widget.initialControlSection ?? MoyasarControlSection.overview;
      _showControl = widget.initialControlSection != null;
      _showSettlements =
          widget.initialSubpage == MoyasarReliabilitySubpage.settlements;
      _showUnsettled =
          widget.initialSubpage == MoyasarReliabilitySubpage.unsettled;
      _kind = null;
      _load();
    }
  }

  void _load() {
    if (_showControl) {
      _controlStatus = (widget.repository ?? MoyasarReliabilityRepository())
          .loadControlStatus();
      return;
    }
    if (_showUnsettled) {
      _unsettled = (widget.repository ?? MoyasarReliabilityRepository())
          .loadUnsettled();
      return;
    }
    if (!_showSettlements) {
      _items = (widget.repository ?? MoyasarReliabilityRepository()).load();
      return;
    }
    _settlements = (widget.repository ?? MoyasarReliabilityRepository())
        .exportSettlements(
          dateFrom: _settlementDateRange?.start,
          dateToExclusive: _settlementDateRange == null
              ? null
              : DateTime(
                  _settlementDateRange!.end.year,
                  _settlementDateRange!.end.month,
                  _settlementDateRange!.end.day + 1,
                ),
          branchId: _settlementBranchId,
        );
    final request = _settlements;
    request.then(
      (rows) {
        if (!mounted || request != _settlements) return;
        final ids = rows
            .map((row) => row.branchId)
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toSet();
        if (ids.difference(_settlementBranchIds).isNotEmpty) {
          setState(() {
            _settlementBranchIds.addAll(ids);
            for (final row in rows) {
              final id = row.branchId;
              if (id != null && id.isNotEmpty) {
                _settlementBranchExamples.putIfAbsent(id, () => row);
              }
            }
          });
        }
      },
      onError: (Object _) {
        // The FutureBuilder displays the error from the original request.
      },
    );
  }

  void _refresh() => setState(_load);

  Future<void> _requestRecheck(String paymentId) async {
    if (_busyPaymentId != null) return;
    setState(() => _busyPaymentId = paymentId);
    try {
      await (widget.repository ?? MoyasarReliabilityRepository())
          .requestRecheck(paymentId);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.moyasarRecheckQueued)));
        _refresh();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.moyasarRecheckFailed)));
      }
    } finally {
      if (mounted) setState(() => _busyPaymentId = null);
    }
  }

  Future<String?> _requestReason(String title) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(title),
          content: adminDialogFormContent(
            child: TextField(
              controller: controller,
              minLines: 2,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(labelText: S.paymentControlReason),
              onChanged: (_) => setDialogState(() {}),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(S.paymentControlCancel),
            ),
            FilledButton(
              onPressed: controller.text.trim().length < 10
                  ? null
                  : () => Navigator.pop(dialogContext, controller.text.trim()),
              child: Text(S.paymentControlConfirm),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _changeSuspension(MoyasarControlStatus status) async {
    if (_controlMutationBusy ||
        !status.canManageSuspension ||
        status.suspended == null) {
      return;
    }
    setState(() => _controlMutationBusy = true);
    try {
      final suspend = status.suspended != true;
      final reason = await _requestReason(S.paymentControlSuspensionConfirm);
      if (reason == null || !mounted) return;
      await (widget.repository ?? MoyasarReliabilityRepository()).setSuspension(
        suspended: suspend,
        expectedSuspended: status.suspended!,
        reason: reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showAppToast(
          SnackBar(
            content: Text(
              suspend ? S.paymentControlSuspended : S.paymentControlActive,
            ),
          ),
        );
        _refresh();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.paymentControlSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _controlMutationBusy = false);
    }
  }

  Future<void> _changeMethod(
    MoyasarControlStatus status,
    MoyasarMethodStatus method,
  ) async {
    if (_controlMutationBusy || !status.canManageMethods) return;
    final enable = !method.databaseEnabled;
    if (enable &&
        (method.online != true ||
            method.serverEnabled != true ||
            method.configurationMismatch ||
            (!const {'card', 'mada'}.contains(method.code) &&
                !method.merchantVerified) ||
            status.credentialsConfigured != true)) {
      return;
    }
    setState(() => _controlMutationBusy = true);
    try {
      final reason = await _requestReason(
        S.paymentControlMethodName(method.code),
      );
      if (reason == null || !mounted) return;
      await (widget.repository ?? MoyasarReliabilityRepository()).setMethod(
        code: method.code,
        enabled: enable,
        expectedEnabled: method.databaseEnabled,
        reason: reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.paymentControlSaved)));
        _refresh();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.paymentControlSaveFailed)));
      }
    } finally {
      if (mounted) setState(() => _controlMutationBusy = false);
    }
  }

  Future<void> _showControlAudit() async {
    final repository = widget.repository ?? MoyasarReliabilityRepository();
    try {
      final rows = await repository.loadControlAudit();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(S.paymentControlAuditTitle),
          content: SizedBox(
            width: AppDimensions.dialogAuditWidth,
            height: 440,
            child: rows.isEmpty
                ? Center(child: Text(S.paymentControlAuditEmpty))
                : ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      final recorded = DateTime.tryParse(
                        '${row['recorded_at'] ?? ''}',
                      );
                      return ListTile(
                        title: Text(_auditAction('${row['action'] ?? ''}')),
                        subtitle: Text(
                          '${row['reason'] ?? ''} · ${S.paymentControlActor}: ${row['actor_name'] ?? S.paymentControlUnknown}',
                        ),
                        trailing: recorded == null
                            ? null
                            : Text(
                                MaterialLocalizations.of(context)
                                    .formatMediumDate(recorded.toLocal()),
                              ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.paymentControlCancel),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.paymentControlLoadFailed)));
      }
    }
  }

  String _auditAction(String value) => switch (value) {
    'suspended' => S.paymentControlSuspended,
    'resumed' => S.paymentControlActive,
    'method_enabled' => S.paymentControlEnable,
    'method_disabled' => S.paymentControlDisable,
    _ => S.paymentControlUnknown,
  };

  Future<void> _export({bool csv = false}) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final rows = await _settlements;
      if (!mounted) return;
      final table = <List<String>>[
        [
          S.moyasarSettlementId,
          S.moyasarPaymentId,
          S.moyasarRecoveryOrder,
          S.moyasarLineType,
          S.currencyCode,
          S.moyasarGross,
          S.moyasarNet,
          S.moyasarFee,
          S.moyasarTax,
          S.moyasarIssues,
          S.moyasarBranchFilter,
          S.moyasarSettlementNet,
          S.moyasarSettlementFees,
          S.moyasarSettlementVat,
          S.moyasarSettlementDate,
          S.moyasarTransactionsCount,
        ],
        for (final row in rows)
          [
            row.settlementId,
            row.paymentId,
            row.orderId ?? '',
            row.lineType,
            row.currency,
            row.amountText(row.paymentAmountMinor),
            row.amountText(row.netAmountMinor),
            row.amountText(row.feeMinor),
            row.amountText(row.taxMinor),
            '${row.openIssues}',
            _branchLabel(row),
            row.settlementNetMinor == null
                ? ''
                : row.settlementAmountText(row.settlementNetMinor!),
            row.settlementFeeMinor == null
                ? ''
                : row.settlementAmountText(row.settlementFeeMinor!),
            row.settlementTaxMinor == null
                ? ''
                : row.settlementAmountText(row.settlementTaxMinor!),
            row.settlementAt?.toIso8601String() ?? '',
            row.settlementCount?.toString() ?? '',
          ],
      ];
      if (csv) {
        await SettlementCsv.save(table, S.moyasarSettlementExport);
      } else {
        await ExcelReportSaver.save(
          dialogTitle: S.moyasarSettlementExport,
          baseName: 'moyasar-settlements',
          sheetName: 'Settlements',
          rows: table,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.paymentsExportFailed)));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _pickSettlementDates() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today.add(const Duration(days: 1)),
      initialDateRange: _settlementDateRange,
    );
    if (!mounted || selected == _settlementDateRange) return;
    setState(() {
      _settlementDateRange = selected;
      _load();
    });
  }

  String _branchLabel(MoyasarSettlementRow row) {
    final candidate = AppLocale.instance.isArabic
        ? row.branchNameAr?.trim()
        : row.branchNameEn?.trim();
    final name = candidate?.isNotEmpty == true
        ? candidate!
        : row.branchCode?.trim().isNotEmpty == true
        ? row.branchCode!.trim()
        : row.branchId?.substring(0, 8) ?? '';
    return row.branchCode?.trim().isNotEmpty == true &&
            name != row.branchCode!.trim()
        ? '$name (${row.branchCode})'
        : name;
  }

  String _branchOptionLabel(String id) {
    final row = _settlementBranchExamples[id];
    return row == null ? id.substring(0, 8) : _branchLabel(row);
  }

  @override
  Widget build(BuildContext context) => AdminDirectoryPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PaymentReportPage(),
                ),
              ),
              child: Text(paymentReportTitle),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const RefundReviewPanel(),
                ),
              ),
              child: Text(refundReviewTitle),
            ),
            ChoiceChip(
              label: Text(S.paymentControlOverview),
              selected: _showControl,
              onSelected: (_) => setState(() {
                _showControl = true;
                _controlSection = MoyasarControlSection.overview;
                _showSettlements = false;
                _showUnsettled = false;
                _load();
              }),
            ),
            ChoiceChip(
              label: Text(S.moyasarRecoveryTitle),
              selected: !_showControl && !_showSettlements && !_showUnsettled,
              onSelected: (_) => setState(() {
                _showControl = false;
                _showSettlements = false;
                _showUnsettled = false;
                _load();
              }),
            ),
            ChoiceChip(
              label: Text(S.moyasarSettlementReport),
              selected: _showSettlements,
              onSelected: (_) => setState(() {
                _showControl = false;
                _showSettlements = true;
                _showUnsettled = false;
                _load();
              }),
            ),
            ChoiceChip(
              label: Text(S.moyasarUnsettled),
              selected: _showUnsettled,
              onSelected: (_) => setState(() {
                _showControl = false;
                _showSettlements = false;
                _showUnsettled = true;
                _load();
              }),
            ),
            TextButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: Text(S.tryAgain),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: _showControl
              ? _buildControlStatus()
              : _showSettlements
              ? _buildSettlements()
              : _showUnsettled
              ? _buildUnsettled()
              : _buildCases(),
        ),
      ],
    ),
  );

  Widget _buildControlStatus() => FutureBuilder<MoyasarControlStatus>(
    future: _controlStatus,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return AdminInlineError(
          message: S.paymentControlLoadFailed,
          onRetry: _refresh,
        );
      }
      return _ControlStatusView(
        status: snapshot.data!,
        section: _controlSection,
        mutationBusy: _controlMutationBusy,
        onSuspensionChanged: () => _changeSuspension(snapshot.data!),
        onMethodChanged: (method) => _changeMethod(snapshot.data!, method),
        onAudit: _showControlAudit,
      );
    },
  );

  Widget _buildCases() => FutureBuilder<List<MoyasarReliabilityItem>>(
    future: _items,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return AdminInlineError(
          message: S.moyasarRecoveryLoadFailed,
          onRetry: _refresh,
        );
      }
      final items = snapshot.data ?? const <MoyasarReliabilityItem>[];
      final kinds = items.map((e) => e.kind).toSet().toList()..sort();
      final visible = _kind == null
          ? items
          : items.where((item) => item.kind == _kind).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(S.moyasarAllCases),
                  selected: _kind == null,
                  onSelected: (_) => setState(() => _kind = null),
                ),
                for (final kind in kinds) ...[
                  const SizedBox(width: AppSpacing.xs),
                  ChoiceChip(
                    label: Text(S.moyasarRecoveryKind(kind)),
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: visible.isEmpty
                ? Center(child: Text(S.moyasarRecoveryEmpty))
                : ListView.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = visible[index];
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.moyasarRecoveryKind(item.kind),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            SelectableText(item.paymentId),
                            Text(
                              '${item.status} · ${item.amount} ${item.currency}',
                            ),
                            if (item.orderId != null)
                              SelectableText(
                                '${S.moyasarRecoveryOrder}: ${item.orderId}',
                              ),
                            TextButton.icon(
                              onPressed: _busyPaymentId == null
                                  ? () => _requestRecheck(item.paymentId)
                                  : null,
                              icon: const Icon(Icons.sync),
                              label: Text(S.moyasarRequestRecheck),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );

  Widget _buildSettlements() => FutureBuilder<List<MoyasarSettlementRow>>(
    future: _settlements,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return AdminInlineError(
          message: S.moyasarRecoveryLoadFailed,
          onRetry: _refresh,
        );
      }
      final rows = snapshot.data ?? const <MoyasarSettlementRow>[];
      final headerRows = <String, MoyasarSettlementRow>{
        for (final row in rows) row.settlementId: row,
      }.values.toList();
      final currencies = headerRows
          .map((row) => row.settlementCurrencyCode)
          .toSet();
      String totalFor(
        String currency,
        int? Function(MoyasarSettlementRow) amount,
      ) {
        final total = headerRows
            .where((row) => row.settlementCurrencyCode == currency)
            .fold<int>(0, (sum, row) => sum + (amount(row) ?? 0));
        return '${formatMoyasarMinor(total, currency)} $currency';
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _pickSettlementDates,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  _settlementDateRange == null
                      ? S.moyasarDateRange
                      : '${MaterialLocalizations.of(context).formatMediumDate(_settlementDateRange!.start)} – '
                            '${MaterialLocalizations.of(context).formatMediumDate(_settlementDateRange!.end)}',
                ),
              ),
              if (_settlementDateRange != null)
                IconButton(
                  tooltip: S.moyasarAllDates,
                  onPressed: () => setState(() {
                    _settlementDateRange = null;
                    _load();
                  }),
                  icon: const Icon(Icons.clear),
                ),
              if (_settlementBranchIds.isNotEmpty)
                DropdownButton<String?>(
                  value: _settlementBranchIds.contains(_settlementBranchId)
                      ? _settlementBranchId
                      : null,
                  hint: Text(S.moyasarAllBranches),
                  onChanged: (value) => setState(() {
                    _settlementBranchId = value;
                    _load();
                  }),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(S.moyasarAllBranches),
                    ),
                    for (final id in _settlementBranchIds.toList()..sort())
                      DropdownMenuItem<String?>(
                        value: id,
                        child: Text(_branchOptionLabel(id)),
                      ),
                  ],
                ),
            ],
          ),
          if (headerRows.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              S.moyasarSettlementTotals,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final currency in currencies)
              if (headerRows.any(
                (row) =>
                    row.settlementCurrencyCode == currency &&
                    (row.settlementNetMinor != null ||
                        row.settlementFeeMinor != null ||
                        row.settlementTaxMinor != null),
              ))
                Text(
                  '$currency · ${S.moyasarSettlementNet}: ${totalFor(currency, (row) => row.settlementNetMinor)} · '
                  '${S.moyasarSettlementFees}: ${totalFor(currency, (row) => row.settlementFeeMinor)} · '
                  '${S.moyasarSettlementVat}: ${totalFor(currency, (row) => row.settlementTaxMinor)}',
                ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              children: [
                TextButton(
                  onPressed: rows.isEmpty || _exporting
                      ? null
                      : () => _export(csv: true),
                  child: const Text('CSV'),
                ),
                TextButton.icon(
                  onPressed: rows.isEmpty || _exporting ? null : _export,
                  icon: const Icon(Icons.download),
                  label: Text(S.moyasarSettlementExport),
                ),
              ],
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? Center(child: Text(S.moyasarSettlementEmpty))
                : ListView.separated(
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final row = rows[index];
                      return Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${row.lineType} · ${row.status}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            SelectableText(
                              '${S.moyasarSettlementId}: ${row.settlementId}',
                            ),
                            if (row.settlementAt != null)
                              Text(
                                '${S.moyasarSettlementDate}: ${MaterialLocalizations.of(context).formatMediumDate(row.settlementAt!.toLocal())}',
                              ),
                            if (row.branchId != null)
                              Text(
                                '${S.moyasarBranchFilter}: ${_branchLabel(row)}',
                              ),
                            SelectableText(
                              '${S.moyasarPaymentId}: ${row.paymentId}',
                            ),
                            if (row.orderId != null)
                              SelectableText(
                                '${S.moyasarRecoveryOrder}: ${row.orderId}',
                              ),
                            Text(
                              '${S.moyasarGross}: ${row.amountText(row.paymentAmountMinor)} ${row.currency} · '
                              '${S.moyasarNet}: ${row.settlementAmountText(row.netAmountMinor)} ${row.settlementCurrencyCode}',
                            ),
                            Text(
                              '${S.moyasarFee}: ${row.amountText(row.feeMinor)} · '
                              '${S.moyasarTax}: ${row.amountText(row.taxMinor)} · '
                              '${S.moyasarIssues}: ${row.openIssues}',
                            ),
                            if (row.openIssueKinds.isNotEmpty)
                              Text(
                                row.openIssueKinds
                                    .map(S.moyasarRecoveryKind)
                                    .join(' · '),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );

  Widget _buildUnsettled() => FutureBuilder<List<MoyasarUnsettledPayment>>(
    future: _unsettled,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return AdminInlineError(
          message: S.moyasarRecoveryLoadFailed,
          onRetry: _refresh,
        );
      }
      final rows = snapshot.data ?? const <MoyasarUnsettledPayment>[];
      if (rows.isEmpty) return Center(child: Text(S.moyasarUnsettledEmpty));
      return ListView.separated(
        itemCount: rows.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final row = rows[index];
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText('${S.moyasarPaymentId}: ${row.paymentId}'),
                if (row.orderId != null)
                  SelectableText('${S.moyasarRecoveryOrder}: ${row.orderId}'),
                Text('${row.amount} ${row.currency}'),
                TextButton.icon(
                  onPressed: _busyPaymentId == null
                      ? () => _requestRecheck(row.paymentId)
                      : null,
                  icon: const Icon(Icons.sync),
                  label: Text(S.moyasarRequestRecheck),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _ControlStatusView extends StatelessWidget {
  const _ControlStatusView({
    required this.status,
    required this.section,
    required this.mutationBusy,
    required this.onSuspensionChanged,
    required this.onMethodChanged,
    required this.onAudit,
  });

  final MoyasarControlStatus status;
  final MoyasarControlSection section;
  final bool mutationBusy;
  final VoidCallback onSuspensionChanged;
  final ValueChanged<MoyasarMethodStatus> onMethodChanged;
  final VoidCallback onAudit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 680;
      final metricWidth = compact
          ? constraints.maxWidth
          : (constraints.maxWidth - AppSpacing.lg * 3) / 4;
      return ListView(
        padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.xl),
        children: [
          if (section == MoyasarControlSection.overview)
            _sectionHeading(context, S.paymentControlFinancialActivity),
          if (section == MoyasarControlSection.overview)
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.lg,
              children: [
                _MetricTile(
                  width: metricWidth,
                  label: S.paymentControlTransactionsCount,
                  value: status.transactionCount,
                  icon: Icons.receipt_long_outlined,
                ),
                _MetricTile(
                  width: metricWidth,
                  label: S.paymentControlRefundsCount,
                  value: status.refundCount,
                  icon: Icons.currency_exchange,
                ),
                _MetricTile(
                  width: metricWidth,
                  label: S.paymentControlSettlementsCount,
                  value: status.settlementCount,
                  icon: Icons.account_balance_outlined,
                ),
                _MetricTile(
                  width: metricWidth,
                  label: S.paymentControlOpenIssues,
                  value:
                      status.recoveryIssueCount + status.settlementIssueCount,
                  icon: Icons.warning_amber_rounded,
                  warning:
                      status.recoveryIssueCount + status.settlementIssueCount >
                      0,
                ),
              ],
            ),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.merchant)
            _sectionHeading(context, S.paymentControlMerchant),
          if ((section == MoyasarControlSection.overview ||
                  section == MoyasarControlSection.merchant) &&
              !status.canViewGlobalConfig)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(S.paymentControlGlobalPermissionRequired),
            )
          else if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.merchant)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Wrap(
                  spacing: AppSpacing.xxl,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _StateLabel(
                      label: S.paymentControlEnvironment,
                      value: _modeLabel(status.mode),
                      tone: status.mode == 'sandbox'
                          ? _StatusTone.safe
                          : _StatusTone.neutral,
                    ),
                    _StateLabel(
                      label: S.paymentControlCredentialStatus,
                      value: _boolLabel(status.credentialsConfigured),
                      tone: status.credentialsConfigured == true
                          ? _StatusTone.safe
                          : _StatusTone.neutral,
                    ),
                    _StateLabel(
                      label: S.paymentControlLive,
                      value: S.paymentControlLiveDisabled,
                      tone: _StatusTone.neutral,
                    ),
                    if (status.configurationVerifiedAt != null)
                      _StateLabel(
                        label: S.paymentControlConfigurationVerifiedAt,
                        value: MaterialLocalizations.of(context)
                            .formatMediumDate(
                              status.configurationVerifiedAt!.toLocal(),
                            ),
                        tone: _StatusTone.safe,
                      ),
                    _StateLabel(
                      label: S.paymentControlMerchantCapabilities,
                      value: status.merchantCapabilities == 'verified'
                          ? S.paymentControlVerified
                          : S.paymentControlNotVerified,
                    ),
                    _StateLabel(
                      label: S.paymentControlWebhookConfigured,
                      value: _boolLabel(status.webhookConfigured),
                    ),
                  ],
                ),
              ),
            ),
          if (status.canViewGlobalConfig &&
              (section == MoyasarControlSection.overview ||
                  section == MoyasarControlSection.merchant))
            _ReadinessCard(status: status),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.methods)
            _sectionHeading(context, S.paymentControlMethods),
          if ((section == MoyasarControlSection.overview ||
                  section == MoyasarControlSection.methods) &&
              !status.canViewGlobalConfig &&
              !status.canManageMethods)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(S.paymentControlGlobalPermissionRequired),
            )
          else if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.methods)
            if (status.methods.isEmpty)
              _EmptyState(label: S.paymentControlNoData)
            else
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.lg,
                children: [
                  for (final method in status.methods)
                    SizedBox(
                      width: compact
                          ? constraints.maxWidth
                          : metricWidth * 2 + AppSpacing.lg,
                      child: _MethodStatusCard(
                        method: method,
                        suspended: status.suspended,
                        credentialsConfigured: status.credentialsConfigured,
                        merchantVerified: method.merchantVerified,
                        mutationBusy: mutationBusy,
                        canManage: status.canManageMethods,
                        merchantCapabilityMissing:
                            !const {'card', 'mada'}.contains(method.code) &&
                            !method.merchantVerified,
                        canEnable:
                            status.credentialsConfigured == true &&
                            status.suspended == false &&
                            method.online &&
                            method.serverEnabled == true &&
                            !method.configurationMismatch &&
                            (const {'card', 'mada'}.contains(method.code) ||
                                method.merchantVerified),
                        onToggle: () => onMethodChanged(method),
                      ),
                    ),
                ],
              ),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.operations)
            _sectionHeading(context, S.paymentControlOperations),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.operations)
            _OperationSummary(status: status),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.operations)
            _sectionHeading(context, S.paymentControlNotificationsPending),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.operations)
            _MetricTile(
              width: compact
                  ? constraints.maxWidth
                  : metricWidth * 2 + AppSpacing.lg,
              label: S.paymentControlNotificationsPending,
              value: status.notificationPendingCount,
              icon: Icons.notifications_none,
            ),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.settings)
            _sectionHeading(context, S.paymentControlSettings),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.settings)
            Card(
              child: ListTile(
                leading: Icon(
                  status.suspended == true
                      ? Icons.pause_circle_outline
                      : Icons.play_circle_outline,
                ),
                title: Text(S.paymentControlSuspension),
                subtitle: Text(
                  status.suspended == true
                      ? _nonEmpty(status.suspensionReason) ??
                            S.paymentControlUnknown
                      : S.paymentControlCashUnaffected,
                ),
                trailing: Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    Chip(
                      label: Text(
                        status.suspended == true
                            ? S.paymentControlSuspended
                            : status.suspended == false
                            ? S.paymentControlActive
                            : S.paymentControlUnknown,
                      ),
                    ),
                    if (status.canManageSuspension && status.suspended != null)
                      FilledButton.tonal(
                        onPressed: mutationBusy ? null : onSuspensionChanged,
                        child: Text(
                          status.suspended == true
                              ? S.paymentControlResume
                              : S.paymentControlSuspension,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (section == MoyasarControlSection.overview ||
              section == MoyasarControlSection.settings)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.md,
                top: AppSpacing.xs,
              ),
              child: Text(S.paymentControlInFlightRemain),
            ),
          if (status.canViewAudit &&
              (section == MoyasarControlSection.overview ||
                  section == MoyasarControlSection.settings ||
                  section == MoyasarControlSection.audit))
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: onAudit,
                icon: const Icon(Icons.history),
                label: Text(S.paymentControlAuditTitle),
              ),
            ),
          if (section == MoyasarControlSection.audit && !status.canViewAudit)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(S.paymentControlGlobalPermissionRequired),
            ),
        ],
      );
    },
  );

  Widget _sectionHeading(BuildContext context, String label) => Padding(
    padding: const EdgeInsetsDirectional.only(
      top: AppSpacing.xxl,
      bottom: AppSpacing.sm,
    ),
    child: Text(label, style: Theme.of(context).textTheme.titleMedium),
  );

  String _modeLabel(String? mode) => switch (mode) {
    'sandbox' => S.paymentControlSandbox,
    'production' => S.paymentControlLive,
    _ => S.paymentControlUnknown,
  };

  String _boolLabel(bool? value) => value == null
      ? S.paymentControlUnknown
      : value
      ? S.paymentControlConfigured
      : S.paymentControlUnavailable;

  String? _nonEmpty(String? value) =>
      value == null || value.trim().isEmpty ? null : value.trim();
}

class _ReadinessCard extends StatelessWidget {
  const _ReadinessCard({required this.status});
  final MoyasarControlStatus status;

  @override
  Widget build(BuildContext context) {
    final methodCount = status.methods
        .where(
          (method) =>
              method.databaseEnabled &&
              method.online &&
              method.serverEnabled == true,
        )
        .length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              S.paymentControlReadiness,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            _readinessItem(
              context,
              S.paymentControlSandboxReadiness,
              status.credentialsConfigured == true && status.mode == 'sandbox',
            ),
            _readinessItem(
              context,
              '${S.paymentControlMethodsReady}: $methodCount',
              methodCount > 0,
            ),
            _readinessItem(
              context,
              S.paymentControlWebhookConfigured,
              status.webhookConfigured == true,
            ),
            _readinessItem(
              context,
              S.paymentControlProviderAcceptancePending,
              false,
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
              child: Text(
                S.paymentControlBankAcceptancePending,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Chip(
              avatar: const Icon(Icons.lock_outline),
              label: Text(S.paymentControlLiveDisabled),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readinessItem(BuildContext context, String label, bool ready) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Icon(
              ready ? Icons.check_circle_outline : Icons.pending_outlined,
              color: ready
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(label)),
            Text(
              ready
                  ? S.paymentControlVerified
                  : S.paymentControlReadinessBlocked,
            ),
          ],
        ),
      );
}

class _OperationSummary extends StatelessWidget {
  const _OperationSummary({required this.status});
  final MoyasarControlStatus status;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Card(
        child: ListTile(
          leading: const Icon(Icons.webhook_outlined),
          title: Text(S.paymentControlWebhookHealth),
          subtitle: Text(
            status.webhookVisible
                ? '${S.paymentControlWebhookReceipts}: ${status.webhookReceiptCount} · '
                      '${S.paymentControlWebhookFailures}: ${status.webhookFailureCount} · '
                      '${S.paymentControlDuplicates}: ${status.webhookDuplicateCount}'
                : S.paymentControlGlobalPermissionRequired,
          ),
        ),
      ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.notifications_none),
          title: Text(S.paymentControlNotificationSettings),
          subtitle: Text(
            '${S.paymentControlNotificationActivation}: ${status.notificationsActivated == true
                ? S.paymentControlActivated
                : status.notificationsActivated == false
                ? S.paymentControlNotActivated
                : S.paymentControlUnknown} · '
            '${S.paymentControlNotificationEventCount}: ${status.notificationEventCount} · '
            '${S.paymentControlNotificationDeliveryCount}: ${status.notificationDeliveryCount} · '
            '${S.paymentControlNotificationsPending}: ${status.notificationPendingCount}',
          ),
        ),
      ),
      if (status.webhookVisible) ...[
        Padding(
          padding: const EdgeInsetsDirectional.only(
            top: AppSpacing.md,
            bottom: AppSpacing.xs,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              S.paymentControlWebhookHistory,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        if (status.webhookReceipts.isEmpty)
          Card(child: ListTile(title: Text(S.paymentControlNoData)))
        else
          for (final receipt in status.webhookReceipts)
            Card(
              child: ListTile(
                leading: Icon(
                  receipt.processingOutcome == 'failed' ||
                          receipt.processingOutcome == 'rejected'
                      ? Icons.error_outline
                      : receipt.duplicateCount > 0
                      ? Icons.copy_all_outlined
                      : Icons.webhook_outlined,
                ),
                title: Text(
                  '${S.paymentControlWebhookEvent(receipt.eventType)} · ${receipt.environment == 'sandbox' ? S.paymentControlSandbox : S.paymentControlLive}',
                ),
                subtitle: Text(
                  [
                    _processingLabel(receipt.processingOutcome),
                    _reconciliationLabel(receipt.reconciliationStatus),
                    if (receipt.duplicateCount > 0)
                      '${S.paymentControlDuplicates}: ${receipt.duplicateCount}',
                    if (receipt.processingDuration != null)
                      '${receipt.processingDuration!.inMilliseconds} ms',
                    if (receipt.failureClass != null)
                      S.paymentControlWebhookFailureClass(receipt.failureClass),
                    if (receipt.paymentReference != null)
                      receipt.paymentReference!,
                    if (receipt.receivedAt != null)
                      MaterialLocalizations.of(context)
                          .formatMediumDate(receipt.receivedAt!.toLocal()),
                  ].where((value) => value.isNotEmpty).join(' · '),
                ),
                isThreeLine: true,
              ),
            ),
      ],
      for (final worker in status.workers)
        Card(
          child: ListTile(
            leading: _healthIcon(worker.health),
            title: Text(_workerName(worker.name)),
            subtitle: Text(
              '${S.paymentControlWorkerHealth}: ${_healthLabel(context, worker.health)}'
              '${worker.lastSucceededAt == null ? '' : ' · ${S.paymentControlLastSuccess}: ${MaterialLocalizations.of(context).formatMediumDate(worker.lastSucceededAt!.toLocal())}'}'
              '${worker.nextExpectedAt == null ? '' : ' · ${S.paymentControlNextRun}: ${MaterialLocalizations.of(context).formatMediumDate(worker.nextExpectedAt!.toLocal())}'}',
            ),
            trailing: _HealthBadge(health: worker.health),
          ),
        ),
      if (status.workers.isEmpty)
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(S.paymentControlWorkerHealth),
            subtitle: Text(S.paymentControlUnknown),
          ),
        ),
    ],
  );

  String _processingLabel(String value) => switch (value) {
    'received' => S.paymentControlProcessingPending,
    'processed' => S.paymentControlProcessingSuccess,
    'ignored' => S.paymentControlProcessingIgnored,
    'rejected' => S.paymentControlProcessingRejected,
    'failed' => S.paymentControlProcessingFailed,
    _ => S.paymentControlUnknown,
  };

  String _reconciliationLabel(String value) => switch (value) {
    'not_required' => '',
    'verified' => S.paymentControlReconciliationVerified,
    'discrepancy' => S.paymentControlReconciliationDiscrepancy,
    'unknown' => S.paymentControlReconciliationUnknown,
    _ => S.paymentControlProcessingPending,
  };

  String _workerName(String value) => switch (value) {
    'reconcile' => S.moyasarRecoveryTitle,
    'settlement-reconcile' => S.moyasarSettlementReport,
    _ => S.paymentControlWorkerUnknown,
  };

  Widget _healthIcon(WorkerHealth health) => Icon(switch (health) {
    WorkerHealth.healthy => Icons.check_circle_outline,
    WorkerHealth.running => Icons.autorenew,
    WorkerHealth.pending => Icons.hourglass_empty,
    WorkerHealth.delayed => Icons.schedule,
    WorkerHealth.failed => Icons.error_outline,
    WorkerHealth.disabled => Icons.pause_circle_outline,
    WorkerHealth.unknown => Icons.help_outline,
  });

  String _healthLabel(BuildContext context, WorkerHealth health) =>
      switch (health) {
        WorkerHealth.healthy => S.paymentControlWorkerHealthy,
        WorkerHealth.running => S.paymentControlWorkerRunning,
        WorkerHealth.pending => S.paymentControlWorkerPending,
        WorkerHealth.delayed => S.paymentControlWorkerDelayed,
        WorkerHealth.failed => S.paymentControlWorkerFailed,
        WorkerHealth.disabled => S.paymentControlWorkerDisabled,
        WorkerHealth.unknown => S.paymentControlWorkerUnknown,
      };
}

class _MethodStatusCard extends StatelessWidget {
  const _MethodStatusCard({
    required this.method,
    required this.suspended,
    required this.credentialsConfigured,
    required this.merchantVerified,
    required this.mutationBusy,
    required this.canManage,
    required this.canEnable,
    required this.merchantCapabilityMissing,
    required this.onToggle,
  });
  final MoyasarMethodStatus method;
  final bool? suspended;
  final bool? credentialsConfigured;
  final bool merchantVerified;
  final bool mutationBusy;
  final bool canManage;
  final bool canEnable;
  final bool merchantCapabilityMissing;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final effective =
        method.databaseEnabled &&
        method.online &&
        method.serverEnabled == true &&
        credentialsConfigured == true &&
        suspended == false &&
        (const {'card', 'mada'}.contains(method.code) || merchantVerified);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    S.paymentControlMethodName(method.code),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                _HealthBadge(
                  health: effective
                      ? WorkerHealth.healthy
                      : WorkerHealth.disabled,
                  customLabel: suspended == true
                      ? S.paymentControlSuspended
                      : effective
                      ? S.paymentControlEnabled
                      : S.paymentControlUnavailable,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _StateLabel(
              label: S.paymentControlDatabaseAvailability,
              value: method.databaseEnabled
                  ? S.paymentControlEnabled
                  : S.paymentControlUnavailable,
              tone: method.databaseEnabled
                  ? _StatusTone.safe
                  : _StatusTone.neutral,
            ),
            const SizedBox(height: AppSpacing.xs),
            _StateLabel(
              label: S.paymentControlOperational,
              value: effective
                  ? S.paymentControlEnabled
                  : S.paymentControlUnavailable,
              tone: effective ? _StatusTone.safe : _StatusTone.neutral,
            ),
            const SizedBox(height: AppSpacing.xs),
            _StateLabel(
              label: S.paymentControlMerchantVerification,
              value: merchantVerified
                  ? S.paymentControlVerified
                  : S.paymentControlNotVerified,
              tone: merchantVerified ? _StatusTone.safe : _StatusTone.neutral,
            ),
            const SizedBox(height: AppSpacing.xs),
            _StateLabel(
              label: S.paymentControlServerAvailability,
              value: method.serverEnabled == null
                  ? S.paymentControlUnknown
                  : method.serverEnabled!
                  ? S.paymentControlEnabled
                  : S.paymentControlUnavailable,
              tone: method.serverEnabled == true
                  ? _StatusTone.safe
                  : _StatusTone.neutral,
            ),
            if (method.configurationMismatch)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.sm),
                child: Text(
                  S.paymentControlMethodsMismatch,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (merchantCapabilityMissing)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.sm),
                child: Text(
                  S.paymentControlPrerequisiteMissing,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (canManage)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: OutlinedButton(
                  onPressed:
                      !mutationBusy && (method.databaseEnabled || canEnable)
                      ? onToggle
                      : null,
                  child: Text(
                    method.databaseEnabled
                        ? S.paymentControlDisable
                        : S.paymentControlEnable,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _StatusTone { safe, caution, danger, neutral }

class _StateLabel extends StatelessWidget {
  const _StateLabel({
    required this.label,
    required this.value,
    this.tone = _StatusTone.neutral,
  });
  final String label;
  final String value;
  final _StatusTone tone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      const SizedBox(height: AppSpacing.xxs),
      Text(value, style: TextStyle(color: _toneColor(context, tone))),
    ],
  );
}

class _HealthBadge extends StatelessWidget {
  const _HealthBadge({required this.health, this.customLabel});
  final WorkerHealth health;
  final String? customLabel;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: Icon(_icon, size: AppSizes.px16),
    label: Text(customLabel ?? _label),
    backgroundColor: _toneColor(context, _tone).withValues(alpha: 0.12),
    side: BorderSide(color: _toneColor(context, _tone).withValues(alpha: 0.35)),
  );

  IconData get _icon => switch (health) {
    WorkerHealth.healthy => Icons.check_circle_outline,
    WorkerHealth.running => Icons.autorenew,
    WorkerHealth.pending => Icons.hourglass_empty,
    WorkerHealth.delayed => Icons.schedule,
    WorkerHealth.failed => Icons.error_outline,
    WorkerHealth.disabled => Icons.pause_circle_outline,
    WorkerHealth.unknown => Icons.help_outline,
  };

  _StatusTone get _tone => switch (health) {
    WorkerHealth.healthy => _StatusTone.safe,
    WorkerHealth.running || WorkerHealth.pending => _StatusTone.caution,
    WorkerHealth.delayed || WorkerHealth.failed => _StatusTone.danger,
    WorkerHealth.disabled || WorkerHealth.unknown => _StatusTone.neutral,
  };

  String get _label => switch (health) {
    WorkerHealth.healthy => S.paymentControlWorkerHealthy,
    WorkerHealth.running => S.paymentControlWorkerRunning,
    WorkerHealth.pending => S.paymentControlWorkerPending,
    WorkerHealth.delayed => S.paymentControlWorkerDelayed,
    WorkerHealth.failed => S.paymentControlWorkerFailed,
    WorkerHealth.disabled => S.paymentControlWorkerDisabled,
    WorkerHealth.unknown => S.paymentControlWorkerUnknown,
  };
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    this.warning = false,
  });
  final double width;
  final String label;
  final int value;
  final IconData icon;
  final bool warning;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Icon(
              icon,
              color: warning
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                  Text(
                    value.toString(),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Center(child: Text(label)),
    ),
  );
}

Color _toneColor(BuildContext context, _StatusTone tone) => switch (tone) {
  _StatusTone.safe => AppColor.adminStatusSafe,
  _StatusTone.caution => AppColor.adminStatusCaution,
  _StatusTone.danger => Theme.of(context).colorScheme.error,
  _StatusTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
};
