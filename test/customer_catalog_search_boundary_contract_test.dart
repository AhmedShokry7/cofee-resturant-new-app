import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final migration = File(
    'supabase/migrations/20261207035321_customer_search_rate_limit_boundary.sql',
  ).readAsStringSync();
  final edge = File('supabase/functions/catalog-search/index.ts')
      .readAsStringSync();
  final identity = File('supabase/functions/_shared/assistant-guard.ts')
      .readAsStringSync();
  final repository = File(
    'lib/features/menu/data/repositories/supabase_product_repository.dart',
  ).readAsStringSync();
  final config = File('supabase/config.toml')
      .readAsStringSync()
      .replaceAll('\r\n', '\n');

  test('quota storage is private and the fixed-window increment is atomic', () {
    expect(migration, contains('enable row level security'));
    expect(migration, contains('from public, anon, authenticated'));
    expect(migration, contains('to service_role'));
    expect(migration, contains('on conflict (bucket_key)'));
    expect(migration, contains('expires_at <= v_now'));
    expect(migration, contains('cleanup-catalog-search-rate-limits'));
  });

  test('direct public search RPC execution is revoked from app roles', () {
    expect(migration, contains('public.search_products('));
    expect(migration, contains(') from public, anon, authenticated;'));
    expect(migration, contains(') to service_role;'));
    expect(
      File('supabase/tests/catalog_search_rate_limit_boundary_test.sql')
          .readAsStringSync(),
      contains('search_rpc_grants'),
    );
  });

  test(
    'Edge search verifies users and hashes guest addresses before counting',
    () {
      expect(edge, contains('getUserFromRequest(req)'));
      expect(edge, contains('buildCallerIdentity(user?.id ?? null, req)'));
      expect(edge, contains('increment_catalog_search_rate_limit'));
      expect(edge, contains('catalog-search:\${identity.key}'));
      expect(identity, contains('sha256Hex(ip)'));
      expect(identity, contains('cf-connecting-ip'));
      expect(edge, isNot(contains('console.log(request')));
    },
  );

  test(
    'the customer repository uses only the quota-enforcing search endpoint',
    () {
      expect(repository, contains('functions.invoke('));
      expect(repository, contains("'catalog-search'"));
      expect(repository, isNot(contains("'search_products'")));
      expect(
        config,
        contains('[functions.catalog-search]\nverify_jwt = false'),
      );
    },
  );
}
