import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String migration(String name) =>
      File('supabase/migrations/$name').readAsStringSync();

  test('notification directory revokes default function execution', () {
    final sql = migration(
      '20261207192000_admin_notification_campaign_directory_reconciled.sql',
    );
    expect(
      sql,
      contains(
        'revoke all on function public.admin_notifications(text, text, boolean, text, integer, integer) from public, anon;',
      ),
    );
    expect(
      sql,
      contains(
        'grant execute on function public.admin_notifications(text, text, boolean, text, integer, integer) to authenticated, service_role;',
      ),
    );
  });

  test('filtered notification directory has explicit API role grants', () {
    final sql = migration(
      '20261207192100_admin_notification_campaign_filters_reconciled.sql',
    );
    expect(
      sql,
      contains(
        'revoke all on function public.admin_notifications_filtered(text, text, boolean, text, integer, integer, text, timestamptz, timestamptz) from public, anon;',
      ),
    );
    expect(
      sql,
      contains(
        'grant execute on function public.admin_notifications_filtered(text, text, boolean, text, integer, integer, text, timestamptz, timestamptz) to authenticated;',
      ),
    );
    expect(
      sql,
      contains(
        'grant execute on function public.admin_notifications_filtered(text, text, boolean, text, integer, integer, text, timestamptz, timestamptz) to service_role;',
      ),
    );
  });

  test('invitation deletion remains permission-gated by staff identity', () {
    final sql = migration(
      '20261207192200_admin_delete_staff_invitation_reconciled.sql',
    );
    expect(sql, contains("identity.has_permission('admin.staff.write')"));
    expect(sql, contains('identity.can_manage_branch(v_invitation.branch_id)'));
    expect(
      sql,
      contains(
        'revoke all on function public.admin_delete_staff_invitation(uuid) from public, anon;',
      ),
    );
    expect(
      sql,
      contains(
        'grant execute on function public.admin_delete_staff_invitation(uuid) to authenticated;',
      ),
    );
  });

  test('abandoned cart metrics is not executable by public callers', () {
    final sql = migration(
      '20261207192300_admin_assistant_abandoned_cart_metrics_reconciled.sql',
    );
    expect(
      sql,
      contains(
        'revoke all on function public.admin_assistant_abandoned_cart_metrics(integer) from public, anon;',
      ),
    );
    expect(sql, contains("identity.has_permission('orders.read')"));
    expect(
      sql,
      contains(
        'grant execute on function public.admin_assistant_abandoned_cart_metrics(integer) to service_role;',
      ),
    );
  });

  test('subscription metrics is staff-permission-gated and explicitly granted', () {
    final sql = migration(
      '20261207192400_admin_assistant_subscription_metrics_reconciled.sql',
    );
    expect(
      sql,
      contains(
        'revoke all on function public.admin_assistant_subscription_metrics() from public, anon;',
      ),
    );
    expect(sql, contains("identity.has_permission('subscriptions.manage')"));
    expect(
      sql,
      contains(
        'grant execute on function public.admin_assistant_subscription_metrics() to service_role;',
      ),
    );
  });
}
