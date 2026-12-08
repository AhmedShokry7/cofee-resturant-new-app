import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final migration = File(
    'supabase/migrations/20261206100000_customer_product_subscription_admin_scope.sql',
  ).readAsStringSync().replaceAll('\r\n', '\n');
  final rlsMigration = File(
    'supabase/migrations/20261207130000_customer_product_subscription_rls_scope.sql',
  ).readAsStringSync().replaceAll('\r\n', '\n');
  final repository = File(
    'lib/features/product_subscriptions/data/repositories/product_subscription_repository.dart',
  ).readAsStringSync();

  test('admin subscription RPCs require authenticated staff permission', () {
    expect(migration, contains('security definer'));
    expect(migration, contains("set search_path = ''"));
    expect(
      migration,
      contains("identity.has_permission('subscriptions.manage')"),
    );
    expect(migration, contains('auth.uid()'));
    expect(migration, contains('from public, anon;'));
    expect(migration, contains('to authenticated;'));
    expect(migration, contains("sm.status = 'active'"));
  });

  test('subscription reads join permission and branch scope on one role', () {
    expect(
      migration,
      contains('join identity.staff_roles sr on sr.staff_id = sm.id'),
    );
    expect(migration, contains('join identity.roles r on r.id = sr.role_id'));
    expect(migration, contains('rp.role_id = r.id'));
    expect(migration, contains('sr.branch_id = s.branch_id'));
    expect(migration, contains("r.code = 'owner'"));
    expect(migration, contains('sr.branch_id is null'));
  });

  test(
    'status mutation locks the row and rechecks branch scope before write',
    () {
      expect(migration, contains('for update'));
      expect(migration, contains('sr.branch_id = v_branch_id'));
      expect(
        migration,
        contains('where id = p_id\n     and branch_id = v_branch_id'),
      );
      expect(
        migration,
        contains(
          "v_status not in ('active', 'paused', 'cancelled', 'expired')",
        ),
      );
    },
  );

  test(
    'direct table policies use same-role subscription permission and branch',
    () {
      expect(
        rlsMigration,
        contains('identity.can_manage_customer_product_subscription_branch'),
      );
      expect(rlsMigration, contains("p.code = 'subscriptions.manage'"));
      expect(rlsMigration, contains('rp.role_id = r.id'));
      expect(rlsMigration, contains("sm.status = 'active'"));
      expect(rlsMigration, contains('sr.branch_id = p_branch_id'));
      expect(rlsMigration, contains('sr.branch_id is null'));
      expect(rlsMigration, isNot(contains('identity.is_staff()')));
      expect(rlsMigration, contains('cps_select_own'));
      expect(rlsMigration, contains('cps_update_own'));
      expect(rlsMigration, contains('cpsi_select_own'));
      expect(rlsMigration, contains('cpsi_update_own'));
      expect(rlsMigration, contains('cpsi_delete_own'));
      expect(rlsMigration, contains('cpsr_select_own'));
      expect(rlsMigration, contains('revoke all'));
      expect(rlsMigration, contains('from public, anon, authenticated'));
      expect(rlsMigration, contains('grant select on table'));
    },
  );

  test('customer subscription mutations use validated RPCs only', () {
    for (final rpc in [
      'create_customer_product_subscription',
      'pause_my_customer_product_subscription',
      'resume_my_customer_product_subscription',
      'cancel_my_customer_product_subscription',
      'skip_my_customer_product_subscription_run',
    ]) {
      expect(repository, contains(rpc));
    }
    expect(
      repository,
      isNot(contains("from('customer_product_subscriptions')")),
    );
    expect(
      repository,
      isNot(contains("from('customer_product_subscription_items')")),
    );
  });
}
