import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/branch/presentation/views/widgets/branch_selector.dart';

const _branch = Branch(
  id: 'branch-a',
  code: 'A',
  nameAr: 'أبو سبيلة',
  nameEn: 'Abo Sbela',
);

class _RecoveringBranches implements BranchRepository {
  int calls = 0;
  @override
  Future<List<Branch>> activeBranches() async {
    if (++calls == 1) throw StateError('transient branch outage');
    return const [_branch];
  }
}

void main() {
  for (final language in AppLanguage.values) {
    testWidgets(
      'branch selector recovers an unavailable list: ${language.code}',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'selected_branch_v1': _branch.id,
        });
        final previous = AppLocale.instance.language;
        AppLocale.instance.debugSet(language);
        addTearDown(() => AppLocale.instance.debugSet(previous));
        final repository = _RecoveringBranches();
        final cubit = BranchCubit(repository: repository);
        addTearDown(cubit.close);
        await cubit.stream.firstWhere((s) => !s.isLoading);
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: language.isArabic
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: BlocProvider.value(
                value: cubit,
                child: const Scaffold(body: BranchSelector()),
              ),
            ),
          ),
        );
        expect(find.text(S.retry), findsOneWidget);
        await tester.tap(find.text(S.retry));
        await tester.pumpAndSettle();
        expect(repository.calls, 2);
        expect(cubit.state.selected?.id, _branch.id);
        expect(cubit.state.error, isNull);
        expect(find.text(_branch.name), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
