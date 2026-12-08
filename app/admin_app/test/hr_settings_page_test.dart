import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/settings/hr_settings_cubit.dart';
import 'package:admin_app/features/hr/settings/hr_settings_page.dart';
import 'package:admin_app/features/hr/settings/hr_settings_repository.dart';

class _FakeHrSettingsRepository implements HrSettingsRepository {
  var loads = 0;
  var saves = 0;

  @override
  Future<Map<String, dynamic>> load() async {
    loads++;
    return const {};
  }

  @override
  Future<void> save({
    required String timeZone,
    required int graceMinutes,
    double? lateRate,
    double? earlyRate,
    double? absenceRate,
    required bool cashierDeductions,
    double? deductionCap,
    double? unpaidLeaveRate,
  }) async {
    saves++;
  }
}

void main() {
  testWidgets('HR settings denies access without manage permission', (
    tester,
  ) async {
    final repository = _FakeHrSettingsRepository();
    final cubit = HrSettingsCubit(repository: repository);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrSettingsPage(canManage: false, cubit: cubit)),
      ),
    );
    await tester.pump();

    expect(repository.loads, 0);
    expect(repository.saves, 0);
    expect(find.text(S.errorNoPermission), findsOneWidget);
    expect(find.text(S.hrSettingsSave), findsNothing);
  });
}
