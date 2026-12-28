import 'dart:convert';
import 'dart:io';
import 'dart:math';

const source = '.tmp/performance-20261226';
const destination = 'docs/performance/20261226';
dynamic read(String path) =>
    jsonDecode(File(path).readAsStringSync().replaceFirst('\uFEFF', ''));
Map<String, num> phases(Map c) => {
  'dns': c['dns'] * 1000,
  'tcp': (c['connect'] - c['dns']) * 1000,
  'tls': (c['tls'] - c['connect']) * 1000,
  'firstByte': (c['ttfb'] - c['tls']) * 1000,
  'download': (c['total'] - c['ttfb']) * 1000,
  'ttfb': c['ttfb'] * 1000,
  'total': c['total'] * 1000,
};
num percentile(List<num> values, double p) {
  final sorted = [...values]..sort();
  return sorted[max(0, (sorted.length * p).ceil() - 1)];
}

void main() {
  Directory('$destination/evidence').createSync(recursive: true);
  final samples = <Map<String, dynamic>>[];
  for (final r in read('$source/jazan-regions.json') as List) {
    samples.add({
      'kind': 'regional_proxy',
      'city': 'Jazan',
      'region': r['region'],
      'round': r['round'],
      'utc': r['utc'],
      'httpStatus': r['cumulativeSeconds']['status'],
      'transportExit': r['curlExit'],
      'timingsMs': phases(r['cumulativeSeconds']),
    });
  }
  for (final r in read('$source/regions/samples.json') as List) {
    final t = r['timings'] as Map;
    samples.add({
      'kind': 'regional_proxy',
      'city': r['city'],
      'region': r['region'],
      'round': r['round'],
      'utc': r['createdAt'],
      'httpStatus': r['httpStatus'],
      'status': r['status'],
      'probeId': r['id'],
      'network': r['network'],
      'asn': r['asn'],
      'timingsMs': {
        ...t,
        'ttfb': t['dns'] + t['tcp'] + t['tls'] + t['firstByte'],
      },
    });
  }
  for (final r in read('$source/saudi-catalog.json') as List) {
    final t = r['timings'] as Map;
    samples.add({
      'kind': 'production_catalog',
      'city': r['city'],
      'region': 'Seoul',
      'round': r['round'],
      'utc': r['createdAt'],
      'httpStatus': r['httpStatus'],
      'probeId': r['id'],
      'network': r['network'],
      'asn': r['asn'],
      'timingsMs': {
        ...t,
        'ttfb': t['dns'] + t['tcp'] + t['tls'] + t['firstByte'],
      },
    });
  }
  if (File('$source/jazan-catalog.json').existsSync()) {
    final data = read('$source/jazan-catalog.json');
    for (final r in data['raw'] as List) {
      samples.add({
        'kind': 'production_catalog',
        'city': 'Jazan',
        'region': 'Seoul',
        'utc': data['utc'],
        'httpStatus': r['status'],
        'timingsMs': phases(r),
      });
    }
  }
  final groups = <String, List<Map<String, dynamic>>>{};
  for (final r in samples) {
    groups
        .putIfAbsent('${r['kind']}|${r['city']}|${r['region']}', () => [])
        .add(r);
  }
  final summary = <Map<String, dynamic>>[];
  final md = StringBuffer(
    '# Network measurements\n\nAll values in milliseconds; nearest-rank percentiles. DNS/TCP/TLS/first-byte wait/download are per-sample phases, not differences of percentiles. First-byte wait includes request transit, server work and response transit; it is not database execution time.\n\n',
  );
  for (final kind in ['regional_proxy', 'production_catalog']) {
    md.writeln(
      '## $kind\n\n| City | Region | n | DNS p50/95/99 | TCP p50/95/99 | TLS p50/95/99 | Wait p50/95/99 | Transfer p50/95/99 | TTFB p50/95/99 | Total p50/95/99 |\n|---|---|---:|---|---|---|---|---|---|---|',
    );
    for (final key in groups.keys.where((k) => k.startsWith(kind))) {
      final rows = groups[key]!;
      final stats = <String, Map<String, num>>{};
      for (final metric in [
        'dns',
        'tcp',
        'tls',
        'firstByte',
        'download',
        'ttfb',
        'total',
      ]) {
        final v = [for (final r in rows) r['timingsMs'][metric] as num];
        stats[metric] = {
          'p50': percentile(v, .5),
          'p95': percentile(v, .95),
          'p99': percentile(v, .99),
        };
      }
      summary.add({
        'kind': kind,
        'city': rows.first['city'],
        'region': rows.first['region'],
        'n': rows.length,
        'metricsMs': stats,
        'httpStatuses': rows.map((r) => r['httpStatus']).toSet().toList(),
      });
      md.writeln(
        '| ${rows.first['city']} | ${rows.first['region']} | ${rows.length} | ${stats.values.map((s) => s.values.map((v) => v.toStringAsFixed(1)).join('/')).join(' | ')} |',
      );
    }
    md.writeln();
  }
  const encoder = JsonEncoder.withIndent('  ');
  File('$destination/evidence/network-samples.json')
      .writeAsStringSync(encoder.convert(samples));
  File('$destination/evidence/network-summary.json')
      .writeAsStringSync(encoder.convert(summary));
  File('$destination/NETWORK_MEASUREMENTS.md').writeAsStringSync(md.toString());
  for (final row in summary) {
    stdout.writeln(
      '${row['kind']} ${row['city']} ${row['region']}: ${row['metricsMs']['total']}',
    );
  }
}
