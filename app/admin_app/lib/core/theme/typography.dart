import 'package:material_ui/material_ui.dart';

/// أوزان الخطوط المعتمدة في التطبيق.
///
/// الواجهات لا تستخدم [FontWeight] مباشرة، بل تشير إلى هذه الأسماء.
abstract final class AppFontWeights {
  static const FontWeight light = FontWeight.w300;
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;
  static const FontWeight extraBold = FontWeight.w800;
}

/// أحجام الخطوط المستخدمة في التطبيق.
///
/// اسم كل حجم يطابق قيمته حتى لا يختلط المقاس عند الاستخدام.
abstract final class AppFontSizes {
  static const double size7_5 = 7.5;
  static const double size8 = 8;
  static const double size8_5 = 8.5;
  static const double size8_8 = 8.8;
  static const double size9 = 9;
  static const double size9_5 = 9.5;
  static const double size10 = 10;
  static const double size10_5 = 10.5;
  static const double size11 = 11;
  static const double size11_5 = 11.5;
  static const double size12 = 12;
  static const double size12_5 = 12.5;
  static const double size13 = 13;
  static const double size13_5 = 13.5;
  static const double size14 = 14;
  static const double size14_5 = 14.5;
  static const double size15 = 15;
  static const double size16 = 16;
  static const double size17 = 17;
  static const double size18 = 18;
  static const double size20 = 20;
  static const double size21 = 21;
  static const double size22 = 22;
  static const double size23 = 23;
  static const double size24 = 24;
  static const double size27 = 27;
  static const double size28 = 28;
  static const double size31 = 31;
  static const double size32 = 32;
  static const double size34 = 34;
  static const double size36 = 36;
  static const double size45 = 45;
  static const double size57 = 57;
}

/// ارتفاعات الأسطر المستخدمة في أنماط النصوص.
///
/// الرقم في الاسم هو قيمة الارتفاع نفسها.
abstract final class AppTextHeights {
  static const double line1 = 1;
  static const double line1_1 = 1.1;
  static const double line1_15 = 1.15;
  static const double line1_2 = 1.2;
  static const double line1_3 = 1.3;
  static const double line1_35 = 1.35;
  static const double line1_4 = 1.4;
  static const double line1_5 = 1.5;
  static const double line1_55 = 1.55;
  static const double line1_6 = 1.6;
  static const double line1_7 = 1.7;
  static const double line1_8 = 1.8;
  static const double line1_12 = 1.12;
  static const double line1_16 = 1.16;
  static const double line1_22 = 1.22;
  static const double line1_25 = 1.25;
  static const double line1_27 = 1.27;
  static const double line1_29 = 1.29;
  static const double line1_33 = 1.33;
  static const double line1_43 = 1.43;
  static const double line1_45 = 1.45;
}

/// تباعد الحروف المستخدم في أنماط النصوص.
abstract final class AppLetterSpacings {
  static const double space0_2 = 0.2;
  static const double space0_4 = 0.4;
  static const double space0_8 = 0.8;
  static const double space1_1 = 1.1;
  static const double spaceNegative0_5 = -0.5;
  static const double spaceNegative0_8 = -0.8;
  static const double space0_1 = 0.1;
  static const double space0_15 = 0.15;
  static const double space0_25 = 0.25;
  static const double space0_5 = 0.5;
}

/// Material 3 type ramp and the Admin roles mapped onto its semantic slots.
///
/// Font families intentionally stay unset here. `ThemeClass` applies the
/// user's selected, bundled Arabic or Latin family to the whole application.
abstract final class AppTypography {
  AppTypography._();

