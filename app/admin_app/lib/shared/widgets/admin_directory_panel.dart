import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_shadows.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

/// The bordered surface that holds an admin directory list.
class AdminDirectoryPanel extends StatelessWidget {
  const AdminDirectoryPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border.all(color: adminCardBorderColor(theme)),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: dark ? const [] : const [AppShadows.soft],
      ),
      padding: padding,
      child: child,
    );
  }
}
