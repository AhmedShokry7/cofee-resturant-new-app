import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/payments/data/settlement_csv.dart';
import 'package:admin_app/features/payments/data/models/moyasar_control_status.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/moyasar_reliability_panel.dart';
import 'package:admin_app/features/payments/presentation/pages/payment_control_center_page.dart';

class _Fixture extends MoyasarReliabilityRepository {
  int controlStatusCalls = 0;
  _Fixture()
    : super(
        client: SupabaseClient(
          'https://fixture.supabase.co',
          'fixture-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  @override
  Future<List<MoyasarReliabilityItem>> load() async => [
    MoyasarReliabilityItem(
      paymentId: 'a6fc1e70-d080-4eb7-9570-9d6e5a267b9e',
      orderId: '3fa85f64-5717-4562-b3fc-2c963f66afa6',
      kind: 'paid_unfinalized',
      status: 'captured',
      amount: 10,
      currency: 'SAR',
      updatedAt: DateTime.utc(2026, 12, 12),
    ),
  ];

  @override
  Future<List<MoyasarSettlementRow>> loadSettlements({
    int offset = 0,
    DateTime? dateFrom,
    DateTime? dateToExclusive,
    String? branchId,
  }) async => [
    MoyasarSettlementRow(
      settlementId: '3fa85f64-5717-4562-b3fc-2c963f66afa6',
      paymentId: 'a6fc1e70-d080-4eb7-9570-9d6e5a267b9e',
      status: 'discrepancy',
      lineType: 'payment',
      currency: 'SAR',
      paymentAmountMinor: 1000,
      netAmountMinor: 960,
      feeMinor: 40,
      taxMinor: 5,
      openIssues: 1,
      branchId: 'branch-0001',
      settlementAt: DateTime.utc(2026, 12, 12),
      settlementNetMinor: 960,
      settlementFeeMinor: 40,
      settlementTaxMinor: 5,
      settlementCount: 1,
    ),
  ];

  @override
  Future<List<MoyasarUnsettledPayment>> loadUnsettled() async => [
    MoyasarUnsettledPayment(
      paymentId: 'b6fc1e70-d080-4eb7-9570-9d6e5a267b9e',
      amount: 15,
      currency: 'SAR',
      createdAt: DateTime.utc(2026, 12, 1),
    ),
  ];

  @override
  Future<MoyasarControlStatus> loadControlStatus() async {
    controlStatusCalls++;
    return const MoyasarControlStatus(
      mode: 'sandbox',
      credentialsConfigured: true,
      configurationVerifiedAt: null,
      methods: [],
      workers: [
        MoyasarWorkerStatus(name: 'reconcile', health: WorkerHealth.disabled),
      ],
      transactionCount: 2,
      refundCount: 1,
      settlementCount: 1,
      recoveryIssueCount: 0,
      settlementIssueCount: 0,
      webhookReceiptCount: 0,
      webhookFailureCount: 0,
      webhookDuplicateCount: 0,
      webhookVisible: true,
      webhookReceipts: [],
      notificationPendingCount: 0,
      notificationEventCount: 0,
      notificationDeliveryCount: 0,
      notificationsActivated: false,
      suspended: false,
      suspensionReason: null,
      canManageMethods: false,
      canManageSuspension: false,
      canViewGlobalConfig: true,
      canViewAudit: true,
      webhookConfigured: true,
      merchantCapabilities: 'unknown',
    );
  }

  @override
  Future<void> requestRecheck(String paymentId) async {}
}

class _EndlessPages extends _Fixture {
  int calls = 0;
  @override
  Future<List<MoyasarSettlementRow>> loadSettlements({
    int offset = 0,
    DateTime? dateFrom,
    DateTime? dateToExclusive,
    String? branchId,
  }) async {
    calls++;
    return List.filled(500, (await super.loadSettlements()).single);
  }
}

void main() {
  test('CSV preserves Arabic, escaped quotes and monetary signs safely', () {
    final csv = utf8.decode(
      SettlementCsv.encode([
        ['فرع, "أ"', ' =1+1', '-2.35'],
      ]),
    );
    expect(csv, contains('"فرع, ""أ"""'));
    expect(csv, contains('"\' =1+1"'));
    expect(csv, contains('"-2.35"'));
  });
  test(
    'an endless settlement response fails without a partial export',
    () async {
      final repo = _EndlessPages();
      await expectLater(repo.exportSettlements(), throwsStateError);
      expect(repo.calls, 101);
    },
  );
  test('settlement minor units respect currency precision', () {
    expect(formatMoyasarMinor(960, 'SAR'), '9.60');
    expect(formatMoyasarMinor(960, 'JPY'), '960');
    expect(formatMoyasarMinor(960, 'KWD'), '0.960');
  });
  for (final language in [AppLanguage.english, AppLanguage.arabic]) {
    testWidgets(
      'financial recovery renders at phone width in ${language.code}',
      (tester) async {
        AppLocale.instance.debugSet(language);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          AppLocale.instance.debugSet(AppLanguage.english);
        });
        final key = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Directionality(
                textDirection: AppLocale.instance.textDirection,
                child: RepaintBoundary(
                  key: key,
                  child: MoyasarReliabilityPanel(repository: _Fixture()),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(S.moyasarRecoveryKind('paid_unfinalized')),
          findsWidgets,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(S.moyasarSettlementReport).first);
        await tester.pumpAndSettle();
        expect(find.textContaining('9.60'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(S.moyasarUnsettled).first);
        await tester.pumpAndSettle();
        expect(find.textContaining('b6fc1e70'), findsWidgets);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(S.paymentControlOverview).first);
        await tester.pumpAndSettle();
        expect(find.text(S.paymentControlFinancialActivity), findsOneWidget);
        expect(find.text(S.paymentControlTransactionsCount), findsOneWidget);
        expect(find.text('2'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final directory = Platform.environment['MOYASAR_UI_CAPTURE_DIR'];
        if (directory != null) {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('$directory/admin-recovery-${language.code}.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
        }
      },
    );
  }

  for (final language in AppLanguage.values) {
    for (final width in [390.0, 1280.0]) {
      testWidgets(
        'Payment Control Center responds at ${width.toInt()}px in ${language.code}',
        (tester) async {
          AppLocale.instance.debugSet(language);
          tester.view.physicalSize = Size(width, width < 500 ? 844 : 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            AppLocale.instance.debugSet(AppLanguage.english);
          });
          final key = GlobalKey();
          final fixture = _Fixture();
          await tester.pumpWidget(
            MaterialApp(
              home: RepaintBoundary(
                key: key,
                child: PaymentControlCenterPage(
                  payments: const [],
                  onPrint: (_) {},
                  reliabilityRepository: fixture,
                  reportPage: const Center(
                    child: Text('financial report fixture'),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text(S.paymentControlCenterTitle), findsOneWidget);
          expect(find.text(S.paymentControlFinancialActivity), findsOneWidget);
          expect(find.text('financial report fixture'), findsNothing);
          final methodsDestination = find.text(S.paymentControlMethods).first;
          await tester.ensureVisible(methodsDestination);
          await tester.tap(methodsDestination);
          await tester.pumpAndSettle();
          expect(find.text(S.paymentControlMethods), findsWidgets);
          final operationsDestination = find
              .text(S.paymentControlOperations)
              .first;
          await tester.ensureVisible(operationsDestination);
          await tester.tap(operationsDestination);
          await tester.pumpAndSettle();
          expect(fixture.controlStatusCalls, 3);
          expect(find.text(S.paymentControlLoadFailed), findsNothing);
          expect(find.text(S.paymentControlWebhookHealth), findsOneWidget);
          expect(find.text(S.paymentControlWorkerHealthy), findsNothing);
          expect(tester.takeException(), isNull);
          final reportsDestination = find.text(S.paymentControlReports).first;
          await tester.ensureVisible(reportsDestination);
          await tester.tap(reportsDestination);
          await tester.pumpAndSettle();
          expect(find.text('financial report fixture'), findsOneWidget);
          final directory = Platform.environment['MOYASAR_UI_CAPTURE_DIR'];
          if (directory != null) {
            final boundary =
                key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File('$directory/payment-control-${width.toInt()}.png')
                .writeAsBytes(bytes!.buffer.asUint8List());
          }
        },
      );
    }
  }
}
