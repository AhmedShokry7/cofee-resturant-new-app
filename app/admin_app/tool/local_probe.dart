import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:admin_app/features/admin_assistant/local/native.dart';

// GetProcessTimes reports kernel and user time in 100 ns units.
int cpu() {
  final lib = DynamicLibrary.open('kernel32.dll');
  final times = calloc<Uint64>(4);
  try {
    final ok = lib
        .lookupFunction<
          Int32 Function(
            IntPtr,
            Pointer<Uint64>,
            Pointer<Uint64>,
            Pointer<Uint64>,
            Pointer<Uint64>,
          ),
          int Function(
            int,
            Pointer<Uint64>,
            Pointer<Uint64>,
            Pointer<Uint64>,
            Pointer<Uint64>,
          )
        >('GetProcessTimes')(-1, times, times + 1, times + 2, times + 3);
    if (ok == 0) throw StateError('Process clock');
    return (times[2] + times[3]) ~/ 10000;
  } finally {
    calloc.free(times);
  }
}

Future<void> main(List<String> args) async {
  final sw = Stopwatch()..start();
  void report(String phase) => stdout.writeln(
    '$phase ${sw.elapsedMilliseconds} ${cpu()} ${ProcessInfo.currentRss}',
  );
  report('start');
  await Future<void>.delayed(const Duration(seconds: 2));
  report('idle');
  for (final cancel in [false, true]) {
    final engine = LocalEngine();
    try {
      await engine.load(args.single, 2);
      report('loaded');
      var output = '';
      await for (final chunk in engine.classify('اعرض الطلبات')) {
        output += chunk;
        if (cancel) {
          report('cancel');
          engine.cancel();
          break;
        }
      }
      if (!cancel) report(parseIntent(output).name);
    } finally {
      await engine.dispose();
      report('disposed');
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    report('idle');
  }
}
