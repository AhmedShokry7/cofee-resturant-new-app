import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_recovery_repository.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/moyasar_recovery_banner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/toastification_test_setup.dart';

class _RecoveryFixture extends MoyasarRecoveryRepository {
  _RecoveryFixture(this.url)
    : super(
        client: SupabaseClient(
          'https://fixture.supabase.co',
          'anon-fixture',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final String url;
  bool failed = false;

  @override
  Future<List<MoyasarRecoverableAttempt>> recover() async => [
    if (failed)
      const MoyasarRecoverableAttempt(
        paymentId: 'other',
        status: 'finalized',
        kind: 'checkout',
      ),
    MoyasarRecoverableAttempt(
      paymentId: '55555555-5555-4555-8555-555555555555',
      status: failed ? 'failed' : 'pending',
      kind: 'checkout',
    ),
  ];

  @override
  String? transactionUrlFor(String paymentId) => url;
}

void main() {
  testWidgets(
    'blocked checkout rechecks without charging or showing unrelated orders',
    (tester) async {
      final repo = _RecoveryFixture('');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MoyasarRecoveryBanner(
              repository: repo,
              blockedAttempts: await repo.recover(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(S.paymentRecoveryPending), findsOneWidget);
      repo.failed = true;
      await tester.tap(find.text(S.retry));
      await tester.pumpAndSettle();
      expect(find.text(S.previousPaymentFailed), findsOneWidget);
      expect(find.text(S.paymentRecoveryCompleted), findsNothing);
    },
  );
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  testWidgets('failed challenge launch preserves the recovery action', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    var launches = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'launch');
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          expect(
            args['url'],
            'https://api.moyasar.com/v1/transactions/fixture',
          );
          launches++;
          return false;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: MoyasarRecoveryBanner(
              repository: _RecoveryFixture(
                'https://api.moyasar.com/v1/transactions/fixture',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.paymentContinueAuthentication));
    await tester.pumpAndSettle();

    expect(launches, 1);
    expect(find.text(S.paymentRetryLater), findsOneWidget);
    expect(find.text(S.paymentRecoveryPending), findsOneWidget);
    expect(find.text(S.paymentContinueAuthentication), findsOneWidget);
  });

  testWidgets('reopened checkout offers only a validated bank challenge URL', (
    tester,
  ) async {
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              key: captureKey,
              child: MoyasarRecoveryBanner(
                repository: _RecoveryFixture(
                  'https://api.moyasar.com/v1/transactions/fixture',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.paymentContinueAuthentication), findsOneWidget);
    final directory = Platform.environment['MOYASAR_UI_CAPTURE_DIR'];
    if (directory != null) {
      final boundary =
          captureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$directory/customer-recovery.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    }

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: MoyasarRecoveryBanner(
              key: const ValueKey('untrusted'),
              repository: _RecoveryFixture(
                'https://attacker.example/transaction',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(S.paymentContinueAuthentication), findsNothing);
  });
}
