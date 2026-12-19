import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/roles/data/models/admin_role.dart';
import 'package:admin_app/features/roles/domain/repositories/role_repository.dart';
import 'package:admin_app/features/roles/presentation/manager/admin_role_cubit.dart';
import 'package:admin_app/features/roles/presentation/manager/admin_role_state.dart';

class _DeferredRoleRepository implements RoleRepository {
  final requests = <Completer<List<AdminRole>>>[];

  @override
  Future<List<AdminRole>> loadRoles() {
    final request = Completer<List<AdminRole>>();
    requests.add(request);
    return request.future;
  }

  @override
  Future<List<Map<String, dynamic>>> loadPermissions() async => [];

  @override
  Future<void> setRolePermission(
    String roleId,
    String code,
    bool granted,
  ) async {}

  @override
  Future<String> createRole({
    required String nameAr,
    required String nameEn,
    required String description,
    required List<String> permissionCodes,
  }) async => '';

  @override
  Future<void> updateRole({
    required String roleId,
    required String nameAr,
    required String nameEn,
    required String description,
    required List<String> permissionCodes,
  }) async {}

  @override
  Future<void> deleteRole(String roleId) async {}
}

AdminRole _role(String id) => AdminRole(id: id, code: 'custom_$id');

void main() {
  test('only the latest concurrent role load is published', () async {
    final repository = _DeferredRoleRepository();
    final cubit = AdminRoleCubit(repository: repository);
    addTearDown(cubit.close);

    final older = cubit.load();
    final newer = cubit.load();
    repository.requests[1].complete([_role('new')]);
    await newer;
    repository.requests[0].complete([_role('old')]);
    await older;

    expect(cubit.state.status, AdminRoleStatus.ready);
    expect(cubit.state.roles.map((role) => role.id), ['new']);
  });

  test('a role load completing after close does not emit', () async {
    final repository = _DeferredRoleRepository();
    final cubit = AdminRoleCubit(repository: repository);
    final load = cubit.load();
    await cubit.close();

    repository.requests.single.complete([_role('late')]);
    await load;

    expect(cubit.isClosed, isTrue);
  });
}
