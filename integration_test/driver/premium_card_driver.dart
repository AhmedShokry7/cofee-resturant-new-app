import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  await Directory('artifacts/animated_credit_card/runtime')
      .create(recursive: true);
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      final file = File('artifacts/animated_credit_card/runtime/$name.png');
      await file.writeAsBytes(bytes, flush: true);
      return true;
    },
  );
}
