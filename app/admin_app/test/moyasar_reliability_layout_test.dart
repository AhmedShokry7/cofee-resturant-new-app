import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/payments/data/repositories/moyasar_reliability_repository.dart';
import 'package:admin_app/features/payments/presentation/widgets/moyasar_reliability_panel.dart';

class _Fixture extends MoyasarReliabilityRepository {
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
  Future<void> requestRecheck(String paymentId) async {}
}

void main() {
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
}
