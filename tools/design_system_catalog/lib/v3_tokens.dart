import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum CatalogAppearance { light, dark }

enum CatalogSide { current, proposed }

/// Read-only published values plus review-only V3 candidates. These values are
/// scoped to tools/design_system_catalog and do not write AppColor or a server.
class CatalogTokens {
  const CatalogTokens._({
    required this.side,
    required this.appearance,
    required this.primary,
    required this.secondary,
    required this.canvas,
    required this.surface,
    required this.text,
    required this.textSecondary,
    required this.border,
    required this.selected,
    required this.selectedText,
    required this.disabled,
    required this.success,
    required this.error,
    required this.warning,
    required this.info,
    required this.onPrimary,
    required this.onStatus,
  });

  final CatalogSide side;
  final CatalogAppearance appearance;
  final Color primary, secondary, canvas, surface, text, textSecondary, border;
  final Color selected, selectedText, disabled, success, error, warning, info;
  final Color onPrimary, onStatus;

  bool get isDark => appearance == CatalogAppearance.dark;
  Color get primaryPressed {
    if (side == CatalogSide.current) return primary;
    return isDark ? const Color(0xff4DC6AA) : const Color(0xff005F4F);
  }

  Color get primaryHover {
    if (side == CatalogSide.current) {
      if (isDark) return primary;
      // CustomBtn currently mixes its published start color with an unchanged
      // blue end stop and overlays 18% white on that end stop.
      return Color.lerp(const Color(0xff2563EB), const Color(0xffffffff), .18)!;
    }
    return isDark ? const Color(0xff7DE0C7) : const Color(0xff006B58);
  }

  Color get statusSurface =>
      isDark ? const Color(0xff1B2432) : const Color(0xffFFFFFF);

  factory CatalogTokens.forView(
    CatalogSide side,
    CatalogAppearance appearance, {
    Color? primaryOverride,
  }) {
    final dark = appearance == CatalogAppearance.dark;
    if (side == CatalogSide.current) {
      return CatalogTokens._(
        side: side,
        appearance: appearance,
        // Exact public app_settings snapshot for light mode; source getter for
        // dark primary, which the published setter does not replace.
        primary:
            primaryOverride ??
            (dark ? const Color(0xff267660) : const Color(0xff007C63)),
        secondary: dark ? const Color(0xff007B40) : const Color(0xff007B40),
        canvas: dark ? const Color(0xff111827) : const Color(0xffF8FAF8),
        surface: dark ? const Color(0xff1B2432) : const Color(0xffFFFFFF),
        text: dark ? const Color(0xffF2F4F7) : const Color(0xff22332D),
        textSecondary: dark ? const Color(0xffAAB3C0) : const Color(0xff07602C),
        border: dark ? const Color(0xff3A3A3A) : const Color(0xffE3E9E4),
        selected: dark ? const Color(0xff243A37) : const Color(0xffE5F3EF),
        selectedText: dark ? const Color(0xffB7E9DA) : const Color(0xff075A49),
        disabled: dark ? const Color(0xff374151) : const Color(0xffE8ECE9),
        success: dark ? const Color(0xff86EFAC) : const Color(0xff2E7D32),
        error: dark ? const Color(0xffFCA5A5) : const Color(0xffDC2626),
        warning: dark ? const Color(0xffFCD34D) : const Color(0xffB45309),
        info: dark ? const Color(0xff7DD3FC) : const Color(0xff1E40AF),
        onPrimary: dark ? const Color(0xffF2F4F7) : const Color(0xffFFFFFF),
        onStatus: dark ? const Color(0xff111827) : const Color(0xffFFFFFF),
      );
    }
    return CatalogTokens._(
      side: side,
      appearance: appearance,
      primary:
          primaryOverride ??
          (dark ? const Color(0xff65D6BD) : const Color(0xff007E69)),
      secondary: dark ? const Color(0xffB5F7E6) : const Color(0xff007B40),
      canvas: dark ? const Color(0xff111827) : const Color(0xffF8FAF8),
      surface: dark ? const Color(0xff1B2432) : const Color(0xffFFFFFF),
      text: dark ? const Color(0xffF2F4F7) : const Color(0xff22332D),
      textSecondary: dark ? const Color(0xffB8C0CC) : const Color(0xff4D5D55),
      border: dark ? const Color(0xff8290A3) : const Color(0xff767676),
      selected: dark ? const Color(0xff164E43) : const Color(0xffDDF5EF),
      selectedText: dark ? const Color(0xffB5F7E6) : const Color(0xff0F513F),
      disabled: dark ? const Color(0xff374151) : const Color(0xffE8ECE9),
      success: dark ? const Color(0xff86EFAC) : const Color(0xff166534),
      error: dark ? const Color(0xffFCA5A5) : const Color(0xffB91C1C),
      warning: dark ? const Color(0xffFCD34D) : const Color(0xff92400E),
      info: dark ? const Color(0xff7DD3FC) : const Color(0xff1E40AF),
      onPrimary: dark ? const Color(0xff111827) : const Color(0xffFFFFFF),
      onStatus: dark ? const Color(0xff111827) : const Color(0xffFFFFFF),
    );
  }

