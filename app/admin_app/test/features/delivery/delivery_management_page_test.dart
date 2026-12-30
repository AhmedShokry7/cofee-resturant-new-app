import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/core/services/postgres_changes_feed.dart';
import 'package:admin_app/features/delivery/data/delivery_repository.dart';
import 'package:admin_app/features/delivery/domain/delivery_models.dart';
import 'package:admin_app/features/delivery/presentation/delivery_management_page.dart';
import 'package:admin_app/features/delivery/presentation/delivery_handover_panel.dart';

class _FixtureDeliveryRepository extends DeliveryRepository {
  // The fixture client only satisfies the base repository constructor.
  // ignore: use_super_parameters
  _FixtureDeliveryRepository._(
    SupabaseClient client,
    this.representatives, {
    this.includeCashOrder = false,
  }) : super(client);

  factory _FixtureDeliveryRepository({
    List<DeliveryRepresentative> representatives = const [],
    bool includeCashOrder = false,
  }) => _FixtureDeliveryRepository._(
    SupabaseClient(
      'https://fixture.invalid',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    ),
    representatives,
    includeCashOrder: includeCashOrder,
  );

  final List<DeliveryRepresentative> representatives;
  final bool includeCashOrder;
  List<DeliveryStaffCandidate> candidateFixtures = const [];
  final assignments = <(String, String, String?)>[];
  final statuses = <(String, String, String?)>[];
  final cashConfirmations = <(String, double, String?)>[];
  final policies = <(String, String)>[];
  int loads = 0;

  @override
  Future<
    ({
      List<DeliveryOrder> orders,
      List<DeliveryRepresentative> representatives,
      List<DeliveryBranchSetting> settings,
    })
  >
  load() async {
    loads++;
    return (
      orders: [
        for (var index = 0; index < 18; index++)
          DeliveryOrder({
            'id': 'fixture-order-$index',
            'branch_id': 'fixture-branch',
            'order_number': 'FIXTURE-$index',
            'branch_name_en':
                'Fixture branch with a long name for layout testing',
            'customer_name':
                'Fictional customer with a deliberately long display name $index',
            'customer_phone': '+15550100000',
            'address': {
              'label': 'Fixture home',
              'details': List.filled(
                12,
                'Long fictional address detail to verify line wrapping',
              ).join(', '),
              'city': 'Fixture city',
              'latitude': 24.7136,
              'longitude': 46.6753,
            },
            'payment_method_en': 'Card',
            'payment_method_code': 'card',
            'payment_status': 'paid',
            'grand_total': 120.0,
            'delivery_status': 'unassigned',
          }),
        DeliveryOrder({
          'id': 'fixture-assigned-order',
          'branch_id': 'fixture-branch',
          'order_number': 'FIXTURE-ASSIGNED',
          'branch_name_en': 'Fixture branch',
          'customer_name': 'Fictional assigned customer',
          'customer_phone': '+15550100001',
          'address': {'label': 'Fixture address', 'city': 'Fixture city'},
          'payment_method_en': 'Card',
          'payment_method_code': 'card',
          'payment_status': 'paid',
          'grand_total': 80.0,
          'delivery_status': 'out_for_delivery',
          'assignment_id': 'fixture-assignment',
          'representative_id': 'fixture-representative',
          'representative_name': 'Fictional courier',
        }),
        if (includeCashOrder)
          DeliveryOrder({
            'id': 'fixture-cash-order',
            'order_number': 'FIXTURE-CASH',
            'branch_id': 'fixture-branch',
            'branch_name_en': 'Fixture branch',
            'customer_name': 'Fictional cash customer',
            'customer_phone': '+15550100002',
            'payment_method_en': 'Cash',
            'payment_method_code': 'cash',
            'payment_status': 'unpaid',
            'grand_total': 120.0,
            'cash_due': 120.0,
            'cash_collection_required': true,
            'delivery_status': 'delivered',
            'assignment_id': 'fixture-cash-assignment',
            'representative_id': 'fixture-representative',
            'representative_name': 'Fictional courier',
          }),
      ],
      representatives: representatives,
      settings: [
        DeliveryBranchSetting({
          'branch_id': 'fixture-branch',
          'branch_name_en': 'Sample branch',
          'assignment_policy': 'on_accept',
        }),
      ],
    );
  }

