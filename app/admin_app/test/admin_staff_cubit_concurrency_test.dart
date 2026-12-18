import 'dart:async';

import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/domain/entities/admin_staff_page.dart';
import 'package:admin_app/features/staff/domain/repositories/staff_repository.dart';
import 'package:admin_app/features/staff/presentation/manager/admin_staff_cubit.dart';
import 'package:admin_app/features/staff/presentation/manager/admin_staff_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'staff directory uses a bounded page and localized search aliases',
    () async {
      final repository = _ControlledStaffRepository();
      final cubit = AdminStaffCubit(repository: repository);
      addTearDown(cubit.close);
      final load = cubit.load(search: 'Manager', status: 'active', page: 2);
      final call = repository.pageCalls.single;
      expect(call['limit'], AdminStaffCubit.pageSize);
      expect(call['offset'], 16);
      expect(call['search'], 'Manager');
      expect(call['status'], 'active');
      expect(call['roleCodes'], contains('manager'));
      repository.requests.single.complete(
        AdminStaffPage(rows: [_staff('paged')], total: 21, activeCount: 12),
      );
      await load;
      expect(cubit.state.total, 21);
      expect(cubit.state.activeCount, 12);
    },
  );

  test('a stale staff refresh cannot replace the newest result', () async {
    final repository = _ControlledStaffRepository();
    final cubit = AdminStaffCubit(repository: repository);
    addTearDown(cubit.close);

    final firstLoad = cubit.load(page: 0);
    final secondLoad = cubit.load(page: 1);
    repository.requests[1].complete(
      AdminStaffPage(rows: [_staff('newest')], total: 18),
    );
    await secondLoad;
    expect(cubit.state.staff.single.id, 'newest');

    repository.requests[0].complete(
      AdminStaffPage(rows: [_staff('stale')], total: 18),
    );
    await firstLoad;
    expect(cubit.state.status, AdminStaffStatus.ready);
    expect(cubit.state.staff.single.id, 'newest');
  });

  test('a staff query completing after close does not emit', () async {
    final repository = _ControlledStaffRepository();
    final cubit = AdminStaffCubit(repository: repository);

    final pendingLoad = cubit.load();
    await cubit.close();
    repository.requests.single.complete(
      AdminStaffPage(rows: [_staff('late')], total: 1),
    );

    await expectLater(pendingLoad, completes);
    expect(cubit.state.staff, isEmpty);
  });

  test(
    'a stale invitation query cannot restore an outdated acceptance code',
    () async {
      final repository = _ControlledStaffRepository();
      final cubit = AdminStaffCubit(repository: repository);
      addTearDown(cubit.close);

      final oldLoad = cubit.loadInvitations();
      final latestLoad = cubit.loadInvitations();
      repository.invitationRequests[1].complete(const []);
      await latestLoad;

      repository.invitationRequests[0].complete([_invitation('stale-code')]);
      await oldLoad;

      expect(cubit.state.invitations, isEmpty);
    },
  );

  test('an invitation query completing after close does not emit', () async {
    final repository = _ControlledStaffRepository();
    final cubit = AdminStaffCubit(repository: repository);

    final pendingLoad = cubit.loadInvitations();
    await cubit.close();
    repository.invitationRequests.single.complete([_invitation('late-code')]);

    await expectLater(pendingLoad, completes);
    expect(cubit.state.invitations, isEmpty);
  });
}

AdminStaffMember _staff(String id) => AdminStaffMember(
  id: id,
  userId: 'user-$id',
  fullName: id,
  status: 'active',
);

AdminStaffInvitation _invitation(String token) => AdminStaffInvitation(
  id: token,
  email: 'staff@example.com',
  fullName: 'Staff',
  roleCode: 'cashier',
  roleNameAr: 'كاشير',
  roleNameEn: 'Cashier',
  status: 'pending',
  token: token,
);

class _ControlledStaffRepository implements StaffRepository {
  final requests = <Completer<AdminStaffPage>>[];
  final pageCalls = <Map<String, Object>>[];
  final invitationRequests = <Completer<List<AdminStaffInvitation>>>[];

  @override
  Future<List<AdminStaffMember>> loadStaff() {
    return Future.value(const <AdminStaffMember>[]);
  }

  @override
  Future<AdminStaffPage> loadStaffPage({
    required String search,
    required String status,
    required List<String> roleCodes,
    required List<String> permissionCodes,
    required List<String> statusCodes,
    required int limit,
    required int offset,
  }) {
    pageCalls.add({
      'search': search,
      'status': status,
      'roleCodes': roleCodes,
      'permissionCodes': permissionCodes,
      'statusCodes': statusCodes,
      'limit': limit,
      'offset': offset,
    });
    final request = Completer<AdminStaffPage>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<List<AdminStaffInvitation>> loadInvitations() {
    final request = Completer<List<AdminStaffInvitation>>();
    invitationRequests.add(request);
    return request.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
