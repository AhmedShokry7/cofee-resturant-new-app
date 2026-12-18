import 'package:flutter/widgets.dart';

import 'package:new_coffee/features/design/data/model/published_design.dart';

/// Published motion preference for presentation widgets.
///
/// The scope keeps theme configuration out of Cubits and business flows. Widgets
/// can depend on a single inherited value, and a published change updates
/// mounted animations without rebuilding their owners manually.
class DesignMotionScope extends InheritedWidget {
  const DesignMotionScope({
    super.key,
    required this.preset,
    required super.child,
  });

  final DesignMotionPreset preset;

  static DesignMotionPreset presetOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesignMotionScope>()?.preset ??
      DesignMotionPreset.standard;

  /// OS accessibility settings always win over the published preference.
  static bool isReduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ||
      presetOf(context) == DesignMotionPreset.reduced;

  @override
  bool updateShouldNotify(DesignMotionScope oldWidget) =>
      oldWidget.preset != preset;
}
