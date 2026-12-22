import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_cubit.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_page.dart';
import 'package:admin_app/features/hr/dashboard/hr_dashboard_repository.dart';

class _DashboardRepository implements HrDashboardRepository {
  @override
  Future<Map<String, dynamic>> load({String? branchId}) async => {
    '_branches': [
      {'id': 'branch-1', 'name_en': 'North branch', 'name_ar': 'الفرع الشمالي'},
    ],
    'headcount': {'total': 5, 'active': 4, 'probation': 1},
    'today_attendance': {'scheduled': 4, 'present': 3},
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
