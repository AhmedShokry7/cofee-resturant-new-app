import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  group('localized delivery branch names', () {
    test('uses the Arabic name in Arabic and English name in English', () {
      const branch = DeliveryBranchSetting({
        'branch_name_ar': 'فرع العليا',
        'branch_name_en': 'Olaya branch',
      });

      expect(branch.branch, 'Olaya branch');
      AppLocale.instance.debugSet(AppLanguage.arabic);
      expect(branch.branch, 'فرع العليا');
      AppLocale.instance.debugSet(AppLanguage.english);
      expect(branch.branch, 'Olaya branch');
    });

    test('falls back to the available stored name, never an identifier', () {
      AppLocale.instance.debugSet(AppLanguage.arabic);
      expect(
        const DeliveryRepresentative({
          'branch_id': 'branch-id',
          'branch_name_ar': '',
          'branch_name_en': 'Olaya branch',
        }).branch,
        'Olaya branch',
      );
      expect(
        const DeliveryRepresentative({'branch_id': 'branch-id'}).branch,
        'اسم الفرع غير متاح',
      );
    });
  });

  group('authoritative delivery payment display', () {
    DeliveryOrder order({
      String status = 'unpaid',
      String method = 'card',
      double total = 100,
      double paid = 0,
      double refunded = 0,
      bool includeStatus = true,
    }) => DeliveryOrder({
      if (includeStatus) 'payment_status': status,
      'payment_method_code': method,
      'grand_total': total,
      'verified_paid': paid,
      'verified_refunded': refunded,
      'cash_due': method == 'cash' ? total - paid : 0,
    });

    test('distinguishes paid, unpaid, cash due, and partial payment', () {
      expect(order(status: 'paid', paid: 100).paymentDisplayState, 'paid');
      expect(order().paymentDisplayState, 'unpaid');
      expect(order(method: 'cash').paymentDisplayState, 'cash_on_delivery');
      expect(
        order(status: 'pending', paid: 25).paymentDisplayState,
        'partially_paid',
      );
    });

    test('distinguishes pending, failed, full and partial refunds', () {
      expect(order(status: 'pending').paymentDisplayState, 'pending');
      expect(order(status: 'failed').paymentDisplayState, 'failed');
      expect(
        order(status: 'refunded', paid: 100, refunded: 100).paymentDisplayState,
        'refunded',
      );
      expect(
        order(status: 'paid', paid: 100, refunded: 20).paymentDisplayState,
        'partially_refunded',
      );
    });

    test('keeps missing payment information unknown', () {
      expect(order(includeStatus: false).paymentDisplayState, 'unknown');
      expect(order(status: 'paid').paymentDisplayState, 'unknown');
    });
  });
}
