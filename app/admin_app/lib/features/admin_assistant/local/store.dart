import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'android_budget.dart';

import 'package:crypto/crypto.dart';
import 'package:disk_space_plus/disk_space_plus.dart';
import 'package:ffi/ffi.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

bool get supported => [
  Abi.windowsX64,
  Abi.androidArm64,
  Abi.androidX64,
  Abi.iosArm64,
  Abi.macosArm64,
  Abi.macosX64,
  Abi.linuxX64,
].contains(Abi.current());
int get threads => (Platform.numberOfProcessors ~/ 2).clamp(1, 4);
Future<int?> freeRam() async {
  if (Platform.isWindows) {
    final status = calloc<Uint64>(8);
    try {
      status[0] = 64;
      final ok = DynamicLibrary.open('kernel32.dll')
          .lookupFunction<
            Int32 Function(Pointer<Uint64>),
            int Function(Pointer<Uint64>)
          >('GlobalMemoryStatusEx')(status);
      if (ok != 0) return status[2];
    } finally {
      calloc.free(status);
    }
  }
  if (Platform.isAndroid) {
    final snap = await AndroidBudget.read();
    return snap.blocked ? 0 : snap.available;
  }
  if (Platform.isLinux) {
    final info = await File('/proc/meminfo').readAsString();
    final value = RegExp(r'MemAvailable:\s+(\d+)').firstMatch(info);
    if (value != null) return int.parse(value[1]!) * 1024;
  }
  if (Platform.isIOS || Platform.isMacOS) {
    try {
      return DynamicLibrary.process()
          .lookupFunction<Uint64 Function(), int Function()>(
            'os_proc_available_memory',
          )();
    } on ArgumentError {
      return null;
    }
  }
  return null;
}

Future<void> checkBudget(Model m) async {
  final ram = await freeRam();
  if (!supported || ram == null || ram < m.bytes + 805306368) {
    throw StateError('Insufficient memory');
  }
}

Future<File> target(Model m) async {
  final dir = Platform.isAndroid
      ? (await AndroidBudget.read()).directory
      : (await getApplicationSupportDirectory()).path;
  return File('$dir/ai-${m.digest}.gguf');
}

final Map<String, DateTime> _verifiedFiles = {};

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest digest) => value = digest;

  @override
  void close() {}
}

Future<bool> verify(File f, Model m, {bool Function()? cancelled}) async =>
    (await verifyDetailed(f, m, cancelled: cancelled)).valid;

Future<IntegrityReport> verifyDetailed(
  File f,
  Model m, {
  bool Function()? cancelled,
}) async {
  final total = Stopwatch()..start();
  IntegrityReport report(
    bool valid, {
    bool hashed = false,
    int bytes = 0,
    Duration fileRead = Duration.zero,
  }) => IntegrityReport(
    valid: valid,
    fullHash: hashed,
    bytesRead: bytes,
    elapsed: total.elapsed,
    fileRead: fileRead,
  );
  if (cancelled?.call() ?? false) return report(false);
  if (!await f.exists()) return report(false);
  final stat = await f.stat();
  if (stat.size != m.bytes) {
    _verifiedFiles.remove(f.path);
    return report(false);
  }
  if (_verifiedFiles[f.path] == stat.modified) return report(true);
  final sink = _DigestSink();
  final converter = sha256.startChunkedConversion(sink);
  var closed = false;
  var bytesRead = 0;
  final fileRead = Stopwatch()..start();
  try {
    await for (final chunk in f.openRead()) {
      if (cancelled?.call() ?? false) {
        fileRead.stop();
        return report(
          false,
          hashed: true,
          bytes: bytesRead,
          fileRead: fileRead.elapsed,
        );
      }
      bytesRead += chunk.length;
      converter.add(chunk);
    }
    fileRead.stop();
    if (cancelled?.call() ?? false) {
      return report(
        false,
        hashed: true,
        bytes: bytesRead,
        fileRead: fileRead.elapsed,
      );
    }
    converter.close();
    closed = true;
  } finally {
    if (fileRead.isRunning) fileRead.stop();
    if (!closed) converter.close();
  }
  final finalStat = await f.stat();
  final unchanged =
      finalStat.size == stat.size && finalStat.modified == stat.modified;
  final valid = unchanged && sink.value?.toString() == m.digest;
  if (valid) {
    _verifiedFiles[f.path] = stat.modified;
  } else {
    _verifiedFiles.remove(f.path);
  }
  return report(
    valid,
    hashed: true,
    bytes: bytesRead,
    fileRead: fileRead.elapsed,
  );
}

