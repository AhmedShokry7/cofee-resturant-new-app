import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/shared/widgets/admin_filter_button.dart';
import 'package:admin_app/shared/widgets/admin_toolbar.dart';

/// The search box and the single filter menu shared by the admin directories.
class AdminDirectoryToolbar<T> extends StatelessWidget {
  const AdminDirectoryToolbar({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.searchHint,
    required this.filter,
    required this.allLabel,
    required this.options,
    required this.optionLabel,
    required this.onFilterChanged,
    required this.onClearFilter,
    required this.filterLabel,
    this.hasActiveFilter = false,
    this.trailingActions = const <Widget>[],
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final String searchHint;

  final T filter;
  final String allLabel;
  final List<T> options;
  final String Function(T option) optionLabel;
  final ValueChanged<T> onFilterChanged;
  final VoidCallback onClearFilter;

  /// The name of the filter menu, used for its tooltip.
  final String filterLabel;

  final bool hasActiveFilter;
  final List<Widget> trailingActions;

  @override
  Widget build(BuildContext context) {
    final search = AdminSearchField(
      controller: searchController,
      onChanged: onSearchChanged,
      hintText: searchHint,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        final actions = _actions();
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              search,
              const SizedBox(height: AppSizes.px8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: actions,
              ),
            ],
          );
        }
        return Row(
          children: [
            SizedBox(
              width: constraints.maxWidth >= AppBreakpoints.wideLayout
                  ? AppDimensions.searchFieldWidth
                  : AppDimensions.searchFieldWidthCompact,
              child: search,
            ),
            const Spacer(),
            actions,
          ],
        );
      },
    );
  }

  Widget _actions() => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      AdminFilterButton<T>(
        filter: filter,
        options: options,
        optionLabel: optionLabel,
        onFilterChanged: onFilterChanged,
        filterLabel: filterLabel,
        hasActiveFilter: hasActiveFilter,
        onClearFilter: onClearFilter,
      ),
      ...trailingActions,
    ],
  );
}