  static const TextTheme material3 = TextTheme(
    displayLarge: TextStyle(
      fontSize: AppFontSizes.size57,
      height: AppTextHeights.line1_12,
      fontWeight: AppFontWeights.regular,
    ),
    displayMedium: TextStyle(
      fontSize: AppFontSizes.size45,
      height: AppTextHeights.line1_16,
      fontWeight: AppFontWeights.regular,
    ),
    displaySmall: TextStyle(
      fontSize: AppFontSizes.size36,
      height: AppTextHeights.line1_22,
      fontWeight: AppFontWeights.regular,
    ),
    headlineLarge: TextStyle(
      fontSize: AppFontSizes.size32,
      height: AppTextHeights.line1_25,
      fontWeight: AppFontWeights.regular,
    ),
    headlineMedium: TextStyle(
      fontSize: AppFontSizes.size28,
      height: AppTextHeights.line1_29,
      fontWeight: AppFontWeights.regular,
    ),
    headlineSmall: TextStyle(
      fontSize: AppFontSizes.size24,
      height: AppTextHeights.line1_33,
      fontWeight: AppFontWeights.regular,
    ),
    titleLarge: TextStyle(
      fontSize: AppFontSizes.size22,
      height: AppTextHeights.line1_27,
      fontWeight: AppFontWeights.regular,
    ),
    titleMedium: TextStyle(
      fontSize: AppFontSizes.size16,
      height: AppTextHeights.line1_5,
      fontWeight: AppFontWeights.medium,
      letterSpacing: AppLetterSpacings.space0_15,
    ),
    titleSmall: TextStyle(
      fontSize: AppFontSizes.size14,
      height: AppTextHeights.line1_43,
      fontWeight: AppFontWeights.medium,
      letterSpacing: AppLetterSpacings.space0_1,
    ),
    bodyLarge: TextStyle(
      fontSize: AppFontSizes.size16,
      height: AppTextHeights.line1_5,
      fontWeight: AppFontWeights.regular,
    ),
    bodyMedium: TextStyle(
      fontSize: AppFontSizes.size14,
      height: AppTextHeights.line1_43,
      fontWeight: AppFontWeights.regular,
      letterSpacing: AppLetterSpacings.space0_25,
    ),
    bodySmall: TextStyle(
      fontSize: AppFontSizes.size12,
      height: AppTextHeights.line1_33,
      fontWeight: AppFontWeights.regular,
      letterSpacing: AppLetterSpacings.space0_4,
    ),
    labelLarge: TextStyle(
      fontSize: AppFontSizes.size14,
      height: AppTextHeights.line1_43,
      fontWeight: AppFontWeights.medium,
      letterSpacing: AppLetterSpacings.space0_1,
    ),
    labelMedium: TextStyle(
      fontSize: AppFontSizes.size12,
      height: AppTextHeights.line1_33,
      fontWeight: AppFontWeights.medium,
      letterSpacing: AppLetterSpacings.space0_5,
    ),
    labelSmall: TextStyle(
      fontSize: AppFontSizes.size11,
      height: AppTextHeights.line1_45,
      fontWeight: AppFontWeights.medium,
      letterSpacing: AppLetterSpacings.space0_5,
    ),
  );

  static TextStyle pageTitle(TextTheme textTheme) =>
      textTheme.headlineSmall ?? const TextStyle(fontSize: AppFontSizes.size24);

  static TextStyle pageDescription(TextTheme textTheme) =>
      textTheme.bodyMedium ?? const TextStyle(fontSize: AppFontSizes.size14);

  static TextStyle sectionHeading(TextTheme textTheme) =>
      textTheme.titleLarge ?? const TextStyle(fontSize: AppFontSizes.size22);

  static TextStyle cardTitle(TextTheme textTheme) =>
      textTheme.titleMedium ?? const TextStyle(fontSize: AppFontSizes.size16);

  static TextStyle kpiValue(TextTheme textTheme) =>
      textTheme.titleLarge ?? const TextStyle(fontSize: AppFontSizes.size22);

  static TextStyle tableHeader(TextTheme textTheme) =>
      textTheme.labelMedium ?? const TextStyle(fontSize: AppFontSizes.size12);

  static TextStyle tableCell(TextTheme textTheme) =>
      textTheme.bodyMedium ?? const TextStyle(fontSize: AppFontSizes.size14);

