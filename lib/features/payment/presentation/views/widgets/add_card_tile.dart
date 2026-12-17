import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';

import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class AddCardTile extends StatelessWidget {
  const AddCardTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      // No InkWell wash: its ripple read as a stained rectangle under the
      // tile.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.r8),
            border: Border.all(color: AppColor.borderColor),
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.creditCard,
                size: AppSpacing.xl,
                color: context.customerOnSurfaceVariant,
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  S.addCard,
                  style: AppFonts.regular14(context)
                      .copyWith(color: context.customerOnSurfaceVariant),
                ),
              ),
              Icon(
                AppIcons.add,
                size: AppSizes.px20,
                color: context.customerOnSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
