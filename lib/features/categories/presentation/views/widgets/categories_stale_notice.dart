import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';

/// Makes the presentation-only category cache visible as stale while a server
/// refresh is running or has failed.
class CategoriesStaleNotice extends StatelessWidget {
  const CategoriesStaleNotice({
    super.key,
    required this.isRefreshing,
    required this.onRetry,
  });

  final bool isRefreshing;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColor.cardSurface,
        border: Border.all(color: AppColor.borderColor),
        borderRadius: BorderRadius.circular(AppRadius.r12),
      ),
      child: Row(
        children: [
          Icon(AppIcons.offline, color: AppColor.greyColor),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              S.categoriesDataMayBeOutdated,
              style: AppFonts.base(context),
            ),
          ),
          CustomTextButton(
            onPressed: isRefreshing ? null : onRetry,
            child: Text(S.retry),
          ),
        ],
      ),
    ),
  );
}
