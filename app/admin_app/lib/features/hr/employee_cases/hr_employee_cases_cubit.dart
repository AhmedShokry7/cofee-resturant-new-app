import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/admin_error_message.dart';
import 'hr_employee_case.dart';
import 'hr_employee_case_repository.dart';
import 'supabase_hr_employee_case_repository.dart';

enum HrEmployeeCasesStatus { loading, ready, failure }

class HrEmployeeCasesState {
  const HrEmployeeCasesState({
    this.status = HrEmployeeCasesStatus.loading,
    this.records = const [],
    this.requestedBy,
    this.errorMessage,
    this.saving = false,
  });

  final HrEmployeeCasesStatus status;
  final List<HrEmployeeCaseRecord> records;
  final String? requestedBy;
  final String? errorMessage;
  final bool saving;

  HrEmployeeCasesState copyWith({
    HrEmployeeCasesStatus? status,
    List<HrEmployeeCaseRecord>? records,
    String? requestedBy,
    String? errorMessage,
    bool clearError = false,
    bool? saving,
  }) => HrEmployeeCasesState(
    status: status ?? this.status,
    records: records ?? this.records,
    requestedBy: requestedBy ?? this.requestedBy,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    saving: saving ?? this.saving,
  );
}

class HrEmployeeCasesCubit extends Cubit<HrEmployeeCasesState> {
  HrEmployeeCasesCubit({HrEmployeeCaseRepository? repository})
    : _repository = repository ?? SupabaseHrEmployeeCaseRepository(),
      super(const HrEmployeeCasesState());

  final HrEmployeeCaseRepository _repository;

  Future<void> load(String staffId) async {
    if (state.status == HrEmployeeCasesStatus.loading &&
        state.records.isNotEmpty) {
      return;
    }
    emit(
      state.copyWith(status: HrEmployeeCasesStatus.loading, clearError: true),
    );
    try {
      final history = await _repository.load(staffId);
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrEmployeeCasesStatus.ready,
            records: history.records,
            requestedBy: history.requestedBy,
            clearError: true,
          ),
        );
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrEmployeeCasesStatus.failure,
            errorMessage: adminErrorMessage(error),
          ),
        );
      }
    }
  }

  Future<bool> create({
    required String staffId,
    required String recordType,
    required DateTime recordedOn,
    required String title,
    required String details,
    String? sourceReference,
  }) => _save(
    () => _repository.create(
      staffId: staffId,
      recordType: recordType,
      recordedOn: recordedOn,
      title: title,
      details: details,
      sourceReference: sourceReference,
    ),
    staffId,
  );

  Future<bool> resolve({
    required String staffId,
    required String recordId,
    required String outcome,
    required String resolutionNote,
  }) => _save(
    () => _repository.resolve(
      recordId: recordId,
      outcome: outcome,
      resolutionNote: resolutionNote,
    ),
    staffId,
  );

  Future<bool> _save(Future<void> Function() action, String staffId) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await action();
      final history = await _repository.load(staffId);
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrEmployeeCasesStatus.ready,
            records: history.records,
            requestedBy: history.requestedBy,
            saving: false,
            clearError: true,
          ),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrEmployeeCasesStatus.ready,
            saving: false,
            errorMessage: adminErrorMessage(error),
          ),
        );
      }
      return false;
    }
  }
}
