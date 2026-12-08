import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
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
    final theme = Theme.of(context);
    final modern = theme.extension<AppThemeSettings>()?.isModern ?? false;
    final floating =
        context
            .maybeRead<DesignCubit>()
            ?.state
            .theme
            .componentVariantsForScreen('home')
            .bottomNavigation ==
        BottomNavigationVariant.floating;
    final Widget bar = modern
        ? NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: onTap,
            backgroundColor: theme.colorScheme.surface,
            elevation: AppElevation.flat,
            destinations: [
              for (final tab in tabs)
                NavigationDestination(icon: tab.icon, label: tab.label),
            ],
          )
        : BottomNavigationBar(
            currentIndex: currentIndex,
            onTap: onTap,
            type: BottomNavigationBarType.fixed,
            backgroundColor: AppColor.cardSurface,
            selectedItemColor: context.customerPrimary,
            unselectedItemColor: context.customerOnSurfaceVariant,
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
          AppSpacing.none,
          AppSpacing.md,
          AppSpacing.px10,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.r28),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColor.cardSurface,
              border: Border.all(color: AppColor.borderColor),
              borderRadius: BorderRadius.circular(AppRadius.r28),
              boxShadow: modern
                  ? AppShadows.floating
                  : AppShadows.custom(
                      color: AppColor.shadowSoft,
                      blurRadius: AppSizes.px18,
                      offset: const Offset(0, AppSizes.px5),
                    ),
            ),
            child: bar,
          ),
        ),
      ),
    );
    if (!floating) return bar;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColor.cardSurface,
              border: Border.all(color: AppColor.borderColor),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x16000000),
                  blurRadius: 18,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: bar,
          ),
        ),
      ),
    );
  }
}
