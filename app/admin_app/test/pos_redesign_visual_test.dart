import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/auth/admin_permission_scope.dart';
import 'package:admin_app/core/auth/admin_role_scope.dart';
import 'package:admin_app/core/auth/admin_session.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/pos/domain/entities/pos_cart.dart';
import 'package:admin_app/features/pos/domain/entities/pos_catalog.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_cubit.dart';
import 'package:admin_app/features/pos/presentation/manager/pos_state.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_checkout_dialog.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_page_body.dart';
import 'package:admin_app/features/pos/presentation/widgets/pos_menu_toolbar.dart';
import 'package:admin_app/features/shell/presentation/models/admin_shell_layout_data.dart';
import 'package:admin_app/features/shell/presentation/models/admin_destinations.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_desktop_layout.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_mobile_layout.dart';

import 'golden_harness.dart';

const _branches = <PosBranch>[
  PosBranch(
    id: 'branch-1',
    code: 'CENTRAL',
    nameAr: 'الفرع الرئيسي',
    nameEn: 'Main branch',
  ),
];

const _categories = <PosCategory>[
  PosCategory(
    id: 'coffee',
    nameAr: 'القهوة',
    nameEn: 'Coffee',
    productCount: 8,
    sortOrder: 1,
  ),
  PosCategory(
    id: 'dessert',
    nameAr: 'الحلويات',
    nameEn: 'Desserts',
    productCount: 4,
    sortOrder: 2,
  ),
];

const _payments = <PosPaymentMethod>[
  PosPaymentMethod(
    id: 'payment-cash',
    code: 'cash',
    nameAr: 'نقدي',
    nameEn: 'Cash',
  ),
  PosPaymentMethod(
    id: 'payment-card',
    code: 'card',
    nameAr: 'شبكة',
    nameEn: 'Card',
  ),
];

const _products = <PosProduct>[
  PosProduct(
    id: 'espresso',
    categoryId: 'coffee',
    nameAr: 'إسبريسو',
    nameEn: 'Espresso',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 12,
  ),
  PosProduct(
    id: 'latte',
    categoryId: 'coffee',
    nameAr: 'لاتيه',
    nameEn: 'Latte',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 20,
  ),
  PosProduct(
    id: 'mocha',
    categoryId: 'coffee',
    nameAr: 'موكا',
    nameEn: 'Mocha',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 30,
    regularPrice: 36,
  ),
  PosProduct(
    id: 'cappuccino',
    categoryId: 'coffee',
    nameAr: 'كابتشينو',
    nameEn: 'Cappuccino',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 22,
  ),
  PosProduct(
    id: 'cake',
    categoryId: 'dessert',
    nameAr: 'كيكة الشوكولاتة',
    nameEn: 'Chocolate cake',
    categoryNameAr: 'الحلويات',
    categoryNameEn: 'Desserts',
    unitPrice: 18,
  ),
  PosProduct(
    id: 'cookie',
    categoryId: 'dessert',
    nameAr: 'كوكيز',
    nameEn: 'Cookie',
    categoryNameAr: 'الحلويات',
    categoryNameEn: 'Desserts',
    unitPrice: 8,
  ),
  PosProduct(
    id: 'iced-americano',
    categoryId: 'coffee',
    nameAr: 'أمريكانو بارد',
    nameEn: 'Iced Americano',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 18,
  ),
  PosProduct(
    id: 'spanish-latte',
    categoryId: 'coffee',
    nameAr: 'سبانيش لاتيه',
    nameEn: 'Spanish Latte',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 24,
  ),
  PosProduct(
    id: 'v60',
    categoryId: 'coffee',
    nameAr: 'قهوة V60',
    nameEn: 'V60 Coffee',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 25,
  ),
  PosProduct(
    id: 'turkish-coffee',
    categoryId: 'coffee',
    nameAr: 'قهوة تركية',
    nameEn: 'Turkish Coffee',
    categoryNameAr: 'القهوة',
    categoryNameEn: 'Coffee',
    unitPrice: 16,
  ),
  PosProduct(
    id: 'date-cake',
    categoryId: 'dessert',
    nameAr: 'كيكة التمر',
    nameEn: 'Date Cake',
    categoryNameAr: 'الحلويات',
    categoryNameEn: 'Desserts',
    unitPrice: 20,
  ),
  PosProduct(
    id: 'brownie',
    categoryId: 'dessert',
    nameAr: 'براوني',
    nameEn: 'Brownie',
    categoryNameAr: 'الحلويات',
    categoryNameEn: 'Desserts',
    unitPrice: 14,
  ),
];

PosState _fixture({double cashReceived = 0}) => PosState(
  status: PosStatus.ready,
  branchId: 'branch-1',
  branches: _branches,
  categories: _categories,
  paymentMethods: _payments,
  products: _products,
  currencyCode: 'SAR',
  taxRate: 15,
  taxIncluded: true,
  cashReceived: cashReceived,
  cart: <PosCartLine>[
    PosCartLine(product: _products[1], quantity: 2),
    PosCartLine(product: _products[2]),
  ],
);

