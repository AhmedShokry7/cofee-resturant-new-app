import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/tax_invoice_panel.dart';

class _TaxPanelRepository extends TaxInvoiceRepository {
  @override
  Future<List<Map<String, dynamic>>> loadBranches() async => const [];

  @override
  Future<List<Map<String, dynamic>>> loadInvoices({
    required DateTime from,
    required DateTime until,
    String? branchId,
    String? search,
  }) async => const [];

  @override
  Future<Map<String, dynamic>> loadTaxReport({
    required DateTime from,
    required DateTime until,
    String? branchId,
  }) async => const {};

  @override
  Future<Map<String, dynamic>> loadConfiguration() async => const {
    'registration_status': 'registered',
    'tax_rate': 15,
    'tax_included': true,
    'delivery_fee_taxable': false,
  };

  @override
  Future<Map<String, dynamic>> loadProductTaxWorkspace() async => const {};
}

void main() {
  testWidgets('tax workspace clearly blocks paid subscription invoicing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaxInvoicePanel(
            canConfigureTax: true,
            repository: _TaxPanelRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.financeTaxSettings));
    await tester.pumpAndSettle();
    expect(find.text(S.taxSubscriptionInvoicingTitle), findsOneWidget);
    expect(find.text(S.taxSubscriptionInvoicingBlocked), findsOneWidget);
  });
}
