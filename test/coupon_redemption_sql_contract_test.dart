import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final migration = File(
    'supabase/migrations/20261206170000_coupon_redemption_serialization.sql',
  ).readAsStringSync();
  final checkoutEntries = File(
    'supabase/migrations/058_atomic_checkout_cart_and_order_keys.sql',
  ).readAsStringSync();
  final latestCheckoutEntry = File(
    'supabase/migrations/20261124085115_262_financial_vat_invoice_refund_foundation.sql',
  ).readAsStringSync();
  final rateLimitWrappers = File(
    'supabase/migrations/20261206163959_trusted_rate_limit_enforcement.sql',
  ).readAsStringSync();

  test(
    'checkout serializes coupon redemption before validating usage limits',
    () {
      final locks = RegExp(r'\n\s*for update;').allMatches(migration).toList();
      final cartSelect = migration.indexOf('select c.id into v_locked_cart_id');
      final couponSelect = migration.indexOf('select c.id into v_coupon_id');
      final delegatedValidation = migration.lastIndexOf(
        'place_order_impl_without_coupon_lock',
      );
      expect(locks, hasLength(2));
      expect(cartSelect, lessThan(locks.first.start));
      expect(locks.first.start, lessThan(couponSelect));
      expect(couponSelect, lessThan(locks.last.start));
      expect(locks.last.start, lessThan(delegatedValidation));
      expect(migration, contains('where c.code = upper(btrim(p_coupon_code))'));
    },
  );

  test('the wrapper and original implementation stay private', () {
    expect(
      migration,
      contains('from public, anon, authenticated, service_role'),
    );
    expect(migration, contains('place_order_impl_without_coupon_lock'));
  });

  test('legacy and line-based checkout both reach the guarded implementation', () {
    expect(
      checkoutEntries,
      contains('select * from orders.place_order_impl('),
    );
    expect(
      latestCheckoutEntry,
      contains('select * into v_result from orders.place_order_impl('),
    );
    expect(
      rateLimitWrappers,
      contains('select * from orders.place_order_unlimited('),
    );
    expect(
      rateLimitWrappers,
      contains('select * from orders.place_order_with_lines_unlimited('),
    );
  });

  test('line-based checkout keeps request serialization before cart replacement', () {
    final checkoutStart = latestCheckoutEntry.indexOf(
      'create or replace function orders.place_order_with_lines(',
    );
    final advisoryLock = latestCheckoutEntry.indexOf(
      'perform pg_advisory_xact_lock(',
      checkoutStart,
    );
    final cartReplacement = latestCheckoutEntry.indexOf(
      'v_cart := orders.replace_customer_cart(p_branch_id, p_lines);',
    );
    expect(advisoryLock, greaterThanOrEqualTo(0));
    expect(cartReplacement, greaterThan(advisoryLock));
  });
}
