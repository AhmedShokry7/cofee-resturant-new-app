part of 'customer_page.dart';

extension _CustomerPageExport on _CustomerPageState {
  Future<void> _exportCustomers(CustomerExportRequest request) async {
    if (!mounted) return;
    _exporting.value = true;
    try {
      final filtered = await _cubit.loadCustomersForExport(
        search: request.search,
        filter: request.filter.name,
      );
      final selected = filtered
          .where((customer) => request.selectedIds.contains(customer.id))
          .toList(growable: false);
      final customers = selected.isEmpty ? filtered : selected;
      if (customers.isEmpty) return;
      final saved = await CustomerExcelExporter.save(customers);
      if (saved && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(S.customersExportSuccess)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(S.customersExportFailed)));
      }
    } finally {
      if (mounted) _exporting.value = false;
    }
  }
}
