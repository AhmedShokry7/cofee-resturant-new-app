import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/presentation/models/staff_filter.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_cards.dart';
import 'package:admin_app/features/staff/presentation/widgets/staff_table.dart';
import 'package:admin_app/shared/widgets/admin_directory_panel.dart';
import 'package:admin_app/shared/widgets/admin_directory_toolbar.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_pagination.dart';

class StaffDirectory extends StatefulWidget {
  const StaffDirectory({
    super.key,
    required this.staff,
    required this.search,
    required this.onSearchChanged,
    required this.total,
    required this.page,
    required this.filter,
    required this.onFilterChanged,
    required this.onPageChanged,
    required this.canManagePermissions,
    required this.onManage,
    required this.onEdit,
    required this.onRemove,
    this.canReadEmployeeFiles = false,
    this.onEmployeeFile,
  });

  final List<AdminStaffMember> staff;
  final String search;
  final ValueChanged<String> onSearchChanged;
  final int total;
  final int page;
  final StaffFilter filter;
  final ValueChanged<StaffFilter> onFilterChanged;
  final ValueChanged<int> onPageChanged;
  final bool canManagePermissions;
  final ValueChanged<AdminStaffMember> onManage;
  final ValueChanged<AdminStaffMember> onEdit;
  final ValueChanged<AdminStaffMember> onRemove;
  final bool canReadEmployeeFiles;
  final ValueChanged<AdminStaffMember>? onEmployeeFile;

  @override
  State<StaffDirectory> createState() => _StaffDirectoryState();
}

class _StaffDirectoryState extends State<StaffDirectory> {
  static const _pageSize = 8;

  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.search);
  }

  @override
  void didUpdateWidget(StaffDirectory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.search != widget.search) {
      if (_searchController.text.trim() != widget.search) {
        _searchController.value = TextEditingValue(
          text: widget.search,
          selection: TextSelection.collapsed(offset: widget.search.length),
        );
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AdminStaffMember> get _filtered =>
      filterStaff(widget.staff, search: widget.search, filter: widget.filter);

  void _onSearchChanged(String value) {
    widget.onSearchChanged(value);
  }

  void _setFilter(StaffFilter filter) {
    if (widget.filter == filter) return;
    widget.onFilterChanged(filter);
  }

  void _clearFilter() {
    if (widget.filter == StaffFilter.all) return;
    widget.onFilterChanged(StaffFilter.all);
  }

  void _clearAll() {
    _searchController.clear();
    widget.onSearchChanged('');
    widget.onFilterChanged(StaffFilter.all);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final pages = widget.total == 0 ? 0 : (widget.total / _pageSize).ceil();
    final page = pages == 0 ? 0 : widget.page.clamp(0, pages - 1).toInt();
    final visible = filtered;
    final searching = widget.search.trim().isNotEmpty;
    final hasFilter = widget.filter != StaffFilter.all;

    return AdminDirectoryPanel(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AdminDirectoryToolbar<StaffFilter>(
            searchController: _searchController,
            onSearchChanged: _onSearchChanged,
            searchHint: S.searchStaffHint,
            filter: widget.filter,
            allLabel: S.filters,
            options: StaffFilter.values,
            optionLabel: (filter) => filter.label,
            onFilterChanged: _setFilter,
            onClearFilter: _clearFilter,
            filterLabel: S.staffFilter,
            hasActiveFilter: hasFilter,
          ),
          const SizedBox(height: AppSizes.px14),
          Expanded(
            child: filtered.isEmpty
                ? AdminEmptyState(
                    icon: widget.staff.isEmpty || (!searching && !hasFilter)
                        ? AppIcons.userMultiple
                        : AppIcons.userSearch01,
                    message: searching
                        ? S.staffNoMatches
                        : hasFilter
                        ? S.staffEmptyFilter
                        : S.noStaffFound,
                    action: searching || hasFilter
                        ? TextButton(
                            onPressed: _clearAll,
                            child: Text(S.clearFilters),
                          )
                        : null,
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth < 840) {
                        return StaffCards(
                          staff: visible,
                          canManagePermissions: widget.canManagePermissions,
                          onManage: widget.onManage,
                          onEdit: widget.onEdit,
                          onRemove: widget.onRemove,
                          canReadEmployeeFiles: widget.canReadEmployeeFiles,
                          onEmployeeFile: widget.onEmployeeFile,
                        );
                      }
                      return StaffTable(
                        staff: visible,
                        canManagePermissions: widget.canManagePermissions,
                        onManage: widget.onManage,
                        onEdit: widget.onEdit,
                        onRemove: widget.onRemove,
                        canReadEmployeeFiles: widget.canReadEmployeeFiles,
                        onEmployeeFile: widget.onEmployeeFile,
                      );
                    },
                  ),
          ),
          if (widget.total > 0)
            AdminPagination(
              page: page,
              pages: pages,
              count: widget.total,
              pageSize: _pageSize,
              labelBuilder: (first, last, count) =>
                  S.staffRowsLabel(first, last, count),
              onChanged: widget.onPageChanged,
            ),
        ],
      ),
    );
  }
}
