import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/startup/startup_logging.dart';

void main() {
  test('guarded startup failures omit exception messages from logs', () async {
    final previousDebugPrint = debugPrint;
    final messages = <String>[];
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };
    addTearDown(() => debugPrint = previousDebugPrint);

    await runGuarded('Session.read', () async {
      throw StateError('private customer input');
    });

    final output = messages.join('\n');
    expect(output, contains('[Session.read] StateError'));
    expect(output, isNot(contains('private customer input')));
  });
}
