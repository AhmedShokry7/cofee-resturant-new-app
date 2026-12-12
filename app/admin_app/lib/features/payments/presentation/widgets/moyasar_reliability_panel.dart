import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _items = (widget.repository ?? MoyasarReliabilityRepository()).load();
    _settlements = (widget.repository ?? MoyasarReliabilityRepository())
        .loadSettlements();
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
          .exportSettlements();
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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                            SelectableText(
                              '${S.moyasarPaymentId}: ${row.paymentId}',
                            ),
                            if (row.orderId != null)
                              SelectableText(
                                '${S.moyasarRecoveryOrder}: ${row.orderId}',
                              ),
                            Text(
                              '${S.moyasarGross}: ${row.amountText(row.paymentAmountMinor)} ${row.currency} · '
                              '${S.moyasarNet}: ${row.amountText(row.netAmountMinor)} ${row.currency}',
                            ),
                            Text(
                              '${S.moyasarFee}: ${row.amountText(row.feeMinor)} · '
                              '${S.moyasarTax}: ${row.amountText(row.taxMinor)} · '
                              '${S.moyasarIssues}: ${row.openIssues}',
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
