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
    this.leavePolicyTypes = const [],
    this.leavePolicies = const [],
    this.leavePolicyRequestedBy,
    this.leavePolicyError,
    this.leaveAccrualResult,
    this.settlementPolicies = const [],
    this.settlementPolicyRequestedBy,
    this.settlementPolicyError,
  });
  final HrSettingsStatus status;
  final Map<String, dynamic> values;
  final String? error;
  final bool saving;
  final List<HrPayrollProrationPolicy> prorationPolicies;
  final String? prorationRequestedBy;
  final String? prorationError;
  final bool policySaving;
  final List<Map<String, dynamic>> leavePolicyTypes;
  final List<HrLeavePolicyVersion> leavePolicies;
  final String? leavePolicyRequestedBy;
  final String? leavePolicyError;
  final Map<String, dynamic>? leaveAccrualResult;
  final List<HrSettlementPolicyVersion> settlementPolicies;
  final String? settlementPolicyRequestedBy;
  final String? settlementPolicyError;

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
    List<Map<String, dynamic>>? leavePolicyTypes,
    List<HrLeavePolicyVersion>? leavePolicies,
    String? leavePolicyRequestedBy,
    String? leavePolicyError,
    bool clearLeavePolicyError = false,
    Map<String, dynamic>? leaveAccrualResult,
    bool clearLeaveAccrualResult = false,
    List<HrSettlementPolicyVersion>? settlementPolicies,
    String? settlementPolicyRequestedBy,
    String? settlementPolicyError,
    bool clearSettlementPolicyError = false,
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
    leavePolicyTypes: leavePolicyTypes ?? this.leavePolicyTypes,
    leavePolicies: leavePolicies ?? this.leavePolicies,
    leavePolicyRequestedBy:
        leavePolicyRequestedBy ?? this.leavePolicyRequestedBy,
    leavePolicyError: clearLeavePolicyError
        ? null
        : leavePolicyError ?? this.leavePolicyError,
    leaveAccrualResult: clearLeaveAccrualResult
        ? null
        : leaveAccrualResult ?? this.leaveAccrualResult,
    settlementPolicies: settlementPolicies ?? this.settlementPolicies,
    settlementPolicyRequestedBy:
        settlementPolicyRequestedBy ?? this.settlementPolicyRequestedBy,
    settlementPolicyError: clearSettlementPolicyError
        ? null
        : settlementPolicyError ?? this.settlementPolicyError,
  );
}

class HrSettingsCubit extends Cubit<HrSettingsState> {
  HrSettingsCubit({HrSettingsRepository? repository})
    : _repository = repository ?? SupabaseHrSettingsRepository(),
      super(const HrSettingsState());

  final HrSettingsRepository _repository;

