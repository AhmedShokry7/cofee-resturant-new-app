import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/models/dining_table.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/pos/domain/repositories/pos_repository.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_cubit.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_table_dialog.dart';

import 'golden_harness.dart';

const _tables = <DiningTable>[
  DiningTable(
    id: 'table-1',
    branchId: 'branch-1',
    name: 'طاولة 1',
    capacity: 4,
  ),
];

class _TableRepository implements PosRepository {
  int loadCount = 0;

  @override
  Future<List<DiningTable>> loadTables(String branchId) async {
    loadCount += 1;
    return _tables;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SeededPosCubit extends PosCubit {
  _SeededPosCubit(_TableRepository repository) : super(repository: repository) {
    emit(
      const PosState(
        status: PosStatus.ready,
        branchId: 'branch-1',
        tables: _tables,
      ),
    );
  }
}

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('table search has breathing room and refresh says what it does', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _TableRepository();
    final cubit = _SeededPosCubit(repository);
    addTearDown(cubit.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.light(),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showPosTableDialog(context, cubit: cubit),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    final subtitle = tester.getRect(find.text(S.posTablePickerSubtitle));
    final search = tester.getRect(find.byKey(const Key('pos-table-search')));
    expect(search.top - subtitle.bottom, greaterThanOrEqualTo(8));
    expect(find.text(S.posRefreshTables), findsOneWidget);
    await expectLater(
      find.byKey(const Key('pos-table-dialog')),
      matchesGoldenFile('goldens/pos_redesign/table_picker_900x800_rtl.png'),
    );

    await tester.tap(find.text(S.posRefreshTables));
    await tester.pumpAndSettle();
    expect(repository.loadCount, 1);
  });
}
