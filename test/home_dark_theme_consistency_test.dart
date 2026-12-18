import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/theme_mode_cubit.dart';
import 'package:new_coffee/features/categories/data/model/category_model.dart';
import 'package:new_coffee/features/design/data/design_applier.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:new_coffee/features/home/presentation/views/widgets/category_circle_item.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_bottom_bar.dart';
import 'package:new_coffee/features/main/presentation/views/widgets/main_tabs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    ThemeModeCubit.applyRoles(isDark: false);
    applyPublishedTheme(PublishedTheme.none);
  });

  testWidgets(
    'home category text and bottom bar stay dark after design refresh',
    (tester) async {
      final design = PublishedTheme.fromJson(<String, Object?>{
        'preset': 'modern',
      });
      applyPublishedTheme(design);
      ThemeModeCubit.applyRoles(isDark: true);
      applyPublishedTheme(design);

      final tabs = <MainTabView>[
        (label: 'Home', icon: const Icon(Icons.home), page: const SizedBox()),
        (
          label: 'Cart',
          icon: const Icon(Icons.shopping_cart),
          page: const SizedBox(),
        ),
      ];
      Widget homeSurface(ThemeMode mode) => MaterialApp(
        themeMode: mode,
        theme: ThemeClass.light(),
        darkTheme: ThemeClass.dark(),
        home: Scaffold(
          body: CategoryCircleItem(
            category: const CategoryModel(label: 'Coffee', icon: Icons.coffee),
            onTap: () {},
          ),
          bottomNavigationBar: MainBottomBar(
            tabs: tabs,
            currentIndex: 0,
            onTap: (_) {},
          ),
        ),
      );
      await tester.pumpWidget(homeSurface(ThemeMode.dark));

      expect(
        tester.widget<Text>(find.text('Coffee')).style?.color,
        AppColor.darkText,
      );
      expect(
        tester
            .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
            .backgroundColor,
        AppColor.darkCard,
      );

      ThemeModeCubit.applyRoles(isDark: false);
      await tester.pumpWidget(homeSurface(ThemeMode.light));
      expect(
        tester.widget<Text>(find.text('Coffee')).style?.color,
        AppColor.modernTextPrimary,
      );
      expect(
        tester
            .widget<BottomNavigationBar>(find.byType(BottomNavigationBar))
            .backgroundColor,
        AppColor.modernCardSurface,
      );
    },
  );
}
