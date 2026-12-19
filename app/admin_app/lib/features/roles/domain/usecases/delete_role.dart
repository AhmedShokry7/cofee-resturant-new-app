import 'package:admin_app/features/roles/domain/repositories/role_repository.dart';

/// Deletes an unused custom role.
class DeleteRoleUseCase {
  const DeleteRoleUseCase(this._repository);

  final RoleRepository _repository;

  Future<void> call(String roleId) => _repository.deleteRole(roleId);
}
