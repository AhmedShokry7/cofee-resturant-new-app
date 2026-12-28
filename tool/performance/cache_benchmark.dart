import 'dart:convert';
import 'dart:io';

import 'package:new_coffee/shared/utils/cache_manager.dart';

// Run as a compiled executable; this isolates cache CPU cost from Flutter,
// disk, network and rendering. It is not an application latency benchmark.
void main(List<String> args) {
  final cache = CacheManager();
  const iterations = 10000;
  const sampleCount = 100;
  final results = <Map<String, Object>>[];
  var checksum = 0;
  for (final size in [16, 128, CacheManager.maxEntries]) {
    cache.clear();
    final keys = List.generate(size, (i) => 'entry_$i');
    for (var i = 0; i < size; i++) {
      cache.set(keys[i], i, ttl: const Duration(hours: 1));
    }
    for (var i = 0; i < iterations; i++) {
      checksum += cache.get<int>(keys[i % size])!;
    }
    final samples = <double>[];
    for (var sample = 0; sample < sampleCount; sample++) {
      final watch = Stopwatch()..start();
      for (var i = 0; i < iterations; i++) {
        checksum += cache.get<int>(keys[i % size])!;
      }
      watch.stop();
      samples.add(watch.elapsedMicroseconds / iterations);
    }
    final sorted = [...samples]..sort();
    results.add({
      'entries': size,
      'samples': sampleCount,
      'readsPerSample': iterations,
      'unit': 'microseconds_per_read',
      'p50': sorted[49],
      'p95': sorted[94],
      'p99': sorted[98],
      'raw': samples,
    });
  }
  final report = const JsonEncoder.withIndent('  ').convert({
    'kind': 'AOT cache microbenchmark, not device/application latency',
    'runtime': Platform.version,
    'os': Platform.operatingSystemVersion,
    'utc': DateTime.now().toUtc().toIso8601String(),
    'percentiles':
        'nearest rank of 100 batches; each batch averages 10000 reads',
    'results': results,
    'checksum': checksum,
  });
  final outputs = args.where((arg) => arg != '--check').toList();
  if (outputs.isNotEmpty) File(outputs.single).writeAsStringSync('$report\n');
  stdout.writeln(report);
  if (args.contains('--check')) {
    final ratio =
        (results.last['p50'] as double) / (results.first['p50'] as double);
    // A relative scaling guard avoids hardware-specific nanosecond thresholds.
    // The removed full scan measured >13x; constant-time reads should stay flat.
    if (!ratio.isFinite || ratio > 4) {
      stderr.writeln('Cache read scaling regression: 512/16 entries = $ratio');
      exitCode = 1;
    }
  }
}
