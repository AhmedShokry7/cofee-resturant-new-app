import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/design/data/repositories/design_repository.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_cubit.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/category_circle_item.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class _DesignRepository implements DesignRepository {
  _DesignRepository(this.design);

  final PublishedDesign design;

  @override
  Future<PublishedDesign?> published({bool forceRefresh = false}) async =>
      design;

  @override
  Future<PublishedDesign?> lastKnown() async => design;
}

void main() {
  testWidgets('Modern preset renders square coffee-category tiles', (
    tester,
  ) async {
    final cubit = DesignCubit(
      repository: _DesignRepository(
        const PublishedDesign(
          theme: PublishedTheme(preset: DesignPreset.modern),
        ),
      ),
    );
    await cubit.initialLoad;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: CategoryCircleItem(
              category: CategoryModel(
                id: 'coffee',
                label: 'Coffee',
                icon: Icons.coffee,
              ),
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final imageTile = tester.widget<Container>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.rectangle,
      ),
    );
    final decoration = imageTile.decoration! as BoxDecoration;
    expect(decoration.borderRadius, BorderRadius.circular(AppRadius.r20));
    await tester.pumpWidget(const SizedBox.shrink());
    await cubit.close();
  });
}
