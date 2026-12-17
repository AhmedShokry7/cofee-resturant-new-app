import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_tier_threshold.dart';
import 'package:admin_app/features/loyalty/domain/repositories/loyalty_repository.dart';
import 'package:admin_app/features/loyalty/presentation/widgets/loyalty_tier_dialog.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('tier thresholds save as localized lifetime values', (
    tester,
  ) async {
    List<AdminLoyaltyTierThreshold>? saved;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showLoyaltyTierDialog(
                context: context,
                tiers: const [
                  AdminLoyaltyTierThreshold(
                    tier: 'bronze',
                    sortOrder: 0,
                    minimumLifetimePoints: 0,
                  ),
                  AdminLoyaltyTierThreshold(
                    tier: 'silver',
                    sortOrder: 1,
                    minimumLifetimePoints: null,
                  ),
                  AdminLoyaltyTierThreshold(
                    tier: 'gold',
                    sortOrder: 2,
                    minimumLifetimePoints: null,
                  ),
                  AdminLoyaltyTierThreshold(
                    tier: 'platinum',
                    sortOrder: 3,
                    minimumLifetimePoints: null,
                  ),
                ],
                onSave: (tiers) async {
                  saved = tiers;
                  return LoyaltyTierSaveOutcome.saved;
                },
              ),
              child: const Text('Open tiers'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open tiers'));
    await tester.pumpAndSettle();
    for (final entry in const {
      'silver': '500',
      'gold': '1500',
      'platinum': '3000',
    }.entries) {
      final field = find.descendant(
        of: find.byKey(ValueKey('loyalty-tier-${entry.key}')),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(field, entry.value);
    }
    await tester.tap(find.text(S.loyaltyTierSave));
    await tester.pumpAndSettle();

    expect(saved?.map((tier) => tier.minimumLifetimePoints), [
      0,
      500,
      1500,
      3000,
    ]);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('tiers must increase from silver through platinum', (
    tester,
  ) async {
    var saveCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showLoyaltyTierDialog(
                context: context,
                tiers: const [],
                onSave: (_) async {
                  saveCalled = true;
                  return LoyaltyTierSaveOutcome.saved;
                },
              ),
              child: const Text('Open tiers'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open tiers'));
    await tester.pumpAndSettle();
    for (final entry in const {
      'silver': '500',
      'gold': '400',
      'platinum': '3000',
    }.entries) {
      final field = find.descendant(
        of: find.byKey(ValueKey('loyalty-tier-${entry.key}')),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(field, entry.value);
    }
    await tester.tap(find.text(S.loyaltyTierSave));
    await tester.pumpAndSettle();

    expect(saveCalled, isFalse);
    expect(find.text(S.loyaltyTierThresholdValidation), findsWidgets);
  });
}
