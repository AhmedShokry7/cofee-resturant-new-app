import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/customers/domain/entities/admin_customer.dart';

enum CustomerFilter { all, vip, blacklisted, buyers, noOrders }

extension CustomerFilterView on CustomerFilter {
  String get label => switch (this) {
    CustomerFilter.all => S.customersFilterAll,
    CustomerFilter.vip => S.customersFilterVip,
    CustomerFilter.blacklisted => S.customersFilterBlacklisted,
    CustomerFilter.buyers => S.customersFilterBuyers,
    CustomerFilter.noOrders => S.customersFilterNoOrders,
  };

  bool matches(AdminCustomer customer) => switch (this) {
    CustomerFilter.all => true,
    CustomerFilter.vip => customer.isVip,
    CustomerFilter.blacklisted => customer.isBlacklisted,
    CustomerFilter.buyers => customer.ordersCount > 0,
    CustomerFilter.noOrders => customer.ordersCount == 0,
  };
}

List<AdminCustomer> filterCustomers(
  List<AdminCustomer> customers, {
  String search = '',
  CustomerFilter filter = CustomerFilter.all,
}) {
  final query = search.trim().toLowerCase();
  final phoneQuery = _normalizedSaudiPhone(query);
  return customers
      .where((customer) {
        if (!filter.matches(customer)) return false;
        if (query.isEmpty) return true;
        final text = <String>[
          customer.fullName ?? '',
          customer.email ?? '',
          customer.phone ?? '',
        ].join(' ').toLowerCase();
        if (text.contains(query)) return true;
        if (phoneQuery == null) return false;
        final phoneDigits = (customer.phone ?? '').replaceAll(
          RegExp(r'[^0-9]'),
          '',
        );
        return _normalizedSaudiPhone(phoneDigits) == phoneQuery;
      })
      .toList(growable: false);
}

String? _normalizedSaudiPhone(String value) {
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('00966')) return digits.substring(2);
  if (digits.startsWith('966')) return digits;
  if (digits.startsWith('05') && digits.length == 10) {
    return '966${digits.substring(1)}';
  }
  if (digits.startsWith('5') && digits.length == 9) return '966$digits';
  return digits;
}
