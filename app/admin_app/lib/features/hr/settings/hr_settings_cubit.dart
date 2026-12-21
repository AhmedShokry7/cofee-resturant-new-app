import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/error/admin_error_message.dart';
import 'hr_settings_repository.dart';

enum HrSettingsStatus { initial, loading, ready, failure }

class HrSettingsState {
  const HrSettingsState({
    this.status = HrSettingsStatus.initial,
    this.values = const {},
    this.error,
    this.saving = false,
    this.prorationPolicies = const [],
    this.prorationRequestedBy,
    this.prorationError,
    this.policySaving = false,
  });
  final HrSettingsStatus status;
  final Map<String, dynamic> values;
  final String? error;
  final bool saving;
  final List<HrPayrollProrationPolicy> prorationPolicies;
  final String? prorationRequestedBy;
  final String? prorationError;
  final bool policySaving;

  HrSettingsState copyWith({
    HrSettingsStatus? status,
    Map<String, dynamic>? values,
    String? error,
    bool clearError = false,
    bool? saving,
    List<HrPayrollProrationPolicy>? prorationPolicies,
    String? prorationRequestedBy,
    String? prorationError,
    bool clearProrationError = false,
    bool? policySaving,
  }) => HrSettingsState(
    status: status ?? this.status,
    values: values ?? this.values,
    error: clearError ? null : error ?? this.error,
    saving: saving ?? this.saving,
    prorationPolicies: prorationPolicies ?? this.prorationPolicies,
    prorationRequestedBy: prorationRequestedBy ?? this.prorationRequestedBy,
    prorationError: clearProrationError
        ? null
        : prorationError ?? this.prorationError,
    policySaving: policySaving ?? this.policySaving,
  );
}

class HrSettingsCubit extends Cubit<HrSettingsState> {
  HrSettingsCubit({HrSettingsRepository? repository})
    : _repository = repository ?? SupabaseHrSettingsRepository(),
      super(const HrSettingsState());

  final HrSettingsRepository _repository;

  Future<void> load() async {
    emit(state.copyWith(status: HrSettingsStatus.loading, clearError: true));
    try {
      final values = await _repository.load();
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrSettingsStatus.ready,
            values: values,
            clearError: true,
          ),
        );
      }
      try {
        final history = await _repository.loadProrationPolicies();
        if (!isClosed) {
          emit(
            state.copyWith(
              prorationPolicies: history.policies,
              prorationRequestedBy: history.requestedBy,
              clearProrationError: true,
            ),
          );
        }
      } catch (error) {
        if (!isClosed) {
          emit(state.copyWith(prorationError: adminErrorMessage(error)));
        }
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrSettingsStatus.failure,
            error: adminErrorMessage(error),
          ),
        );
      }
    }
  }

  Future<bool> save({
    required String timeZone,
    required int graceMinutes,
    double? lateRate,
    double? earlyRate,
    double? absenceRate,
    required bool cashierDeductions,
    double? deductionCap,
    double? unpaidLeaveRate,
  }) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repository.save(
        timeZone: timeZone,
        graceMinutes: graceMinutes,
        lateRate: lateRate,
        earlyRate: earlyRate,
        absenceRate: absenceRate,
        cashierDeductions: cashierDeductions,
        deductionCap: deductionCap,
        unpaidLeaveRate: unpaidLeaveRate,
      );
      final values = await _repository.load();
      if (!isClosed) {
        emit(
          state.copyWith(
            status: HrSettingsStatus.ready,
            saving: false,
            values: values,
            clearError: true,
          ),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(saving: false, error: adminErrorMessage(error)));
      }
      return false;
    }
  }

  Future<bool> saveProrationDraft({
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String method,
    required String sourceReference,
    String? note,
  }) => _runPolicyAction(
    () => _repository.saveProrationDraft(
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      method: method,
      sourceReference: sourceReference,
      note: note,
    ),
  );

  Future<bool> approveProrationPolicy(String policyId) =>
      _runPolicyAction(() => _repository.approveProrationPolicy(policyId));

  Future<bool> _runPolicyAction(Future<void> Function() action) async {
    emit(state.copyWith(policySaving: true, clearProrationError: true));
    try {
      await action();
      final history = await _repository.loadProrationPolicies();
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            prorationPolicies: history.policies,
            prorationRequestedBy: history.requestedBy,
            clearProrationError: true,
          ),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            prorationError: adminErrorMessage(error),
          ),
        );
      }
      return false;
    }
  }
}
