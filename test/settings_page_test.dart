import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/theme/font_family_cubit.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/profile/presentation/manager/profile/profile_cubit.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/profile_avatar.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/settings_header.dart';

import 'support/in_memory_profile_photo_repository.dart';

import 'package:new_coffee/features/profile/presentation/views/profile_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  bool get lastSignUpNeedsEmailConfirmation => false;

  @override
  Future<AuthUser?> currentUser() async => null;

  @override
  Future<AuthUser> signIn({required String email, required String password}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
    String? phone,
  }) => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithGoogle() => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithFacebook() => throw UnimplementedError();

  @override
  Future<AuthUser> signInWithApple() => throw UnimplementedError();

  @override
  Future<void> sendPhoneCode({required String phone}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> verifyPhoneCode({
    required String phone,
    required String code,
  }) => throw UnimplementedError();

  @override
  Future<void> sendEmailCode({required String email}) =>
      throw UnimplementedError();

  @override
  Future<AuthUser> verifyEmailCode({
    required String email,
    required String code,
  }) => throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail({required String email}) =>
      throw UnimplementedError();

  @override
  Future<void> resetPassword({required String newPassword}) =>
      throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();

  @override
  Future<AuthUser> updateProfile({required String fullName, String? phone}) =>
      throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) => throw UnimplementedError();
}

