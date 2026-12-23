import 'package:admin_app/core/theme/theme_class.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' as mui;

void useHrCompactViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget hrCompactRtlTestApp(Widget page) => mui.MaterialApp(
  theme: ThemeClass.light(),
  builder: (context, child) => mui.MediaQuery(
    data: mui.MediaQuery.of(context)
        .copyWith(textScaler: const TextScaler.linear(1.5)),
    child: mui.Directionality(
      textDirection: mui.TextDirection.rtl,
      child: child!,
    ),
  ),
  home: mui.Scaffold(body: page),
);
