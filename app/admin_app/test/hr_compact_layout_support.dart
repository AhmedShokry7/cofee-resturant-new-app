import 'package:admin_app/core/theme/theme_class.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;

Future<void> loadHrVisualFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final loader = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await loader.load();
    for (final family in [
      'HgiStrokeRounded',
      'packages/hugeicons/HgiStrokeRounded',
    ]) {
      final iconLoader = FontLoader(family)
        ..addFont(
          rootBundle.load(
            'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
          ),
        );
      await iconLoader.load();
    }
  });
}

void useHrCompactViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget hrCompactRtlTestApp(
  Widget page, {
  mui.ThemeData? theme,
  TextScaler textScaler = const TextScaler.linear(1.5),
}) => mui.MaterialApp(
  theme: theme ?? ThemeClass.light(),
  builder: (context, child) => mui.MediaQuery(
    data: mui.MediaQuery.of(context).copyWith(textScaler: textScaler),
    child: mui.Directionality(
      textDirection: mui.TextDirection.rtl,
      child: child!,
    ),
  ),
  home: mui.Scaffold(body: page),
);
