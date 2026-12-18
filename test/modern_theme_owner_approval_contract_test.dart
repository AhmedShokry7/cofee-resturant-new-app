import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final migration = File(
    'supabase/migrations/20261206231944_modern_theme_owner_approval.sql',
  ).readAsStringSync();
  final databaseContract = File(
    'supabase/tests/modern_theme_owner_approval_test.sql',
  ).readAsStringSync();

  test('Modern publication has a database-side explicit approval gate', () {
    expect(migration, contains('before insert or update of document'));
    expect(migration, contains("new.document #>> '{theme,preset}'"));
    expect(migration, contains('modern_theme_owner_approval_required'));
    expect(migration, contains("s.key = 'app_design_modern_approval'"));
    expect(migration, contains("'approved', p_approved"));
    expect(migration, contains("'approved_by', auth.uid()"));
  });

  test('only an active owner can write audited approval state', () {
    expect(migration, contains("sm.status = 'active'"));
    expect(migration, contains("r.code = 'owner'"));
    expect(migration, contains('explicit owner approval note is required'));
    expect(migration, contains('identity.audit('));
    expect(migration, contains('from public, anon;'));
    expect(migration, contains('to authenticated;'));
    expect(
      migration,
      contains('modern_theme_must_be_rolled_back_before_revoking_approval'),
    );
    expect(migration, contains('hashtextextended'));
    expect(migration, contains('app_design_protected_update'));
    expect(migration, contains('app_design_protected_insert'));
    expect(migration, contains('app_design_protected_delete'));
  });

  test(
    'database catalog contract checks grants, trigger, and owner boundary',
    () {
      expect(
        databaseContract,
        contains('trg_app_design_modern_owner_approval'),
      );
      expect(databaseContract, contains('has_function_privilege'));
      expect(databaseContract, contains("r.code = ''owner''"));
      expect(databaseContract, contains('active-owner authorization'));
    },
  );
}