Future<void> _rememberVerifiedMove(File source, File destination) async {
  _verifiedFiles.remove(source.path);
  _verifiedFiles[destination.path] = (await destination.stat()).modified;
}

int _windowsFreeSpace(String dir) {
  final path = dir.toNativeUtf16();
  final result = calloc<Uint64>();
  try {
    final ok = DynamicLibrary.open('kernel32.dll')
        .lookupFunction<
          Int32 Function(
            Pointer<Utf16>,
            Pointer<Uint64>,
            Pointer<Uint64>,
            Pointer<Uint64>,
          ),
          int Function(
            Pointer<Utf16>,
            Pointer<Uint64>,
            Pointer<Uint64>,
            Pointer<Uint64>,
          )
        >('GetDiskFreeSpaceExW')(path, result, nullptr, nullptr);
    if (ok == 0) throw StateError('Storage unavailable');
    return result.value;
  } finally {
    malloc.free(path);
    calloc.free(result);
  }
}

int _posixFreeSpace(String dir) {
  final path = dir.toNativeUtf8();
  final values = calloc<Uint64>(32);
  try {
    final libc = Platform.isLinux
        ? DynamicLibrary.open('libc.so.6')
        : DynamicLibrary.process();
    final result = libc
        .lookupFunction<
          Int32 Function(Pointer<Utf8>, Pointer<Uint64>),
          int Function(Pointer<Utf8>, Pointer<Uint64>)
        >('statvfs')(path, values);
    if (result != 0) throw StateError('Storage unavailable');
    final fragmentSize = values[1] == 0 ? values[0] : values[1];
    return values[4] * fragmentSize;
  } finally {
    malloc.free(path);
    calloc.free(values);
  }
}

class Store {
  HttpClient? client;
  bool stopped = false;
  void cancel() {
    stopped = true;
    client?.close(force: true);
  }

  Future<void> remove(Model m) async {
    final f = await target(m);
    _verifiedFiles.remove(f.path);
    for (final item in [f, File('${f.path}.part')]) {
      if (await item.exists()) await item.delete();
    }
  }

  Future<void> install(Model m, void Function(double) progress) async {
    await checkBudget(m);
    final f = await target(m);
    if (await verify(f, m, cancelled: () => stopped)) return;
    if (await f.exists()) await f.delete();
    final part = File('${f.path}.part');
    var offset = await part.exists() ? await part.length() : 0;
    if (offset >= m.bytes) {
      if (await verify(part, m, cancelled: () => stopped)) {
        if (!stopped) {
          await part.rename(f.path);
          await _rememberVerifiedMove(part, f);
        }
        return;
      }
      await part.delete();
      offset = 0;
    }
    int? free;
    if (Platform.isAndroid) free = (await AndroidBudget.read()).storage;
    if (Platform.isWindows) free = _windowsFreeSpace(f.parent.path);
    if (Platform.isIOS) {
      free =
          ((await DiskSpacePlus().getFreeDiskSpaceForPath(f.parent.path) ?? 0) *
                  1048576)
              .floor();
    }
    if (Platform.isLinux || Platform.isMacOS) {
      free = _posixFreeSpace(f.parent.path);
    }
    if (free != null && free < m.bytes - offset + 67108864) {
      throw StateError('Storage');
    }
    if (stopped) return;
    final http = client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await http.getUrl(m.uri);
      if (offset > 0) req.headers.set('Range', 'bytes=$offset-');
      final response = await req.close().timeout(const Duration(seconds: 45));
      if (response.statusCode == 200) {
        offset = 0;
      } else if (response.statusCode != 206 ||
          response.headers.value('content-range') !=
              'bytes $offset-${m.bytes - 1}/${m.bytes}') {
        throw const HttpException('Range');
      }
      final out = await part.open(
        mode: offset == 0 ? FileMode.write : FileMode.append,
      );
      try {
        await for (final chunk in response.timeout(
          const Duration(seconds: 45),
        )) {
          if (stopped) return;
          offset += chunk.length;
          if (offset > m.bytes) throw const FormatException();
          await out.writeFrom(chunk);
          progress(offset / m.bytes);
        }
      } finally {
        await out.close();
      }
      if (stopped) return;
      if (!await verify(part, m, cancelled: () => stopped)) {
        await part.delete();
        throw const FormatException('Digest');
      }
      if (!stopped) {
        await part.rename(f.path);
        await _rememberVerifiedMove(part, f);
      }
    } finally {
      http.close(force: true);
      client = null;
    }
  }
}
