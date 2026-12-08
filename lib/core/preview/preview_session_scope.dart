import 'package:material_ui/material_ui.dart';

/// Synthetic authentication state for isolated Customer previews.
///
/// This scope is only enabled by [AppProviders] when preview mode is active;
/// production authentication continues to read Supabase's current session.
class PreviewSessionScope extends InheritedWidget {
  const PreviewSessionScope({
    super.key,
    required this.isSignedIn,
    required super.child,
  });

  final bool isSignedIn;

  static bool signedInOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PreviewSessionScope>()
          ?.isSignedIn ??
      false;

  @override
  bool updateShouldNotify(PreviewSessionScope oldWidget) =>
      isSignedIn != oldWidget.isSignedIn;
}