void _setViewport(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _showPage(WidgetTester tester) async {
  final search = TextEditingController();
  final shellSearch = AdminSearchController();
  final shellSearchText = TextEditingController();
  addTearDown(search.dispose);
  addTearDown(shellSearch.dispose);
  addTearDown(shellSearchText.dispose);
  final page = PosPageBody(
    state: _fixture(),
    searchController: search,
    onSearchChanged: (_) {},
    onCategoryChanged: (_) {},
    onClearFilters: () {},
    onRefresh: () {},
    onAddProduct: (_) {},
    onIncrement: (_) {},
    onDecrement: (_) {},
    onRemoveLine: (_) {},
    onClearCart: () {},
    onChooseCustomer: () {},
    onClearCustomer: () {},
    onChooseTable: () {},
    onClearTable: () {},
    onRefreshTables: () {},
    onNoteChanged: (_) {},
    onCheckout: () {},
    onOpenCart: () {},
  );
  final session = AdminSession(
    staffId: 'visual-test',
    email: 'visual-test@example.com',
    fullName: 'Counter User',
    status: 'active',
    roles: const [AdminRoleScope(roleId: 'owner', roleCode: 'owner')],
    permissionScopes: const [
      AdminPermissionScope(permissions: ['pos.manage']),
    ],
    canManageAllBranches: true,
  );
  final data = AdminShellLayoutData(
    session: session,
    destinations: adminDestinations,
    selectedId: 'pos',
    onSelected: (_) {},
    onSignOut: () {},
    searchController: shellSearch,
    searchTextController: shellSearchText,
    title: S.pos,
    searchHint: '',
    appBarActions: PosAppBarControls(
      state: _fixture(),
      onBranchChanged: (_) {},
      onShiftPressed: () {},
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeClass.light(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(
        key: const Key('pos-visual-screen'),
        child: tester.view.physicalSize.width >= 1200
            ? AdminDesktopLayout(
                data: data,
                content: page,
                compactNavigation: true,
                fullWidthContent: true,
              )
            : AdminMobileLayout(data: data, content: page),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _showPayment(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeClass.light(),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: RepaintBoundary(
        key: const Key('pos-visual-screen'),
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: Color(0xfff4f7f5)),
              const ModalBarrier(color: Color(0x66000000), dismissible: false),
              Center(
                child: PosCheckoutDialog(
                  state: _fixture(cashReceived: 100),
                  onClose: () {},
                  onPaymentModeChanged: (_) {},
                  onCashReceivedChanged: (_) {},
                  onSplitCashChanged: (_) {},
                  onCheckout: () async => PosCheckoutOutcome.success,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadGoldenFonts);
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets(
    'workspace and checkout screenshots across the six target sizes',
    (tester) async {
      const viewports = <(int, int)>[
        (1920, 1080),
        (1440, 900),
        (1280, 800),
        (1024, 768),
        (800, 1280),
        (768, 1024),
      ];

      for (final (width, height) in viewports) {
        _setViewport(tester, width.toDouble(), height.toDouble());
        await _showPage(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: 'workspace $width×$height',
        );
        expect(find.byKey(const Key('pos-product-search')), findsOneWidget);
        expect(find.text(S.pos), findsOneWidget);
        final contentWidth = tester.view.physicalSize.width >= 1200
            ? tester.view.physicalSize.width -
                  AppDimensions.posNavigationRailWidth -
                  1
            : tester.view.physicalSize.width;
        final expectedInset = AppDimensions.pageHorizontalInset(contentWidth);
        final innerWidth = contentWidth - 2 * expectedInset;
        final splitWorkspace = innerWidth >= AppDimensions.posDesktopSplitWidth;
        final expectedCartWidth =
            (innerWidth * AppDimensions.posCartPanelWidthFactor)
                .clamp(
                  AppDimensions.posCartPanelMinWidth,
                  AppDimensions.posCartPanelMaxWidth,
                )
                .toDouble();
        final expectedToolbarLeft = splitWorkspace
            ? expectedInset + expectedCartWidth + AppSizes.px16
            : expectedInset;
        final toolbarRect = tester.getRect(find.byType(PosMenuToolbar));
        expect(
          toolbarRect.left,
          closeTo(expectedToolbarLeft, 0.5),
          reason: 'The POS workspace uses the normal responsive side gutter.',
        );
        expect(
          toolbarRect.right,
          closeTo(contentWidth - expectedInset, 0.5),
          reason: 'The POS workspace keeps the same gutter on both sides.',
        );
        expect(
          tester.getRect(find.text(S.pos)).bottom,
          lessThan(
            tester.getRect(find.byKey(const Key('pos-product-search'))).top,
          ),
          reason: 'The POS title stays in the app header above the workspace.',
        );
        await expectLater(
          find.byKey(const Key('pos-visual-screen')),
          matchesGoldenFile(
            'goldens/pos_redesign/workspace_${width}x${height}_rtl.png',
          ),
        );

        await _showPayment(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: 'payment $width×$height',
        );
        final confirm = find.byKey(const Key('pos-checkout-confirm-payment'));
        expect(confirm, findsOneWidget);
        expect(
          tester.getRect(confirm).bottom,
          lessThanOrEqualTo(height.toDouble()),
          reason: 'The payment action stays reachable at $width×$height.',
        );
        if (width == 768 && height == 1024) {
          expect(
            tester
                .getRect(find.byKey(const Key('pos-keypad-backspace')))
                .bottom,
            lessThanOrEqualTo(tester.getTopLeft(confirm).dy),
            reason: 'The last calculator row remains above the fixed CTA.',
          );
        }
        expect(
          tester.widget<FilledButton>(confirm).onPressed,
          isNotNull,
          reason: 'The fixture has a valid tender at $width×$height.',
        );
        final checkoutScroll = tester.state<ScrollableState>(
          find.descendant(
            of: find.byKey(const Key('pos-checkout-content-scroll')),
            matching: find.byType(Scrollable),
          ),
        );
        expect(
          checkoutScroll.position.maxScrollExtent,
          lessThanOrEqualTo(0.5),
          reason: 'Payment content fits without scrolling at $width×$height.',
        );
        await expectLater(
          find.byKey(const Key('pos-visual-screen')),
          matchesGoldenFile(
            'goldens/pos_redesign/payment_${width}x${height}_rtl.png',
          ),
        );
      }
    },
  );
}
