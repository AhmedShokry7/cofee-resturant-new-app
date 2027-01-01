import 'package:new_coffee/features/design/presentation/design_screen_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_tabs.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/shared/utils/optional_provider.dart';

/// The bar the customer moves the tabs with.
class MainBottomBar extends StatelessWidget {
  const MainBottomBar({
    super.key,
    required this.tabs,
    required this.currentIndex,
    required this.onTap,
  });

  final List<MainTabView> tabs;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final floating =
        context
            .maybeRead<DesignCubit>()
            ?.state
            .theme
            .componentVariantsForScreen('home')
            .bottomNavigation ==
        BottomNavigationVariant.floating;
    final bar = BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      type: BottomNavigationBarType.fixed,
      backgroundColor:
          DesignScreenTheme.surfaceOf(context) ?? AppColor.cardSurface,
      selectedItemColor:
          DesignScreenTheme.primaryOf(context) ?? AppColor.primaryColor,
      unselectedItemColor: AppColor.greyColor,
      selectedLabelStyle: AppFonts.medium12(context),
      unselectedLabelStyle: AppFonts.medium12(context),
      items: [
        for (final tab in tabs)
          BottomNavigationBarItem(icon: tab.icon, label: tab.label),
      ],
    );
    if (!floating) return bar;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.px10,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.r28),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color:
                  DesignScreenTheme.surfaceOf(context) ?? AppColor.cardSurface,
              border: Border.all(color: AppColor.borderColor),
              borderRadius: BorderRadius.circular(AppRadius.r28),
              boxShadow: AppShadows.floatingBottomNavigation,
            ),
            child: bar,
          ),
        ),
      ),
    );
  }
}
