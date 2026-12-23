import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/hr_self_service_repository.dart';

enum HrSelfServiceStatus { initial, loading, ready, failure }

class HrSelfServiceState {
  const HrSelfServiceState({
    this.status = HrSelfServiceStatus.initial,
    this.branches = const <Map<String, dynamic>>[],
    this.attendanceBranches = const <Map<String, dynamic>>[],
    this.selectedBranchId,
    this.businessTimeZone,
    this.openSession,
    this.sessions = const <Map<String, dynamic>>[],
    this.schedules = const <Map<String, dynamic>>[],
    this.leaveTypes = const <Map<String, dynamic>>[],
    this.leaveRequests = const <Map<String, dynamic>>[],
    this.requestHistory = const <Map<String, dynamic>>[],
    this.error,
    this.scheduleError = false,
    this.leaveError = false,
    this.requestHistoryError = false,
    this.attendanceBranchesError = false,
    this.actionBusy = false,
    this.leaveBusy = false,
    this.correctionBusy = false,
    this.correctionError = false,
    this.hasLoaded = false,
  });

  final HrSelfServiceStatus status;
  final List<Map<String, dynamic>> branches;
  final List<Map<String, dynamic>> attendanceBranches;
  final String? selectedBranchId;
  final String? businessTimeZone;
  final Map<String, dynamic>? openSession;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> schedules;
  final List<Map<String, dynamic>> leaveTypes;
  final List<Map<String, dynamic>> leaveRequests;
  final List<Map<String, dynamic>> requestHistory;
  final String? error;
  final bool scheduleError;
  final bool leaveError;
  final bool requestHistoryError;
  final bool attendanceBranchesError;
  final bool actionBusy;
  final bool leaveBusy;
  final bool correctionBusy;
  final bool correctionError;
  final bool hasLoaded;

  bool get isOnBreak => openSession?['is_on_break'] == true;

  HrSelfServiceState copyWith({
    HrSelfServiceStatus? status,
    List<Map<String, dynamic>>? branches,
    List<Map<String, dynamic>>? attendanceBranches,
    String? selectedBranchId,
    String? businessTimeZone,
    bool clearSelectedBranch = false,
    Map<String, dynamic>? openSession,
    bool clearOpenSession = false,
    List<Map<String, dynamic>>? sessions,
    List<Map<String, dynamic>>? schedules,
    List<Map<String, dynamic>>? leaveTypes,
    List<Map<String, dynamic>>? leaveRequests,
    List<Map<String, dynamic>>? requestHistory,
    String? error,
    bool clearError = false,
    bool? scheduleError,
    bool? leaveError,
    bool? requestHistoryError,
    bool? attendanceBranchesError,
    bool? actionBusy,
    bool? leaveBusy,
    bool? correctionBusy,
    bool? correctionError,
    bool? hasLoaded,
  }) => HrSelfServiceState(
    status: status ?? this.status,
    branches: branches ?? this.branches,
    attendanceBranches: attendanceBranches ?? this.attendanceBranches,
    selectedBranchId: clearSelectedBranch
        ? null
        : selectedBranchId ?? this.selectedBranchId,
    businessTimeZone: businessTimeZone ?? this.businessTimeZone,
    openSession: clearOpenSession ? null : openSession ?? this.openSession,
    sessions: sessions ?? this.sessions,
    schedules: schedules ?? this.schedules,
    leaveTypes: leaveTypes ?? this.leaveTypes,
    leaveRequests: leaveRequests ?? this.leaveRequests,
    requestHistory: requestHistory ?? this.requestHistory,
    error: clearError ? null : error ?? this.error,
    scheduleError: scheduleError ?? this.scheduleError,
    leaveError: leaveError ?? this.leaveError,
    requestHistoryError: requestHistoryError ?? this.requestHistoryError,
    attendanceBranchesError:
        attendanceBranchesError ?? this.attendanceBranchesError,
    actionBusy: actionBusy ?? this.actionBusy,
    leaveBusy: leaveBusy ?? this.leaveBusy,
    correctionBusy: correctionBusy ?? this.correctionBusy,
    correctionError: correctionError ?? this.correctionError,
    hasLoaded: hasLoaded ?? this.hasLoaded,
  );
}

