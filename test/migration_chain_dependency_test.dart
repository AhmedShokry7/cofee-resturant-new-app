import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bridge view declares category slug before referencing it', () {
    final bridge = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '032_public_bridge_views.sql',
    ).readAsStringSync();
    final addSlug = bridge.indexOf('add column if not exists slug text;');
    final productView = bridge.indexOf(
      'create or replace view public.products',
    );
    expect(addSlug, greaterThanOrEqualTo(0));
    expect(productView, greaterThan(addSlug));
    expect(bridge.substring(productView), contains('c.slug  as category_slug'));
  });

  test('migration 189 still completes slug backfill and uniqueness', () {
    final catchup = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '189_replay_catchup_for_cli_skipped_files.sql',
    ).readAsStringSync();
    expect(catchup, contains('set slug = core.slugify(name_en)'));
    expect(catchup, contains('alter column slug set not null'));
    expect(catchup, contains('categories_slug_unique unique (slug)'));
  });

  test('permission labels exist before subscription permission inserts', () {
    final rbac = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '004_identity_02_rbac.sql',
    ).readAsStringSync();
    final subscriptions = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '074_subscriptions_01.sql',
    ).readAsStringSync();
    expect(rbac, contains('name_en     text,'));
    expect(rbac, contains(r"code ~ '^[a-z_]+(\.[a-z_]+)+$'"));
    expect(
      subscriptions,
      contains(
        'insert into identity.permissions (code, name_ar, name_en, description)',
      ),
    );
  });

  test(
    'subscription management role grants follow reference-data role seeds',
    () {
      final referenceData = File(
        'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
        '137_reference_data.sql',
      ).readAsStringSync();
      final repair = File(
        'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
        '20261207192500_restore_subscription_management_role_grants.sql',
      ).readAsStringSync();
      expect(referenceData, contains("('branch_manager', 'مدير فرع'"));
      expect(referenceData, contains("('manager',        'مدير عام'"));
      expect(repair, contains("p.code = 'subscriptions.manage'"));
      expect(repair, contains("r.code in ('manager', 'branch_manager')"));
      expect(repair, contains('on conflict do nothing'));
    },
  );

  test('subscription branch managers cannot use NULL as global scope', () {
    final migration = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261207192600_enforce_branch_manager_subscription_scope.sql',
    ).readAsStringSync();
    expect(
      migration,
      contains("sr.branch_id is null and r.code <> 'branch_manager'"),
    );
    expect(
      migration,
      contains(
        'identity.can_manage_customer_product_subscription_branch(s.branch_id)',
      ),
    );
    expect(
      migration,
      contains("v_role_code = 'branch_manager' and new.branch_id is null"),
    );
    expect(migration, contains("branch managers require an assigned branch"));
  });

  test('only owner and global manager retain all-branch role scope', () {
    final migration = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261207192700_enforce_role_branch_scope.sql',
    ).readAsStringSync();
    expect(
      migration,
      contains("or (r.code = 'manager' and sr.branch_id is null)"),
    );
    expect(
      migration,
      contains(
        "r.code = 'owner' or (r.code = 'manager' and sr.branch_id is null)",
      ),
    );
    expect(
      migration,
      contains(
        "new.branch_id is null and v_role_code not in ('owner', 'manager')",
      ),
    );
    expect(
      migration,
      contains(
        'only owners and global managers may have an all-branch assignment',
      ),
    );
  });

  test('staff coupon redemption reads follow order branch scope', () {
    final migration = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261207192800_coupon_redemptions_branch_scope.sql',
    ).readAsStringSync();
    expect(
      migration,
      contains('drop policy if exists coupon_redemptions_select_staff'),
    );
    expect(migration, contains("identity.has_permission('orders.read')"));
    expect(migration, contains('identity.can_manage_branch(o.branch_id)'));
    expect(migration, contains('coupon_redemptions.order_id'));
    expect(
      migration,
      contains('create policy coupon_redemptions_select_staff'),
    );
  });

  test('fixed brand seed precedes dependent branch seed', () {
    final brandMigration = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '005_core_01_brand_branches.sql',
    ).readAsStringSync();
    final branchSeed = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '115_seed_bahtan_branch.sql',
    ).readAsStringSync();
    expect(
      brandMigration,
      contains("'00000000-0000-4000-8000-000000000001', 'كوفي هاوس'"),
    );
    expect(brandMigration, contains('on conflict (id) do nothing'));
    expect(
      branchSeed,
      contains("'00000000-0000-4000-8000-000000000001'::uuid"),
    );
  });

  test(
    'category routine ACL statements match its four-argument definition',
    () {
      final migration = File(
        'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
        '119_admin_catalog_category_write.sql',
      ).readAsStringSync();
      expect(
        migration,
        contains('create or replace function public.admin_create_category('),
      );
      expect(migration, contains('p_description_en text default null'));
      expect(
        migration,
        contains(
          'comment on function public.admin_create_category(text, text, text, text)',
        ),
      );
      expect(
        migration,
        contains(
          'grant execute on function public.admin_create_category(text, text, text, text) to authenticated, service_role;',
        ),
      );
    },
  );

  test('verified phone is read from Auth and gated at checkout', () {
    final wrapper = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '299_admin_pos_search_local_phone.sql',
    ).readAsStringSync();
    final pos = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '306_pos_customer_search_helper_forward.sql',
    ).readAsStringSync();
    final phone = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261208141126_enforce_verified_auth_phone_for_checkout.sql',
    ).readAsStringSync();
    expect(wrapper, contains('rename to admin_pos_customers_raw'));
    expect(
      wrapper,
      contains('return public.admin_pos_customers_raw(v_term, p_limit)'),
    );
    expect(
      pos,
      contains('u.phone_confirmed_at IS NOT NULL AND p.phone = u.phone'),
    );
    expect(phone, contains('SELECT EXISTS'));
    expect(phone, contains('FROM auth.users AS u'));
    expect(phone, contains('u.phone_confirmed_at IS NOT NULL'));
    expect(phone, contains('identity.current_customer_phone_verified()'));
    expect(phone, contains("raise exception ''verified phone required''"));
    final compatibility = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261126161000_mandatory_verified_customer_phone.sql',
    ).readAsStringSync();
    expect(compatibility, contains(r'DO $compatibility$'));
    expect(compatibility, isNot(contains('CREATE TRIGGER')));
    expect(compatibility, isNot(contains('ALTER TABLE auth.users')));

    final legacyCheckout = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261208144700_enforce_verified_phone_on_legacy_checkout.sql',
    ).readAsStringSync();
    expect(legacyCheckout, contains("orders.place_order(uuid,text,text,uuid,text,text,uuid)"));
    expect(legacyCheckout, contains('public.place_order(uuid,text,text,uuid,text,text,uuid)'));
    expect(legacyCheckout, contains('Legacy checkout definition changed since preflight'));
    expect(legacyCheckout, contains('identity.current_customer_phone_verified()'));
    expect(legacyCheckout, contains('orders.place_order_unlimited('));
    expect(
      legacyCheckout.indexOf('IF NOT identity.current_customer_phone_verified()'),
      greaterThan(legacyCheckout.indexOf('RETURN QUERY SELECT v_existing.id')),
      reason: 'valid idempotent replays must return before phone enforcement',
    );
  });

  test('exposed catalog search is limited to backend roles', () {
    final migration = File(
      'supabase${Platform.pathSeparator}migrations${Platform.pathSeparator}'
      '20261208142349_restrict_exposed_catalog_search_rpc_to_service_role.sql',
    ).readAsStringSync();
    expect(
      migration,
      contains('REVOKE ALL ON FUNCTION catalog.search_products'),
    );
    expect(migration, contains('FROM PUBLIC, anon, authenticated'));
    expect(migration, contains('TO service_role'));
    expect(
      migration,
      contains('Catalog search definition changed since preflight'),
    );
    expect(migration, contains('Unexpected catalog search ACL after repair'));
  });
}
