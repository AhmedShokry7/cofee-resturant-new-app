import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/loyalty/presentation/manager/admin_loyalty_excel_controller.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

class LoyaltyPointsImportReportDialog extends StatelessWidget {
  const LoyaltyPointsImportReportDialog({super.key, required this.report});

  final LoyaltyPointsImportReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasErrors = report.errors.isNotEmpty;
    return AlertDialog(
      title: Row(
        children: [
          Icon(
            hasErrors ? Icons.error_outline : Icons.check_circle_outline,
            size: AppSizes.px24,
            color: hasErrors ? AppColor.errorColor : AppColor.adminAccent,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(S.importSummary)),
        ],
      ),
      content: SizedBox(
        width: AppDimensions.dialogBodyWidthContent,
        height: hasErrors ? AppDimensions.dialogBodyHeightForm : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: adminTintedSurfaceColor(theme),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: adminCardBorderColor(theme)),
              ),
              child: Column(
                children: [
                  _summaryRow(context, S.rowsCount, report.rowCount),
                  const SizedBox(height: AppSpacing.xs),
                  _summaryRow(
                    context,
                    S.loyaltyExcelUpdatedCount,
                    report.updated,
                    color: AppColor.adminAccent,
                  ),
                  if (report.unchanged > 0) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _summaryRow(
                      context,
                      S.loyaltyExcelUnchangedCount,
                      report.unchanged,
                    ),
                  ],
                  if (hasErrors) ...[
                    const SizedBox(height: AppSpacing.xs),
                    _summaryRow(
                      context,
                      S.loyaltyExcelFailedCount,
                      report.errors.length,
                      color: AppColor.errorColor,
                    ),
                  ],
                ],
              ),
            ),
            if (hasErrors) ...[
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  S.invalidRows,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: adminCardBorderColor(theme)),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    itemCount: report.errors.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final error = report.errors[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: AppSizes.px56,
                              child: Text(
                                localizeDigits('#${error.rowNumber}'),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: adminMutedColor(theme),
                                  fontWeight: AppFontWeights.semiBold,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (error.customer?.isNotEmpty == true)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: AppSpacing.xxs,
                                      ),
                                      child: Text(
                                        error.customer!,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              fontWeight:
                                                  AppFontWeights.semiBold,
                                            ),
                                      ),
                                    ),
                                  Text(
                                    error.reason,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColor.errorColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(S.close),
        ),
      ],
    );
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    int value, {
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: adminMutedColor(theme),
          ),
        ),
        Text(
          localizeDigits('$value'),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: color ?? adminBodyColor(theme),
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
      ],
    );
  }
}
