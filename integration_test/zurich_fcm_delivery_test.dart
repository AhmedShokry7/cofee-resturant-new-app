import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Zurich Firebase device receives a real FCM message', (
    tester,
  ) async {
    const probeUrl = String.fromEnvironment('FCM_PROBE_URL');
    if (probeUrl.isEmpty) {
      throw StateError('FCM_PROBE_URL must point to the local test harness.');
    }
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: SizedBox.shrink(),
      ),
    );
    await Firebase.initializeApp();
    expect(Firebase.apps, isNotEmpty);
    expect(Firebase.app().options.projectId, 'new-coffee-zurich');
    // Match the production app's current token registration path.
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    expect(token, isNotNull);
    expect(token, isNotEmpty);

    final delivered = FirebaseMessaging.onMessage.first.timeout(
      const Duration(seconds: 45),
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(Uri.parse(probeUrl));
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({'token': token}));
      final response = await request.close();
      expect(response.statusCode, HttpStatus.ok);
      final result = jsonDecode(await response.transform(utf8.decoder).join());
      expect(result, isA<Map<String, dynamic>>());
      expect((result as Map<String, dynamic>)['accepted'], isTrue);
      final message = await delivered;
      expect(message.data['probe'], 'zurich-fcm-delivery');
    } finally {
      client.close(force: true);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
