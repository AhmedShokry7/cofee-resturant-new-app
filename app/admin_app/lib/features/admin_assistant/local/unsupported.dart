import 'native.dart';
import 'models.dart';

const supported = false;
const threads = 1;
Future<bool> installed(Model m) async => false;
Future<LocalEngine> prepare(Model m, bool Function() cancelled) async =>
    throw UnsupportedError('Native inference');
Future<void> loadEngine(LocalEngine engine, Model m, int n) async =>
    throw UnsupportedError('Native inference');

class Store {
  void cancel() {}
  Future<void> install(Model m, void Function(double) progress) async =>
      throw UnsupportedError('Native inference');
  Future<void> remove(Model m) async =>
      throw UnsupportedError('Native inference');
}
