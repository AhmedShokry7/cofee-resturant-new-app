import 'dart:typed_data';

import 'package:admin_app/core/models/admin_product_image.dart';
import 'package:admin_app/features/staff/data/models/admin_staff.dart';
import 'package:admin_app/features/staff/domain/entities/staff_edit_outcome.dart';
import 'package:admin_app/features/staff/domain/entities/staff_invite_outcome.dart';
import 'package:admin_app/features/staff/domain/repositories/staff_repository.dart';
import 'package:admin_app/features/staff/domain/entities/admin_staff_page.dart';

/// دليل موظفين يكتب ما يُرسل إليه لا ما يرسله أحد، ودعوات تجيب بأسباب القاعدة.
///
/// الشاشة لا تملك ساعة ولا نطاقًا: الحالة والرمز والسبب كلها تمرّ من هنا، فيبقى
/// ما تراه الحوار نسخة مما قالته الدالة لا مما ظنته.
class FakeStaffRepository implements StaffRepository {
  FakeStaffRepository({
    this.members = const <AdminStaffMember>[],
    this.options = const AdminInviteOptions(),
    this.invitations = const <AdminStaffInvitation>[],
    this.editOutcome = StaffEditOutcome.success,
    this.editDelay = Duration.zero,
    this.inviteOutcome = StaffInviteOutcome.failed,
    this.inviteCode,
    this.inviteEmailSent = true,
    this.cancelOutcome = StaffInviteOutcome.failed,
    this.deleteInvitationOutcome = StaffInviteOutcome.failed,
  });

  List<AdminStaffMember> members;
  AdminInviteOptions options;
  List<AdminStaffInvitation> invitations;
  StaffEditOutcome editOutcome;

  /// كم تبطئ القاعدة الكتابة، للاختبار الذي يريد حالة الحفظ لا نتيجتها.
  Duration editDelay;

  /// سبب الرفض أو النجاح الذي تجيب به `admin_invite_staff`.
  StaffInviteOutcome inviteOutcome;

  /// الرمز الذي يصل كاتب الدعوة مرة واحدة، أو null حين لا نجاح.
  String? inviteCode;
  bool inviteEmailSent;

  StaffInviteOutcome cancelOutcome;
  StaffInviteOutcome deleteInvitationOutcome;

  /// حين تُضبط تعيد قراءة القائمة هذا الاستثناء بدل الصفوف: جدار صلاحية أو
  /// انقطاع، والشاشة تفرّق بين «لا دعوات» و«لم تصل الدعوات».
  Object? invitationsError;

  /// كل محاولة كتابة، بترتيبها: ما وصل القاعدة لا ما ظنته الشاشة.
  final List<Map<String, String?>> edits = <Map<String, String?>>[];

  /// كل دعوة أُرسلت، بأربعة حقولها كما وصلت.
  final List<Map<String, String?>> invites = <Map<String, String?>>[];

  /// كل دعوة سُحبت، بمعرّفها لا بصفحتها.
  final List<String> cancellations = <String>[];
  final List<String> invitationDeletions = <String>[];

  /// كم مرة أعيدت قراءة القائمة: النجاح وحده يستدعي إعادة القراءة.
  int invitationsReads = 0;

  @override
  Future<List<AdminStaffMember>> loadStaff() async => members;

