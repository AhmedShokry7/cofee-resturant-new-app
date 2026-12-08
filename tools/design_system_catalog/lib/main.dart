import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/features/design/data/design_applier.dart';
import 'package:new_coffee/features/design/data/model/published_design.dart';
import 'package:widgetbook/widgetbook.dart';

import 'v3_fonts.dart';
import 'v3_studio.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadV3AppFonts();
  // This app is an isolated approval tool. Seed the actual published light
  // customer palette observed by a read-only request; production source stays
  // unchanged and the dark getter remains the customer's current #267660.
  AppColor.primaryColor = const Color(0xff007C63);
  AppColor.secondryColor = const Color(0xff007B40);
  AppColor.background = const Color(0xffF8FAF8);
  AppColor.cardSurface = const Color(0xffFFFFFF);
  AppColor.textPrimary = const Color(0xff22332D);
  AppColor.textSecondary = const Color(0xff07602C);
  AppColor.borderColor = const Color(0xffE3E9E4);
  applyPublishedTheme(const PublishedTheme(preset: DesignPreset.modern));
  runApp(const DesignCatalog());
}

class DesignCatalog extends StatelessWidget {
  const DesignCatalog({super.key});

  static const _families = <String>[
    'Buttons and icon buttons',
    'Inputs, search and OTP',
    'Checkbox, radio and switch',
    'Tabs, chips and badges',
    'Dropdown and selection',
    'Navigation and app bars',
    'Product cards and quantity',
    'Dialogs and bottom sheets',
    'Snackbars and notifications',
    'Loading, skeleton, empty and error',
    'Order tracking and status',
    'Loyalty and subscriptions',
  ];

  static const _routes = <String>[
    'Home',
    'Product listing',
    'Product details',
    'Cart',
    'Checkout',
    'Login',
    'Profile',
    'Orders',
    'Loyalty',
    'Subscriptions',
  ];

  @override
  Widget build(BuildContext context) => Widgetbook.material(
    appBuilder: (context, child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.light(preset: DesignPreset.modern),
      darkTheme: ThemeClass.dark(preset: DesignPreset.modern),
      home: Scaffold(body: child),
    ),
    directories: [
      WidgetbookFolder(
        name: 'Ghem & Sohob · V3 review',
        children: [
          WidgetbookComponent(
            name: 'Approval studio',
            useCases: [
              WidgetbookUseCase(
                name: 'Interactive catalog and route comparisons',
                builder: (_) => const V3Studio(),
              ),
            ],
          ),
          WidgetbookComponent(
            name: 'Material 3 live controls',
            useCases: [
              WidgetbookUseCase(
                name: 'Theme driven states and surfaces',
                builder: (_) =>
                    const V3Studio(initialTab: V3StudioTab.m3Components),
              ),
            ],
          ),
          for (final family in _families)
            WidgetbookComponent(
              name: family,
              useCases: [
                WidgetbookUseCase(
                  name: 'Current vs proposed · bilingual states',
                  builder: (_) => V3ComponentGallery(family: family),
                ),
              ],
            ),
          WidgetbookComponent(
            name: 'Customer route comparisons',
            useCases: [
              for (final route in _routes)
                WidgetbookUseCase(
                  name: '$route · populated synthetic state',
                  builder: (_) => V3RouteComparison(route: route),
                ),
            ],
          ),
          WidgetbookComponent(
            name: 'Tokens and contrast',
            useCases: [
              WidgetbookUseCase(
                name: 'V3 candidate tokens · editable playground',
                builder: (_) => const V3Studio(initialTab: V3StudioTab.tokens),
              ),
              WidgetbookUseCase(
                name: 'Current and proposed contrast matrix',
                builder: (_) =>
                    const V3Studio(initialTab: V3StudioTab.contrast),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
