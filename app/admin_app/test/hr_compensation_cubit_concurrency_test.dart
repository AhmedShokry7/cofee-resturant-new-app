import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/hr/compensation/domain/hr_compensation_repository.dart';
import 'package:admin_app/features/hr/compensation/presentation/hr_compensation_cubit.dart';

class _DeferredRepository implements HrCompensationRepository {
  final saveGate = Completer<void>();
  final loadedStaffIds = <String>[];
  String? savedStaffId;

  @override
  Future<List<HrCompensationEmployee>> loadEmployees() async => const [
    HrCompensationEmployee(
      staffId: 'staff-1',
      fullName: 'First Employee',
      employeeNumber: 'E-1',
    ),
    HrCompensationEmployee(
      staffId: 'staff-2',
      fullName: 'Second Employee',
      employeeNumber: 'E-2',
    ),
  ];

  @override
  Future<Map<String, dynamic>?> loadEmployeeCompensation(String staffId) async {
    loadedStaffIds.add(staffId);
    return {
      'current': {'staff_id': staffId},
      'history': const [],
    };
  }

  @override
  Future<void> addCompensation({
    required String staffId,
    required double basicSalary,
    required double housingAllowance,
    required double transportAllowance,
    required double otherAllowance,
    required DateTime effectiveFrom,
    required String note,
  }) async {
    savedStaffId = staffId;
    await saveGate.future;
  }
}

Future<bool> _save(HrCompensationCubit cubit) => cubit.addCompensation(
  basicSalary: 1,
  housingAllowance: 0,
  transportAllowance: 0,
  otherAllowance: 0,
  effectiveFrom: DateTime(2027),
  note: 'Test',
);

void main() {
  test('save completion cannot replace a newly selected employee', () async {
    final repository = _DeferredRepository();
    final cubit = HrCompensationCubit(repository: repository);
    await cubit.load();
    await cubit.selectEmployee('staff-1');

    final save = _save(cubit);
    await cubit.selectEmployee('staff-2');
    expect(cubit.state.compensation?['current']['staff_id'], 'staff-2');

    repository.saveGate.complete();
    expect(await save, isTrue);
    expect(repository.savedStaffId, 'staff-1');
    expect(repository.loadedStaffIds, ['staff-1', 'staff-2']);
    expect(cubit.state.selectedStaffId, 'staff-2');
    expect(cubit.state.compensation?['current']['staff_id'], 'staff-2');
    expect(cubit.state.saving, isFalse);
    await cubit.close();
  });

  test('closing during save prevents a post-close compensation read', () async {
    final repository = _DeferredRepository();
    final cubit = HrCompensationCubit(repository: repository);
    await cubit.load();
    await cubit.selectEmployee('staff-1');

    final save = _save(cubit);
    await cubit.close();
    repository.saveGate.complete();

    expect(await save, isFalse);
    expect(repository.loadedStaffIds, ['staff-1']);
    await cubit.selectEmployee('staff-2');
    expect(repository.loadedStaffIds, ['staff-1']);
  });

  test('a second save is rejected while the first is pending', () async {
    final repository = _DeferredRepository();
    final cubit = HrCompensationCubit(repository: repository);
    await cubit.load();
    await cubit.selectEmployee('staff-1');

    final firstSave = _save(cubit);
    expect(await _save(cubit), isFalse);
    expect(repository.savedStaffId, 'staff-1');

    repository.saveGate.complete();
    expect(await firstSave, isTrue);
    await cubit.close();
  });
}
