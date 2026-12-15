import 'package:admin_app/features/staff/data/models/admin_staff.dart';

enum AdminStaffStatus { initial, loading, ready, failure }

class AdminStaffState {
  const AdminStaffState({
    this.status = AdminStaffStatus.initial,
    this.staff = const <AdminStaffMember>[],
    this.invitations = const <AdminStaffInvitation>[],
    this.total = 0,
    this.page = 0,
    this.search = '',
    this.filter = 'all',
    this.activeCount = 0,
    this.invitedCount = 0,
    this.suspendedCount = 0,
    this.errorMessage,
  });

  final AdminStaffStatus status;
  final List<AdminStaffMember> staff;

  /// الدعوات التي لم تُقبل بعد، كما قرأتها القاعدة آخر مرة.
  ///
  /// تبقى منفصلة عن `staff` لأن المدعو لم يصبح صفّ موظف بعد: الدمج بينهما
  /// يعني حالة وسيطة لا تعرفها القاعدة.
  final List<AdminStaffInvitation> invitations;
  final int total;
  final int page;
  final String search;
  final String filter;
  final int activeCount;
  final int invitedCount;
  final int suspendedCount;
  final String? errorMessage;

  bool get isLoading => status == AdminStaffStatus.loading;
  bool get hasStaff => staff.isNotEmpty;

  /// كم دعوة ما زال يمكن إرسال رمزها.
  int get pendingInvitations =>
      invitations.where((invitation) => invitation.isPending).length;

  AdminStaffState copyWith({
    AdminStaffStatus? status,
    List<AdminStaffMember>? staff,
    List<AdminStaffInvitation>? invitations,
    int? total,
    int? page,
    String? search,
    String? filter,
    int? activeCount,
    int? invitedCount,
    int? suspendedCount,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AdminStaffState(
      status: status ?? this.status,
      staff: staff ?? this.staff,
      invitations: invitations ?? this.invitations,
      total: total ?? this.total,
      page: page ?? this.page,
      search: search ?? this.search,
      filter: filter ?? this.filter,
      activeCount: activeCount ?? this.activeCount,
      invitedCount: invitedCount ?? this.invitedCount,
      suspendedCount: suspendedCount ?? this.suspendedCount,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
