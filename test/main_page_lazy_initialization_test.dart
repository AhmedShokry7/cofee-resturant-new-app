import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/features/categories/presentation/manager/categories/categories_cubit.dart';
import 'package:new_coffee/features/main/presentation/manager/main/main_cubit.dart';
import 'package:new_coffee/features/main/presentation/views/main_page.dart';

class _Categories extends Cubit<CategoriesState> implements CategoriesCubit {
  _Categories() : super(const CategoriesState());
  int loads = 0;
  @override
  Future<void> load() async {
    loads++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('shell callbacks resolve only the feature being refreshed', (
    tester,
  ) async {
    var creations = 0;
    late MainCubit shell;
    late _Categories categories;
    await tester.pumpWidget(
      BlocProvider<CategoriesCubit>(
        create: (_) {
          creations++;
          return categories = _Categories();
        },
        child: Builder(
          builder: (context) {
            // Exercise the real shell provider separately from its pages, whose
            // own legitimate subscriptions should not obscure callback eagerness.
            final provider = const MainPage(
              initialTab: 0,
            ).build(context) as BlocProvider<MainCubit>;
            return provider.buildWithChild(
              context,
              Builder(
                builder: (context) {
                  shell = context.read<MainCubit>();
                  return const SizedBox.shrink();
                },
              ),
            );
          },
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(creations, 0);
    shell.changeTab(MainTab.categories.index);
    await tester.pump();
    expect(creations, 1);
    expect(categories.loads, 1);
    expect(shell.state.index, MainTab.categories.index);
    expect(shell.state.isBuilt(MainTab.categories.index), isTrue);
    shell.refreshVisibleTab();
    await tester.pump();
    expect(creations, 1);
    expect(categories.loads, 2);
  });
}
