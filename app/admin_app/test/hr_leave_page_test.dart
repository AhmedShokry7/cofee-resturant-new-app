import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/hr/leave/domain/models/hr_leave_models.dart';
import 'package:admin_app/features/hr/leave/domain/repositories/hr_leave_repository.dart';
import 'package:admin_app/features/hr/leave/presentation/hr_leave_strings.dart';
import 'package:admin_app/features/hr/leave/presentation/manager/hr_leave_cubit.dart';
import 'package:admin_app/features/hr/leave/presentation/pages/hr_leave_page.dart';

import 'hr_compact_layout_support.dart';

class _LeaveRepository implements HrLeaveRepository {
  _LeaveRepository({
    this.types = const [
      HrLeaveType(
        id: 'type-1',
        code: 'annual',
        nameAr: 'سنوية',
        nameEn: 'Annual',
        tracksBalance: true,
      ),
    ],
  });

  final List<HrLeaveType> types;
  int approveCalls = 0;
  int rejectCalls = 0;
  HrLeaveType? addedType;
  HrLeaveRequest request = HrLeaveRequest(
    id: 'leave-1',
    staffId: 'staff-1',
    staffName: 'Sara Noor',
    leaveTypeId: 'type-1',
    typeNameAr: 'سنوية',
    typeNameEn: 'Annual',
    startsOn: DateTime(2026, 12, 1),
    endsOn: DateTime(2026, 12, 3),
    days: 3,
    status: 'pending',
    reason: 'Family trip',
    tracksBalance: true,
    publishedScheduleConflict: true,
    balance: const {
      'year': 2026,
      'entitled_days': 21,
      'used_days': 2,
      'remaining_days': 19,
    },
  );

  @override
  Future<List<HrLeaveType>> loadTypes() async => types;

  @override
  Future<List<HrLeaveRequest>> loadRequests({String? status}) async =>
      status == null || request.status == status ? [request] : [];

  @override
  Future<void> reviewRequest({
    required String requestId,
    required bool approve,
    String? note,
  }) async {
    if (approve) {
      approveCalls++;
    } else {
      rejectCalls++;
    }
    request = HrLeaveRequest(
      id: request.id,
      staffId: request.staffId,
      staffName: request.staffName,
      leaveTypeId: request.leaveTypeId,
      typeNameAr: request.typeNameAr,
      typeNameEn: request.typeNameEn,
      startsOn: request.startsOn,
      endsOn: request.endsOn,
      days: request.days,
      status: approve ? 'approved' : 'rejected',
      reason: request.reason,
      reviewNote: note,
      tracksBalance: request.tracksBalance,
      balance: request.balance,
      publishedScheduleConflict: request.publishedScheduleConflict,
    );
  }

  @override
  Future<void> setBalance({
    required String staffId,
    required String leaveTypeId,
    required int year,
    required double entitledDays,
  }) async {}

  @override
  Future<void> saveType(HrLeaveType type, {bool create = false}) async {
    addedType = type;
  }
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('reviewer can approve a pending leave request', (tester) async {
    final repository = _LeaveRepository();
    final cubit = HrLeaveCubit(repository: repository);
    await cubit.load();

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: HrLeavePage(
              canReview: true,
              canManageTypes: true,
              cubit: cubit,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sara Noor'), findsOneWidget);
    expect(find.text(HrLeaveStrings.approve), findsOneWidget);
    expect(find.text(HrLeaveStrings.balance), findsOneWidget);
    expect(find.text(HrLeaveStrings.leaveTypes), findsOneWidget);
    expect(find.text(HrLeaveStrings.scheduleConflict), findsOneWidget);

    await tester.tap(find.text(HrLeaveStrings.approve));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, HrLeaveStrings.save));
    await tester.pumpAndSettle();

    expect(repository.approveCalls, 1);
    expect(repository.rejectCalls, 0);
    await cubit.close();
  });

  testWidgets(
    'review actions and type controls are hidden without permission',
    (tester) async {
      final cubit = HrLeaveCubit(repository: _LeaveRepository());
      await cubit.load();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HrLeavePage(
              canReview: false,
              canManageTypes: false,
              cubit: cubit,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(HrLeaveStrings.approve), findsNothing);
      expect(find.text(HrLeaveStrings.reject), findsNothing);
      expect(find.text(HrLeaveStrings.balance), findsNothing);
      expect(find.text(HrLeaveStrings.leaveTypes), findsNothing);
      await cubit.close();
    },
  );

  testWidgets('an empty leave type list has its own helpful message', (
    tester,
  ) async {
    final cubit = HrLeaveCubit(repository: _LeaveRepository(types: const []));
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrLeavePage(
            canReview: false,
            canManageTypes: true,
            cubit: cubit,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(HrLeaveStrings.leaveTypes));
    await tester.pumpAndSettle();

    expect(find.text(HrLeaveStrings.noTypes), findsOneWidget);
    expect(find.text(HrLeaveStrings.noRequests), findsNothing);
    await cubit.close();
  });

  test('leave status label supports Arabic and English', () {
    expect(
      HrLeaveType.fromJson({
        'id': 'annual',
        'code': 'annual',
        'name_ar': 'سنوية',
        'name_en': 'Annual',
        'tracks_balance': true,
      }).label(false),
      'Annual',
    );
    AppLocale.instance.debugSet(AppLanguage.arabic);
    expect(HrLeaveStrings.title, 'إدارة الإجازات');
  });

  testWidgets('leave page fits compact RTL with enlarged text', (tester) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrLeaveCubit(repository: _LeaveRepository());
    await cubit.load();
    await tester.pumpWidget(
      ToastificationWrapper(
        child: hrCompactRtlTestApp(
          HrLeavePage(canReview: true, canManageTypes: true, cubit: cubit),
          textScaler: const TextScaler.linear(2),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(HrLeaveStrings.title), findsOneWidget);
    await cubit.close();
  });

  testWidgets('leave page meets contrast and touch target guidelines', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    final semantics = tester.ensureSemantics();
    try {
      AppLocale.instance.debugSet(AppLanguage.arabic);
      final cubit = HrLeaveCubit(repository: _LeaveRepository());
      addTearDown(cubit.close);
      await cubit.load();
      await tester.pumpWidget(
        ToastificationWrapper(
          child: hrCompactRtlTestApp(
            HrLeavePage(canReview: true, canManageTypes: true, cubit: cubit),
            textScaler: const TextScaler.linear(2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      semantics.dispose();
      AppLocale.instance.debugSet(AppLanguage.english);
    }
  });
}
