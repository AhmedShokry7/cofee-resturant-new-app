import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/payments/data/tax_invoice_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/zatca_workspace_panel.dart';

import 'golden_harness.dart';

class _VisualWorkspaceRepository extends TaxInvoiceRepository {
  @override
  Future<List<Map<String, dynamic>>> loadZatcaWorkspace({
    String? branchId,
  }) async => [
    {
      'id': 'synthetic-branch',
      'code': 'BR-01',
      'name_ar': 'الرياض',
      'name_en': 'Riyadh',
      'legal_name': 'شركة مقهى الاختبار / Synthetic Coffee Company',
      'vat_number': '310122393500003',
      'commercial_registration_number': '1010010000',
      'business_activity': 'Coffee shop / مقهى',
      'address': 'Riyadh / الرياض',
      'national_address': {
        'street': 'King Fahd Road',
        'district': 'Olaya',
        'city': 'Riyadh',
        'buildingNumber': '1234',
        'additionalNumber': '5678',
        'postalCode': '12345',
        'country': 'SA',
      },
      'units': [
        {
          'id': 'synthetic-egs-default',
          'environment': 'simulation',
          'common_name': 'Central EGS / الوحدة المركزية',
          'serial_number': '1-coffee|2-test|3-001',
          'onboarding_status': 'onboarded',
          'certificate_status': 'expiring',
          'certificate_expires_at': '2027-01-20',
          'last_communication_at': '2026-12-31T08:30:00Z',
          'counter': 42,
          'active': true,
          'is_default': true,
          'device_bindings': [
            {'reference': 'synthetic-pos-1', 'label': 'Front counter'},
            {'reference': 'synthetic-pos-2', 'label': 'Drive through'},
          ],
        },
        {
          'id': 'synthetic-egs-secondary',
          'environment': 'simulation',
          'common_name': 'Branch EGS / وحدة الفرع',
          'serial_number': '1-coffee|2-test|3-002',
          'onboarding_status': 'configuration_ready',
          'certificate_status': 'missing',
          'certificate_expires_at': null,
          'last_communication_at': null,
          'counter': 0,
          'active': false,
          'is_default': false,
          'device_bindings': const [],
        },
      ],
      'invoice_counts': {
        'pending': 2,
        'reported': 8,
        'cleared': 12,
        'review': 1,
        'rejected': 0,
      },
      'alerts': 1,
      'alert_details': [
        {'type': 'certificate_expiring', 'deadline': '2027-01-20'},
      ],
      'audit': [
        {
          'event': 'document_state_changed',
          'next': 'reported',
          'at': '2026-12-31T08:30:00Z',
        },
      ],
      'invoices': [
        {
          'id': 'synthetic-invoice-1',
          'invoice_id': 'synthetic-invoice-1',
          'document_id': 'synthetic-invoice-1',
          'document_kind': 'invoice',
          'job_id': 'synthetic-invoice-1',
          'number': 'INV-2026-001',
          'type': 'simplified',
          'issued_at': '2026-12-31T08:30:00Z',
          'status': 'reported',
          'document_status': 'ready',
          'safe_retry': false,
          'has_signed_xml': true,
          'has_cleared_xml': false,
          'warnings': const <Object>[],
          'errors': const <Object>[],
        },
        {
          'id': 'synthetic-note-1',
          'invoice_id': 'synthetic-invoice-1',
          'document_id': 'synthetic-note-1',
          'document_kind': 'adjustment',
          'adjustment_id': 'synthetic-note-1',
          'job_id': 'synthetic-note-1',
          'number': 'DN-2026-00000001',
          'type': 'debit_note',
          'issued_at': '2026-12-31T08:35:00Z',
          'status': 'pending',
          'document_status': 'pending',
          'safe_retry': false,
          'has_signed_xml': false,
          'has_cleared_xml': false,
          'warnings': const <Object>[],
          'errors': const <Object>[],
        },
      ],
    },
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadGoldenFonts);

  testWidgets('renders ZATCA workspace at desktop and mobile widths', (
    tester,
  ) async {
    final previousLanguage = AppLocale.instance.language;
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(previousLanguage));
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    Future<void> render(
      Size size, {
      required bool dark,
      required String golden,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(),
          darkTheme: ThemeClass.dark(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) => Directionality(
            textDirection: AppLocale.instance.textDirection,
            child: child!,
          ),
          home: Scaffold(
            body: ZatcaWorkspacePanel(
              canManage: true,
              repository: _VisualWorkspaceRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(find.text(S.zatcaTitle), findsOneWidget);
      expect(find.text('certificate_expiring'), findsNothing);
      expect(find.textContaining(S.zatcaCertificateExpiring), findsNWidgets(2));
      await expectLater(
        find.byType(ZatcaWorkspacePanel),
        matchesGoldenFile(golden),
      );
    }

    await render(
      const Size(1440, 1000),
      dark: false,
      golden: 'goldens/zatca_workspace_desktop.png',
    );
    await render(
      const Size(390, 844),
      dark: true,
      golden: 'goldens/zatca_workspace_mobile_dark.png',
    );
  });
}
