import 'package:admin_app/main.dart' as admin;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('startup overlaps preference reads and initial link lookup', (
    tester,
  ) async {
    final start = tester.binding.clock.now();
    Duration? elapsed;
    Future<void> read(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));
    final done = admin
        .initializeAdminPreferencesAndLinks(
          locale: () => read(40),
          theme: () => read(1),
          links: () => read(60),
        )
        .then((_) => elapsed = tester.binding.clock.now().difference(start));
    await tester.pump(const Duration(milliseconds: 110));
    await done;
    expect(elapsed, const Duration(milliseconds: 60));
  });
}
