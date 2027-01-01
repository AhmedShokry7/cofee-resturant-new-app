import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/product_tax_assignment_dialog.dart';

class _TaxRepository extends TaxInvoiceRepository {
  Map<String, dynamic>? confirmed;
  int previewCalls = 0;

  @override
  Future<Map<String, dynamic>> loadProductTaxWorkspace() async => {
    'products': [
      {
        'id': 'product-1',
        'sku': 'COF-1',
        'name_en': 'Test coffee',
        'name_ar': 'قهوة اختبار',
        'category_code': 'S',
        'rate': 15,
      },
    ],
    'reasons': [
      {
        'code': 'VATEX-SA-32',
        'category_code': 'Z',
        'reason_en': 'Export of goods',
        'reason_ar': 'تصدير السلع',
      },
    ],
  };

  @override
  Future<Map<String, dynamic>> previewProductTaxAssignment({
    required List<String> productIds,
    required String categoryCode,
    required double rate,
    String? reasonCode,
    String? reasonText,
    required DateTime effectiveAt,
  }) async {
    previewCalls++;
    return {'count': productIds.length, 'preview_sha256': 'synthetic-hash'};
  }

  @override
  Future<int> confirmProductTaxAssignment({
    required List<String> productIds,
    required String categoryCode,
    required double rate,
    String? reasonCode,
    String? reasonText,
    required DateTime effectiveAt,
    required String previewSha256,
  }) async {
    confirmed = {
      'product_ids': productIds,
      'category': categoryCode,
      'rate': rate,
      'reason_code': reasonCode,
      'reason_text': reasonText,
      'preview_hash': previewSha256,
    };
    return productIds.length;
  }
}

void main() {
  testWidgets('previews then confirms a legal zero-rated product change', (
    tester,
  ) async {
    final repository = _TaxRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => ProductTaxAssignmentDialog(
                  repository: repository,
                  standardRate: 15,
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('(Z)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('VATEX-SA-32').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Synthetic legal basis',
    );
    await tester.ensureVisible(find.text('Test coffee'));
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('product-tax-preview')));
    await tester.tap(find.byKey(const Key('product-tax-preview')));
    await tester.pumpAndSettle();
    expect(repository.previewCalls, 1);
    await tester.ensureVisible(find.byKey(const Key('product-tax-confirm')));
    await tester.tap(find.byKey(const Key('product-tax-confirm')));
    await tester.pumpAndSettle();
    expect(repository.confirmed?['category'], 'Z');
    expect(repository.confirmed?['rate'], 0);
    expect(repository.confirmed?['reason_code'], 'VATEX-SA-32');
    expect(repository.confirmed?['reason_text'], 'Synthetic legal basis');
    expect(repository.confirmed?['preview_hash'], 'synthetic-hash');
  });
}
