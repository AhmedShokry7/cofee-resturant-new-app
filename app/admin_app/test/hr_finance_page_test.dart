import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/hr/finance/domain/models/hr_finance_models.dart';
import 'package:admin_app/features/hr/finance/domain/repositories/hr_finance_repository.dart';
import 'package:admin_app/features/hr/finance/presentation/hr_finance_strings.dart';
import 'package:admin_app/features/hr/finance/presentation/manager/hr_finance_cubit.dart';
import 'package:admin_app/features/hr/finance/presentation/pages/hr_finance_page.dart';
import 'hr_compact_layout_support.dart';

class _FinanceRepository implements HrFinanceRepository {
  int advanceApprovals = 0;
  int adjustmentReviews = 0;

  @override
  Future<List<HrAdvance>> loadAdvances() async => const [
    HrAdvance(
      id: 'adv-1',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      amount: 1000,
      installmentAmount: 250,
      settledAmount: 0,
      outstanding: 1000,
      currency: 'SAR',
      status: 'pending',
      reason: 'Emergency',
    ),
  ];

  @override
  Future<List<HrAdjustment>> loadAdjustments() async => const [
    HrAdjustment(
      id: 'adj-1',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      kind: 'bonus',
      amount: 300,
      effectiveDate: '2026-11-01',
      reason: 'Performance',
      status: 'pending',
      sourceType: 'manual',
      claimed: false,
    ),
    HrAdjustment(
      id: 'adj-2',
      staffId: 'staff-1',
      staffName: 'Layla Ahmed',
      kind: 'allowance',
      amount: 100,
      effectiveDate: '2026-10-01',
      reason: 'Already snapshotted',
      status: 'approved',
      sourceType: 'manual',
      claimed: true,
    ),
  ];

  @override
  Future<List<HrDiscrepancy>> loadDiscrepancies() async => const [];
  @override
  Future<List<HrFinanceEmployee>> loadEmployees() async => const [
    HrFinanceEmployee(
      id: 'staff-1',
      name: 'Layla Ahmed',
      branchIds: ['branch-1'],
    ),
  ];
  @override
  Future<bool> loadCashierDeductionEnabled() async => false;

  @override
  Future<void> reviewAdvance(
    String id,
    bool approve,
    double? installment,
    String? note,
  ) async {
    if (approve) advanceApprovals++;
  }

  @override
  Future<void> disburseAdvance(String id, String? note) async {}
  @override
  Future<void> cancelAdvance(String id, String? note) async {}
  @override
  Future<void> createAdjustment(
    String staffId,
    String kind,
    double amount,
    String reason,
    String? date,
  ) async {}
  @override
  Future<void> reviewAdjustment(String id, bool approve, String? note) async {
    adjustmentReviews++;
  }

  @override
  Future<void> reverseAdjustment(String id, String reason) async {}
  @override
  Future<void> reviewDiscrepancy({
    required String id,
    required String action,
    String? note,
    String? evidence,
    String? attributedStaffId,
    double? deductionAmount,
  }) async {}
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('finance reviewer can review a pending advance', (tester) async {
    final repository = _FinanceRepository();
    final cubit = HrFinanceCubit(repository: repository);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HrFinancePage(canManage: true, cubit: cubit)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Layla Ahmed'), findsWidgets);
    final approveButton = find.text(HrFinanceStrings.approve).first;
    await tester.ensureVisible(approveButton);
    await tester.pumpAndSettle();
    await tester.tap(approveButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, HrFinanceStrings.save));
    await tester.pumpAndSettle();

    expect(repository.advanceApprovals, 1);
    await cubit.close();
  });

  testWidgets(
    'finance actions are hidden without permission and claimed adjustments cannot reverse',
    (tester) async {
      final cubit = HrFinanceCubit(repository: _FinanceRepository());
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HrFinancePage(canManage: false, cubit: cubit)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(HrFinanceStrings.approve), findsNothing);
      expect(find.text(HrFinanceStrings.reverse), findsNothing);
      await tester.tap(find.widgetWithText(Tab, HrFinanceStrings.adjustments));
      await tester.pumpAndSettle();
      expect(find.text(HrFinanceStrings.reverse), findsNothing);
      await cubit.close();
    },
  );

  testWidgets(
    'the filter lives in the page header and follows the active tab',
    (tester) async {
      final cubit = HrFinanceCubit(repository: _FinanceRepository());
      await cubit.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: HrFinancePage(canManage: true, cubit: cubit)),
        ),
      );
      await tester.pumpAndSettle();

      // زر التصفية في الترويسة بجانب العنوان، لا معلّقًا داخل المحتوى.
      final filterButton = find.text(S.filterAction);
      expect(filterButton, findsOneWidget);
      final filterTop = tester.getTopLeft(filterButton).dy;
      expect(
        filterTop,
        lessThan(tester.getTopLeft(find.byType(TabBar)).dy),
        reason: 'the filter button lives in the header, above the tabs',
      );

      // تبويب التسويات يغيّر خيارات الزر معه: خيار من قائمة التسويات فقط.
      await tester.tap(find.widgetWithText(Tab, HrFinanceStrings.adjustments));
      await tester.pumpAndSettle();
      await tester.tap(filterButton);
      await tester.pumpAndSettle();
      expect(
        find.text(HrFinanceStrings.statusName('reversed')),
        findsOneWidget,
      );
      await tester.tap(find.text(HrFinanceStrings.statusName('approved')).last);
      await tester.pumpAndSettle();

      // التصفية فعّالة: التسوية المعلّقة خرجت من القائمة والمعتمدة بقت.
      expect(find.text(HrFinanceStrings.statusName('pending')), findsNothing);
      expect(find.text(HrFinanceStrings.statusName('approved')), findsWidgets);
      await cubit.close();
    },
  );

  testWidgets('finance page fits compact RTL with enlarged text', (
    tester,
  ) async {
    useHrCompactViewport(tester);
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final cubit = HrFinanceCubit(repository: _FinanceRepository());
    await cubit.load();
    await tester.pumpWidget(
      hrCompactRtlTestApp(HrFinancePage(canManage: true, cubit: cubit)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(HrFinanceStrings.title), findsOneWidget);
    await cubit.close();
  });
}