  Future<bool> saveScheduleWorkHourPolicy({
    required String basis,
    required String sourceReference,
    required DateTime effectiveOn,
  }) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repository.saveScheduleWorkHourPolicy(
        basis: basis,
        sourceReference: sourceReference,
        effectiveOn: effectiveOn,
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

  Future<bool> saveArticle99EmployeeWorkHourPolicy({
    required String staffId,
    required int dailyWorkLimitMinutes,
    required String jobTitle,
    required String establishmentActivity,
    required String sourceReference,
    required DateTime effectiveFrom,
  }) async {
    emit(state.copyWith(saving: true, clearError: true));
    try {
      await _repository.saveArticle99EmployeeWorkHourPolicy(
        staffId: staffId,
        dailyWorkLimitMinutes: dailyWorkLimitMinutes,
        jobTitle: jobTitle,
        establishmentActivity: establishmentActivity,
        sourceReference: sourceReference,
        effectiveFrom: effectiveFrom,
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
      try {
        final history = await _repository.loadLeavePolicies();
        if (!isClosed) {
          emit(
            state.copyWith(
              leavePolicyTypes: history.leaveTypes,
              leavePolicies: history.policies,
              leavePolicyRequestedBy: history.requestedBy,
              clearLeavePolicyError: true,
            ),
          );
        }
      } catch (error) {
        if (!isClosed) {
          emit(state.copyWith(leavePolicyError: adminErrorMessage(error)));
        }
      }
      try {
        final history = await _repository.loadSettlementPolicies();
        if (!isClosed) {
          emit(
            state.copyWith(
              settlementPolicies: history.policies,
              settlementPolicyRequestedBy: history.requestedBy,
              clearSettlementPolicyError: true,
            ),
          );
        }
      } catch (error) {
        if (!isClosed) {
          emit(state.copyWith(settlementPolicyError: adminErrorMessage(error)));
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

  Future<bool> saveLeavePolicyDraft({
    required String leaveTypeId,
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required double annualEntitlementDays,
    required String accrualMethod,
    required double carryoverCapDays,
    required String dayCountBasis,
    required String sourceReference,
    String? note,
  }) => _runLeavePolicyAction(
    () => _repository.saveLeavePolicyDraft(
      leaveTypeId: leaveTypeId,
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      annualEntitlementDays: annualEntitlementDays,
      accrualMethod: accrualMethod,
      carryoverCapDays: carryoverCapDays,
      dayCountBasis: dayCountBasis,
      sourceReference: sourceReference,
      note: note,
    ),
  );

  Future<bool> approveLeavePolicy(String policyId) =>
      _runLeavePolicyAction(() => _repository.approveLeavePolicy(policyId));

  Future<bool> _runLeavePolicyAction(Future<void> Function() action) async {
    emit(
      state.copyWith(
        policySaving: true,
        clearLeavePolicyError: true,
        clearLeaveAccrualResult: true,
      ),
    );
    try {
      await action();
      final history = await _repository.loadLeavePolicies();
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            leavePolicyTypes: history.leaveTypes,
            leavePolicies: history.policies,
            leavePolicyRequestedBy: history.requestedBy,
            clearLeavePolicyError: true,
          ),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            leavePolicyError: adminErrorMessage(error),
          ),
        );
      }
      return false;
    }
  }

  Future<bool> applyLeaveAccrual({
    required String leaveTypeId,
    required int year,
  }) async {
    emit(
      state.copyWith(
        policySaving: true,
        clearLeavePolicyError: true,
        clearLeaveAccrualResult: true,
      ),
    );
    try {
      final result = await _repository.applyLeaveAccrual(
        leaveTypeId: leaveTypeId,
        year: year,
      );
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            leaveAccrualResult: result,
            clearLeavePolicyError: true,
          ),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            leavePolicyError: adminErrorMessage(error),
          ),
        );
      }
      return false;
    }
  }

  Future<bool> saveSettlementPolicyDraft({
    required DateTime effectiveFrom,
    DateTime? effectiveTo,
    required String currencyCode,
    required String ruleDescription,
    required String sourceReference,
  }) => _runSettlementPolicyAction(
    () => _repository.saveSettlementPolicyDraft(
      effectiveFrom: effectiveFrom,
      effectiveTo: effectiveTo,
      currencyCode: currencyCode,
      ruleDescription: ruleDescription,
      sourceReference: sourceReference,
    ),
  );

  Future<bool> approveSettlementPolicy(String policyId) =>
      _runSettlementPolicyAction(
        () => _repository.approveSettlementPolicy(policyId),
      );

  Future<bool> _runSettlementPolicyAction(
    Future<void> Function() action,
  ) async {
    if (state.policySaving) return false;
    emit(state.copyWith(policySaving: true, clearSettlementPolicyError: true));
    try {
      await action();
      final history = await _repository.loadSettlementPolicies();
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            settlementPolicies: history.policies,
            settlementPolicyRequestedBy: history.requestedBy,
            clearSettlementPolicyError: true,
          ),
        );
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            policySaving: false,
            settlementPolicyError: adminErrorMessage(error),
          ),
        );
      }
      return false;
    }
  }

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
