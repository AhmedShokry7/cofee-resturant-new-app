// What the loyalty page says when the server refuses to answer.
//
// A wallet that could not be read looks identical to a customer with no points
// unless the page says otherwise, and the reward list is public reference data
// that a failed wallet read must not throw away.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toastification/toastification.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    as flutter_localizations
    show GlobalWidgetsLocalizations;

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/features/loyalty/data/model/reward_model.dart';
import 'package:new_coffee/features/loyalty/data/repositories/loyalty_repository.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/loyalty/presentation/views/loyalty_page.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';

import 'support/toastification_test_setup.dart';

class _LoyaltyRepositoryDouble implements LoyaltyRepository {
  _LoyaltyRepositoryDouble({
    this.rewards = const [],
    this.catalogError = false,
  });

  final List<RewardModel> rewards;

  /// Fails the wallet read on every call after the first, standing in for a
  /// session that expired between two loads.
  bool walletError = false;
  final bool catalogError;

  @override
  Future<LoyaltyCatalog> loadCatalog() async {
    if (catalogError) throw StateError('loyalty_rewards: permission denied');
    return LoyaltyCatalog(rewards: rewards);
  }

  @override
  Future<LoyaltyWallet?> loadWallet() async {
    if (walletError) throw StateError('user_points: permission denied');
    return LoyaltyWallet(balance: 100, tier: 'bronze', lifetimePoints: 100);
  }

  @override
  Future<int> redeemReward({required String rewardId, String? branchId}) =>
      Future.value(0);
}

final _reward = RewardModel(
  type: RewardTargetType.bundle,
  targetId: 'bundle-1',
  pointsCost: 50,
  id: 'r1',
  nameEn: 'Free bundle',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    resetToastificationForTest();
  });
  tearDown(resetToastificationForTest);

  Future<void> pumpPage(
    WidgetTester tester,
    LoyaltyCubit cubit, {
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(360, 690) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          locale: locale,
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            flutter_localizations.GlobalWidgetsLocalizations.delegate,
          ],
          home: BlocProvider.value(value: cubit, child: LoyaltyPage()),
          onGenerateRoute: (settings) => settings.name == MainPage.routeName
              ? MaterialPageRoute<void>(
                  builder: (_) => Text('destination:${settings.arguments}'),
                )
              : null,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets(
    'a refused wallet read is not shown as a customer with no points',
    (tester) async {
      final cubit = LoyaltyCubit(
        repository: _LoyaltyRepositoryDouble(catalogError: true),
      );
      addTearDown(cubit.close);

      await pumpPage(tester, cubit);

      expect(find.text(S.couldNotLoadLoyalty), findsOneWidget);
      expect(find.text(S.keepCollectingToUnlock), findsNothing);
      expect(find.text(S.yourBalance), findsNothing);
    },
  );

  testWidgets('an empty rewards list offers a localized path to the menu', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    final cubit = LoyaltyCubit(repository: _LoyaltyRepositoryDouble());
    addTearDown(cubit.close);

    await pumpPage(tester, cubit);

    expect(find.text(S.loyaltyNoRewards), findsOneWidget);
    expect(find.text(S.loyaltyBrowseMenu), findsOneWidget);
    await tester.tap(find.text(S.loyaltyBrowseMenu));
    await tester.pumpAndSettle();
    expect(find.text('destination:categories'), findsOneWidget);
  });

  testWidgets('the empty rewards action is readable in Arabic RTL', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = LoyaltyCubit(repository: _LoyaltyRepositoryDouble());
    addTearDown(cubit.close);

    await pumpPage(tester, cubit, locale: const Locale('ar'));

    expect(find.text('استكشف القائمة'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('استكشف القائمة'))),
      TextDirection.rtl,
    );
  });

  testWidgets('a failed refresh keeps the rewards and says what failed', (
    tester,
  ) async {
    final repository = _LoyaltyRepositoryDouble(rewards: [_reward]);
    final cubit = LoyaltyCubit(repository: repository);
    addTearDown(cubit.close);

    await pumpPage(tester, cubit);
    expect(find.text('Free bundle'), findsOneWidget);

    repository.walletError = true;
    await cubit.load();
    await tester.pumpAndSettle();

    expect(
      find.text('Free bundle'),
      findsOneWidget,
      reason: 'the reward list is reference data, not part of the wallet',
    );
    expect(find.text(S.couldNotRefreshWallet), findsOneWidget);
    expect(
      find.textContaining('user_points'),
      findsNothing,
      reason:
          'the table that refused is the backend\'s business, not the '
          'customer\'s',
    );
  });

  test('a wallet failure lands in state, not only in the observer', () async {
    final cubit = LoyaltyCubit(
      repository: _LoyaltyRepositoryDouble(catalogError: true),
    );
    addTearDown(cubit.close);
    await cubit.settledIfAny();

    expect(cubit.state.error, S.couldNotLoadLoyalty);
    expect(cubit.state.error, isNot(contains('loyalty_rewards')));
    expect(cubit.state.isLoading, isFalse);
  });
}

extension on LoyaltyCubit {
  /// The constructor loads without exposing the future, so a test waits for the
  /// state to stop reporting a load.
  Future<void> settledIfAny() async {
    for (var i = 0; i < 20 && state.isLoading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}
