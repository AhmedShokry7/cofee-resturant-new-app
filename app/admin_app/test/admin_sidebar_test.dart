import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/auth/admin_role_scope.dart';
import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/shell/presentation/models/admin_destinations.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_more_page.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_sidebar.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_sidebar_item.dart';

AdminSession _session() => const AdminSession(
  staffId: 'u1',
  email: 'admin@example.com',
  fullName: 'Admin One',
  status: 'active',
  roles: [],
  permissionScopes: [],
  canManageAllBranches: true,
);

void _setViewport(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('marketing destination is localized in the more page', (
    tester,
  ) async {
    _setViewport(tester, 800);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final marketing = adminDestinations
        .where((destination) => destination.id == 'marketing')
        .toList(growable: false);
    await tester.pumpWidget(
      _wrap(
        AdminMorePage(
          destinations: marketing,
          selectedId: 'marketing',
          onSelect: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.marketingHub), findsOneWidget);
    expect(find.text(S.marketingHubCardSubtitle), findsOneWidget);
    expect(find.text('Marketing Hub'), findsNothing);

    AppLocale.instance.debugSet(AppLanguage.english);
    await tester.pumpWidget(
      _wrap(
        AdminMorePage(
          destinations: adminDestinations
              .where((destination) => destination.id == 'marketing')
              .toList(growable: false),
          selectedId: 'marketing',
          onSelect: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Marketing Hub'), findsOneWidget);
    expect(
      find.text('Campaigns, audience, consent and delivery'),
      findsOneWidget,
    );
  });

  testWidgets('sidebar lists the destinations and reports the selection', (
    tester,
  ) async {
    _setViewport(tester, 1280);
    String? selected;

    await tester.pumpWidget(
      _wrap(
        AdminSidebar(
          session: _session(),
          destinations: adminDestinations,
          selectedId: 'dashboard',
          onSelected: (id) => selected = id,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text(S.dashboard), findsOneWidget);
    expect(find.text(S.sectionManagement), findsOneWidget);

    await tester.tap(find.text(S.products));
    await tester.pump();
    expect(selected, 'products');
  });

  testWidgets('sidebar names the signed-in roles in the active language', (
    tester,
  ) async {
    _setViewport(tester, 1280);
    // الشريط كان يولّد «Branch Manager» من الكود الإنجليزي نفسه، فيكسر عربيّة
    // الواجهة تحت الاسم؛ صار الاسم من خريطة الأدوار المشتركة.
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

    await tester.pumpWidget(
      _wrap(
        AdminSidebar(
          session: const AdminSession(
            staffId: 'u2',
            email: 'manager@example.com',
            fullName: 'منى',
            status: 'active',
            roles: [
              AdminRoleScope(roleId: 'r1', roleCode: 'branch_manager'),
              AdminRoleScope(roleId: 'r2', roleCode: 'cashier'),
            ],
            permissionScopes: [],
            canManageAllBranches: false,
          ),
          destinations: adminDestinations,
          selectedId: 'dashboard',
          onSelected: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    expect(
      find.text('${S.roleBranchManager}، ${S.roleCashier}'),
      findsOneWidget,
    );
    expect(find.text('Branch Manager, Cashier'), findsNothing);
  });

  testWidgets('sidebar shows the live work count on the operations rows', (
    tester,
  ) async {
    _setViewport(tester, 1280);

    await tester.pumpWidget(
      _wrap(
        AdminSidebar(
          session: _session(),
          destinations: adminDestinations,
          selectedId: 'dashboard',
          badges: const <String, int>{'orders': 12, 'kitchen': 140},
          onSelected: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text(localizeDigits('12')), findsOneWidget);
    expect(find.text(localizeDigits('99+')), findsOneWidget);
  });

  testWidgets('the notifications row carries its own unread count', (
    tester,
  ) async {
    _setViewport(tester, 1280);

    await tester.pumpWidget(
      _wrap(
        AdminSidebar(
          session: _session(),
          destinations: adminDestinations,
          selectedId: 'dashboard',
          badges: const <String, int>{'notifications': 7},
          onSelected: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    // The sidebar is a list, and the notifications row sits deep in it, so the
    // row has to be scrolled into view before it exists at all.
    final badge = find.text(localizeDigits('7'));
    await tester.scrollUntilVisible(badge, 200);
    await tester.pump();

    // The counters are keyed by the id of the destination: this proves the
    // number lands on the notifications row itself, not on any other row.
    final row = find.ancestor(
      of: badge,
      matching: find.byType(AdminSidebarItem),
    );
    expect(row, findsOneWidget);
    expect(
      find.descendant(
        of: row,
        matching: find.text(
          adminDestinations.firstWhere((d) => d.id == 'notifications').label,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'the event requests row carries its pending count and opens its page',
    (tester) async {
      _setViewport(tester, 1280);
      String? selected;

      await tester.pumpWidget(
        _wrap(
          AdminSidebar(
            session: _session(),
            destinations: adminDestinations,
            selectedId: 'dashboard',
            badges: const <String, int>{'eventRequests': 3},
            onSelected: (id) => selected = id,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pump();

      final badge = find.text(localizeDigits('3'));
      await tester.scrollUntilVisible(badge, 200);
      await tester.pump();

      final row = find.ancestor(
        of: badge,
        matching: find.byType(AdminSidebarItem),
      );
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text(S.eventRequests)),
        findsOneWidget,
      );

      await tester.tap(row);
      await tester.pump();
      expect(selected, 'eventRequests');
    },
  );

  test('every database feature is listed as a destination', () {
    final ids = adminDestinations.map((destination) => destination.id).toSet();

    expect(
      ids,
      containsAll(<String>[
        'dashboard',
        'orders',
        'pos',
        'kitchen',
        'tables',
        'eventRequests',
        'products',
        'categories',
        'bundles',
        'carts',
        'inventory',
        'stockMovements',
        'payments',
        'customers',
        'staff',
        'hrDashboard',
        'hrAttendance',
        'hrSchedules',
        'hrLeave',
        'hrPayroll',
        'hrOffboarding',
        'hrFinance',
        'hrCompensation',
        'hrSettings',
        'roles',
        'auditLog',
        'branches',
        'content',
        'appSettings',
        'coupons',
        'banners',
        'loyalty',
        'subscriptions',
        'reviews',
        'notifications',
        'websites',
        'aiKnowledge',
        'visualEditor',
      ]),
    );
    expect(ids, contains('deliveryZones'));
    expect(ids, isNot(contains('pricing')));

    final staff = adminDestinations.firstWhere(
      (destination) => destination.id == 'staff',
    );
    expect(staff.permission, 'admin.staff.read');
    expect(staff.section, S.sectionHr);
    final attendance = adminDestinations.firstWhere(
      (destination) => destination.id == 'hrAttendance',
    );
    expect(attendance.permission, 'hr.attendance.read');
    expect(attendance.anyPermissions, contains('hr.attendance.manage'));
    expect(attendance.section, S.sectionHr);
    for (final id in [
      'hrSchedules',
      'hrLeave',
      'hrPayroll',
      'hrOffboarding',
      'hrFinance',
      'hrCompensation',
      'hrSettings',
    ]) {
      expect(
        adminDestinations
            .firstWhere((destination) => destination.id == id)
            .section,
        S.sectionHr,
      );
    }

    for (final destination in adminDestinations) {
      // بوابة «المزيد» ليست صفحة بقاعدة بيانات: بلا قسم ولا جداول.
      if (destination.id == 'more') continue;
      expect(destination.section, isNotNull, reason: destination.id);
      if (destination.id != 'dashboard' &&
          destination.id != 'orders' &&
          destination.id != 'visualEditor') {
        expect(destination.tables, isNotEmpty, reason: destination.id);
      }
    }
  });

  testWidgets('sidebar fits a narrow viewport', (tester) async {
    _setViewport(tester, 360);

    await tester.pumpWidget(
      _wrap(
        AdminSidebar(
          session: _session(),
          destinations: adminDestinations,
          selectedId: 'orders',
          onSelected: (_) {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text(S.orders), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
