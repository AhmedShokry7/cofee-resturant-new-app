import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';

/// Interactive bars for bounded rows returned by scoped reporting RPCs.
class AdminAssistantProductChart extends StatefulWidget {
  const AdminAssistantProductChart({
    super.key,
    required this.products,
    required this.arabic,
  }) : metricKey = 'units_sold',
       detailKey = 'line_sales',
       branchOrders = false;

  const AdminAssistantProductChart.branchOrders({
    super.key,
    required this.products,
    required this.arabic,
  }) : metricKey = 'orders',
       detailKey = 'order_total',
       branchOrders = true;

  final List<Map<String, dynamic>> products;
  final bool arabic;
  final String metricKey;
  final String detailKey;
  final bool branchOrders;

  @override
  State<AdminAssistantProductChart> createState() =>
      _AdminAssistantProductChartState();
}

class _AdminAssistantProductChartState
    extends State<AdminAssistantProductChart> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final rows = widget.products
        .where((row) => row[widget.metricKey] is num)
        .take(6)
        .toList(growable: false);
    if (rows.length < 2) return const SizedBox.shrink();
    final maximum = rows
        .map((row) => (row[widget.metricKey] as num).toDouble())
        .fold<double>(0, (max, value) => value > max ? value : max);
    final safeSelected = _selected < rows.length ? _selected : rows.length - 1;
    final selected = rows[safeSelected];
    final theme = Theme.of(context);
    String name(Map<String, dynamic> row) => widget.branchOrders
        ? '${row[widget.arabic ? 'branch_name_ar' : 'branch_name_en'] ?? row['branch_name_en'] ?? row['branch_name_ar'] ?? ''}'
        : '${row[widget.arabic ? 'name_ar' : 'name_en'] ?? row['name_en'] ?? row['name_ar'] ?? ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSizes.px12),
        Text(
          widget.branchOrders
              ? (widget.arabic ? 'عدد الطلبات حسب الفرع' : 'Orders by branch')
              : (widget.arabic
                    ? 'الوحدات المباعة حسب المنتج'
                    : 'Units sold by product'),
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: AppSizes.px8),
        for (var index = 0; index < rows.length; index++)
          InkWell(
            onTap: () => setState(() => _selected = index),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  SizedBox(
                    width: AppSizes.px96,
                    child: Text(
                      name(rows[index]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: maximum == 0
                          ? 0
                          : ((rows[index][widget.metricKey] as num).toDouble() /
                                    maximum)
                                .clamp(0.0, 1.0),
                      minHeight: index == safeSelected ? 10 : 7,
                      color: index == safeSelected
                          ? theme.colorScheme.primary
                          : theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(width: AppSizes.px8),
                  Text('${rows[index][widget.metricKey]}'),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSizes.px6),
        Text(
          '${name(selected)} · ${widget.branchOrders ? (widget.arabic ? 'إجمالي الطلبات' : 'Order total') : (widget.arabic ? 'مبيعات الأصناف' : 'Item sales')}: '
          '${selected[widget.detailKey] ?? '—'} ${selected['currency_code'] ?? ''}',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
