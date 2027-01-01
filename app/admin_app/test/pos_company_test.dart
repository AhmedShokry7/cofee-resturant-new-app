import 'dart:convert';
import 'dart:io';

import 'golden_harness.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_company_dialog.dart';
import 'package:admin_app/features/pos/data/pos_receipt_print_service.dart';
import 'package:admin_app/features/pos/domain/entities/pos_cart.dart';
import 'package:admin_app/features/pos/domain/entities/pos_catalog.dart';
import 'package:admin_app/features/pos/domain/entities/pos_receipt.dart';
import 'package:admin_app/features/pos/domain/entities/pos_order_result.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadGoldenFonts);
  final output = Platform.environment['COFFEE_TEST_OUTPUT'];
  for (final ar in [true, false]) {
    testWidgets('company form validates, normalizes and removes (RTL $ar)', (
      tester,
    ) async {
      tester.view.physicalSize = ar
          ? const Size(390, 844)
          : const Size(1100, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      AppLocale.instance.debugSet(
        ar ? AppLanguage.arabic : AppLanguage.english,
      );
      Map<String, dynamic>? data;
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ar ? ThemeClass.light() : ThemeClass.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(ar ? 1.15 : 1)),
            child: Directionality(
              textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
              child: child!,
            ),
          ),
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () async {
                  data = await showCompanyDialog(c, data);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text('open'));
      final save = find.byKey(const Key('company-save'));
      await tap(save);
      expect(data, isNull);
      expect(find.text(S.companyRequired), findsWidgets);
      final fields = {
        'name': 'شركة اختبار',
        'vatNumber': '٣١٠٠٠٠٠٠٠٠٠٠٠٠٣',
        'street': 'الملك فهد',
        'district': 'العليا',
        'city': 'الرياض',
        'buildingNumber': '١٢٣٤',
        'additionalNumber': '5678',
        'postalCode': '12345',
      };
      for (final e in fields.entries) {
        final f = find.byKey(Key('company-${e.key}'));
        await tester.ensureVisible(f);
        await tester.enterText(f, e.value);
        await tester.pumpAndSettle();
      }
      await tap(save);
      expect(data?['vatNumber'], '310000000000003');
      expect(data?['address']['buildingNumber'], '1234');
      await tap(find.text('open'));
      expect(find.text('شركة اختبار'), findsOneWidget);
      if (output != null) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(Uri.file('$output/company-$ar.png')),
        );
      }
      await tap(find.text(S.companyRemove));
      expect(data, isEmpty);
    });
  }
  test(
    'company PDF requires clearance and renders the seller and buyer',
    () async {
      AppLocale.instance.debugSet(AppLanguage.arabic);
      final path = Platform.environment['SANDBOX_PRINT_FIXTURE'];
      final fixture = path == null
          ? null
          : jsonDecode(await File(path).readAsString());
      final doc = fixture?['doc'];
      final buyer =
          doc?['snapshot']['buyer'] ??
          {
            'name': 'شركة اختبار',
            'vatNumber': '310000000000003',
            'address': {
              'country': 'SA',
              'city': 'الرياض',
              'district': 'العليا',
              'street': 'الملك فهد',
              'buildingNumber': '1234',
              'additionalNumber': '5678',
              'postalCode': '12345',
            },
          };
      final receipt = PosReceipt(
        result: PosOrderResult(
          orderId: 'test',
          orderNumber: 'TEST',
          invoiceNumber: doc?['invoice_number'] ?? 'TEST-1',
          invoiceIssued: true,
          invoiceType: 'standard',
          phase2InvoiceId: doc?['invoice_id'] ?? 'test',
          phase2Test: true,
          companyBuyer: buyer,
          invoiceIssuedAt: DateTime.parse(
            doc?['snapshot']['issued_at'] ?? '2026-12-15T12:00:00Z',
          ),
          sellerLegalName: 'Coffee Sandbox',
          sellerVatNumber:
              doc?['snapshot']['seller']['vat_number'] ?? '310000000000013',
          sellerAddressAr: 'الرياض، العليا، طريق الملك فهد، 1234، 5678، 12345',
          taxRegistrationStatus: 'registered',
          subtotal: 115,
          grandTotal: 115,
          taxRate: 15,
          taxableTotal: 100,
          vatTotal: 15,
          paymentMethodCode: 'cash',
          paymentMethodNameAr: 'نقدي',
        ),
        lines: [
          PosCartLine(
            product: const PosProduct(id: '1', nameAr: 'قهوة', unitPrice: 40),
            quantity: 2,
          ),
          PosCartLine(
            product: const PosProduct(id: '2', nameAr: 'شاي', unitPrice: 35),
          ),
        ],
        amountReceived: 115,
      );
      expect(buildPosReceiptQrData(receipt), isNull);
      await expectLater(
        buildPosReceiptDocument(receipt, loadSignedQr: (_) async => ''),
        throwsStateError,
      );
      expect(
        posReceiptDetails(receipt),
        contains((S.companyName, buyer['name'] as String)),
      );
      final pdf = await buildPosReceiptDocument(
        receipt,
        loadSignedQr: (_) async => fixture?['qr'] ?? 'TEST-ONLY',
      );
      final bytes = await pdf.save();
      expect(ascii.decode(bytes.take(4).toList()), '%PDF');
      if (output != null && fixture != null) {
        await File('$output/coffee-sandbox.pdf').writeAsBytes(bytes);
      }
    },
  );
}
