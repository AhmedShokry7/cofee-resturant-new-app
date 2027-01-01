import 'package:flutter/services.dart';

/// One snapshot per operation. No background polling or persistent worker.
class AndroidBudget {
  const AndroidBudget(
    this.available,
    this.blocked,
    this.saving,
    this.storage,
    this.directory,
  );
  final int available, storage;
  final bool blocked, saving;
  final String directory;
  static Future<AndroidBudget> read() async {
    final values = await const MethodChannel('admin/device_ai')
        .invokeMapMethod<String, dynamic>('budget');
    if (values == null) throw StateError('Resource information unavailable');
    return AndroidBudget(
      values['available'] as int,
      values['blocked'] as bool,
      values['saving'] as bool,
      values['storage'] as int,
      values['directory'] as String,
    );
  }
}

class AndroidProcessSample {
  const AndroidProcessSample({
    required this.pssKb,
    required this.nativeHeapBytes,
    required this.javaHeapUsedBytes,
    required this.cpuMs,
    required this.threads,
    required this.thermalStatus,
    required this.batteryPercent,
  });

  final int pssKb;
  final int nativeHeapBytes;
  final int javaHeapUsedBytes;
  final int cpuMs;
  final int threads;
  final int thermalStatus;
  final int batteryPercent;

  static Future<AndroidProcessSample> read() async {
    final values = await const MethodChannel('admin/device_ai')
        .invokeMapMethod<String, dynamic>('sample');
    if (values == null) throw StateError('Process sample unavailable');
    int number(String key) => (values[key] as num).toInt();
    return AndroidProcessSample(
      pssKb: number('pss_kb'),
      nativeHeapBytes: number('native_heap_bytes'),
      javaHeapUsedBytes: number('java_heap_used_bytes'),
      cpuMs: number('cpu_ms'),
      threads: number('threads'),
      thermalStatus: number('thermal_status'),
      batteryPercent: number('battery_percent'),
    );
  }

  @override
  String toString() =>
      'PSS=${pssKb}KB native=${nativeHeapBytes}B java=$javaHeapUsedBytes'
      'B cpu=${cpuMs}ms threads=$threads '
      'thermal=$thermalStatus battery=$batteryPercent%';
}
