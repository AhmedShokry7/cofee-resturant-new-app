import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';

/// Material route that uses the Customer motion token for both directions.
class CustomerPageRoute<T> extends MaterialPageRoute<T> {
  CustomerPageRoute({
    required super.builder,
    super.settings,
    super.fullscreenDialog,
    this.duration = MotionTokens.routeTransition,
  });

  final Duration duration;

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => duration;
}