class HrSelfServiceCubit extends Cubit<HrSelfServiceState> {
  HrSelfServiceCubit({
    required this.staffId,
    HrSelfServiceRepository? repository,
  }) : _repository = repository ?? SupabaseHrSelfServiceRepository(),
       super(const HrSelfServiceState());

  final String staffId;
  final HrSelfServiceRepository _repository;

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(status: HrSelfServiceStatus.loading, clearError: true));
    try {
      final reference = await _repository.loadReference();
      final branches = _rows(reference['branches']);
      final leaveTypes = _rows(reference['leave_types']);
      final businessTimeZone = reference['settings'] is Map
          ? (reference['settings'] as Map)['business_time_zone']?.toString()
          : null;
      final attendance = await _repository.loadAttendance();
      List<Map<String, dynamic>> schedules = const [];
      List<Map<String, dynamic>> leaveRequests = const [];
      List<Map<String, dynamic>> requestHistory = const [];
      List<Map<String, dynamic>> attendanceBranches = const [];
      var scheduleError = false;
      var leaveError = false;
      var requestHistoryError = false;
      var attendanceBranchesError = false;
      try {
        schedules = await _repository.loadSchedules(staffId);
      } catch (_) {
        scheduleError = true;
      }
      try {
        leaveRequests = await _repository.loadLeaveRequests(staffId);
      } catch (_) {
        leaveError = true;
      }
      try {
        requestHistory = await _repository.loadRequestHistory();
      } catch (_) {
        requestHistoryError = true;
      }
      try {
        attendanceBranches = await _repository.loadMyAttendanceBranches();
      } catch (_) {
        attendanceBranchesError = true;
      }
      if (isClosed) return;
      final requestedBranch = state.selectedBranchId;
      final branchStillAvailable = branches.any(
        (branch) => branch['id']?.toString() == requestedBranch,
      );
      emit(
        state.copyWith(
          status: HrSelfServiceStatus.ready,
          branches: branches,
          attendanceBranches: attendanceBranches,
          businessTimeZone: businessTimeZone,
          selectedBranchId: branchStillAvailable
              ? requestedBranch
              : branches.isEmpty
              ? null
              : branches.first['id']?.toString(),
          clearSelectedBranch: !branchStillAvailable && branches.isEmpty,
          openSession: _map(attendance['open_session']),
          clearOpenSession: attendance['open_session'] == null,
          sessions: _rows(attendance['sessions']),
          schedules: schedules,
          leaveTypes: leaveTypes,
          leaveRequests: leaveRequests,
          requestHistory: requestHistory,
          scheduleError: scheduleError,
          leaveError: leaveError,
          requestHistoryError: requestHistoryError,
          attendanceBranchesError: attendanceBranchesError,
          hasLoaded: true,
          clearError: true,
        ),
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(status: HrSelfServiceStatus.failure, error: 'load'),
        );
      }
    }
  }

  void selectBranch(String? branchId) {
    if (isClosed) return;
    emit(state.copyWith(selectedBranchId: branchId, clearError: true));
  }

  Future<bool> clockIn() async {
    final branchId = state.selectedBranchId;
    if (branchId == null) return false;
    return _perform(() => _repository.clockIn(branchId));
  }

  Future<bool> clockOut() => _perform(_repository.clockOut);

  Future<bool> startBreak() => _perform(_repository.startBreak);

  Future<bool> endBreak() => _perform(_repository.endBreak);

  Future<bool> requestLeave({
    required String leaveTypeId,
    required DateTime startsOn,
    required DateTime endsOn,
    required String reason,
  }) => _performLeave(
    () => _repository.requestLeave(
      leaveTypeId: leaveTypeId,
      startsOn: startsOn,
      endsOn: endsOn,
      reason: reason,
    ),
  );

  Future<bool> cancelLeaveRequest(String requestId) =>
      _performLeave(() => _repository.cancelLeaveRequest(requestId));

  Future<bool> requestAttendanceCorrection({
    required String? sessionId,
    required DateTime? clockInLocal,
    required DateTime? clockOutLocal,
    required String? branchId,
    required String reason,
  }) async {
    final businessTimeZone = state.businessTimeZone;
    if (businessTimeZone == null || businessTimeZone.trim().isEmpty) {
      return false;
    }
    if (sessionId == null &&
        (branchId == null ||
            branchId.trim().isEmpty ||
            !state.attendanceBranches.any(
              (branch) => branch['id']?.toString() == branchId,
            ))) {
      return false;
    }
    if (isClosed || state.correctionBusy) return false;
    emit(state.copyWith(correctionBusy: true, correctionError: false));
    try {
      await _repository.requestAttendanceCorrection(
        staffId: staffId,
        sessionId: sessionId,
        clockInLocal: clockInLocal,
        clockOutLocal: clockOutLocal,
        businessTimeZone: businessTimeZone,
        branchId: branchId,
        reason: reason,
      );
      Map<String, dynamic>? attendance;
      List<Map<String, dynamic>> requestHistory = state.requestHistory;
      var requestHistoryError = false;
      try {
        attendance = await _repository.loadAttendance();
      } catch (_) {
        // The accepted correction remains successful when a readback fails.
      }
      try {
        requestHistory = await _repository.loadRequestHistory();
      } catch (_) {
        requestHistoryError = true;
      }
      if (isClosed) return true;
      emit(
        state.copyWith(
          openSession: attendance == null
              ? null
              : _map(attendance['open_session']),
          clearOpenSession:
              attendance != null && attendance['open_session'] == null,
          sessions: attendance == null ? null : _rows(attendance['sessions']),
          requestHistory: requestHistory,
          requestHistoryError: requestHistoryError,
          correctionBusy: false,
          correctionError: false,
        ),
      );
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(correctionBusy: false, correctionError: true));
      }
      return false;
    }
  }

  Future<bool> _performLeave(Future<void> Function() action) async {
    if (isClosed || state.leaveBusy) return false;
    emit(state.copyWith(leaveBusy: true, clearError: true));
    try {
      await action();
      List<Map<String, dynamic>> leaveTypes = const [];
      List<Map<String, dynamic>> leaveRequests = const [];
      List<Map<String, dynamic>> requestHistory = state.requestHistory;
      var leaveError = false;
      var requestHistoryError = false;
      try {
        final reference = await _repository.loadReference();
        leaveTypes = _rows(reference['leave_types']);
        leaveRequests = await _repository.loadLeaveRequests(staffId);
      } catch (_) {
        leaveError = true;
      }
      try {
        requestHistory = await _repository.loadRequestHistory();
      } catch (_) {
        requestHistoryError = true;
      }
      if (isClosed) return true;
      emit(
        state.copyWith(
          status: HrSelfServiceStatus.ready,
          leaveTypes: leaveTypes,
          leaveRequests: leaveRequests,
          requestHistory: requestHistory,
          leaveBusy: false,
          leaveError: leaveError,
          requestHistoryError: requestHistoryError,
          hasLoaded: true,
          clearError: true,
        ),
      );
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(leaveBusy: false, leaveError: true));
      }
      return false;
    }
  }

  Future<bool> _perform(Future<void> Function() action) async {
    if (isClosed || state.actionBusy) return false;
    emit(state.copyWith(actionBusy: true, clearError: true));
    try {
      await action();
      final attendance = await _repository.loadAttendance();
      if (isClosed) return true;
      emit(
        state.copyWith(
          status: HrSelfServiceStatus.ready,
          openSession: _map(attendance['open_session']),
          clearOpenSession: attendance['open_session'] == null,
          sessions: _rows(attendance['sessions']),
          actionBusy: false,
          hasLoaded: true,
          clearError: true,
        ),
      );
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(state.copyWith(actionBusy: false, error: 'action'));
      }
      return false;
    }
  }

  Map<String, dynamic>? _map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : null;

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList(growable: false)
      : const <Map<String, dynamic>>[];
}
