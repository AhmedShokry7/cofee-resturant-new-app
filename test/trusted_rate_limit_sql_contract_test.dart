import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final migration = File(
    'supabase/migrations/20261206163959_trusted_rate_limit_enforcement.sql',
  ).readAsStringSync();

  test('only known authenticated operations can consume database quotas', () {
    expect(migration, contains("when 'place_order' then 10"));
    expect(migration, contains("when 'replace_cart' then 60"));
    expect(migration, contains("'db:' || p_endpoint"));
    expect(
      migration,
      contains('from public, anon, authenticated, service_role'),
    );
    expect(migration, contains("errcode = 'P0001'"));
  });

  test('direct order and cart RPC implementations are wrapped', () {
    for (final entry in <String, String>{
      'replace_customer_cart': 'replace_cart',
      'place_order': 'place_order',
      'place_order_with_lines': 'place_order',
    }.entries) {
      expect(
        migration,
        contains("perform public.enforce_customer_rate_limit('${entry.value}'"),
        reason: '${entry.key} has a transaction-side enforcement check',
      );
    }
    expect(migration, contains('replace_customer_cart_unlimited'));
    expect(migration, contains('place_order_unlimited'));
    expect(migration, contains('place_order_with_lines_unlimited'));
  });

  test('coupon validation has a separate trusted authenticated quota', () {
    final couponMigration = File(
      'supabase/migrations/20261207000604_trusted_coupon_validation_rate_limit.sql',
    ).readAsStringSync();
    expect(couponMigration, contains("when 'coupon_validation' then 30"));
    expect(
      couponMigration,
      contains("enforce_customer_rate_limit('coupon_validation', 1)"),
    );
    expect(couponMigration, contains('validate_coupon_for_cart_unlimited'));
    expect(couponMigration, contains('validate_coupon_unlimited'));
    expect(
      couponMigration,
      contains("coalesce(auth.role(), '') <> 'service_role'"),
    );
    expect(couponMigration, contains('from public, anon;'));
  });

  test(
    'cart-scoped APIs require a revision and retire unversioned entry points',
    () {
      final cartMigration = File(
        'supabase/migrations/20261209071012_cart_revision_idempotency.sql',
      ).readAsStringSync();
      expect(cartMigration, contains('public.replace_cart_versioned'));
      expect(cartMigration, contains('public.validate_coupon_for_cart('));
      expect(cartMigration, contains('p_expected_cart_revision bigint'));
      expect(
        cartMigration,
        contains('drop function if exists public.replace_cart'),
      );
      expect(
        cartMigration,
        contains('drop function if exists public.upsert_cart_item'),
      );
      expect(
        cartMigration,
        contains('drop function if exists public.remove_cart_item'),
      );
      expect(
        cartMigration,
        contains('drop function if exists public.remove_all_cart_items'),
      );
      expect(cartMigration, contains('cart_revision_conflict'));
      expect(cartMigration, contains("'cart_revision_required'"));
      expect(
        cartMigration,
        contains("'payment checkout is missing its quoted cart revision'"),
      );
    },
  );
}
