import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';

/// The title, subtitle and actions of an admin page.
///
/// It matches the customers and orders headers and stacks the actions under
/// the title on narrow screens so long Arabic labels never overflow.
class AdminPageHeader extends StatelessWidget {
  const AdminPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const <Widget>[],
    this.progress,
    this.progressLabel,
    this.footer,
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;
  final double? progress;
  final String? progressLabel;

  /// Content under the title, such as the bulk selection row of products.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (progress != null) ...[
          _ProgressRow(progress: progress!, label: progressLabel),
          const SizedBox(height: AppSpacing.sm),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final heading = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.start,
                  style: AppTypography.pageTitle(theme.textTheme).copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                Text(
                  subtitle,
                  textAlign: TextAlign.start,
                  style: AppTypography.pageDescription(theme.textTheme)
                      .copyWith(color: muted),
                ),
              ],
            );

            if (actions.isEmpty) return heading;

            final actionRow = Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            );

            if (constraints.maxWidth < AppBreakpoints.pageCanvas) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading,
                  const SizedBox(height: AppSpacing.md),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: actionRow,
                  ),
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: heading),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * .6,
                  ),
                  child: actionRow,
                ),
              ],
            );
          },
        ),
        if (footer != null) ...[const SizedBox(height: AppSpacing.sm), footer!],
      ],
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({required this.progress, this.label});

  final double progress;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        SizedBox(
          width: AppDimensions.progressIndicatorWidth,
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(
              theme.colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          localizeDigits('${(progress * 100).toInt()}%'),
          style: AppTypography.metadata(theme.textTheme)
              .copyWith(color: muted, fontWeight: AppFontWeights.semiBold),
        ),
        if (label != null && label!.isNotEmpty) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            label!,
            style: AppTypography.metadata(theme.textTheme)
                .copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}
