import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';

import '../data/supabase_hr_schedule_repository.dart';
import '../domain/hr_schedule.dart';
import '../domain/hr_schedule_repository.dart';

enum HrSchedulesStatus { initial, loading, ready, failure }

class HrSchedulesState {
  const HrSchedulesState({
    this.status = HrSchedulesStatus.initial,
    this.schedules = const [],
    this.branches = const [],
    this.employees = const [],
    this.templates = const [],
    this.weeklyRestViolations = const [],
    this.weeklyRestSubstitutions = const [],
    this.article105Approvals = const [],
    this.article106Evidence = const [],
    this.staffAlerts = const [],
    this.actualBreakViolations = const [],
    this.actualWorkHoursAudit = const HrActualWorkHoursAudit(),
    this.error,
    this.branchId,
  });
  final HrSchedulesStatus status;
  final List<HrSchedule> schedules;
  final List<HrScheduleBranch> branches;
  final List<HrScheduleEmployee> employees;
  final List<HrShiftTemplate> templates;
  final List<HrWeeklyRestViolation> weeklyRestViolations;
  final List<HrWeeklyRestSubstitutionNotice> weeklyRestSubstitutions;
  final List<HrWeeklyRestAccumulationApproval> article105Approvals;
  final List<HrArticle106Evidence> article106Evidence;
  final List<HrStaffAlert> staffAlerts;
  final List<HrActualBreakViolation> actualBreakViolations;
  final HrActualWorkHoursAudit actualWorkHoursAudit;
  final String? error;
  final String? branchId;

  HrSchedulesState copyWith({
    HrSchedulesStatus? status,
    List<HrSchedule>? schedules,
    List<HrScheduleBranch>? branches,
    List<HrScheduleEmployee>? employees,
    List<HrShiftTemplate>? templates,
    List<HrWeeklyRestViolation>? weeklyRestViolations,
    List<HrWeeklyRestSubstitutionNotice>? weeklyRestSubstitutions,
    List<HrWeeklyRestAccumulationApproval>? article105Approvals,
    List<HrArticle106Evidence>? article106Evidence,
    List<HrStaffAlert>? staffAlerts,
    List<HrActualBreakViolation>? actualBreakViolations,
    HrActualWorkHoursAudit? actualWorkHoursAudit,
    String? error,
    bool clearError = false,
    String? branchId,
    bool clearBranch = false,
  }) => HrSchedulesState(
    status: status ?? this.status,
    schedules: schedules ?? this.schedules,
    branches: branches ?? this.branches,
    employees: employees ?? this.employees,
    templates: templates ?? this.templates,
    weeklyRestViolations: weeklyRestViolations ?? this.weeklyRestViolations,
    weeklyRestSubstitutions:
        weeklyRestSubstitutions ?? this.weeklyRestSubstitutions,
    article105Approvals: article105Approvals ?? this.article105Approvals,
    article106Evidence: article106Evidence ?? this.article106Evidence,
    staffAlerts: staffAlerts ?? this.staffAlerts,
    actualBreakViolations: actualBreakViolations ?? this.actualBreakViolations,
    actualWorkHoursAudit: actualWorkHoursAudit ?? this.actualWorkHoursAudit,
    error: clearError ? null : error ?? this.error,
    branchId: clearBranch ? null : branchId ?? this.branchId,
  );
}

class HrSchedulesCubit extends Cubit<HrSchedulesState> {
  HrSchedulesCubit({HrScheduleRepository? repository})
    : _repository = repository ?? SupabaseHrScheduleRepository(),
      super(const HrSchedulesState()) {
    if (_repository is SupabaseHrScheduleRepository) {
      _alertsFeed = PostgresChangesFeed(
        tables: const [RealtimeTable('public', 'hr_staff_alerts')],
        channelPrefix: 'hr-staff-alerts',
        client: _repository.client,
      )..start(() => unawaited(_reloadStaffAlerts()));
    }
  }
  final HrScheduleRepository _repository;
  PostgresChangesFeed? _alertsFeed;
  int _loadToken = 0;

