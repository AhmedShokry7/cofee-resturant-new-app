import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/excel_report_saver.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';

class MoyasarReliabilityPanel extends StatefulWidget {
  const MoyasarReliabilityPanel({super.key, this.repository});

  final MoyasarReliabilityRepository? repository;

  @override
  State<MoyasarReliabilityPanel> createState() =>
      _MoyasarReliabilityPanelState();
}

class _MoyasarReliabilityPanelState extends State<MoyasarReliabilityPanel> {
  late Future<List<MoyasarReliabilityItem>> _items;
  late Future<List<MoyasarSettlementRow>> _settlements;
  late Future<List<MoyasarUnsettledPayment>> _unsettled;
  String? _kind;
  bool _showSettlements = false;
  bool _showUnsettled = false;
  bool _exporting = false;
  String? _busyPaymentId;
  DateTimeRange? _settlementDateRange;
  String? _settlementBranchId;
  final Set<String> _settlementBranchIds = <String>{};
  final Map<String, MoyasarSettlementRow> _settlementBranchExamples = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = (widget.repository ?? MoyasarReliabilityRepository()).load();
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
    _settlements.then((rows) {
      if (!mounted) return;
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
    });
    _unsettled = (widget.repository ?? MoyasarReliabilityRepository())
        .loadUnsettled();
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
            .showSnackBar(SnackBar(content: Text(S.moyasarRecheckQueued)));
        _refresh();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(S.moyasarRecheckFailed)));
      }
    } finally {
      if (mounted) setState(() => _busyPaymentId = null);
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final rows = await (widget.repository ?? MoyasarReliabilityRepository())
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
      await ExcelReportSaver.save(
        dialogTitle: S.moyasarSettlementExport,
        baseName: 'moyasar-settlements',
        sheetName: 'Settlements',
        rows: [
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
        ],
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(S.paymentsExportFailed)));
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
            ChoiceChip(
              label: Text(S.moyasarRecoveryTitle),
              selected: !_showSettlements && !_showUnsettled,
              onSelected: (_) => setState(() {
                _showSettlements = false;
                _showUnsettled = false;
              }),
            ),
            ChoiceChip(
              label: Text(S.moyasarSettlementReport),
              selected: _showSettlements,
              onSelected: (_) => setState(() {
                _showSettlements = true;
                _showUnsettled = false;
              }),
            ),
            ChoiceChip(
              label: Text(S.moyasarUnsettled),
              selected: _showUnsettled,
              onSelected: (_) => setState(() {
                _showSettlements = false;
                _showUnsettled = true;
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
          child: _showSettlements
              ? _buildSettlements()
              : _showUnsettled
              ? _buildUnsettled()
              : _buildCases(),
        ),
      ],
    ),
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
            child: TextButton.icon(
              onPressed: rows.isEmpty || _exporting ? null : _export,
              icon: const Icon(Icons.download),
              label: Text(S.moyasarSettlementExport),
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
