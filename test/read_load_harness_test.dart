import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/read_load_harness.dart';

void main() {
  late HttpServer server;
  late int active;
  late int maxActive;
  late int requests;

  setUp(() async {
    active = 0;
    maxActive = 0;
    requests = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(() async {
      await for (final request in server) {
        requests++;
        active++;
        if (active > maxActive) maxActive = active;
        final slow = request.uri.path == '/slow';
        unawaited(() async {
          await Future<void>.delayed(Duration(milliseconds: slow ? 120 : 80));
          if (request.uri.path == '/error') {
            request.response.statusCode = HttpStatus.serviceUnavailable;
          }
          request.response.headers.contentType = ContentType.json;
          request.response.write('{"ok":true}');
          await request.response.close();
          active--;
        }());
      }
    }());
  });

  tearDown(() async => server.close(force: true));

  test(
    'fast responses obey request cap, pace, and reuse connections',
    () async {
      final result = await ReadLoadHarness().run(
        uri: Uri.parse('http://127.0.0.1:${server.port}/fast'),
        virtualUsers: 4,
        maxRequestsPerSecond: 50,
        durationSeconds: 2,
        requestCap: 8,
        responseByteCap: 4096,
        requestTimeout: const Duration(seconds: 1),
        minThinkTime: Duration.zero,
        maxThinkTime: Duration.zero,
      );

      expect(result.aborted, isFalse);
      expect(result.issued, 8);
      expect(result.completed, 8);
      expect(result.samples, hasLength(8));
      expect(result.responseBytes, greaterThan(0));
      expect(maxActive, greaterThan(1));
      expect(
        result.samples.every((sample) => sample.localPort != null),
        isTrue,
      );
      final ordered = [...result.samples]
        ..sort((a, b) => a.startedAtMicros.compareTo(b.startedAtMicros));
      for (var i = 1; i < ordered.length; i++) {
        expect(
          ordered[i].startedAtMicros - ordered[i - 1].startedAtMicros,
          greaterThanOrEqualTo(20000),
        );
      }
      expect(
        ordered.map((sample) => sample.localPort).toSet().length,
        lessThan(ordered.length),
      );
    },
  );

  test('slow response aborts at the deadline without retry', () async {
    final result = await ReadLoadHarness().run(
      uri: Uri.parse('http://127.0.0.1:${server.port}/slow'),
      virtualUsers: 2,
      maxRequestsPerSecond: 10,
      durationSeconds: 2,
      requestCap: 10,
      responseByteCap: 4096,
      requestTimeout: const Duration(milliseconds: 40),
      minThinkTime: Duration.zero,
      maxThinkTime: Duration.zero,
    );

    expect(result.aborted, isTrue);
    expect(result.issued, 1);
    expect(result.completed, 0);
    expect(
      result.samples.single.phase,
      anyOf('response_headers', 'response_body'),
    );
    expect(requests, 1);
  });

  test('non-success HTTP response is not counted as completed', () async {
    final result = await ReadLoadHarness().run(
      uri: Uri.parse('http://127.0.0.1:${server.port}/error'),
      virtualUsers: 1,
      maxRequestsPerSecond: 10,
      durationSeconds: 2,
      requestCap: 10,
      responseByteCap: 4096,
      requestTimeout: const Duration(seconds: 1),
      minThinkTime: Duration.zero,
      maxThinkTime: Duration.zero,
    );

    expect(result.aborted, isTrue);
    expect(result.issued, 1);
    expect(result.completed, 0);
    expect(result.samples.single.statusCode, HttpStatus.serviceUnavailable);
    expect(requests, 1);
  });

  test(
    'response byte cap aborts the active request and reports received bytes',
    () async {
      final result = await ReadLoadHarness().run(
        uri: Uri.parse('http://127.0.0.1:${server.port}/fast'),
        virtualUsers: 2,
        maxRequestsPerSecond: 10,
        durationSeconds: 2,
        requestCap: 10,
        responseByteCap: 4,
        requestTimeout: const Duration(seconds: 1),
        minThinkTime: Duration.zero,
        maxThinkTime: Duration.zero,
      );

      expect(result.aborted, isTrue);
      expect(result.issued, 1);
      expect(result.completed, 0);
      expect(result.responseBytes, greaterThan(4));
      expect(requests, 1);
    },
  );
}