  @override
  Future<List<DeliveryStaffCandidate>> candidates() async => candidateFixtures;

  @override
  Future<void> assign(String orderId, String staffId, {String? reason}) async {
    assignments.add((orderId, staffId, reason));
  }

  @override
  Future<void> setStatus(
    String orderId,
    String status, {
    String? reason,
  }) async {
    statuses.add((orderId, status, reason));
  }

  @override
  Future<Map<String, dynamic>> confirmCashCollection(
    String orderId, {
    required double collectedAmount,
    String? discrepancyReason,
  }) async {
    cashConfirmations.add((orderId, collectedAmount, discrepancyReason));
    return {'status': 'short', 'collected_amount': collectedAmount};
  }

  @override
  Future<void> savePolicy(String branchId, String policy) async {
    policies.add((branchId, policy));
  }
}

class _FixtureDeliveryFeed extends PostgresChangesFeed {
  _FixtureDeliveryFeed()
    : super(tables: const [], channelPrefix: 'delivery-page-test');

  VoidCallback? _onChanged;
  int starts = 0;
  int stops = 0;

  @override
  void start(VoidCallback onChanged) {
    starts++;
    _onChanged = onChanged;
  }

  void emitChange() => _onChanged?.call();

  @override
  Future<void> dispose() async {
    stops++;
    _onChanged = null;
  }
}

Future<void> _loadFonts() async {
  final fontLoader = FontLoader('IBM Plex Sans Arabic')
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  await fontLoader.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  await (FontLoader('packages/hugeicons/HgiStrokeRounded')..addFont(
        rootBundle.load(
          'packages/hugeicons/lib/fonts/hugeicons-stroke-rounded.ttf',
        ),
      ))
      .load();
}