  ThemeData get materialTheme => ThemeData(
    useMaterial3: true,
    brightness: isDark ? Brightness.dark : Brightness.light,
    scaffoldBackgroundColor: canvas,
    fontFamily: 'IBM Plex Sans Arabic',
    colorScheme: ColorScheme.fromSeed(
      seedColor: primary,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      secondary: secondary,
      surface: surface,
      onSurface: text,
      error: error,
    ),
    dividerColor: border,
    textTheme: Typography.material2021().black.apply(
      fontFamily: 'IBM Plex Sans Arabic',
      bodyColor: text,
      displayColor: text,
    ),
  );

  Color surfaceFor(String name) => switch (name) {
    'canvas' => canvas,
    'surface' => surface,
    'selected' => selected,
    'disabled' => disabled,
    _ => surface,
  };
}

class ContrastPair {
  const ContrastPair(
    this.name,
    this.foreground,
    this.background,
    this.minimum, {
    this.composited = false,
    this.source = 'catalog candidate',
  });
  final String name;
  final Color foreground, background;
  final double minimum;
  final bool composited;
  final String source;
  double get ratio => CatalogContrast.ratio(foreground, background);
  bool get passes => ratio >= minimum;
}

abstract final class CatalogContrast {
  static double _channel(int v) {
    final c = v / 255;
    return c <= .04045
        ? c / 12.92
        : math.pow((c + .055) / 1.055, 2.4).toDouble();
  }

  static int _red(Color color) => (color.toARGB32() >> 16) & 0xff;
  static int _green(Color color) => (color.toARGB32() >> 8) & 0xff;
  static int _blue(Color color) => color.toARGB32() & 0xff;

  static double luminance(Color color) =>
      .2126 * _channel(_red(color)) +
      .7152 * _channel(_green(color)) +
      .0722 * _channel(_blue(color));

  static double ratio(Color foreground, Color background) {
    final a = luminance(foreground), b = luminance(background);
    return ((a > b ? a : b) + .05) / ((a < b ? a : b) + .05);
  }

  static Color composite(Color foreground, Color background, double alpha) =>
      Color.fromARGB(
        255,
        (_red(foreground) * alpha + _red(background) * (1 - alpha)).round(),
        (_green(foreground) * alpha + _green(background) * (1 - alpha)).round(),
        (_blue(foreground) * alpha + _blue(background) * (1 - alpha)).round(),
      );
}

List<ContrastPair> contrastPairs(CatalogTokens t) {
  final brandName = t.side == CatalogSide.current
      ? 'published/source brand'
      : 'candidate brand';
  final out = <ContrastPair>[
    ContrastPair(
      '$brandName · primary label',
      t.onPrimary,
      t.primary,
      4.5,
      source: t.side == CatalogSide.current
          ? 'published snapshot/runtime'
          : 'V3 candidate',
    ),
    ContrastPair('$brandName · hover label', t.onPrimary, t.primaryHover, 4.5),
    ContrastPair(
      '$brandName · pressed label',
      t.onPrimary,
      t.primaryPressed,
      4.5,
    ),
    ContrastPair('secondary fill · label', t.onPrimary, t.secondary, 4.5),
    ContrastPair('selected · text', t.selectedText, t.selected, 4.5),
    ContrastPair('focus · canvas', t.primary, t.canvas, 3),
    ContrastPair('focus · surface', t.primary, t.surface, 3),
    ContrastPair('focus · selected', t.primary, t.selected, 3),
    ContrastPair('control border · canvas', t.border, t.canvas, 3),
    ContrastPair('control border · surface', t.border, t.surface, 3),
    ContrastPair('control border · disabled', t.border, t.disabled, 3),
    ContrastPair('text primary · canvas', t.text, t.canvas, 4.5),
    ContrastPair('text primary · surface', t.text, t.surface, 4.5),
    ContrastPair('text secondary · canvas', t.textSecondary, t.canvas, 4.5),
    ContrastPair('text secondary · surface', t.textSecondary, t.surface, 4.5),
    ContrastPair('text · selected', t.selectedText, t.selected, 4.5),
    ContrastPair('status success · fill', t.onStatus, t.success, 4.5),
    ContrastPair('status error · fill', t.onStatus, t.error, 4.5),
    ContrastPair('status warning · fill', t.onStatus, t.warning, 4.5),
    ContrastPair('status info · fill', t.onStatus, t.info, 4.5),
  ];
  for (final base in [t.canvas, t.surface]) {
    final scrim = CatalogContrast.composite(
      const Color(0xff000000),
      base,
      .5412,
    );
    out.add(
      ContrastPair(
        'overlay text · ${base == t.canvas ? 'canvas' : 'surface'} scrim',
        const Color(0xffffffff),
        scrim,
        4.5,
        composited: true,
      ),
    );
  }
  if (t.side == CatalogSide.current) {
    final inputText = Color.lerp(t.border, const Color(0xff000000), .35)!;
    for (final bg in [t.canvas, t.surface]) {
      out.add(
        ContrastPair(
          'published inputTextColor interpolation · field',
          inputText,
          bg,
          4.5,
          source: 'current app border-to-black interpolation',
        ),
      );
    }
    if (!t.isDark) {
      const disabledText = Color(0xff667085);
      for (final bg in [t.canvas, t.surface, t.disabled]) {
        out.add(
          ContrastPair(
            'published disabled override · surface',
            disabledText,
            bg,
            4.5,
            source: 'public app_settings disabled role',
          ),
        );
      }
    }
  }
  return out;
}

extension CatalogColorValue on Color {
  String get hex =>
      '#${toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
}
