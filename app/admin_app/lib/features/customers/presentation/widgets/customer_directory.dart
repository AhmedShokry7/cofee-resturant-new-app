import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';
import 'package:admin_app/features/customers/presentation/models/customer_filter.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_cards.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_directory_toolbar.dart';
import 'package:admin_app/features/customers/presentation/widgets/customer_table.dart';
import 'package:admin_app/shared/widgets/admin_pagination.dart';

class CustomerExportRequest {
  const CustomerExportRequest({
    required this.search,
    required this.filter,
    required this.selectedIds,
  });

  final String search;
  final CustomerFilter filter;
  final Set<String> selectedIds;
}

class CustomerDirectory extends StatefulWidget {
  const CustomerDirectory({
    super.key,
    required this.customers,
    required this.total,
    required this.page,
    required this.search,
    required this.filter,
    required this.onSearchChanged,
    required this.onFilterChanged,
    required this.onPageChanged,
    required this.onOpen,
    required this.onExport,
    required this.exporting,
  });

  final List<AdminCustomer> customers;
  final int total;
  final int page;
  final String search;
  final CustomerFilter filter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<CustomerFilter> onFilterChanged;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<AdminCustomer> onOpen;
  final ValueChanged<CustomerExportRequest> onExport;
  final ValueListenable<bool>? exporting;

  @override
  State<CustomerDirectory> createState() => _CustomerDirectoryState();
}

class _CustomerDirectoryState extends State<CustomerDirectory> {
  // A fuller page keeps the directory useful on the admin's wide layouts and
  // avoids reserving most of the table for decorative empty rows.
  static const _pageSize = 9;

  late final TextEditingController _searchController;
  final Set<String> _selectedIds = <String>{};
  CustomerFilter _filter = CustomerFilter.all;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.search);
    _filter = widget.filter;
  }

  @override
  void didUpdateWidget(CustomerDirectory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.search != widget.search) {
      if (_searchController.text.trim() != widget.search) {
        _searchController.value = TextEditingValue(
          text: widget.search,
          selection: TextSelection.collapsed(offset: widget.search.length),
        );
      }
    }
    if (oldWidget.filter != widget.filter) _filter = widget.filter;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AdminCustomer> get _filtered =>
      filterCustomers(widget.customers, search: widget.search, filter: _filter);

  void _toggle(AdminCustomer customer) {
    setState(() {
      if (!_selectedIds.remove(customer.id)) {
        _selectedIds.add(customer.id);
      }
    });
  }

  void _toggleAll() {
    final filtered = _filtered;
    final allSelected =
        filtered.isNotEmpty &&
        filtered.every((customer) => _selectedIds.contains(customer.id));
    setState(() {
      if (allSelected) {
        for (final customer in filtered) {
          _selectedIds.remove(customer.id);
        }
      } else {
        _selectedIds.addAll(filtered.map((customer) => customer.id));
      }
    });
  }

  void _setFilter(CustomerFilter filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    widget.onFilterChanged(filter);
  }

  void _clearFilter() {
    if (_filter == CustomerFilter.all) return;
    setState(() => _filter = CustomerFilter.all);
    widget.onFilterChanged(CustomerFilter.all);
  }

  void _clearAll() {
    _searchController.clear();
    widget.onSearchChanged('');
    setState(() => _filter = CustomerFilter.all);
    widget.onFilterChanged(CustomerFilter.all);
  }

  void _export() {
    if (widget.total == 0) return;
    widget.onExport(
      CustomerExportRequest(
        search: widget.search,
        filter: _filter,
        selectedIds: Set<String>.unmodifiable(_selectedIds),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final filtered = _filtered;
    final pages = widget.total == 0 ? 0 : (widget.total / _pageSize).ceil();
    final page = pages == 0 ? 0 : widget.page.clamp(0, pages - 1);
    final visible = filtered;
    final selectedCount = filtered
        .where((customer) => _selectedIds.contains(customer.id))
        .length;
    final allSelected = selectedCount == 0
        ? false
        : selectedCount == filtered.length
        ? true
        : null;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(
          color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: dark
            ? const []
            : const [
                BoxShadow(
                  color: AppColor.inkWashFaint,
                  blurRadius: 24,
                  offset: Offset(0, 5),
                ),
              ],
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomerDirectoryToolbar(
            searchController: _searchController,
            onSearchChanged: widget.onSearchChanged,
            filter: _filter,
            onFilterChanged: _setFilter,
            onClearFilter: _clearFilter,
            onExport: _export,
            exporting: widget.exporting,
            exportEnabled: widget.total > 0,
          ),
          const SizedBox(height: AppSizes.px14),
          Expanded(
            child: filtered.isEmpty
                ? _EmptyState(
                    hasCustomers: widget.total > 0,
                    canClear:
                        _filter != CustomerFilter.all ||
                        widget.search.trim().isNotEmpty,
                    onClear: _clearAll,
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      bool isSelected(AdminCustomer customer) =>
                          _selectedIds.contains(customer.id);
                      if (constraints.maxWidth < 840) {
                        return CustomerCards(
                          customers: visible,
                          isSelected: isSelected,
                          onToggle: _toggle,
                          onOpen: widget.onOpen,
                        );
                      }
                      return CustomerTable(
                        customers: visible,
                        isSelected: isSelected,
                        allSelected: allSelected,
                        onToggle: _toggle,
                        onToggleAll: _toggleAll,
                        onOpen: widget.onOpen,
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
                  S.customersRowsLabel(first, last, count),
              onChanged: widget.onPageChanged,
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.hasCustomers,
    required this.canClear,
    required this.onClear,
  });

  final bool hasCustomers;
  final bool canClear;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.userMultiple,
              size: 38,
              color: muted.withValues(alpha: .6),
            ),
            const SizedBox(height: AppSizes.px10),
            Text(
              hasCustomers ? S.customersNoMatches : S.noCustomersFound,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: muted,
                fontSize: AppFontSizes.size12,
                height: AppTextHeights.line1_5,
              ),
            ),
            if (canClear)
              TextButton(
                onPressed: onClear,
                child: Text(S.customersClearFilter),
              ),
          ],
        ),
      ),
    );
  }
}
