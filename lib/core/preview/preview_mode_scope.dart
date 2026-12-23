import 'package:flutter/widgets.dart';

/// Exposes the dependency-injection preview boundary to screens.
///
/// Preview routes may render authenticated destinations against preview
/// repositories. The scope is deliberately separate from Supabase's process
/// state so widget tests and embedded previews can opt in without changing a
/// real customer session.
class PreviewModeScope extends InheritedWidget {
  const PreviewModeScope({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool isEnabled(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PreviewModeScope>()?.enabled ??
      false;

  @override
  bool updateShouldNotify(PreviewModeScope oldWidget) =>
      enabled != oldWidget.enabled;
}
