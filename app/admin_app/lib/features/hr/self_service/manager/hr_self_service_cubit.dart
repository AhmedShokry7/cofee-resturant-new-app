import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/hr_self_service_repository.dart';

enum HrSelfServiceStatus { initial, loading, ready, failure }

class HrSelfServiceState {
  const HrSelfServiceState({
    this.status = HrSelfServiceStatus.initial,
    this.branches = const <Map<String, dynamic>>[],
    this.selectedBranchId,
    this.openSession,
    this.sessions = const <Map<String, dynamic>>[],
    this.schedules = const <Map<String, dynamic>>[],
    this.leaveTypes = const <Map<String, dynamic>>[],
    this.leaveRequests = const <Map<String, dynamic>>[],
    this.error,
    this.scheduleError = false,
    this.leaveError = false,
    this.actionBusy = false,
    this.leaveBusy = false,
    this.hasLoaded = false,
  });

  final HrSelfServiceStatus status;
  final List<Map<String, dynamic>> branches;
  final String? selectedBranchId;
  final Map<String, dynamic>? openSession;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> schedules;
  final List<Map<String, dynamic>> leaveTypes;
  final List<Map<String, dynamic>> leaveRequests;
  final String? error;
  final bool scheduleError;
  final bool leaveError;
  final bool actionBusy;
  final bool leaveBusy;
  final bool hasLoaded;

  bool get isOnBreak => openSession?['is_on_break'] == true;

  HrSelfServiceState copyWith({
    HrSelfServiceStatus? status,
    List<Map<String, dynamic>>? branches,
    String? selectedBranchId,
    bool clearSelectedBranch = false,
    Map<String, dynamic>? openSession,
    bool clearOpenSession = false,
    List<Map<String, dynamic>>? sessions,
    List<Map<String, dynamic>>? schedules,
    List<Map<String, dynamic>>? leaveTypes,
    List<Map<String, dynamic>>? leaveRequests,
    String? error,
    bool clearError = false,
    bool? scheduleError,
    bool? leaveError,
    bool? actionBusy,
    bool? leaveBusy,
    bool? hasLoaded,
  }) => HrSelfServiceState(
    status: status ?? this.status,
    branches: branches ?? this.branches,
    selectedBranchId: clearSelectedBranch
        ? null
        : selectedBranchId ?? this.selectedBranchId,
    openSession: clearOpenSession ? null : openSession ?? this.openSession,
    sessions: sessions ?? this.sessions,
    schedules: schedules ?? this.schedules,
    leaveTypes: leaveTypes ?? this.leaveTypes,
    leaveRequests: leaveRequests ?? this.leaveRequests,
    error: clearError ? null : error ?? this.error,
    scheduleError: scheduleError ?? this.scheduleError,
    leaveError: leaveError ?? this.leaveError,
    actionBusy: actionBusy ?? this.actionBusy,
    leaveBusy: leaveBusy ?? this.leaveBusy,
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
      final branches = await _repository.loadBranches();
      final attendance = await _repository.loadAttendance();
      List<Map<String, dynamic>> schedules = const [];
      List<Map<String, dynamic>> leaveTypes = const [];
      List<Map<String, dynamic>> leaveRequests = const [];
      var scheduleError = false;
      var leaveError = false;
      try {
        schedules = await _repository.loadSchedules(staffId);
      } catch (_) {
        scheduleError = true;
      }
      try {
        final values = await Future.wait([
          _repository.loadLeaveTypes(),
          _repository.loadLeaveRequests(staffId),
        ]);
        leaveTypes = values[0];
        leaveRequests = values[1];
      } catch (_) {
        leaveError = true;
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
          scheduleError: scheduleError,
          leaveError: leaveError,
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

  Future<bool> _performLeave(Future<void> Function() action) async {
    if (isClosed || state.leaveBusy) return false;
    emit(state.copyWith(leaveBusy: true, clearError: true));
    try {
      await action();
      final values = await Future.wait([
        _repository.loadLeaveTypes(),
        _repository.loadLeaveRequests(staffId),
      ]);
      if (isClosed) return true;
      emit(
        state.copyWith(
          status: HrSelfServiceStatus.ready,
          leaveTypes: values[0],
          leaveRequests: values[1],
          leaveBusy: false,
          leaveError: false,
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