  Future<void> _reloadStaffAlerts() async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository || isClosed) return;
    try {
      final alerts = await (repository as HrWeeklyRestAuditRepository)
          .loadStaffAlerts();
      if (!isClosed) emit(state.copyWith(staffAlerts: alerts));
    } catch (_) {
      // Keep the last inbox snapshot; the feed retries and refreshes after reconnect.
    }
  }

  @override
  Future<void> close() async {
    await _alertsFeed?.dispose();
    await super.close();
  }

  Future<void> load({
    required DateTime from,
    required DateTime to,
    required bool canReadEmployees,
    bool canManage = false,
    String? branchId,
  }) async {
    final token = ++_loadToken;
    emit(state.copyWith(status: HrSchedulesStatus.loading, clearError: true));
    try {
      final reference = await _repository.loadReference(
        canReadEmployees: canReadEmployees,
      );
      final schedules = await _repository.loadSchedules(
        from: from,
        to: to,
        branchId: branchId,
      );
      final templateRepository = _repository;
      final templates = templateRepository is HrShiftTemplateRepository
          ? await (templateRepository as HrShiftTemplateRepository)
                .loadShiftTemplates()
          : state.templates;
      final auditRepository = _repository;
      final restViolations = auditRepository is HrWeeklyRestAuditRepository
          ? await (auditRepository as HrWeeklyRestAuditRepository)
                .loadWeeklyRestViolations(
                  from: from,
                  to: to,
                  branchId: branchId,
                )
          : const <HrWeeklyRestViolation>[];
      final alerts = auditRepository is HrWeeklyRestAuditRepository
          ? await (auditRepository as HrWeeklyRestAuditRepository)
                .loadStaffAlerts()
          : const <HrStaffAlert>[];
      final breakViolations = auditRepository is HrWeeklyRestAuditRepository
          ? await (auditRepository as HrWeeklyRestAuditRepository)
                .loadActualBreakViolations(
                  from: from,
                  to: to,
                  branchId: branchId,
                )
          : const <HrActualBreakViolation>[];
      final actualWorkHoursAudit =
          auditRepository is HrWeeklyRestAuditRepository
          ? await (auditRepository as HrWeeklyRestAuditRepository)
                .loadActualWorkHoursAudit(
                  from: from,
                  to: to,
                  branchId: branchId,
                )
          : const HrActualWorkHoursAudit();
      final restSubstitutions =
          canManage &&
              canReadEmployees &&
              auditRepository is HrWeeklyRestAuditRepository
          ? await (auditRepository as HrWeeklyRestAuditRepository)
                .loadWeeklyRestSubstitutions(
                  from: from,
                  to: to,
                  branchId: branchId,
                )
          : const <HrWeeklyRestSubstitutionNotice>[];
      final article105 =
          canManage &&
              canReadEmployees &&
              auditRepository is HrArticle105Repository
          ? await (auditRepository as HrArticle105Repository)
                .loadArticle105Approvals(from: from, to: to, branchId: branchId)
          : const <HrWeeklyRestAccumulationApproval>[];
      final article106 =
          canManage &&
              canReadEmployees &&
              auditRepository is HrArticle106Repository
          ? await (auditRepository as HrArticle106Repository)
                .loadArticle106Evidence(from: from, to: to, branchId: branchId)
          : const <HrArticle106Evidence>[];
      if (isClosed || token != _loadToken) return;
      emit(
        state.copyWith(
          status: HrSchedulesStatus.ready,
          branches: reference.$1,
          employees: reference.$2,
          templates: templates,
          weeklyRestViolations: restViolations,
          staffAlerts: alerts,
          actualBreakViolations: breakViolations,
          actualWorkHoursAudit: actualWorkHoursAudit,
          weeklyRestSubstitutions: restSubstitutions,
          article105Approvals: article105,
          article106Evidence: article106,
          schedules: schedules,
          branchId: branchId,
          clearBranch: branchId == null,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || token != _loadToken) return;
      emit(
        state.copyWith(
          status: HrSchedulesStatus.failure,
          error: adminErrorMessage(error),
        ),
      );
    }
  }

  Future<void> markStaffAlertRead(String alertId) async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository) return;
    final changed = await (repository as HrWeeklyRestAuditRepository)
        .markStaffAlertRead(alertId);
    if (isClosed || !changed) return;
    emit(
      state.copyWith(
        staffAlerts: state.staffAlerts
            .where((alert) => alert.id != alertId)
            .toList(growable: false),
      ),
    );
  }

  Future<void> reviewWeeklyRest({
    required String staffId,
    required DateTime weekStart,
    required String note,
  }) async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository) {
      throw StateError('Weekly rest review is unavailable');
    }
    final result = await (repository as HrWeeklyRestAuditRepository)
        .reviewWeeklyRest(staffId: staffId, weekStart: weekStart, note: note);
    if (isClosed) return;
    emit(
      state.copyWith(
        weeklyRestViolations: state.weeklyRestViolations
            .map(
              (violation) =>
                  violation.staffId == staffId &&
                      violation.weekStart == weekStart
                  ? violation.withReview(result)
                  : violation,
            )
            .toList(growable: false),
      ),
    );
  }

  Future<void> recordWeeklyRestSubstitution({
    required String staffId,
    required String branchId,
    required int alternativeWeekday,
    required DateTime effectiveFrom,
    DateTime? effectiveUntil,
    required DateTime notifiedOn,
    required String noticeReference,
    required String noticeDocumentId,
  }) async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository) {
      throw StateError('Weekly rest substitution is unavailable');
    }
    final notice = await (repository as HrWeeklyRestAuditRepository)
        .recordWeeklyRestSubstitution(
          staffId: staffId,
          branchId: branchId,
          alternativeWeekday: alternativeWeekday,
          effectiveFrom: effectiveFrom,
          effectiveUntil: effectiveUntil,
          notifiedOn: notifiedOn,
          noticeReference: noticeReference,
          noticeDocumentId: noticeDocumentId,
        );
    if (isClosed) return;
    emit(
      state.copyWith(
        weeklyRestSubstitutions: [...state.weeklyRestSubstitutions, notice],
      ),
    );
  }

  Future<void> issueOvertimeAssignment({
    required String staffId,
    required String branchId,
    required DateTime workDate,
    required double plannedHours,
    required String reason,
  }) async {
    final repository = _repository;
    if (repository is! HrOvertimeAssignmentRepository) {
      throw StateError('Overtime assignment is unavailable');
    }
    await (repository as HrOvertimeAssignmentRepository)
        .issueOvertimeAssignment(
          staffId: staffId,
          branchId: branchId,
          workDate: workDate,
          plannedHours: plannedHours,
          reason: reason,
        );
  }

  Future<void> endWeeklyRestSubstitution({
    required String noticeId,
    required DateTime effectiveUntil,
  }) async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository) {
      throw StateError('Weekly rest substitution is unavailable');
    }
    final endDate = await (repository as HrWeeklyRestAuditRepository)
        .endWeeklyRestSubstitution(
          noticeId: noticeId,
          effectiveUntil: effectiveUntil,
        );
    if (isClosed) return;
    emit(
      state.copyWith(
        weeklyRestSubstitutions: state.weeklyRestSubstitutions
            .map(
              (notice) =>
                  notice.id == noticeId ? notice.withEndDate(endDate) : notice,
            )
            .toList(growable: false),
      ),
    );
  }

  Future<List<HrWeeklyRestAccumulationDocument>> loadArticle105Documents(
    String staffId,
  ) async {
    final repository = _repository;
    if (repository is! HrArticle105Repository) return const [];
    return (repository as HrArticle105Repository).loadArticle105Documents(
      staffId,
    );
  }

  Future<List<HrArticle106Document>> loadArticle106Documents(
    String staffId,
  ) async {
    final repository = _repository;
    if (repository is! HrArticle106Repository) return const [];
    return (repository as HrArticle106Repository).loadArticle106Documents(
      staffId,
    );
  }

  Future<void> recordArticle106Evidence({
    required String staffId,
    required String branchId,
    required String caseType,
    required DateTime from,
    required DateTime until,
    required int days,
    required String documentId,
    required String reference,
    required String reason,
  }) async {
    final repository = _repository;
    if (repository is! HrArticle106Repository) {
      throw StateError('Article 106 evidence is unavailable');
    }
    final evidence = await (repository as HrArticle106Repository)
        .recordArticle106Evidence(
          staffId: staffId,
          branchId: branchId,
          caseType: caseType,
          from: from,
          until: until,
          days: days,
          documentId: documentId,
          reference: reference,
          reason: reason,
        );
    if (!isClosed) {
      emit(
        state.copyWith(
          article106Evidence: [...state.article106Evidence, evidence],
        ),
      );
    }
  }

  Future<void> recordArticle105Approval({
    required String staffId,
    required String branchId,
    required DateTime from,
    required DateTime until,
    required DateTime arrivalAtNearestCity,
    required DateTime returnedToNearestCity,
    required String locality,
    required String agreementDocumentId,
    required String ministryDocumentId,
    required String ministryReference,
    required int accumulatedWeeks,
  }) async {
    final repository = _repository;
    if (repository is! HrArticle105Repository) {
      throw StateError('Article 105 approval evidence is unavailable');
    }
    final approval = await (repository as HrArticle105Repository)
        .recordArticle105Approval(
          staffId: staffId,
          branchId: branchId,
          from: from,
          until: until,
          arrivalAtNearestCity: arrivalAtNearestCity,
          returnedToNearestCity: returnedToNearestCity,
          locality: locality,
          agreementDocumentId: agreementDocumentId,
          ministryDocumentId: ministryDocumentId,
          ministryReference: ministryReference,
          accumulatedWeeks: accumulatedWeeks,
        );
    if (!isClosed) {
      emit(
        state.copyWith(
          article105Approvals: [...state.article105Approvals, approval],
        ),
      );
    }
  }

  Future<List<HrWeeklyRestNoticeDocument>> loadWeeklyRestNoticeDocuments(
    String staffId,
  ) async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository) return const [];
    return (repository as HrWeeklyRestAuditRepository)
        .loadWeeklyRestNoticeDocuments(staffId);
  }

  Future<void> loadWeeklyRestSubstitutions({
    required DateTime from,
    required DateTime to,
    String? branchId,
  }) async {
    final repository = _repository;
    if (repository is! HrWeeklyRestAuditRepository) return;
    final notices = await (repository as HrWeeklyRestAuditRepository)
        .loadWeeklyRestSubstitutions(from: from, to: to, branchId: branchId);
    if (notices.isEmpty && state.weeklyRestSubstitutions.isEmpty) return;
    if (!isClosed) emit(state.copyWith(weeklyRestSubstitutions: notices));
  }

  Future<void> save({
    required String staffId,
    required String branchId,
    required DateTime start,
    required DateTime end,
    required int breakMinutes,
    required String status,
    required String note,
    bool applyRamadanLimit = false,
    String ramadanWorkHourStandard = 'daily',
    String? id,
    required DateTime from,
    required DateTime to,
    required bool canReadEmployees,
  }) async {
    try {
      await _repository.saveSchedule(
        staffId: staffId,
        branchId: branchId,
        start: start,
        end: end,
        breakMinutes: breakMinutes,
        status: status,
        note: note,
        applyRamadanLimit: applyRamadanLimit,
        ramadanWorkHourStandard: ramadanWorkHourStandard,
        id: id,
      );
      await load(
        from: from,
        to: to,
        canReadEmployees: canReadEmployees,
        branchId: branchId,
      );
    } catch (error) {
      emit(
        state.copyWith(
          error: adminErrorMessage(
            error,
            reasons: {
              'published schedules must leave a full weekly rest day':
                  S.hrScheduleWeeklyRestRequired,
              'published schedules must leave at least 24 consecutive hours of weekly rest':
                  S.hrScheduleWeeklyRestRequired,
            },
          ),
        ),
      );
    }
  }

  Future<void> setStatus({
    required String id,
    required String status,
    required DateTime from,
    required DateTime to,
    required bool canReadEmployees,
  }) async {
    try {
      await _repository.setStatus(id, status);
      await load(
        from: from,
        to: to,
        canReadEmployees: canReadEmployees,
        branchId: state.branchId,
      );
    } catch (error) {
      emit(
        state.copyWith(
          error: adminErrorMessage(
            error,
            reasons: {
              'published schedules must leave a full weekly rest day':
                  S.hrScheduleWeeklyRestRequired,
              'published schedules must leave at least 24 consecutive hours of weekly rest':
                  S.hrScheduleWeeklyRestRequired,
            },
          ),
        ),
      );
    }
  }

  Future<int?> assignShiftTemplate({
    required String templateId,
    required List<String> staffIds,
    required String branchId,
    required DateTime from,
    required DateTime to,
    required String status,
    required String note,
    bool applyRamadanLimit = false,
    String ramadanWorkHourStandard = 'daily',
    required bool canReadEmployees,
  }) async {
    try {
      final repository = _repository;
      if (repository is! HrRecurringScheduleRepository) {
        throw StateError('Recurring schedule creation is not configured');
      }
      final recurringRepository = repository as HrRecurringScheduleRepository;
      final createdCount = await recurringRepository.assignShiftTemplate(
        templateId: templateId,
        staffIds: staffIds,
        branchId: branchId,
        from: from,
        to: to,
        status: status,
        note: note,
        applyRamadanLimit: applyRamadanLimit,
        ramadanWorkHourStandard: ramadanWorkHourStandard,
      );
      await load(
        from: from,
        to: to,
        canReadEmployees: canReadEmployees,
        branchId: branchId,
      );
      return createdCount;
    } catch (error) {
      final message = adminErrorMessage(
        error,
        reasons: {
          'published schedules must leave a full weekly rest day':
              S.hrScheduleWeeklyRestRequired,
          'published schedules must leave at least 24 consecutive hours of weekly rest':
              S.hrScheduleWeeklyRestRequired,
        },
      );
      await load(
        from: from,
        to: to,
        canReadEmployees: canReadEmployees,
        branchId: branchId,
      );
      emit(state.copyWith(error: message));
      return null;
    }
  }

  Future<bool> saveShiftTemplate({
    String? id,
    required String name,
    required String branchId,
    required List<int> weekdays,
    required DateTime startTime,
    required DateTime endTime,
    required int breakMinutes,
  }) async {
    final repository = _repository;
    if (repository is! HrShiftTemplateRepository) {
      emit(state.copyWith(error: 'Schedule templates are not configured'));
      return false;
    }
    try {
      final templateRepository = repository as HrShiftTemplateRepository;
      await templateRepository.saveShiftTemplate(
        id: id,
        name: name,
        branchId: branchId,
        weekdays: weekdays,
        startTime: startTime,
        endTime: endTime,
        breakMinutes: breakMinutes,
      );
      final templates = await templateRepository.loadShiftTemplates();
      emit(state.copyWith(templates: templates, clearError: true));
      return true;
    } catch (error) {
      emit(state.copyWith(error: adminErrorMessage(error)));
      return false;
    }
  }

  Future<bool> archiveShiftTemplate(String id) async {
    final repository = _repository;
    if (repository is! HrShiftTemplateRepository) return false;
    try {
      final templateRepository = repository as HrShiftTemplateRepository;
      await templateRepository.archiveShiftTemplate(id);
      final templates = await templateRepository.loadShiftTemplates();
      emit(state.copyWith(templates: templates, clearError: true));
      return true;
    } catch (error) {
      emit(state.copyWith(error: adminErrorMessage(error)));
      return false;
    }
  }
}