  static TextStyle formLabel(TextTheme textTheme) =>
      textTheme.labelLarge ?? const TextStyle(fontSize: AppFontSizes.size14);

  static TextStyle formInput(TextTheme textTheme) =>
      textTheme.bodyLarge ?? const TextStyle(fontSize: AppFontSizes.size16);

  static TextStyle helperText(TextTheme textTheme) =>
      textTheme.bodySmall ?? const TextStyle(fontSize: AppFontSizes.size12);

  static TextStyle errorText(TextTheme textTheme) =>
      helperText(textTheme).copyWith(fontWeight: AppFontWeights.medium);

  static TextStyle navigationLabel(TextTheme textTheme) =>
      textTheme.labelMedium ?? const TextStyle(fontSize: AppFontSizes.size12);

  static TextStyle navigationGroupHeading(TextTheme textTheme) =>
      textTheme.titleSmall ?? const TextStyle(fontSize: AppFontSizes.size14);

  static TextStyle chartLabel(TextTheme textTheme) =>
      textTheme.labelSmall ?? const TextStyle(fontSize: AppFontSizes.size11);

  static TextStyle metadata(TextTheme textTheme) => helperText(textTheme);

  static TextStyle dialogTitle(TextTheme textTheme) =>
      textTheme.titleLarge ?? const TextStyle(fontSize: AppFontSizes.size22);

  /// Aligns changing currency and quantity values with tabular figures where
  /// the selected font family provides that OpenType feature.
  static TextStyle financialAmount(TextTheme textTheme) =>
      (textTheme.titleMedium ?? const TextStyle(fontSize: AppFontSizes.size16))
          .copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
            fontWeight: AppFontWeights.semiBold,
          );
}

/// أنماط النصوص الجاهزة: الوزن والحجم من [AppFontWeights] و[AppFontSizes] فقط.
class AppFonts {
  const AppFonts._();

  static TextStyle base(BuildContext context) =>
      TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color);

  static TextStyle _style(
    BuildContext context,
    FontWeight weight,
    double size,
  ) =>
      base(context)
          .copyWith(fontWeight: weight, fontSize: size.clamp(1.0, 1000.0));

  // ===== Regular =====
  static TextStyle regular12(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size12);
  static TextStyle regular14(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size14);
  static TextStyle regular16(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size16);
  static TextStyle regular18(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size18);
  static TextStyle regular20(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size20);
  static TextStyle regular24(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size24);
  static TextStyle regular28(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size28);
  static TextStyle regular32(BuildContext context) =>
      _style(context, AppFontWeights.regular, AppFontSizes.size32);

  // ===== Medium =====
  static TextStyle medium12(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size12);
  static TextStyle medium14(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size14);
  static TextStyle medium16(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size16);
  static TextStyle medium18(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size18);
  static TextStyle medium20(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size20);
  static TextStyle medium24(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size24);
  static TextStyle medium28(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size28);
  static TextStyle medium32(BuildContext context) =>
      _style(context, AppFontWeights.medium, AppFontSizes.size32);

  // ===== SemiBold =====
  static TextStyle semiBold12(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size12);
  static TextStyle semiBold14(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size14);
  static TextStyle semiBold16(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size16);
  static TextStyle semiBold18(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size18);
  static TextStyle semiBold20(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size20);
  static TextStyle semiBold24(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size24);
  static TextStyle semiBold28(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size28);
  static TextStyle semiBold32(BuildContext context) =>
      _style(context, AppFontWeights.semiBold, AppFontSizes.size32);

  // ===== Bold =====
  static TextStyle bold12(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size12);
  static TextStyle bold14(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size14);
  static TextStyle bold16(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size16);
  static TextStyle bold18(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size18);
  static TextStyle bold20(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size20);
  static TextStyle bold24(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size24);
  static TextStyle bold28(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size28);
  static TextStyle bold32(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size32);
  static TextStyle bold36(BuildContext context) =>
      _style(context, AppFontWeights.bold, AppFontSizes.size36);
}
