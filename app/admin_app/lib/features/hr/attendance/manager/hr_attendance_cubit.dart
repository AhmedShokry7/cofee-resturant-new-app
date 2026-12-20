import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/error/admin_error_message.dart';
import '../data/hr_attendance_repository.dart';

enum HrAttendanceStatus { initial, loading, ready, failure }

class HrAttendanceState {
  const HrAttendanceState({
    this.status = HrAttendanceStatus.initial,
    this.from,
    this.to,
    this.branchId,
    this.branches = const [],
    this.attendanceStaff = const [],
    this.sessions = const [],
    this.corrections = const [],
    this.error,
    this.reviewingCorrectionId,
    this.requestingAttendance = false,
    this.attendanceEntryFailure,
    this.hasLoaded = false,
  });

  final HrAttendanceStatus status;
  final DateTime? from;
  final DateTime? to;
  final String? branchId;
  final List<Map<String, dynamic>> branches;
  final List<Map<String, dynamic>> attendanceStaff;
  final List<Map<String, dynamic>> sessions;
  final List<Map<String, dynamic>> corrections;
  final String? error;
  final String? reviewingCorrectionId;
  final bool requestingAttendance;
  final String? attendanceEntryFailure;
  final bool hasLoaded;

  bool get reviewing => reviewingCorrectionId != null;

  HrAttendanceState copyWith({
    HrAttendanceStatus? status,
    DateTime? from,
    DateTime? to,
    String? branchId,
    bool clearBranch = false,
    List<Map<String, dynamic>>? branches,
    List<Map<String, dynamic>>? attendanceStaff,
    List<Map<String, dynamic>>? sessions,
    List<Map<String, dynamic>>? corrections,
    String? error,
    bool clearError = false,
    String? reviewingCorrectionId,
    bool clearReviewing = false,
    bool? requestingAttendance,
    String? attendanceEntryFailure,
    bool clearAttendanceEntryFailure = false,
    bool? hasLoaded,
  }) => HrAttendanceState(
    status: status ?? this.status,
    from: from ?? this.from,
    to: to ?? this.to,
    branchId: clearBranch ? null : branchId ?? this.branchId,
    branches: branches ?? this.branches,
    attendanceStaff: attendanceStaff ?? this.attendanceStaff,
    sessions: sessions ?? this.sessions,
    corrections: corrections ?? this.corrections,
    error: clearError ? null : error ?? this.error,
    reviewingCorrectionId: clearReviewing
        ? null
        : reviewingCorrectionId ?? this.reviewingCorrectionId,
    requestingAttendance: requestingAttendance ?? this.requestingAttendance,
    attendanceEntryFailure: clearAttendanceEntryFailure
        ? null
        : attendanceEntryFailure ?? this.attendanceEntryFailure,
    hasLoaded: hasLoaded ?? this.hasLoaded,
  );
}

class _AttendanceStaffLoad {
  const _AttendanceStaffLoad({required this.rows, this.failure});

  final List<Map<String, dynamic>> rows;
  final String? failure;
}

class HrAttendanceCubit extends Cubit<HrAttendanceState> {
  HrAttendanceCubit({
    HrAttendanceRepository? repository,
    this.canReview = false,
  }) : _repository = repository ?? SupabaseHrAttendanceRepository(),
       super(
         HrAttendanceState(
           from: DateTime.now().subtract(const Duration(days: 6)),
           to: DateTime.now(),
         ),
       );

  final HrAttendanceRepository _repository;
  final bool canReview;
  int _request = 0;

  Future<void> load({
    DateTime? from,
    DateTime? to,
    String? branchId,
    bool clearBranch = false,
  }) async {
    if (isClosed) return;
    final start = from ?? state.from!;
    final end = to ?? state.to!;
    if (end.isBefore(start) || end.difference(start).inDays > 92) {
      emit(state.copyWith(error: 'hr_date_range_invalid'));
      return;
    }
    final request = ++_request;
    emit(
      state.copyWith(
        status: HrAttendanceStatus.loading,
        from: start,
        to: end,
        branchId: branchId,
        clearBranch: clearBranch,
        clearError: true,
      ),
    );
    try {
      final branchesFuture = _repository.loadBranches();
      final attendanceStaffFuture = canReview
          ? _loadAttendanceStaffSafely()
          : Future.value(
              const _AttendanceStaffLoad(rows: <Map<String, dynamic>>[]),
            );
      final sessionsFuture = _repository.loadAttendance(
        from: start,
        to: end,
        branchId: clearBranch ? null : branchId ?? state.branchId,
      );
      final correctionsFuture = canReview
          ? _repository.loadCorrections()
          : Future.value(const <Map<String, dynamic>>[]);
      final results = await Future.wait<List<Map<String, dynamic>>>([
        branchesFuture,
        sessionsFuture,
        correctionsFuture,
      ]);
      final attendanceStaff = await attendanceStaffFuture;
      if (!isClosed && request == _request) {
        emit(
          state.copyWith(
            status: HrAttendanceStatus.ready,
            branches: results[0],
            attendanceStaff: attendanceStaff.rows,
            sessions: results[1],
            corrections: results[2],
            attendanceEntryFailure: attendanceStaff.failure,
            clearAttendanceEntryFailure: attendanceStaff.failure == null,
            hasLoaded: true,
            clearError: true,
          ),
        );
      }
    } catch (error) {
      if (!isClosed && request == _request) {
        emit(
          state.copyWith(
            status: HrAttendanceStatus.failure,
            error: adminErrorMessage(error),
          ),
        );
      }
    }
  }

  Future<_AttendanceStaffLoad> _loadAttendanceStaffSafely() async {
    try {
      return _AttendanceStaffLoad(
        rows: await _repository.loadAttendanceStaff(),
      );
    } catch (error) {
      final missingRpc =
          error is PostgrestException &&
          (error.code == 'PGRST202' ||
              error.message.toLowerCase().contains(
                'could not find the function',
              ));
      return _AttendanceStaffLoad(
        rows: const <Map<String, dynamic>>[],
        failure: missingRpc ? 'database_update_required' : 'staff_load_failed',
      );
    }
  }

  Future<void> setBranch(String? id) =>
      load(branchId: id, clearBranch: id == null);

  Future<bool> review({
    required String correctionId,
    required bool approve,
    required String note,
  }) async {
    if (isClosed) return false;
    emit(state.copyWith(reviewingCorrectionId: correctionId, clearError: true));
    try {
      await _repository.reviewCorrection(
        correctionId: correctionId,
        approve: approve,
        note: note,
      );
      if (isClosed) return true;
      await load();
      if (!isClosed) emit(state.copyWith(clearReviewing: true));
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(clearReviewing: true, error: adminErrorMessage(error)),
        );
      }
      return false;
    }
  }

  Future<bool> requestAttendanceRecord({
    required String staffId,
    required String branchId,
    required DateTime date,
    required String clockIn,
    String? clockOut,
    required String reason,
  }) async {
    if (isClosed || state.requestingAttendance) return false;
    emit(state.copyWith(requestingAttendance: true, clearError: true));
    try {
      await _repository.requestAttendanceRecord(
        staffId: staffId,
        branchId: branchId,
        date: date,
        clockIn: clockIn,
        clockOut: clockOut,
        reason: reason,
      );
      if (isClosed) return true;
      await load();
      if (!isClosed) emit(state.copyWith(requestingAttendance: false));
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            requestingAttendance: false,
            error: adminErrorMessage(error),
          ),
        );
      }
      return false;
    }
  }
}
