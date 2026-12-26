import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';

/// One "Label: value" line, as the subscription pages list their figures.
class SubscriptionDetailRow extends StatelessWidget {
  const SubscriptionDetailRow({
    super.key,
    required this.label,
    required this.value,
    this.style,
  });

  final String label;
  final String value;

  /// Optional emphasis for this one line (for example the plan price);
  /// the wording stays a single sentence either way.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text(
        '$label: $value',
        style: style ?? AppFonts.regular14(context),
      ),
    );
  }
}
