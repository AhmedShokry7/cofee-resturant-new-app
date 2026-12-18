import 'package:admin_app/core/theme/typography.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/app_theme.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

/// صفحة المظهر: وضع الألوان ونوع الخط. كل اختيار يُطبَّق فورًا على اللوحة.
class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminPageFrame(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminPageHeader(
              title: S.appearance,
              subtitle: S.appearanceSubtitle,
            ),
            const SizedBox(height: AppSpacing.lg),
            ListenableBuilder(
              listenable: AppTheme.instance,
              builder: (context, _) => AdminSectionCard(
                title: S.appearanceModeTitle,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final mode in AppThemeMode.values)
                      _ChoiceTile(
                        key: ValueKey('mode-${mode.name}'),
                        icon: _modeIcon(mode),
                        label: _modeLabel(mode),
                        selected: AppTheme.instance.mode == mode,
                        onTap: () => AppTheme.instance.setMode(mode),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ListenableBuilder(
              listenable: AppTheme.instance,
              builder: (context, _) => AdminSectionCard(
                title: S.appearanceFontTitle,
                child: Column(
                  children: [
                    for (final font in AdminFontFamily.values)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: _FontTile(
                          key: ValueKey('font-${font.name}'),
                          font: font,
                          selected: AppTheme.instance.font == font,
                          onTap: () => AppTheme.instance.setFont(font),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _modeLabel(AppThemeMode mode) => switch (mode) {
    AppThemeMode.system => S.themeSystem,
    AppThemeMode.light => S.themeLight,
    AppThemeMode.dark => S.themeDark,
  };

  static IconData _modeIcon(AppThemeMode mode) => switch (mode) {
    AppThemeMode.system => AppIcons.smartPhone01,
    AppThemeMode.light => AppIcons.sun03,
    AppThemeMode.dark => AppIcons.moon01,
  };
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _TileFrame(
      selected: selected,
      onTap: onTap,
      width: 160,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            icon,
            size: 18,
            color: selected ? AppColor.adminAccent : adminMutedColor(theme),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            label,
            style: TextStyle(
              fontWeight: AppFontWeights.semiBold,
              color: adminHeadingColor(theme),
            ),
          ),
        ],
      ),
    );
  }
}

class _FontTile extends StatelessWidget {
  const _FontTile({
    super.key,
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final AdminFontFamily font;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _TileFrame(
      selected: selected,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  font.family,
                  style: TextStyle(
                    fontWeight: AppFontWeights.semiBold,
                    color: adminHeadingColor(theme),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  S.appearanceFontSample,
                  style: TextStyle(
                    fontFamily: font.family,
                    fontSize: AppFontSizes.size16,
                    color: adminBodyColor(theme),
                  ),
                ),
              ],
            ),
          ),
          if (selected)
            const AppIcon(
              AppIcons.checkmarkCircle01,
              size: 20,
              color: AppColor.adminAccent,
            ),
        ],
      ),
    );
  }
}

class _TileFrame extends StatelessWidget {
  const _TileFrame({
    required this.selected,
    required this.onTap,
    required this.child,
    this.width,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = adminIsDark(theme);
    return SizedBox(
      width: width,
      child: Material(
        color: selected
            ? (dark
                  ? adminTintedSurfaceColor(theme)
                  : AppColor.adminAccentSurface)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected
                    ? AppColor.adminAccent
                    : adminControlBorderColor(theme),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
