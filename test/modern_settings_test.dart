import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/design_motion_scope.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/loyalty/data/repositories/loyalty_repository.dart';
import 'package:new_coffee/features/loyalty/presentation/manager/loyalty/loyalty_cubit.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/modern_settings_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/in_memory_profile_photo_repository.dart';

class _UserRepository extends Fake implements AuthRepository {
  @override
  Future<AuthUser?> currentUser() async => const AuthUser(
    id: 'customer-1',
    name: 'Maya Hassan',
    email: 'maya@example.com',
  );
}

class _LoyaltyRepository implements LoyaltyRepository {
  @override
  Future<LoyaltyCatalog> loadCatalog() async => const LoyaltyCatalog();

  @override
  Future<LoyaltyWallet?> loadWallet() async =>
      const LoyaltyWallet(balance: 420, lifetimePoints: 860, tier: 'gold');

  @override
  Future<int> redeemReward({
    required String rewardId,
    String? branchId,
  }) async => 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pumpModernSettings(
    WidgetTester tester, {
    required bool arabic,
    ThemeData? themeData,
    bool darkMode = false,
  }) async {
    AppLocale.instance.debugSet(
      arabic ? AppLanguage.arabic : AppLanguage.english,
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: themeData ?? ThemeData.light(),
        home: Directionality(
          textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            body: SafeArea(
              child: DesignMotionScope(
                preset: DesignMotionPreset.standard,
                child: MultiBlocProvider(
                  providers: [
                    BlocProvider(
                      create: (_) =>
                          CurrentUserCubit(repository: _UserRepository())
                            ..load(),
                    ),
                    BlocProvider(
                      create: (_) => ProfileCubit(
                        repository: InMemoryProfilePhotoRepository(),
                      ),
                    ),
                    BlocProvider(
                      create: (_) =>
                          LoyaltyCubit(repository: _LoyaltyRepository()),
                    ),
                    BlocProvider(
                      create: (_) => ThemeModeCubit(
                        initialMode: darkMode
                            ? ThemeMode.dark
                            : ThemeMode.light,
                      ),
                    ),
                  ],
                  child: ModernSettingsView(
                    theme: const PublishedTheme(preset: DesignPreset.modern),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('English account studio shows actual account and wallet data', (
    tester,
  ) async {
    await pumpModernSettings(tester, arabic: false);

    expect(find.text('Maya Hassan'), findsOneWidget);
    expect(find.text('maya@example.com'), findsOneWidget);
    expect(find.text('420'), findsOneWidget);
    expect(find.text(S.myOrders), findsOneWidget);
    expect(find.text(S.myAddresses), findsOneWidget);
    expect(find.text(S.paymentMethod), findsOneWidget);
    expect(find.text(S.coupon), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arabic dark account studio lays out in RTL without overflow', (
    tester,
  ) async {
    await pumpModernSettings(
      tester,
      arabic: true,
      themeData: ThemeData.dark(),
      darkMode: true,
    );

    expect(find.text('Maya Hassan'), findsOneWidget);
    expect(find.text(S.loyaltyPoints), findsOneWidget);
    expect(find.text(S.mySubscription), findsOneWidget);
    expect(find.text(S.language), findsOneWidget);
    await tester.ensureVisible(find.text(S.help));
    await tester.pumpAndSettle();
    expect(find.text(S.privacyPolicy), findsOneWidget);
    expect(find.text(S.logOut), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