Future<void> _mountFixture(
  WidgetTester tester,
  _FixtureDeliveryRepository repository,
) async {
  AppLocale.instance.debugSet(AppLanguage.english);
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final searchController = AdminSearchController();
  addTearDown(searchController.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeClass.light(),
      locale: const Locale('en'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: DeliveryManagementPage(
          searchController: searchController,
          repository: repository,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(_loadFonts);
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('delivery refreshes on live event, resume, and reentry only', (
    tester,
  ) async {
    final repository = _FixtureDeliveryRepository();
    final feed = _FixtureDeliveryFeed();
    final searchController = AdminSearchController();
    addTearDown(searchController.dispose);

    Widget page(bool shown) => MaterialApp(
      home: Scaffold(
        body: DeliveryManagementPage(
          key: const ValueKey<String>('delivery-page'),
          searchController: searchController,
          repository: repository,
          liveFeed: feed,
          isShown: shown,
        ),
      ),
    );

    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(repository.loads, 1);
    expect(feed.starts, 1);

    feed.emitChange();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(repository.loads, 2);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(repository.loads, 3);

    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    expect(feed.stops, 1);
    feed.emitChange();
    await tester.pumpAndSettle();
    expect(repository.loads, 3);

    await tester.pumpWidget(page(true));
    await tester.pumpAndSettle();
    expect(feed.starts, 2);
    expect(repository.loads, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'delivery queue scrolls without overflow across widths, locales, and long fixture data',
    (tester) async {
      final viewports = <Size>[
        const Size(390, 844),
        const Size(760, 900),
        const Size(1365, 900),
        const Size(1920, 1080),
      ];

      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      final searchController = AdminSearchController();
      addTearDown(searchController.dispose);
      final repository = _FixtureDeliveryRepository();

      for (final language in [AppLanguage.english, AppLanguage.arabic]) {
        AppLocale.instance.debugSet(language);
        for (final size in viewports) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                appBar: AppBar(title: const Text('Fixture harness')),
                body: DeliveryManagementPage(
                  searchController: searchController,
                  repository: repository,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final layoutException = tester.takeException();
          expect(
            layoutException,
            isNull,
            reason:
                'overflow at $size in ${language.name}: '
                '${layoutException is FlutterError ? layoutException.toStringDeep() : layoutException}',
          );
          expect(find.byType(SingleChildScrollView), findsAtLeastNWidgets(1));
          expect(find.text('Fictional courier'), findsOneWidget);
        }
      }

      addTearDown(tester.view.resetPhysicalSize);
    },
  );

  testWidgets('sanitized mobile delivery screens match their screenshots', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final searchController = AdminSearchController();
    addTearDown(searchController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('delivery-golden-harness'),
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: DeliveryManagementPage(
            searchController: searchController,
            repository: _FixtureDeliveryRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/delivery_orders_mobile_en.png'),
    );

    final representativesTab = find.text('Representatives');
    await tester.ensureVisible(representativesTab);
    await tester.pumpAndSettle();
    await tester.tap(representativesTab);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/delivery_representatives_mobile_en.png'),
    );

    final settingsTab = find.text(S.deliverySettings);
    await tester.ensureVisible(settingsTab);
    await tester.pumpAndSettle();
    await tester.tap(settingsTab);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Keep this snapshot at the stable transition into the settings content.
    await tester.drag(find.byKey(deliveryPageScrollKey), const Offset(0, -160));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/delivery_settings_mobile_en.png'),
    );
  });

  testWidgets('the delivery overview groups its desktop metrics', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    tester.view.physicalSize = const Size(1024, 960);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final searchController = AdminSearchController();
    addTearDown(searchController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('delivery-desktop-golden-harness'),
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        locale: const Locale('en'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: DeliveryManagementPage(
            searchController: searchController,
            repository: _FixtureDeliveryRepository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/delivery_overview_1024x960_en.png'),
    );
  });

  testWidgets('assignment with no eligible representative stays queued', (
    tester,
  ) async {
    final repository = _FixtureDeliveryRepository();
    await _mountFixture(tester, repository);

    final assign = find.widgetWithText(FilledButton, S.deliveryAssign).first;
    await tester.ensureVisible(assign);
    await tester.pumpAndSettle();
    await tester.tap(assign);
    await tester.pumpAndSettle();

    expect(find.text(S.deliveryNoEligible), findsOneWidget);
    expect(repository.assignments, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual assignment opens the sanitized handover preview', (
    tester,
  ) async {
    const representative = DeliveryRepresentative({
      'id': 'fixture-rep-id',
      'staff_id': 'fixture-staff',
      'branch_id': 'fixture-branch',
      'full_name': 'Fictional courier',
      'phone': '+15550100003',
      'availability': 'available',
      'workload': 0,
      'capacity': 3,
      'active': true,
    });
    final repository =
        _FixtureDeliveryRepository(representatives: const [representative])
          ..candidateFixtures = const [
            DeliveryStaffCandidate({
              'staff_id': 'fixture-staff',
              'branch_id': 'fixture-branch',
              'full_name': 'Fictional courier',
              'phone': '+15550100003',
              'is_representative': true,
            }),
          ];
    await _mountFixture(tester, repository);

    final assign = find.widgetWithText(FilledButton, S.deliveryAssign).first;
    await tester.ensureVisible(assign);
    await tester.pumpAndSettle();
    await tester.tap(assign);
    await tester.pumpAndSettle();
    expect(find.textContaining('Fictional courier'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, S.save));
    await tester.pumpAndSettle();

    expect(repository.assignments, hasLength(1));
    expect(repository.assignments.single.$1, 'fixture-order-0');
    expect(repository.assignments.single.$2, 'fixture-staff');
    expect(tester.takeException(), isNull);
  });

  testWidgets('assigned order opens the sanitized handover preview', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    final repository = _FixtureDeliveryRepository();
    await _mountFixture(tester, repository);

    final assignedNumber = find.text('#FIXTURE-ASSIGNED');
    await tester.ensureVisible(assignedNumber);
    final orderCard = find.ancestor(
      of: assignedNumber,
      matching: find.byType(Card),
    );
    await tester.tap(
      find.descendant(of: orderCard, matching: find.text('Details')),
    );
    await tester.pumpAndSettle();
    final handover = find.text('Handover');
    expect(handover, findsOneWidget);
    await tester.tap(handover);
    await tester.pumpAndSettle();

    expect(find.byType(DeliveryHandoverPanel), findsOneWidget);
    expect(find.textContaining('Fictional assigned customer'), findsOneWidget);
    await tester.tap(find.text(S.close));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed delivery and completion require their safeguards', (
    tester,
  ) async {
    final repository = _FixtureDeliveryRepository();
    await _mountFixture(tester, repository);

    final failed = find.text(S.deliveryStatusFailed).last;
    await tester.ensureVisible(failed);
    await tester.pumpAndSettle();
    await tester.tap(failed);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Fixture reason');
    await tester.tap(find.widgetWithText(FilledButton, S.save));
    await tester.pumpAndSettle();
    expect(repository.statuses.last, (
      'fixture-assigned-order',
      'failed',
      'Fixture reason',
    ));

    final delivered = find.text(S.deliveryStatusDelivered).last;
    await tester.ensureVisible(delivered);
    await tester.pumpAndSettle();
    await tester.tap(delivered);
    await tester.pumpAndSettle();
    expect(find.text(S.deliveryCashExplicitOnly), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, S.save));
    await tester.pumpAndSettle();
    expect(repository.statuses.last, (
      'fixture-assigned-order',
      'delivered',
      '',
    ));
    expect(tester.takeException(), isNull);
  });

  testWidgets('cash discrepancy requires a reason before recording', (
    tester,
  ) async {
    final repository = _FixtureDeliveryRepository(includeCashOrder: true);
    await _mountFixture(tester, repository);

    AppLocale.instance.debugSet(AppLanguage.english);
    final historyTab = find.text('Delivery history');
    await tester.ensureVisible(historyTab);
    await tester.tap(historyTab);
    await tester.pumpAndSettle();

    final cashButton = find.textContaining(S.deliveryCashConfirm).last;
    await tester.ensureVisible(cashButton);
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    await tester.tap(cashButton);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '100');
    await tester.pumpAndSettle();
    final reason = find.byType(TextField).last;
    expect(reason, findsOneWidget);
    await tester.enterText(reason, 'Fixture short count');
    await tester.tap(find.widgetWithText(FilledButton, S.deliveryCashConfirm));
    await tester.pumpAndSettle();

    expect(repository.cashConfirmations, [
      ('fixture-cash-order', 100.0, 'Fixture short count'),
    ]);
    expect(find.text(S.deliveryCashConfirmRecorded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('branch timing policy saves through the injected fixture', (
    tester,
  ) async {
    final repository = _FixtureDeliveryRepository();
    await _mountFixture(tester, repository);

    final settingsTab = find.text(S.deliverySettings);
    await tester.ensureVisible(settingsTab);
    await tester.pumpAndSettle();
    await tester.tap(settingsTab);
    await tester.pumpAndSettle();
    final policy = find.byType(DropdownButtonFormField<String>);
    await tester.ensureVisible(policy);
    await tester.tap(policy);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.deliveryPolicyManual).last);
    await tester.pumpAndSettle();

    expect(repository.policies, [('fixture-branch', 'manual')]);
    expect(tester.takeException(), isNull);
  });
}
