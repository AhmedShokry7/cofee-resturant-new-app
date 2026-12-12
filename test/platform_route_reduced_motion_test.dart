import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('standard Material routes keep normal duration by default', (
    tester,
  ) async {
    final route = MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('destination'),
        ),
      ),
    );

    await tester.pumpWidget(_app(route));
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(route.animation!.status, AnimationStatus.forward);

    await tester.pump(route.transitionDuration);
    expect(route.animation!.status, AnimationStatus.completed);
  });

  testWidgets('standard Material routes honor system reduced motion', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    expect(
      tester.binding.platformDispatcher.accessibilityFeatures.disableAnimations,
      isTrue,
    );

    final route = MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('destination'),
        ),
      ),
    );

    await tester.pumpWidget(_app(route));

    await tester.tap(find.text('open'));
    await tester.pump();
    expect(route.animation!.status, AnimationStatus.forward);

    await tester.pump(const Duration(milliseconds: 100));
    expect(route.animation!.status, AnimationStatus.completed);
    expect(find.text('destination'), findsOneWidget);

    await tester.tap(find.text('destination'));
    await tester.pump();
    expect(route.animation!.status, AnimationStatus.reverse);

    await tester.pump(const Duration(milliseconds: 100));
    expect(route.animation!.status, AnimationStatus.dismissed);
    expect(find.text('open'), findsOneWidget);
  });
}

Widget _app(MaterialPageRoute<void> route) => MaterialApp(
  theme: ThemeData(platform: TargetPlatform.android),
  home: Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => Navigator.of(context).push(route),
        child: const Text('open'),
      ),
    ),
  ),
);
