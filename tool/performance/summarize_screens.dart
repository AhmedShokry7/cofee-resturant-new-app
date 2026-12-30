import 'dart:convert';
import 'dart:io';
import 'dart:math';

void main(List<String> args) {
  if (args.length != 3) {
    throw ArgumentError('log path, app label, output prefix required');
  }
  final chunks = <int, Map<int, String>>{}, counts = <int, int>{};
  final pattern = RegExp(r'SCREEN_PERF_CHUNK (\d+) (\d+) (\d+) (.*)$');
  for (final line in File(args[0]).readAsLinesSync()) {
    final m = pattern.firstMatch(line);
    if (m == null) continue;
    final seq = int.parse(m[1]!), index = int.parse(m[2]!);
    counts[seq] = int.parse(m[3]!);
    chunks.putIfAbsent(seq, () => {})[index] = m[4]!;
  }
  final rows = <Map<String, dynamic>>[], failures = <String>[];
  for (final seq in chunks.keys.toList()..sort()) {
    try {
      final parts = chunks[seq]!;
      if (parts.length != counts[seq]) throw StateError('incomplete chunks');
      rows.add(
        jsonDecode([for (var i = 0; i < counts[seq]!; i++) parts[i]!].join())
            as Map<String, dynamic>,
      );
    } catch (error) {
      failures.add('sequence $seq: ${error.runtimeType}');
    }
  }
  num p(List values, double percentile) {
    if (values.isEmpty) return double.nan;
    final sorted = values.cast<num>().toList()..sort();
    return sorted[max(0, (sorted.length * percentile).ceil() - 1)];
  }

  final csv = StringBuffer(
    'app,route,navigation_samples,navigation_p50_ms,navigation_p95_ms,navigation_p99_ms,frames,ui_p95_ms,raster_p95_ms,frames_over_16_67_ms_pct,frames_over_8_33_ms_pct,rss_bytes,error_count\n',
  );
  for (final r in rows.where((r) => r['event'] == 'route')) {
    final nav = r['navigationToFrameSubmitMs'] as List,
        ui = r['uiMs'] as List,
        raster = r['rasterMs'] as List;
    double slow(double budget) => ui.isEmpty
        ? double.nan
        : 100 *
              List.generate(
                ui.length,
                (i) => max(ui[i] as num, raster[i] as num),
              ).where((t) => t > budget).length /
              ui.length;
    csv.writeln(
      [
        args[1],
        r['route'],
        nav.length,
        p(nav, .5),
        p(nav, .95),
        p(nav, .99),
        ui.length,
        p(ui, .95),
        p(raster, .95),
        slow(1000 / 60),
        slow(1000 / 120),
        r['rssBytes'],
        (r['errors'] as List).length,
      ].join(','),
    );
  }
  File('${args[2]}.json').writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({
      'app': args[1],
      'conditions': 'Profile Android x86_64 emulator; disconnected/preview repositories. Nav n=5 is exploratory; p95/p99 are maximum, not tail acceptance. Frame budget overruns are not measured dropped-frame percentage. No physical hardware or production populated screen verification.',
      'parseFailures': failures,
      'complete': rows.any((r) => r['event'] == 'complete'),
      'events': rows,
    }),
  );
  File('${args[2]}.csv').writeAsStringSync(csv.toString());
  stdout.writeln(
    '${args[1]}: ${rows.where((r) => r['event'] == 'route').length} routes, ${failures.length} parse failures, complete=${rows.any((r) => r['event'] == 'complete')}',
  );
}
