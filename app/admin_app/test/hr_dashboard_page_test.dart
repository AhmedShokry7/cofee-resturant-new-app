import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_cubit.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_page.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_repository.dart';
import 'package:admin_app/shared/widgets/admin_surface.dart';

class _DashboardRepository implements HrDashboardRepository {
  @override
  Future<Map<String, dynamic>> load({String? branchId}) async => {
    '_branches': [
      {'id': 'branch-1', 'name_en': 'North branch', 'name_ar': 'الفرع الشمالي'},
    ],
    'headcount': {
      'total': 5,
      'active': 4,
      'probation': 1,
      'on_leave': 0,
      'terminated': 0,
    },
    'today_attendance': {
      'scheduled': 4,
      'present': 3,
      'open': 1,
      'late': 0,
      'on_leave': 0,
    },
    'pending': {'leave_requests': 2},
  };
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('dashboard details open the matching existing destination', (
    tester,
  ) async {
    final cubit = HrDashboardCubit(repository: _DashboardRepository());
    addTearDown(cubit.close);
    await cubit.load();
    String? opened;
    String? openedBranch;
    await cubit.setBranch('branch-1');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrDashboardPage(
            cubit: cubit,
            canOpenDestination: (_) => true,
            onOpenDestination: (id, branchId) {
              opened = id;
              openedBranch = branchId;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.hrActiveEmployees).first);
    await tester.pumpAndSettle();
    expect(find.text(S.hrDashboardOpenRelated), findsOneWidget);

    await tester.tap(find.text(S.hrDashboardOpenRelated));
    await tester.pumpAndSettle();
    expect(opened, 'staff');
    expect(openedBranch, 'branch-1');
  });

  testWidgets('metric cards expose a named tap action to screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final cubit = HrDashboardCubit(repository: _DashboardRepository());
    addTearDown(cubit.close);
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrDashboardPage(cubit: cubit)),
      ),
    );
    await tester.pumpAndSettle();

    final expectedLabel = '${S.hrActiveEmployees}: 4';
    final metric = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics && widget.properties.label == expectedLabel,
    );
    expect(metric, findsOneWidget);
    final semanticsData = tester.getSemantics(metric).getSemanticsData();
    expect(semanticsData.hasAction(SemanticsAction.tap), isTrue);
    expect(semanticsData.flagsCollection.isButton, isTrue);
    semantics.dispose();
  });

  testWidgets('people and attendance cards have matching desktop heights', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cubit = HrDashboardCubit(repository: _DashboardRepository());
    addTearDown(cubit.close);
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrDashboardPage(cubit: cubit)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(S.hrActiveEmployees).first, findsOneWidget);
    expect(find.text(S.hrProbationEmployees).first, findsOneWidget);
    expect(find.text(S.hrOnLeaveEmployees).first, findsOneWidget);
    expect(find.text(S.hrTerminatedEmployees).first, findsOneWidget);
    final peopleCard = find.ancestor(
      of: find.text(S.hrPeopleOverview),
      matching: find.byType(AdminSectionCard),
    );
    final attendanceCard = find.ancestor(
      of: find.text(S.hrAttendanceOverview),
      matching: find.byType(AdminSectionCard),
    );
    expect(peopleCard, findsOneWidget);
    expect(attendanceCard, findsOneWidget);
    expect(
      tester.getSize(peopleCard).height,
      tester.getSize(attendanceCard).height,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard remains usable at compact RTL with enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AppLocale.instance.debugSet(AppLanguage.arabic);

    final cubit = HrDashboardCubit(repository: _DashboardRepository());
    addTearDown(cubit.close);
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: Scaffold(
          body: HrDashboardPage(
            cubit: cubit,
            canOpenDestination: (_) => true,
            onOpenDestination: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(S.hrActiveEmployees).first, findsOneWidget);
  });

  testWidgets('dashboard hides destinations the session cannot open', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrDashboardCubit(repository: _DashboardRepository());
    addTearDown(cubit.close);
    await cubit.load();

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: HrDashboardPage(
              cubit: cubit,
              canOpenDestination: (_) => false,
              onOpenDestination: (_, _) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.hrActiveEmployees).first);
    await tester.pumpAndSettle();
    expect(find.text(S.hrDashboardOpenRelated), findsNothing);
    expect(find.text(S.close), findsOneWidget);
  });
}
