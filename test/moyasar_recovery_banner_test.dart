import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/payment/data/repositories/moyasar_recovery_repository.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/moyasar_recovery_banner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _RecoveryFixture extends MoyasarRecoveryRepository {
  _RecoveryFixture(this.url)
      : super(client: SupabaseClient('https://fixture.supabase.co', 'anon-fixture',
            authOptions: const AuthClientOptions(autoRefreshToken: false)));

  final String url;

  @override
  Future<List<MoyasarRecoverableAttempt>> recover() async => const [
        MoyasarRecoverableAttempt(
          paymentId: '55555555-5555-4555-8555-555555555555',
          status: 'pending',
          kind: 'checkout',
        ),
      ];

  @override
  String? transactionUrlFor(String paymentId) => url;
}

void main() {
  testWidgets('reopened checkout offers only a validated bank challenge URL',
      (tester) async {
    final captureKey = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RepaintBoundary(key: captureKey, child: MoyasarRecoveryBanner(
          repository: _RecoveryFixture('https://api.moyasar.com/v1/transactions/fixture'),
        )),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(S.paymentContinueAuthentication), findsOneWidget);
    final directory = Platform.environment['MOYASAR_UI_CAPTURE_DIR'];
    if (directory != null) {
      final boundary = captureKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$directory/customer-recovery.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    }

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MoyasarRecoveryBanner(
          key: const ValueKey('untrusted'),
          repository: _RecoveryFixture('https://attacker.example/transaction'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(S.paymentContinueAuthentication), findsNothing);
  });
}
