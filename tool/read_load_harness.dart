import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// A bounded, reusable-connection HTTP harness for local diagnostics.
///
/// This harness intentionally has no built-in production endpoints or project
/// credentials. Each request starts only after the global pacing slot is
/// available. It records scheduler delay separately from connection/request,
/// response-header, and body timing, performs no retries, and closes the client
/// on the first failed/slow response.
class ReadLoadHarness {
  ReadLoadHarness({HttpClient? client, Random? random})
    : _client = client ?? HttpClient(),
      _random = random ?? Random();

  final HttpClient _client;
  final Random _random;
  final Stopwatch _clock = Stopwatch();
  final List<LoadSample> _samples = [];
  final Object _lock = Object();
  int _issued = 0;
  int _reserved = 0;
  int _completed = 0;
  int _bytes = 0;
  int _nextSlotMicros = 0;
  bool _stopped = false;
  Object? _abortReason;

  Future<LoadRunResult> run({
    required Uri uri,
    required int virtualUsers,
    required double maxRequestsPerSecond,
    required int durationSeconds,
    required int requestCap,
    required int responseByteCap,
    required Duration requestTimeout,
    required Duration minThinkTime,
    required Duration maxThinkTime,
    String method = 'GET',
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    if (virtualUsers < 1 ||
        virtualUsers > 100 ||
        maxRequestsPerSecond <= 0 ||
        durationSeconds < 1 ||
        requestCap < 1 ||
        responseByteCap < 1 ||
        minThinkTime < Duration.zero ||
        maxThinkTime < minThinkTime ||
        !{'GET', 'POST'}.contains(method.toUpperCase())) {
      throw ArgumentError('Invalid load limits.');
    }
    if (uri.scheme != 'http' && uri.scheme != 'https') {
      throw ArgumentError.value(uri, 'uri', 'HTTP(S) required');
    }

    _clock.start();
    _client.maxConnectionsPerHost = virtualUsers;
    final deadline = Duration(seconds: durationSeconds).inMicroseconds;
    final interval = (Duration.microsecondsPerSecond / maxRequestsPerSecond)
        .round();
    await Future.wait([
      for (var user = 0; user < virtualUsers; user++)
        _worker(
          user,
          uri: uri,
          deadline: deadline,
          interval: interval,
          requestCap: requestCap,
          responseByteCap: responseByteCap,
          requestTimeout: requestTimeout,
          minThinkTime: minThinkTime,
          maxThinkTime: maxThinkTime,
          method: method.toUpperCase(),
          headers: headers,
          body: body,
        ),
    ]);
    _client.close(force: _stopped);
    return LoadRunResult(
      samples: List.unmodifiable(_samples),
      issued: _issued,
      completed: _completed,
      responseBytes: _bytes,
      aborted: _stopped,
      abortReason: _abortReason?.toString(),
    );
  }

  Future<void> _worker(
    int user, {
    required Uri uri,
    required int deadline,
    required int interval,
    required int requestCap,
    required int responseByteCap,
    required Duration requestTimeout,
    required Duration minThinkTime,
    required Duration maxThinkTime,
    required String method,
    required Map<String, String> headers,
    required Object? body,
  }) async {
    while (!_stopped && _clock.elapsedMicroseconds < deadline) {
      final thinkRange =
          maxThinkTime.inMicroseconds - minThinkTime.inMicroseconds;
      final think =
          minThinkTime.inMicroseconds +
          (_random.nextDouble() * (thinkRange + 1)).floor();
      if (think > 0) await Future<void>.delayed(Duration(microseconds: think));
      if (_stopped || _clock.elapsedMicroseconds >= deadline) break;

      final scheduled = _reserveSlot(interval, requestCap, deadline);
      if (scheduled == null) break;
      final delay = scheduled - _clock.elapsedMicroseconds;
      if (delay > 0) await Future<void>.delayed(Duration(microseconds: delay));
      if (_stopped || _clock.elapsedMicroseconds >= deadline) break;
      await _send(
        user,
        uri: uri,
        scheduledAt: scheduled,
        requestTimeout: requestTimeout,
        responseByteCap: responseByteCap,
        method: method,
        headers: headers,
        body: body,
      );
    }
  }

  int? _reserveSlot(int interval, int requestCap, int deadline) {
    if (_stopped || _reserved >= requestCap) return null;
    final now = _clock.elapsedMicroseconds;
    final slot = max(now, _nextSlotMicros);
    if (slot >= deadline) return null;
    _reserved++;
    _nextSlotMicros = slot + interval;
    return slot;
  }

  Future<void> _send(
    int user, {
    required Uri uri,
    required int scheduledAt,
    required Duration requestTimeout,
    required int responseByteCap,
    required String method,
    required Map<String, String> headers,
    required Object? body,
  }) async {
    final start = _clock.elapsedMicroseconds;
    _issued++;
    final sample = LoadSample(
      user: user,
      scheduledAtMicros: scheduledAt,
      startedAtMicros: start,
      scheduledDelayMicros: start - scheduledAt,
    );
    HttpClientRequest? request;
    HttpClientResponse? response;
    var phase = 'socket_queue_or_connect';
    try {
      request = await _client.openUrl(method, uri).timeout(requestTimeout);
      headers.forEach(request.headers.set);
      if (body != null) {
        request.headers.contentType ??= ContentType.json;
        request.write(body is String ? body : jsonEncode(body));
      }
      final closeAt = _clock.elapsedMicroseconds;
      phase = 'response_headers';
      response = await request.close().timeout(
        _remaining(start, requestTimeout),
        onTimeout: () {
          request!.abort(TimeoutException('response headers timeout'));
          throw TimeoutException('response headers timeout');
        },
      );
      sample
        ..statusCode = response.statusCode
        ..localPort = response.connectionInfo?.localPort
        ..headersMicros = _clock.elapsedMicroseconds - closeAt;
      phase = 'response_body';
      final received = Completer<int>();
      var bodyBytes = 0;
      final subscription = response.listen(
        (chunk) => bodyBytes += chunk.length,
        onError: received.completeError,
        onDone: () => received.complete(bodyBytes),
        cancelOnError: true,
      );
      try {
        sample.responseBytes = await received.future.timeout(
          _remaining(start, requestTimeout),
        );
      } on TimeoutException {
        await subscription.cancel();
        throw TimeoutException('response body timeout');
      }
      sample.bodyMicros =
          _clock.elapsedMicroseconds - closeAt - sample.headersMicros!;
      if (sample.responseBytes! > responseByteCap - _bytes) {
        throw StateError('response byte cap reached');
      }
      _bytes += sample.responseBytes!;
      _completed++;
      _samples.add(sample..totalMicros = _clock.elapsedMicroseconds - start);
      if (sample.statusCode! < 200 || sample.statusCode! >= 300) {
        throw HttpException('HTTP ${sample.statusCode}');
      }
    } catch (error) {
      sample
        ..phase = phase
        ..error = error.toString()
        ..totalMicros = _clock.elapsedMicroseconds - start;
      _samples.add(sample);
      _stopped = true;
      _abortReason ??= error;
      request?.abort(error);
      _client.close(force: true);
    }
  }

  Duration _remaining(int start, Duration timeout) {
    final remaining =
        timeout.inMicroseconds - (_clock.elapsedMicroseconds - start);
    if (remaining <= 0) throw TimeoutException('request deadline exceeded');
    return Duration(microseconds: remaining);
  }
}

class LoadSample {
  LoadSample({
    required this.user,
    required this.scheduledAtMicros,
    required this.startedAtMicros,
    required this.scheduledDelayMicros,
  });
  final int user;
  final int scheduledAtMicros;
  final int startedAtMicros;
  final int scheduledDelayMicros;
  int? statusCode;
  int? headersMicros;
  int? bodyMicros;
  int? totalMicros;
  int? responseBytes;
  String? phase;
  int? localPort;
  String? error;
}

class LoadRunResult {
  const LoadRunResult({
    required this.samples,
    required this.issued,
    required this.completed,
    required this.responseBytes,
    required this.aborted,
    required this.abortReason,
  });
  final List<LoadSample> samples;
  final int issued;
  final int completed;
  final int responseBytes;
  final bool aborted;
  final String? abortReason;
}
