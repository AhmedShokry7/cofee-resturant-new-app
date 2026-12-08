import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_bottom_bar.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_tabs.dart';

void main() {
  test('Modern maps the complete M3 scheme and status roles in both modes', () {
    final previousDarkMode = AppColor.isDarkMode;
    try {
      AppColor.isDarkMode = false;
      final light = ThemeClass.light(preset: DesignPreset.modern);
      expect(light.useMaterial3, isTrue);
      expect(light.colorScheme.brightness, Brightness.light);
      expect(light.colorScheme.primary, AppColor.primaryColor);
      expect(light.colorScheme.secondary, AppColor.secondryColor);
      expect(light.colorScheme.tertiary, AppColor.successColorDeep);
      expect(light.colorScheme.error, AppColor.errorColor);
      expect(
        light.colorScheme.surfaceContainerLowest,
        isNot(Colors.transparent),
      );
      expect(
        light.colorScheme.surfaceContainerHighest,
        isNot(Colors.transparent),
      );
      expect(light.colorScheme.inverseSurface, isNot(Colors.transparent));
      expect(light.colorScheme.inversePrimary, AppColor.primaryColor);
      expect(light.extension<AppSemanticColors>()?.warning, isNotNull);
      expect(light.extension<AppSemanticColors>()?.information, isNotNull);
      _expectM3Contrast(light);

      AppColor.isDarkMode = true;
      final dark = ThemeClass.dark(preset: DesignPreset.modern);
      expect(dark.useMaterial3, isTrue);
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(dark.colorScheme.surface, AppColor.darkSurface);
      expect(
        dark.colorScheme.surfaceContainerLowest,
        isNot(light.colorScheme.surfaceContainerLowest),
      );
      expect(dark.colorScheme.onSurface, AppColor.darkText);
      expect(
        dark.extension<AppSemanticColors>()?.disabledForeground,
        isNotNull,
      );
      _expectM3Contrast(dark);
    } finally {
      AppColor.isDarkMode = previousDarkMode;
    }
  });

  test(
    'Modern uses the M3 type roles while Classic keeps its fallback scale',
    () {
      const color = Colors.black;
      final modern = buildMaterial3TextTheme(color);
      final classic = buildTextTheme(color);

      expect(modern.displayLarge?.fontSize, 57);
      expect(modern.displayMedium?.fontSize, 45);
      expect(modern.displaySmall?.fontSize, 36);
      expect(modern.headlineLarge?.fontSize, 32);
      expect(modern.headlineMedium?.fontSize, 28);
      expect(modern.headlineSmall?.fontSize, 24);
      expect(modern.titleLarge?.fontSize, 22);
      expect(modern.titleMedium?.fontSize, 16);
      expect(modern.titleSmall?.fontSize, 14);
      expect(modern.bodyLarge?.fontSize, 16);
      expect(modern.bodyMedium?.fontSize, 14);
      expect(modern.bodySmall?.fontSize, 12);
      expect(modern.labelLarge?.fontSize, 14);
      expect(modern.labelMedium?.fontSize, 12);
      expect(modern.labelSmall?.fontSize, 11);
      expect(modern.displayLarge?.fontFamily, AppFontFamily.primary);
      expect(modern.displayLarge?.height, AppTextHeights.m3DisplayLarge);
      expect(modern.bodyMedium?.height, AppTextHeights.m3BodyMedium);
      expect(modern.bodyLarge?.letterSpacing, AppLetterSpacings.m3BodyLarge);
      expect(modern.labelSmall?.letterSpacing, AppLetterSpacings.m3LabelSmall);
      expect(classic.displayLarge?.fontSize, 40);
    },
  );

  test('shared interactive minimum meets the 48 logical pixel contract', () {
    expect(AppDimensions.tapTargetMin, greaterThanOrEqualTo(48));
    expect(ThemeClass.light().iconButtonTheme.style?.minimumSize, isNotNull);
  });

  testWidgets('Modern button and icon button render 48dp hit boxes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(preset: DesignPreset.modern),
        home: Scaffold(
          body: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
              FilledButton(onPressed: () {}, child: const Text('Continue')),
              CustomBtn(
                text: 'Small request grows its target',
                onPressed: () {},
                width: 36,
                height: 36,
              ),
            ],
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(IconButton)).width,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(IconButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(FilledButton).first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(CustomBtn)).width,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(CustomBtn)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('Modern app navigation uses the Material 3 navigation bar', (
    tester,
  ) async {
    const tabs = <MainTabView>[
      (label: 'Home', icon: Icon(Icons.home_outlined), page: SizedBox.shrink()),
      (
        label: 'Orders',
        icon: Icon(Icons.shopping_bag_outlined),
        page: SizedBox.shrink(),
      ),
      (
        label: 'Account',
        icon: Icon(Icons.person_outline),
        page: SizedBox.shrink(),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(preset: DesignPreset.modern),
        home: Scaffold(
          bottomNavigationBar: MainBottomBar(
            tabs: tabs,
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
      ),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Orders'), findsOneWidget);
  });

  test('Modern disabled states use the semantic disabled roles', () {
    final theme = ThemeClass.light(preset: DesignPreset.modern);
    final semantic = theme.extension<AppSemanticColors>()!;
    const disabled = {WidgetState.disabled};

    expect(
      theme.filledButtonTheme.style?.backgroundColor?.resolve(disabled),
      semantic.disabledContainer,
    );
    expect(
      theme.filledButtonTheme.style?.foregroundColor?.resolve(disabled),
      semantic.disabledForeground,
    );
    expect(
      theme.checkboxTheme.fillColor?.resolve(disabled),
      semantic.disabledContainer,
    );
    expect(
      theme.switchTheme.trackColor?.resolve(disabled),
      semantic.disabledContainer,
    );
  });

  testWidgets('dynamic foregrounds retain or repair contrast by backdrop', (
    tester,
  ) async {
    Color? validLight;
    Color? repairedLight;
    Color? validDark;
    Color? repairedDark;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(preset: DesignPreset.modern),
        home: Builder(
          builder: (context) {
            validLight = context.readableForeground(Colors.black, Colors.white);
            repairedLight = context.readableForeground(
              Colors.yellow,
              Colors.white,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.dark(preset: DesignPreset.modern),
        home: Builder(
          builder: (context) {
            validDark = context.readableForeground(Colors.white, Colors.black);
            repairedDark = context.readableForeground(
              Colors.black,
              Colors.black,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(validLight, Colors.black);
    expect(repairedLight, Colors.black);
    expect(validDark, Colors.white);
    expect(repairedDark, Colors.white);
  });

  testWidgets('Custom button motion stops when reduced motion is requested', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(preset: DesignPreset.modern),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: CustomBtn(text: 'Continue', onPressed: () {}),
          ),
        ),
      ),
    );

    expect(
      tester
          .widget<AnimatedContainer>(find.byType(AnimatedContainer).first)
          .duration,
      Duration.zero,
    );
  });
}

void _expectM3Contrast(ThemeData theme) {
  final scheme = theme.colorScheme;
  final semantic = theme.extension<AppSemanticColors>()!;
  for (final pair in <(Color, Color)>[
    (scheme.onPrimary, scheme.primary),
    (scheme.onSecondary, scheme.secondary),
    (scheme.onSecondaryContainer, scheme.secondaryContainer),
    (scheme.onTertiary, scheme.tertiary),
    (scheme.onTertiaryContainer, scheme.tertiaryContainer),
    (scheme.onError, scheme.error),
    (scheme.onErrorContainer, scheme.errorContainer),
    (scheme.onSurface, scheme.surface),
    (scheme.onSurfaceVariant, scheme.surface),
    (semantic.onSuccess, semantic.success),
    (semantic.onSuccessContainer, semantic.successContainer),
    (semantic.onWarning, semantic.warning),
    (semantic.onWarningContainer, semantic.warningContainer),
    (semantic.onInformation, semantic.information),
    (semantic.onInformationContainer, semantic.informationContainer),
  ]) {
    expect(
      _contrast(pair.$1, pair.$2),
      greaterThanOrEqualTo(4.5),
      reason: 'Insufficient M3 text contrast: ${pair.$1} on ${pair.$2}',
    );
  }
  expect(
    _contrast(scheme.outline, scheme.surface),
    greaterThanOrEqualTo(3),
    reason: 'M3 outline needs a visible non-text boundary contrast.',
  );
}

double _contrast(Color foreground, Color background) {
  double luminance(Color color) {
    double linearize(double value) => value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * linearize(color.r) +
        0.7152 * linearize(color.g) +
        0.0722 * linearize(color.b);
  }

  final first = luminance(foreground);
  final second = luminance(background);
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}
