import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/motion_tokens.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';

/// The same underlined, equal-width tabs used by order history.
class PageTabs extends StatelessWidget {
  const PageTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColor.borderColor)),
    ),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < labels.length; index++)
            Expanded(
              child: Semantics(
                button: true,
                selected: selectedIndex == index,
                label: labels[index],
                excludeSemantics: true,
                onTap: () => onSelected(index),
                child: Material(
                  color: AppColor.transparent,
                  child: InkWell(
                    onTap: () => onSelected(index),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSizes.px48,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              labels[index],
                              textAlign: TextAlign.center,
                              style: AppFonts.medium16(context).copyWith(
                                color: selectedIndex == index
                                    ? AppColor.primaryColor
                                    : AppColor.greyColor,
                              ),
                            ),
                          ),
                          Container(
                            height: AppSpacing.xs,
                            decoration: BoxDecoration(
                              color: selectedIndex == index
                                  ? AppColor.primaryColor
                                  : AppColor.transparent,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(AppRadius.r8),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Keeps taps and horizontal swipes on one controller, including Arabic RTL.
class SwipeTabs extends StatelessWidget {
  const SwipeTabs({super.key, required this.labels, required this.children});
  final List<String> labels;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    assert(labels.length == children.length);
    assert(labels.length > 1);
    return DefaultTabController(
      length: labels.length,
      animationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : MotionTokens.pageSlide,
      child: Builder(
        builder: (context) {
          final controller = DefaultTabController.of(context);
          return Column(
            children: [
              AnimatedBuilder(
                animation: controller,
                builder: (context, _) => PageTabs(
                  labels: labels,
                  selectedIndex: controller.index,
                  onSelected: (index) => controller.animateTo(index),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: controller,
                  children: [
                    for (final child in children) _RetainedTab(child: child),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RetainedTab extends StatefulWidget {
  const _RetainedTab({required this.child});
  final Widget child;
  @override
  State<_RetainedTab> createState() => _RetainedTabState();
}

class _RetainedTabState extends State<_RetainedTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
