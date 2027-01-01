import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/hr/operations/hr_employee_operations_panel.dart';
import 'package:admin_app/features/hr/operations/hr_employee_operations_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _OperationsRepo implements HrEmployeeOperationsRepository {
  _OperationsRepo({this.fail = false});
  final bool fail;
  @override
  Future<Map<String, dynamic>> load(String staffId) async {
    if (fail) throw StateError('offline');
    return {
      'contracts': [
        {
          'id': 'c1',
          'contract_number': 'C-1',
          'contract_type': 'fixed_term',
          'starts_on': '2027-01-01',
          'ends_on': '2027-12-31',
          'status': 'draft',
        },
      ],
      'assets': [
        {
          'id': 'a1',
          'branch_id': 'b1',
          'asset_tag': 'LAP-1',
          'asset_name': 'Laptop',
          'asset_category': 'computer',
          'purchase_cost': 3000,
          'status': 'available',
        },
      ],
    };
  }

  @override
  Future<void> createContract(Map<String, dynamic> values) async {}
  @override
  Future<void> decideContract(String id, String decision, String note) async {}
  @override
  Future<void> saveAsset(Map<String, dynamic> values) async {}
  @override
  Future<void> assignAsset(Map<String, dynamic> values) async {}
  @override
  Future<void> returnAsset(
    String assignmentId,
    DateTime date,
    String note,
  ) async {}
}

void main() {
  testWidgets(
    'read-only operations user sees contract and asset data without actions',
    (tester) async {
      AppLocale.instance.debugSet(AppLanguage.english);
      addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HrEmployeeOperationsPanel(
              staffId: 's1',
              branches: const [],
              canManage: false,
              canApproveContracts: false,
              repository: _OperationsRepo(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('C-1 · fixed_term'), findsOneWidget);
      expect(find.text('LAP-1 · Laptop'), findsOneWidget);
      expect(find.text('New contract'), findsNothing);
      expect(find.text('Register asset'), findsNothing);
      expect(find.text('Approve'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('contract approval remains separate from operations management', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeOperationsPanel(
            staffId: 's1',
            branches: const [],
            canManage: false,
            canApproveContracts: true,
            repository: _OperationsRepo(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Approve'), findsOneWidget);
    expect(find.text('New contract'), findsNothing);
    expect(find.text('Register asset'), findsNothing);
  });

  testWidgets('operations read error offers retry', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeOperationsPanel(
            staffId: 's1',
            branches: const [],
            canManage: false,
            canApproveContracts: false,
            repository: _OperationsRepo(fail: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load contracts and assets'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
}
