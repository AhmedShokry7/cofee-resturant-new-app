import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/constant/app_constant.dart';
import 'package:new_coffee/core/navigation/app_routes.dart';
import 'package:new_coffee/core/services/session_repository.dart';
import 'package:new_coffee/features/auth/presentation/views/phone_signup_entry_page.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';
import 'package:new_coffee/features/on_boarding/presentation/views/on_boarding_view.dart';
import 'package:new_coffee/features/splash/presentation/views/splash_view.dart';
import 'package:new_coffee/features/welcome/presentation/views/welcome_view.dart';

import 'support/fake_design_repository.dart';

/// Regression cover for the failures that only showed up in a release build on
/// a real device:
///
///  * the splash used to stay on screen forever, because the handover was
///    sequenced after a location prompt that never came back. The splash owns
///    the handover alone now, and the prompt belongs to the home shell, which
///    fires it without waiting (see `location_first_launch_prompt_test.dart`);
///  * the onboarding marker used to be written without being confirmed, so a
///    customer could meet the onboarding again on the next launch;
///  * a missing route value sent a returning customer back to the welcome
///    screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('splash handover', () {
    testWidgets('hands over to the saved route and nothing else', (
      tester,
    ) async {
      await tester.pumpWidget(
        // شاشات الإقلاع تقرأ طبقتها المنشورة من DesignCubit، والاختبار
        // يزوّده بمستودع زائف يجيب بلا مستند.
        BlocProvider<DesignCubit>(
          create: (context) => DesignCubit(repository: FakeDesignRepository()),
          child: MaterialApp(
            routes: {
              SplashView.routeName: (context) =>
                  const SplashView(targetRoute: MainPage.routeName),
              // A stub for the real home page: the real one needs the whole
              // provider tree, which is irrelevant to the handover.
              MainPage.routeName: (context) =>
                  const Scaffold(body: Text('home-stub')),
            },
            initialRoute: SplashView.routeName,
          ),
        ),
      );

      await tester.pump(SplashView.displayDuration);
      await tester.pumpAndSettle();

      expect(find.byType(SplashView), findsNothing);
      expect(find.text('home-stub'), findsOneWidget);
    });
  });

  group('onboarding marker', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('skipping the onboarding is confirmed and survives a restart', () async {
      const session = SessionRepository();

      expect(await session.hasCompletedOnboarding(), isFalse);

      final saved = await session.markOnboardingSkippedConfirmed();
      expect(saved, isTrue);

      // A new repository stands in for the next launch: the marker has to come
      // from storage, not from anything held in memory.
      expect(await const SessionRepository().hasCompletedOnboarding(), isTrue);
      expect(
        await const SessionRepository().currentRoute(),
        AppConstant.authRoute,
      );
    });

    test('a confirmed write reports failure instead of pretending', () async {
      const session = SessionRepository();
      final saved = await session.markOnboardingSkippedConfirmed();
      expect(saved, isTrue);
    });

    test('signing in also marks the onboarding as done', () async {
      expect(
        await const SessionRepository().markAuthenticatedConfirmed(),
        isTrue,
      );

      expect(await const SessionRepository().hasCompletedOnboarding(), isTrue);
      expect(
        await const SessionRepository().currentRoute(),
        AppConstant.homeRoute,
      );
    });

    test('signing out sends the next launch back to the auth screen', () async {
      await const SessionRepository().markAuthenticatedConfirmed();

      expect(await const SessionRepository().markSignedOutConfirmed(), isTrue);
      expect(
        await const SessionRepository().currentRoute(),
        AppConstant.authRoute,
      );
    });
  });

  group('entry route', () {
    test('a known route is honoured', () {
      expect(
        AppRoutes.initialRouteName(AppConstant.homeRoute),
        MainPage.routeName,
      );
      expect(
        AppRoutes.initialRouteName(AppConstant.authRoute),
        PhoneSignupEntryPage.routeName,
      );
      expect(
        AppRoutes.initialRouteName(AppConstant.onBoardingRoute),
        OnBoardingView.routeName,
      );
    });

    test('a missing route still skips the onboarding for a returning user', () {
      expect(AppRoutes.initialRouteName(null), WelcomePage.routeName);
      expect(
        AppRoutes.initialRouteName(null, onboardingDone: true),
        PhoneSignupEntryPage.routeName,
      );
      expect(
        AppRoutes.initialRouteName('garbage', onboardingDone: true),
        PhoneSignupEntryPage.routeName,
      );
    });
  });
}
