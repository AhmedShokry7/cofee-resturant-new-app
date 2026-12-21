import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/data/model/card_brand.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/card_preview.dart';

Widget _screen({
  required String number,
  bool showBack = false,
  bool disableAnimations = true,
  bool enableMotion = true,
  Stream<Offset>? tiltEvents,
}) => MaterialApp(
  home: Scaffold(
    body: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Center(
        child: CardPreview(
          cardData: CardPreviewData.fromNumber(number),
          name: 'Ahmed Shokry',
          expiry: '12/30',
          showBackView: showBack,
          enableFloatingCard: enableMotion,
          tiltEvents: tiltEvents,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('renders one branded front with masked data and official logo', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(number: '4242 4242 4242 4242'));
    expect(find.text('•••• •••• •••• 4242'), findsOneWidget);
    expect(find.text('4242 4242 4242 4242'), findsNothing);
    expect(find.byType(AspectRatio), findsOneWidget);
    expect(find.text('AHMED SHOKRY'), findsOneWidget);
    expect(find.text('12/30'), findsOneWidget);
    expect(find.byKey(const ValueKey(CardBrand.visa)), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(2));
    expect(find.text('FRONT FACE'), findsNothing);
    expect(find.text('REVERSE'), findsNothing);
  });

  testWidgets('network classification and official logo update from prefix', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(number: '4'));
    expect(find.byKey(const ValueKey(CardBrand.visa)), findsOneWidget);
    expect(find.text('•••• •••• •••• ••••'), findsOneWidget);

    await tester.pumpWidget(_screen(number: '5555'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey(CardBrand.mastercard)), findsOneWidget);
    expect(find.text('•••• •••• •••• ••••'), findsOneWidget);
  });

  testWidgets('mada prefix switches to official mada logo without validation', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(number: '22337902'));
    expect(find.byKey(const ValueKey(CardBrand.mada)), findsOneWidget);
    expect(find.text('•••• •••• •••• ••••'), findsOneWidget);
  });

  testWidgets('CVV focus displays a reverse with masked security code', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(number: '4242424242424242', showBack: true),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('•••'), findsOneWidget);
    expect(find.text('4242 4242 4242 4242'), findsNothing);

    await tester.pumpWidget(_screen(number: '4242424242424242'));
    await tester.pumpAndSettle();
    expect(find.text('•••'), findsNothing);
    expect(find.text('•••• •••• •••• 4242'), findsOneWidget);
  });

  testWidgets('manual tap and horizontal swipe flip the single card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _screen(
        number: '4242424242424242',
        disableAnimations: false,
        enableMotion: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    final card = find.byType(CardPreview);
    await tester.tap(card);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('•••'), findsOneWidget);
    expect(find.text('4242 4242 4242 4242'), findsNothing);

    await tester.drag(card, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(find.text('•••'), findsNothing);
    expect(find.text('•••• •••• •••• 4242'), findsOneWidget);
  });

  testWidgets('reduced motion keeps CVV side state and stops the ticker', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        number: '4242424242424242',
        showBack: true,
        disableAnimations: true,
        enableMotion: true,
      ),
    );
    final tickerMode = tester.widget<TickerMode>(
      find.descendant(
        of: find.byType(CardPreview),
        matching: find.byType(TickerMode),
      ),
    );
    expect(tickerMode.enabled, isFalse);
    expect(find.text('•••'), findsOneWidget);
  });

  testWidgets('processing disables all preview movement immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(number: '4242424242424242', enableMotion: false),
    );
    final tickerMode = tester.widget<TickerMode>(
      find.descendant(
        of: find.byType(CardPreview),
        matching: find.byType(TickerMode),
      ),
    );
    expect(tickerMode.enabled, isFalse);
    expect(find.text('•••• •••• •••• 4242'), findsOneWidget);
  });

  testWidgets('background and resumed lifecycle suspend and restart motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(
        number: '4242424242424242',
        disableAnimations: false,
        enableMotion: true,
      ),
    );
    Finder motionMode() => find.descendant(
      of: find.byType(CardPreview),
      matching: find.byType(TickerMode),
    );

    expect(tester.widget<TickerMode>(motionMode()).enabled, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(tester.widget<TickerMode>(motionMode()).enabled, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(tester.widget<TickerMode>(motionMode()).enabled, isTrue);
  });

  testWidgets('device tilt subscription cancels on pause and disposal', (
    tester,
  ) async {
    var canceled = 0;
    final events = StreamController<Offset>.broadcast(
      onCancel: () => canceled++,
    );
    addTearDown(events.close);
    await tester.pumpWidget(
      _screen(
        number: '4242424242424242',
        disableAnimations: false,
        enableMotion: true,
        tiltEvents: events.stream,
      ),
    );
    expect(events.hasListener, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump();
    expect(events.hasListener, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(events.hasListener, isTrue);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('covered')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(events.hasListener, isFalse);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(events.hasListener, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(events.hasListener, isFalse);
    expect(canceled, greaterThanOrEqualTo(2));
  });
}
