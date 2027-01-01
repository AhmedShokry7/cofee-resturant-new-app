import 'package:new_coffee/core/theme/app_color.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';

/// A local theme keeps two mounted tabs from overwriting one another's colors.
class DesignScreenTheme extends StatelessWidget {
  const DesignScreenTheme({
    super.key,
    required this.pageId,
    required this.child,
  });
  final String pageId;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final palette = context.select(
      (DesignCubit? cubit) => cubit?.state.design.screenColors[pageId],
    );
    final base = Theme.of(context);
    Color? parse(String? hex) => hex == null
        ? null
        : Color(int.parse('FF${hex.substring(1)}', radix: 16));
    final primary = parse(palette?.primary);
    final background = parse(palette?.background);
    final surface = parse(palette?.surface);
    final text = parse(palette?.text);
    final onPrimary = primary == null
        ? null
        : primary.computeLuminance() > .18
        ? AppColor.blackDefault
        : AppColor.whiteColor;
    final scheme = base.colorScheme.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      surface: surface,
      onSurface: text,
    );
    final theme = palette == null
        ? base
        : base.copyWith(
            primaryColor: primary,
            scaffoldBackgroundColor: background,
            canvasColor: background,
            cardColor: surface,
            colorScheme: scheme,
            textTheme: base.textTheme.apply(
              bodyColor: text,
              displayColor: text,
            ),
            cardTheme: base.cardTheme.copyWith(color: surface),
            appBarTheme: base.appBarTheme.copyWith(
              backgroundColor: background,
              foregroundColor: text,
            ),
            filledButtonTheme: primary == null
                ? base.filledButtonTheme
                : FilledButtonThemeData(
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: onPrimary,
                    ).merge(base.filledButtonTheme.style),
                  ),
            elevatedButtonTheme: primary == null
                ? base.elevatedButtonTheme
                : ElevatedButtonThemeData(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: onPrimary,
                    ).merge(base.elevatedButtonTheme.style),
                  ),
          );
    return Theme(
      data: theme,
      child: _PageColors(
        primary: primary,
        surface: surface,
        background: background,
        text: text,
        child: child,
      ),
    );
  }

  // Headers have white text and icons even when a light accent is chosen.
  static List<Color> header(BuildContext context, Color start, Color end) {
    final color = primaryOf(context);
    if (color == null) return [start, end];
    final base = color.computeLuminance() > .18
        ? Color.lerp(color, AppColor.blackDefault, .56)!
        : color;
    return [base, Color.lerp(base, AppColor.blackDefault, .24)!];
  }

  static Color? primaryOf(BuildContext context) =>
      _PageColors.of(context)?.primary;
  static Color? surfaceOf(BuildContext context) =>
      _PageColors.of(context)?.surface;
  static Color? backgroundOf(BuildContext context) =>
      _PageColors.of(context)?.background;
  static Color? textOf(BuildContext context) => _PageColors.of(context)?.text;
}

class _PageColors extends InheritedWidget {
  const _PageColors({
    required this.primary,
    required this.surface,
    required this.background,
    required this.text,
    required super.child,
  });
  final Color? primary, surface, background, text;
  static _PageColors? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PageColors>();
  @override
  bool updateShouldNotify(_PageColors old) =>
      primary != old.primary ||
      surface != old.surface ||
      background != old.background ||
      text != old.text;
}
