import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/font_family_cubit.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/app_icon.dart';
import 'package:new_coffee/shared/widgets/selection_radio.dart';
import 'package:new_coffee/shared/widgets/sheet_handle.dart';

/// Unified appearance sheet combining color mode (light/dark) and font family
/// selection in one place, matching the admin dashboard's Appearance grouping.
Future<void> showSettingsAppearanceSheet(
  BuildContext context, {
  ThemeModeCubit? themeCubit,
  FontFamilyCubit? fontCubit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColor.cardSurface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.r32)),
    ),
    builder: (sheetContext) => _AppearanceSheet(
      themeCubit: themeCubit,
      fontCubit: fontCubit,
    ),
  );
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet({
    required this.themeCubit,
    required this.fontCubit,
  });

  final ThemeModeCubit? themeCubit;
  final FontFamilyCubit? fontCubit;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.8;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: SheetHandle()),
              SizedBox(height: AppSpacing.md),
              Text(
                S.appearance,
                textAlign: TextAlign.center,
                style: AppFonts.bold18(context),
              ),
              if (themeCubit != null) ...[
                SizedBox(height: AppSpacing.lg),
                Text(
                  S.colorMode,
                  style: AppFonts.semiBold14(context)
                      .copyWith(color: AppColor.textSecondary),
                ),
                SizedBox(height: AppSpacing.sm),
                BlocBuilder<ThemeModeCubit, ThemeMode>(
                  bloc: themeCubit,
                  builder: (context, mode) => Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Expanded(
                        child: _ModeCard(
                          label: S.lightTheme,
                          icon: AppIcons.sparkles,
                          selected: mode != ThemeMode.dark,
                          onTap: () => themeCubit!.set(ThemeMode.light),
                        ),
                      ),
                      Expanded(
                        child: _ModeCard(
                          label: S.darkTheme,
                          icon: AppIcons.darkMode,
                          selected: mode == ThemeMode.dark,
                          onTap: () => themeCubit!.set(ThemeMode.dark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (fontCubit != null) ...[
                SizedBox(height: AppSpacing.lg),
                Text(
                  S.fontDialogTitle,
                  style: AppFonts.semiBold14(context)
                      .copyWith(color: AppColor.textSecondary),
                ),
                SizedBox(height: AppSpacing.sm),
                BlocBuilder<FontFamilyCubit, CustomerFontFamily>(
                  bloc: fontCubit,
                  builder: (context, currentFont) => Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.xs,
                    children: [
                      for (final font in CustomerFontFamily.values)
                        _FontOption(
                          font: font,
                          selected: currentFont == font,
                          onTap: () => fontCubit!.setFont(font),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activeColor = AppColor.isDarkMode
        ? AppColor.textPrimary
        : AppColor.primaryColorDeep;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? AppColor.primarySoft : AppColor.surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.r16),
          side: BorderSide(
            color: selected ? AppColor.primaryColor : AppColor.borderColor,
            width: selected ? AppSizes.px1_5 : AppSizes.px1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppIcon(
                  icon,
                  size: AppIconSize.lg,
                  color: selected ? activeColor : AppColor.textSecondary,
                ),
                SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.semiBold14(context).copyWith(
                        color: selected ? activeColor : AppColor.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FontOption extends StatelessWidget {
  const _FontOption({
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final CustomerFontFamily font;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      checked: selected,
      child: Material(
        color: selected ? AppColor.primarySoft : AppColor.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.r14),
          side: BorderSide(
            color: selected ? AppColor.primaryRing : AppColor.borderColor,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                SelectionRadio(selected: selected),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        font.family,
                        style: AppFonts.semiBold14(context),
                      ),
                      SizedBox(height: AppSpacing.xxs),
                      Text(
                        S.fontSample,
                        style: AppFonts.regular12(context).copyWith(
                          fontFamily: font.family,
                          color: AppColor.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
