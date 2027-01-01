import 'dart:io';

import 'android_budget.dart';
import 'native.dart';
import 'store.dart';
import 'models.dart';
export 'store.dart' show supported, threads, Store;

Future<bool> installed(Model m) async => (await target(m)).exists();
Future<LocalEngine> prepare(Model m, bool Function() cancelled) async {
  await checkBudget(m);
  if (cancelled()) throw StateError('Cancelled');
  final integrity = await verifyDetailed(
    await target(m),
    m,
    cancelled: cancelled,
  );
  if (!integrity.valid) {
    throw StateError('Verify installation');
  }
  if (cancelled()) throw StateError('Cancelled');
  return LocalEngine()..integrity = integrity;
}

Future<void> loadEngine(LocalEngine engine, Model m, int n) async {
  final path = (await target(m)).path;
  await checkBudget(m);
  final saving = Platform.isAndroid && (await AndroidBudget.read()).saving;
  await engine.load(path, saving ? 1 : n);
}
