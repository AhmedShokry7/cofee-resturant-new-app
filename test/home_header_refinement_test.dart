import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/home_header.dart';

const _captureOnly = bool.fromEnvironment('CAPTURE_HOME_HEADER_ONLY');
const _captureName = String.fromEnvironment(
  'HOME_HEADER_CAPTURE_NAME',
  defaultValue: 'after',
);

void main() {
  setUpAll(() async {
    final brandFont = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await brandFont.load();
    final icons = FontLoader('packages/hugeicons/HgiStrokeRounded')
      ..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      );
    await icons.load();
  });

  testWidgets('header refinement keeps type hierarchy and avatar dimensions', (
    tester,
  ) async {
    await _pump(tester, width: 390, direction: TextDirection.ltr);

    if (!_captureOnly) {
      expect(find.text('Good Morning, Ahmed'), findsOneWidget);
      expect(find.text('What would you like today?'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Good Morning, Ahmed')).style?.fontSize,
        AppFontSizes.size16,
      );
      expect(
        tester.widget<Text>(find.text('Good Morning, Ahmed')).style?.fontWeight,
        AppFontWeights.medium,
      );
      expect(tester.widget<Text>(find.text('Good Morning, Ahmed')).maxLines, 1);
      expect(
        tester.widget<Text>(find.text('What would you like today?')).style,
        AppFonts.bold20(tester.element(find.text('What would you like today?')))
            .copyWith(color: AppColor.whiteColor),
      );

      final avatar = tester.getSize(find.byType(CircleAvatar).first);
      expect(avatar, const Size(AppSizes.px56, AppSizes.px56));
    }
    await expectLater(
      find.byType(HomeHeader),
      matchesGoldenFile('screenshots/home-header-$_captureName.png'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('header has no layout errors in compact RTL and wide LTR', (
    tester,
  ) async {
    for (final viewport in <({double width, TextDirection direction})>[
      (width: 320, direction: TextDirection.rtl),
      (width: 800, direction: TextDirection.ltr),
    ]) {
      await _pump(
        tester,
        width: viewport.width,
        direction: viewport.direction,
        textScale: 1.5,
        greeting: viewport.width == 320
            ? 'Good Morning, Ahmed Abdulrahman Al-Harbi'
            : 'Good Morning, Ahmed',
      );
      expect(
        tester
            .widget<Text>(
              find.text(
                viewport.width == 320
                    ? 'Good Morning, Ahmed Abdulrahman Al-Harbi'
                    : 'Good Morning, Ahmed',
              ),
            )
            .maxLines,
        1,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  required TextDirection direction,
  double textScale = 1,
  String greeting = 'Good Morning, Ahmed',
}) async {
  tester.view.physicalSize = Size(width, 180);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  AppLocale.instance.debugSet(
    direction == TextDirection.rtl ? AppLanguage.arabic : AppLanguage.english,
  );

  await tester.pumpWidget(
    BlocProvider(
      create: (_) => CurrentUserCubit(repository: _GuestAuthRepository()),
      child: MaterialApp(
        theme: ThemeClass.light(),
        locale: Locale(direction == TextDirection.rtl ? 'ar' : 'en'),
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 180),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Align(
                alignment: Alignment.topCenter,
                child: HomeHeader(
                  greeting: greeting,
                  question: 'What would you like today?',
                  showLoyaltyPill: false,
                  showNotification: false,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

class _GuestAuthRepository implements AuthRepository {
  @override
  Future<AuthUser?> currentUser() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
