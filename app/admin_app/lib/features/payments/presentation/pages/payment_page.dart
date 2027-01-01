import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/payments/data/models/admin_payment.dart';
import 'package:admin_app/features/payments/data/payment_excel_exporter.dart';
import 'package:admin_app/features/payments/data/payment_print_service.dart';
import 'package:admin_app/features/payments/presentation/manager/admin_payment_cubit.dart';
import 'package:admin_app/features/payments/presentation/manager/admin_payment_state.dart';
import 'package:admin_app/features/payments/presentation/widgets/payment_records.dart';
import 'package:admin_app/features/payments/presentation/widgets/moyasar_reliability_panel.dart';
import 'package:admin_app/features/payments/presentation/widgets/tax_invoice_panel.dart';
import 'package:admin_app/features/payments/presentation/widgets/zatca_workspace_panel.dart';
import 'package:admin_app/features/payments/presentation/widgets/payment_report_page.dart';
import 'package:admin_app/features/payments/presentation/pages/payment_control_center_page.dart';
import 'package:admin_app/shared/widgets/admin_excel_button.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';

class PaymentPage extends StatefulWidget {
  const PaymentPage({
    super.key,
    required this.searchController,
    this.cubit,
    this.canConfigureTax = false,
    this.isOwner = false,
    this.reportPage,
  });

  static const String routeName = '/payments';

  final AdminSearchController searchController;
  final AdminPaymentCubit? cubit;
  final bool canConfigureTax;
  final bool isOwner;
  final Widget? reportPage;

  @override
  State<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends State<PaymentPage> {
  late final AdminPaymentCubit _cubit;
  late final bool _ownsCubit;
  String _searchQuery = '';
  bool _exporting = false;
  bool _financeView = false;
  bool _reliabilityView = false;
  bool _reportView = false;
  bool _zatcaView = false;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminPaymentCubit();
    if (_ownsCubit) _cubit.load();
    widget.searchController.bind(_onSearch);
  }

  /// The shell keeps this page alive: when it is shown again it
  /// receives a fresh widget, so it rebinds the search of the shell
  /// here instead of on a remount that would refetch everything.
  @override
  void didUpdateWidget(PaymentPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.searchController.bind(_onSearch);
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  void _onSearch(String query) {
    setState(() => _searchQuery = query.trim().toLowerCase());
  }

  Future<void> _exportPayments(List<AdminPayment> payments) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final saved = await PaymentExcelExporter.save(payments);
      if (saved && mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(S.paymentsExportSuccess)));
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

  Future<void> _printPayments(List<AdminPayment> payments) async {
    final printed = await PaymentPrintService.printPayments(payments);
    if (!printed && mounted) _showPrintFailure();
  }

  Future<void> _printPayment(AdminPayment payment) async {
    final printed = await PaymentPrintService.printPayment(payment);
    if (!printed && mounted) _showPrintFailure();
  }

  void _showPrintFailure() {
    ScaffoldMessenger.of(context)
        .showAppToast(SnackBar(content: Text(S.paymentsPrintFailed)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminPaymentCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminPaymentCubit, AdminPaymentState>(
        builder: (context, state) {
          final firstLoad = !state.hasPayments;
          final failed = state.status == AdminPaymentStatus.failure;
          final payments = filterPayments(state.payments, _searchQuery);
          final searching = _searchQuery.isNotEmpty;
          return AdminPageFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminPageHeader(
                  title: _reliabilityView
                      ? S.moyasarRecoveryTitle
                      : _reportView
                      ? paymentReportTitle
                      : _financeView
                      ? S.financeInvoices
                      : S.payments,
                  subtitle: _reliabilityView
                      ? S.moyasarRecoveryDescription
                      : _financeView
                      ? S.financeDescription
                      : _reportView
                      ? 'Transactions, refunds and operational events'
                      : S.paymentsDescription,
                  actions: [
                    if (!_financeView && !_reliabilityView && !_reportView)
                      AdminExcelButton(
                        action: ExcelAction.export,
                        label: S.paymentsExport,
                        busy: _exporting,
                        onPressed: _exporting || payments.isEmpty
                            ? null
                            : () => _exportPayments(payments),
                      ),
                    if (!_financeView && !_reliabilityView && !_reportView)
                      AdminToolbarButton(
                        label: S.paymentsPrint,
                        icon: AppIcons.printer,
                        onPressed: payments.isEmpty
                            ? null
                            : () => _printPayments(payments),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  // كل أدوات التنقل في سطر واحد دائمًا؛ على الشاشات الضيقة
                  // يمرّر السطر أفقيًا بدل أن ينكسر لسطر ثانٍ.
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        TextButton.icon(
                          icon: const Icon(Icons.tune),
                          label: Text(S.paymentControlCenterTitle),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PaymentControlCenterPage(
                                payments: payments,
                                onPrint: _printPayment,
                              ),
                            ),
                          ),
                        ),
                        ChoiceChip(
                          label: Text(S.payments),
                          selected:
                              !_financeView &&
                              !_reliabilityView &&
                              !_reportView &&
                              !_zatcaView,
                          onSelected: (_) => setState(() {
                            _financeView = false;
                            _reliabilityView = false;
                            _reportView = false;
                            _zatcaView = false;
                          }),
                        ),
                        ChoiceChip(
                          label: Text(paymentReportTitle),
                          selected: _reportView,
                          onSelected: (_) => setState(() {
                            _financeView = false;
                            _reliabilityView = false;
                            _reportView = true;
                            _zatcaView = false;
                          }),
                        ),
                        ChoiceChip(
                          label: Text(S.financeInvoices),
                          selected: _financeView,
                          onSelected: (_) => setState(() {
                            _financeView = true;
                            _zatcaView = false;
                            _reliabilityView = false;
                            _reportView = false;
                          }),
                        ),
                        ChoiceChip(
                          key: const Key('payments-zatca-workspace'),
                          label: Text(S.zatcaTitle),
                          selected: _zatcaView,
                          onSelected: (_) => setState(() {
                            _financeView = false;
                            _zatcaView = true;
                            _reliabilityView = false;
                            _reportView = false;
                          }),
                        ),
                        ChoiceChip(
                          label: Text(S.moyasarRecoveryTitle),
                          selected: _reliabilityView,
                          onSelected: (_) => setState(() {
                            _financeView = false;
                            _reliabilityView = true;
                            _reportView = false;
                            _zatcaView = false;
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_zatcaView) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Expanded(
                    child: ZatcaWorkspacePanel(
                      canManage: widget.canConfigureTax,
                      canApprovePolicies: widget.isOwner,
                    ),
                  ),
                ] else if (_reportView) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Expanded(
                    child: widget.reportPage ?? const PaymentReportPage(),
                  ),
                ] else if (_reliabilityView) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const Expanded(child: MoyasarReliabilityPanel()),
                ] else if (_financeView) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Expanded(
                    child: TaxInvoicePanel(
                      canConfigureTax: widget.canConfigureTax,
                    ),
                  ),
                ] else ...[
                  if (failed && !firstLoad)
                    AdminInlineError(
                      message: state.errorMessage ?? '',
                      onRetry: _cubit.load,
                    ),
                  const SizedBox(height: AppSpacing.lg),
                  Expanded(
                    child: firstLoad && state.isLoading
                        ? const AdminLoadingView()
                        : firstLoad && failed
                        ? AdminFailureView(
                            message: state.errorMessage,
                            onRetry: _cubit.load,
                          )
                        : PaymentRecords(
                            payments: payments,
                            searching: searching,
                            onPrint: _printPayment,
                          ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