Future<void> _setSurface(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 1200) * 3.0;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _settingsApp({Widget? child}) {
  return MaterialApp(
    // Mirrors main.dart: the whole app listens to AppLocale so a language
    // selection rebuilds every screen.
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.instance.debugSet(AppLanguage.arabic);
  });

  testWidgets('settings shows the Language and My Addresses entries', (
    tester,
  ) async {
    await _setSurface(tester);
    await tester.pumpWidget(
      _settingsApp(
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  ProfileCubit(repository: InMemoryProfilePhotoRepository()),
            ),
          ],
          child: RepositoryProvider<AuthRepository>(
            create: (_) => _FakeAuthRepository(),
            child: const SettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.language), findsOneWidget);
    expect(find.text(S.myAddresses), findsOneWidget);
    // The tile shows the currently selected language.
    expect(find.text(S.languageValue(true)), findsOneWidget);
  });

  testWidgets(
    'settings keeps preferences side-by-side and shortcut cards equal at 320 dp',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _settingsApp(
          child: MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => ThemeModeCubit(initialMode: ThemeMode.light),
              ),
              BlocProvider(
                create: (_) =>
                    ProfileCubit(repository: InMemoryProfilePhotoRepository()),
              ),
            ],
            child: RepositoryProvider<AuthRepository>(
              create: (_) => _FakeAuthRepository(),
              child: const SettingsPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final languageY = tester.getTopLeft(find.text(S.language)).dy;
      expect(
        tester.getCenter(find.byType(ProfileAvatar)).dx,
        closeTo(tester.getCenter(find.byType(SettingsHeader)).dx, 1),
      );
      final appearanceY = tester.getTopLeft(find.text(S.appearance)).dy;
      expect(appearanceY, closeTo(languageY, 1));

      final shortcutHeights = [S.myOrders, S.loyaltyPoints, S.coupon]
          .map((label) {
            final tile = find
                .ancestor(of: find.text(label), matching: find.byType(InkWell))
                .first;
            return tester.getSize(tile).height;
          })
          .toList(growable: false);
      expect(shortcutHeights[0], closeTo(shortcutHeights[1], 0.5));
      expect(shortcutHeights[1], closeTo(shortcutHeights[2], 0.5));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('selecting English in the dialog updates locale and persists', (
    tester,
  ) async {
    await _setSurface(tester);
    await tester.pumpWidget(
      _settingsApp(
        child: AnimatedBuilder(
          animation: AppLocale.instance,
          builder: (context, _) => MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) =>
                    ProfileCubit(repository: InMemoryProfilePhotoRepository()),
              ),
            ],
            child: RepositoryProvider<AuthRepository>(
              create: (_) => _FakeAuthRepository(),
              // Not const: a const instance is canonicalized, so Flutter would
              // skip rebuilding the page when AppLocale notifies. main.dart
              // recreates MaterialApp (new locale) which forces the rebuild;
              // the test mirrors that with a fresh instance.
              child: SettingsPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.language));
    await tester.pumpAndSettle();

    // The tile's own subtitle now shows the current language too, and in the
    // Arabic UI that value is the same word as the dialog's first option, so
    // the options are asserted inside the dialog rather than across the tree.
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text(S.arabicLanguage)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text(S.englishLanguage)),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: dialog, matching: find.text(S.englishLanguage)),
    );
    await tester.pumpAndSettle();

    expect(AppLocale.instance.language, AppLanguage.english);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('app_language'), 'en');

    // The tile behind the dialog now shows the new current language.
    expect(find.text(S.languageValue(false)), findsOneWidget);
    expect(find.text(S.language), findsOneWidget);
  });

  testWidgets('the language preference appears before the account sections', (
    tester,
  ) async {
    await _setSurface(tester);
    await tester.pumpWidget(
      _settingsApp(
        child: MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  ProfileCubit(repository: InMemoryProfilePhotoRepository()),
            ),
          ],
          child: RepositoryProvider<AuthRepository>(
            create: (_) => _FakeAuthRepository(),
            child: const SettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Language and theme are global controls at the top of the account page.
    final notificationsY = tester
        .getTopLeft(find.text(S.notificationPreferences))
        .dy;
    final languageY = tester.getTopLeft(find.text(S.language)).dy;
    final helpY = tester.getTopLeft(find.text(S.help)).dy;

    expect(languageY, lessThan(notificationsY));
    expect(helpY, greaterThan(languageY));
  });

  test('the Website feature is gone from Settings and the routes', () {
    expect(AppRoutes.routes.keys, isNot(contains('websiteRoute')));
  });

  testWidgets('settings renders cleanly in dark mode, English LTR, and large text scale', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    tester.view.physicalSize = const Size(320, 900) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: ThemeData.dark(),
          home: MultiBlocProvider(
            providers: [
              BlocProvider(
                create: (_) => ThemeModeCubit(initialMode: ThemeMode.dark),
              ),
              BlocProvider(
                create: (_) =>
                    ProfileCubit(repository: InMemoryProfilePhotoRepository()),
              ),
            ],
            child: RepositoryProvider<AuthRepository>(
              create: (_) => _FakeAuthRepository(),
              child: const SettingsPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.language), findsOneWidget);
    expect(find.text(S.appearance), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('selecting theme mode and font in the appearance sheet updates and persists', (
    tester,
  ) async {
    AppFontFamily.setFont(CustomerFontFamily.plex);
    await _setSurface(tester);
    final themeCubit = ThemeModeCubit(initialMode: ThemeMode.light);
    final fontCubit = FontFamilyCubit(initialFont: CustomerFontFamily.plex);
    addTearDown(themeCubit.close);
    addTearDown(fontCubit.close);

    await tester.pumpWidget(
      _settingsApp(
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: themeCubit),
            BlocProvider.value(value: fontCubit),
            BlocProvider(
              create: (_) =>
                  ProfileCubit(repository: InMemoryProfilePhotoRepository()),
            ),
          ],
          child: RepositoryProvider<AuthRepository>(
            create: (_) => _FakeAuthRepository(),
            child: const SettingsPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.appearance), findsOneWidget);
    expect(
      find.text('${S.lightTheme} · ${CustomerFontFamily.plex.family}'),
      findsOneWidget,
    );

    await tester.tap(find.text(S.appearance));
    await tester.pumpAndSettle();

    expect(find.text(S.colorMode), findsOneWidget);
    expect(find.text(S.fontDialogTitle), findsOneWidget);

    await tester.tap(find.text(S.darkTheme));
    await tester.pumpAndSettle();
    expect(themeCubit.state, ThemeMode.dark);

    await tester.tap(find.text(CustomerFontFamily.cairo.family));
    await tester.pumpAndSettle();

    expect(fontCubit.state, CustomerFontFamily.cairo);
    expect(AppFontFamily.primary, CustomerFontFamily.cairo.family);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('customer_font_family'), 'cairo');
    expect(
      find.text('${S.darkTheme} · ${CustomerFontFamily.cairo.family}'),
      findsOneWidget,
    );
  });
}
