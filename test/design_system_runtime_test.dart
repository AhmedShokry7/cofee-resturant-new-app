import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';

void main() {
  test('customer defaults use the published brand colors', () {
    expect(AppColor.primaryDefault.toARGB32(), 0xFF007C63);
    expect(AppColor.secondryDefault.toARGB32(), 0xFF007B40);
  });

  test('published accent customization survives both brightness modes', () {
    final previousPrimary = AppColor.primaryColor;
    final previousDarkMode = AppColor.isDarkMode;
    const customizedPrimary = Color(0xFF3B6E59);
    try {
      AppColor.primaryColor = customizedPrimary;
      AppColor.isDarkMode = false;
      expect(AppColor.primaryColor, customizedPrimary);
      AppColor.isDarkMode = true;
      expect(AppColor.primaryColor, customizedPrimary);
    } finally {
      AppColor.primaryColor = previousPrimary;
      AppColor.isDarkMode = previousDarkMode;
    }
  });

  test('published brand and semantic text pairs meet normal-text contrast', () {
    final previousDarkMode = AppColor.isDarkMode;
    try {
      AppColor.isDarkMode = false;
      expect(
        _contrast(const Color(0xFFFFFFFF), AppColor.primaryDefault),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(const Color(0xFFFFFFFF), AppColor.secondryDefault),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(const Color(0xFFFFFFFF), AppColor.primaryColorDeep),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColor.textSecondaryDefault, AppColor.backgroundDefault),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(AppColor.textSecondaryDefault, AppColor.surfaceDefault),
        greaterThanOrEqualTo(4.5),
      );
      AppColor.isDarkMode = true;
      expect(
        _contrast(AppColor.darkTextSecondary, AppColor.darkSurface),
        greaterThanOrEqualTo(4.5),
      );
    } finally {
      AppColor.isDarkMode = previousDarkMode;
    }
  });
}

double _contrast(Color foreground, Color background) {
  double luminance(Color color) {
    double linearize(double value) => value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    final r = linearize(color.r);
    final g = linearize(color.g);
    final b = linearize(color.b);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  final first = luminance(foreground);
  final second = luminance(background);
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}
