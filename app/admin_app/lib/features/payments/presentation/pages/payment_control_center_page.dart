import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/features/payments/data/models/admin_payment.dart';
import 'package:admin_app/features/payments/presentation/widgets/moyasar_reliability_panel.dart';
import 'package:admin_app/features/payments/presentation/widgets/payment_records.dart';
import 'package:admin_app/features/payments/presentation/widgets/payment_report_page.dart';
import 'package:admin_app/features/payments/presentation/widgets/refund_review_panel.dart';
import 'package:admin_app/features/payments/presentation/pages/bank_reconciliation_page.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';

enum _Destination {
  overview,
  transactions,
  methods,
  merchant,
  refunds,
  recovery,
  settlements,
  bankReconciliation,
  operations,
  reports,
  settings,
  audit,
}

class PaymentControlCenterPage extends StatefulWidget {
  const PaymentControlCenterPage({
    super.key,
    required this.payments,
    required this.onPrint,
    this.reliabilityRepository,
    this.reportPage,
  });

  final List<AdminPayment> payments;
  final ValueChanged<AdminPayment> onPrint;
  final MoyasarReliabilityRepository? reliabilityRepository;
  final Widget? reportPage;

  @override
  State<PaymentControlCenterPage> createState() =>
      _PaymentControlCenterPageState();
}

class _PaymentControlCenterPageState extends State<PaymentControlCenterPage> {
  _Destination _selected = _Destination.overview;

  static const _destinations = _Destination.values;

  String _label(_Destination value) => switch (value) {
    _Destination.overview => S.paymentControlOverview,
    _Destination.transactions => S.paymentControlTransactions,
    _Destination.methods => S.paymentControlMethods,
    _Destination.merchant => S.paymentControlMerchant,
    _Destination.refunds => S.paymentControlRefunds,
    _Destination.recovery => S.paymentControlRecovery,
    _Destination.settlements => S.paymentControlSettlements,
    _Destination.bankReconciliation => S.paymentControlBankReconciliation,
    _Destination.operations => S.paymentControlOperations,
    _Destination.reports => S.paymentControlReports,
    _Destination.settings => S.paymentControlSettings,
    _Destination.audit => S.paymentControlAudit,
  };

  IconData _icon(_Destination value) => switch (value) {
    _Destination.overview => Icons.dashboard_outlined,
    _Destination.transactions => Icons.receipt_long_outlined,
    _Destination.methods => Icons.credit_card_outlined,
    _Destination.merchant => Icons.store_outlined,
    _Destination.refunds => Icons.currency_exchange,
    _Destination.recovery => Icons.sync_problem_outlined,
    _Destination.settlements => Icons.account_balance_outlined,
    _Destination.bankReconciliation => Icons.account_balance_wallet_outlined,
    _Destination.operations => Icons.monitor_heart_outlined,
    _Destination.reports => Icons.analytics_outlined,
    _Destination.settings => Icons.security_outlined,
    _Destination.audit => Icons.history,
  };

  Widget _content() => switch (_selected) {
    _Destination.overview => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialControlSection: MoyasarControlSection.overview,
    ),
    _Destination.transactions => PaymentRecords(
      payments: widget.payments,
      onPrint: widget.onPrint,
    ),
    _Destination.methods => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialControlSection: MoyasarControlSection.methods,
    ),
    _Destination.merchant => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialControlSection: MoyasarControlSection.merchant,
    ),
    _Destination.refunds => const RefundReviewPanel(),
    _Destination.recovery => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
    ),
    _Destination.settlements => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialSubpage: MoyasarReliabilitySubpage.settlements,
    ),
    _Destination.bankReconciliation => const BankReconciliationPage(),
    _Destination.operations => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialControlSection: MoyasarControlSection.operations,
    ),
    _Destination.reports => widget.reportPage ?? const PaymentReportPage(),
    _Destination.settings => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialControlSection: MoyasarControlSection.settings,
    ),
    _Destination.audit => MoyasarReliabilityPanel(
      repository: widget.reliabilityRepository,
      initialControlSection: MoyasarControlSection.audit,
    ),
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(S.paymentControlCenterTitle)),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 960;
        final content = Expanded(
          child: Padding(padding: const EdgeInsets.all(16), child: _content()),
        );
        if (desktop) {
          return Row(
            children: [
              SizedBox(
                width: 248,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 8,
                  ),
                  children: [
                    for (final destination in _destinations)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: ListTile(
                          selected: _selected == destination,
                          leading: Icon(_icon(destination)),
                          title: Text(_label(destination)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                          ),
                          onTap: () => setState(() => _selected = destination),
                        ),
                      ),
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              content,
            ],
          );
        }
        return Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  for (final destination in _destinations)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        avatar: Icon(_icon(destination), size: 18),
                        label: Text(_label(destination)),
                        selected: _selected == destination,
                        onSelected: (_) =>
                            setState(() => _selected = destination),
                      ),
                    ),
                ],
              ),
            ),
            content,
          ],
        );
      },
    ),
  );
}