  @override
  Future<AdminStaffPage> loadStaffPage({
    required String search,
    required String status,
    required List<String> roleCodes,
    required List<String> permissionCodes,
    required List<String> statusCodes,
    required int limit,
    required int offset,
  }) async {
    final filtered = members
        .where((member) {
          if (status != 'all' && member.status != status) return false;
          final term = search.toLowerCase();
          if (term.isEmpty) return true;
          return (member.fullName ?? '').toLowerCase().contains(term) ||
              (member.email ?? '').toLowerCase().contains(term) ||
              member.roles.any(
                (role) =>
                    role.roleCode.contains(term) ||
                    roleCodes.contains(role.roleCode),
              ) ||
              member.permissions.any(
                (permission) =>
                    permission.contains(term) ||
                    permissionCodes.contains(permission),
              ) ||
              statusCodes.contains(member.status);
        })
        .toList(growable: false);
    return AdminStaffPage(
      rows: filtered.skip(offset).take(limit).toList(growable: false),
      total: filtered.length,
      activeCount: members.where((m) => m.status == 'active').length,
      invitedCount: members.where((m) => m.status == 'invited').length,
      suspendedCount: members.where((m) => m.status == 'suspended').length,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> loadPermissions() async => const [];

  @override
  Future<void> setStaffPermission(
    String staffId,
    String permissionCode,
    bool granted,
  ) async {}

  @override
  Future<StaffEditOutcome> updateStaff({
    required String staffId,
    String? fullName,
    String? email,
    String? status,
  }) async {
    edits.add({
      'staff': staffId,
      'name': fullName,
      'email': email,
      'status': status,
    });
    final delay = editDelay;
    if (delay > Duration.zero) await Future.delayed(delay);
    if (editOutcome == StaffEditOutcome.success) {
      members = [
        for (final member in members)
          if (member.id == staffId)
            AdminStaffMember(
              id: member.id,
              userId: member.userId,
              fullName: fullName ?? member.fullName,
              email: email ?? member.email,
              status: status ?? member.status,
              avatarUrl: member.avatarUrl,
              createdAt: member.createdAt,
              roles: member.roles,
              permissions: member.permissions,
            )
          else
            member,
      ];
    }
    return editOutcome;
  }

  @override
  Future<StaffEditOutcome> setStaffImage(String staffId, String? path) async {
    if (editOutcome == StaffEditOutcome.success) {
      members = [
        for (final member in members)
          if (member.id == staffId)
            AdminStaffMember(
              id: member.id,
              userId: member.userId,
              fullName: member.fullName,
              email: member.email,
              status: member.status,
              avatarUrl: path == null
                  ? null
                  : 'https://signed/$path?token=fresh',
              createdAt: member.createdAt,
              roles: member.roles,
              permissions: member.permissions,
            )
          else
            member,
      ];
    }
    return editOutcome;
  }

  @override
  Future<StaffEditOutcome> uploadStaffImage({
    required String staffId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    String? replaces,
    void Function(AdminImageUploadPhase phase)? onPhase,
  }) => setStaffImage(staffId, 'staff/$staffId/$fileName');

  @override
  Future<void> deleteStaffImageFile(String? displayedUrl) async {}

  @override
  Future<List<AdminStaffInvitation>> loadInvitations() async {
    invitationsReads++;
    final failure = invitationsError;
    if (failure != null) throw failure;
    return invitations;
  }

  @override
  Future<AdminInviteOptions> loadInviteOptions() async => options;

  @override
  Future<StaffInviteResult> inviteStaff({
    required String email,
    required String fullName,
    required String roleCode,
    String? branchId,
  }) async {
    invites.add({
      'email': email,
      'name': fullName,
      'role': roleCode,
      'branch': branchId,
    });
    if (inviteOutcome != StaffInviteOutcome.success) {
      return StaffInviteResult.refused(inviteOutcome);
    }
    return StaffInviteResult(
      outcome: StaffInviteOutcome.success,
      invitationId: 'inv-${invites.length}',
      code: inviteCode,
      email: email,
      emailSent: inviteEmailSent,
      acceptanceUrl: 'https://admin.example.test/?invite=$inviteCode',
    );
  }

  @override
  Future<StaffInviteOutcome> cancelInvitation(String invitationId) async {
    cancellations.add(invitationId);
    return cancelOutcome;
  }

  @override
  Future<StaffInviteOutcome> deleteInvitation(String invitationId) async {
    invitationDeletions.add(invitationId);
    return deleteInvitationOutcome;
  }
}
