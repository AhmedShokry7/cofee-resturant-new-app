import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/payment/presentation/views/widgets/card_preview.dart';

import 'support/card_design_concepts.dart';

void main() {
  const viewport = Size(430, 1100);

  setUpAll(() async {
    final brandFont = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await brandFont.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });

  Future<void> renderConcept(
    WidgetTester tester,
    CardDesignConcept concept,
    String golden,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: CardDesignConceptPage(
          concept: concept,
          cardData: CardPreviewData.fromNumber('4242424242424242'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FRONT FACE'), findsOneWidget);
    expect(find.text('REVERSE'), findsOneWidget);
    expect(find.text('Cardholder name'), findsOneWidget);
    expect(find.text('Pay securely'), findsOneWidget);
    expect(find.text('•••• •••• •••• 4242'), findsOneWidget);
    expect(find.text('•••'), findsWidgets);
    await expectLater(
      find.byType(CardDesignConceptPage),
      matchesGoldenFile(golden),
    );
  }

  testWidgets('renders Signature Coffee concept', (tester) async {
    await renderConcept(
      tester,
      CardDesignConcept.signatureCoffee,
      'goldens/payment_card_concepts/signature_coffee.png',
    );
  });

  testWidgets('renders Premium Glass concept', (tester) async {
    await renderConcept(
      tester,
      CardDesignConcept.premiumGlass,
      'goldens/payment_card_concepts/premium_glass.png',
    );
  });

  testWidgets('renders Midnight Metal concept', (tester) async {
    await renderConcept(
      tester,
      CardDesignConcept.midnightMetal,
      'goldens/payment_card_concepts/midnight_metal.png',
    );
  });

  testWidgets('concept card flips by tap and swipe without card input data', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        home: CardDesignConceptPage(
          concept: CardDesignConcept.signatureCoffee,
          cardData: CardPreviewData.fromNumber('4242424242424242'),
        ),
      ),
    );

    final card = find.byKey(const ValueKey('front'));
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('reverse')), findsOneWidget);
    expect(find.text('4242'), findsNothing);

    await tester.drag(
      find.byKey(const ValueKey('reverse')),
      const Offset(-90, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('front')), findsOneWidget);
  });
}
