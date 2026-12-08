import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';

void main() {
  setUpAll(() async {
    final brand = FontLoader('IBM Plex Sans Arabic')
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    await brand.load();
    final materialIcons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await materialIcons.load();
  });

  const configurations = [
    (
      mode: Brightness.light,
      direction: TextDirection.rtl,
      locale: 'ar',
      size: Size(360, 800),
    ),
    (
      mode: Brightness.light,
      direction: TextDirection.ltr,
      locale: 'en',
      size: Size(412, 900),
    ),
    (
      mode: Brightness.dark,
      direction: TextDirection.rtl,
      locale: 'ar',
      size: Size(412, 900),
    ),
    (
      mode: Brightness.dark,
      direction: TextDirection.ltr,
      locale: 'en',
      size: Size(960, 800),
    ),
  ];
  for (final configuration in configurations) {
    testWidgets(
      'Material 3 ${configuration.mode.name} ${configuration.locale} component evidence',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = configuration.size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final theme = configuration.mode == Brightness.light
            ? ThemeClass.light(preset: DesignPreset.modern)
            : ThemeClass.dark(preset: DesignPreset.modern);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            home: Directionality(
              textDirection: configuration.direction,
              child: Scaffold(
                appBar: AppBar(title: const Text('نظام القهوة · Material 3')),
                bottomNavigationBar: NavigationBar(
                  selectedIndex: 0,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      label: 'الرئيسية',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.shopping_bag_outlined),
                      label: 'الطلبات',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      label: 'حسابي',
                    ),
                  ],
                ),
                body: MediaQuery(
                  data: MediaQueryData(
                    size: configuration.size,
                    textScaler: const TextScaler.linear(1.25),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        children: [
                          Text(
                            'مشروبك المفضل',
                            style: theme.textTheme.headlineSmall,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const TextField(
                            decoration: InputDecoration(
                              labelText: 'ملاحظة للفرع',
                              hintText: 'اكتب طلبك هنا',
                              prefixIcon: Icon(Icons.edit_outlined),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              FilledButton.icon(
                                onPressed: () {},
                                icon: const Icon(Icons.check),
                                label: const Text('متابعة'),
                              ),
                              FilledButton.tonal(
                                onPressed: () {},
                                child: const Text('إضافة للسلة'),
                              ),
                              const FilledButton(
                                onPressed: null,
                                child: Text('غير متاح'),
                              ),
                              const ChoiceChip(
                                label: Text('قهوة اليوم'),
                                selected: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.check_circle_outline),
                              title: const Text('تم استلام الطلب'),
                              subtitle: const Text('سيكون جاهزاً بعد قليل'),
                              trailing: Icon(
                                Icons.chevron_right,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: theme
                                  .extension<AppSemanticColors>()!
                                  .warningContainer,
                              borderRadius: BorderRadius.circular(
                                AppDimensions.cardRadius,
                              ),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(AppSpacing.md),
                              child: Text('الفرع مزدحم قليلاً'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/material3_${configuration.mode.name}_${configuration.locale}_${configuration.size.width.toInt()}px_large_text.png',
          ),
        );
      },
    );
  }
}
