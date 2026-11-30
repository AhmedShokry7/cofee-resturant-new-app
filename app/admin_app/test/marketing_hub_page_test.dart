import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/marketing/domain/entities/marketing_entities.dart';
import 'package:admin_app/features/marketing/domain/repositories/marketing_repository.dart';
import 'package:admin_app/features/marketing/presentation/manager/marketing_cubit.dart';
import 'package:admin_app/features/marketing/presentation/pages/marketing_workspace_page.dart';

class _MarketingRepository implements MarketingRepository {
  _MarketingRepository(this.campaigns);

  final List<MarketingCampaign> campaigns;

  @override
  Future<List<MarketingCampaign>> loadCampaigns() async => campaigns;

  @override
  Future<MarketingCampaign> loadCampaign(String campaignId) async =>
      campaigns.firstWhere((campaign) => campaign.id == campaignId);

  @override
  Future<String> createCampaign({
    required String name,
    required String channel,
    required String purpose,
    String? segmentId,
  }) async => 'campaign-new';

  @override
  Future<String> createVersion({
    required String campaignId,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
    String? imageUrl,
    String? destination,
  }) async => 'version-new';

  @override
  Future<void> submitForReview(String campaignId) async {}

  @override
  Future<void> approve(String campaignId) async {}

  @override
  Future<void> returnToDraft(String campaignId, {String? reason}) async {}

  @override
  Future<String> schedule(String campaignId, DateTime scheduledFor) async =>
      'execution-new';

  @override
  Future<void> cancel(String campaignId) async {}

  @override
  Future<void> pauseExecution(String executionId) async {}

  @override
  Future<void> resumeExecution(String executionId) async {}

  @override
  Future<List<MarketingRecipient>> loadRecipients(String executionId) async =>
      const [];

  @override
  Future<List<MarketingAttempt>> loadAttempts(String executionId) async =>
      const [];

  @override
  Future<List<ConsentState>> loadConsents(String userId) async => const [];
}

MarketingCampaign _campaign(String id, MarketingCampaignStatus status) =>
    MarketingCampaign(
      id: id,
      name: 'Summer launch',
      channel: 'email',
      purpose: 'promotions',
      status: status,
      recipientTotal: 120,
      sentTotal: 96,
    );

Future<MarketingCubit> _loadedCubit(List<MarketingCampaign> campaigns) async {
  final cubit = MarketingCubit(repository: _MarketingRepository(campaigns));
  await cubit.load();
  return cubit;
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required double width,
  required double height,
  required MarketingCubit cubit,
  required AppLanguage language,
}) async {
  AppLocale.instance.debugSet(language);
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(cubit.close);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeClass.light(),
      home: Directionality(
        textDirection: language.isArabic
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: Scaffold(
          body: MarketingWorkspacePage(
            canCreate: true,
            canReadConsent: true,
            cubit: cubit,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('desktop workspace shows live campaign metrics', (tester) async {
    final cubit = await _loadedCubit([
      _campaign('summer', MarketingCampaignStatus.completed),
    ]);
    await _pumpPage(
      tester,
      width: 1440,
      height: 1000,
      cubit: cubit,
      language: AppLanguage.english,
    );

    expect(find.text('Marketing'), findsWidgets);
    expect(find.text('Marketing Command Center'), findsWidgets);
    expect(find.text('Campaigns'), findsWidgets);
    expect(find.text('Audience & Customers'), findsOneWidget);
    expect(find.text('Automation & Recovery'), findsOneWidget);
    expect(find.text('Advertising'), findsOneWidget);
    expect(find.text('Content Studio & Calendar'), findsOneWidget);
    expect(find.text('Analytics & Reports'), findsOneWidget);
    expect(find.text('Integrations & Settings'), findsOneWidget);
    expect(find.text('Overview'), findsNothing);
    expect(find.text('All Campaigns'), findsNothing);
    expect(find.text('Summer launch'), findsOneWidget);
    expect(find.text('Attributed revenue'), findsOneWidget);
    expect(find.text('Messages marked sent'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('campaign status filters show only matching records', (
    tester,
  ) async {
    final cubit = await _loadedCubit([
      _campaign('summer', MarketingCampaignStatus.completed),
      _campaign('draft', MarketingCampaignStatus.draft),
    ]);
    await _pumpPage(
      tester,
      width: 1440,
      height: 1000,
      cubit: cubit,
      language: AppLanguage.english,
    );

    await tester.tap(find.text('Campaigns').first);
    await tester.pumpAndSettle();
    expect(find.text('2 campaigns'), findsOneWidget);
    await tester.tap(find.text('Drafts'));
    await tester.pumpAndSettle();

    expect(find.text('1 campaigns'), findsOneWidget);
    expect(find.text('No campaigns match these filters.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('audience editor supports multi-condition AND/OR rules', (
    tester,
  ) async {
    final cubit = await _loadedCubit(const []);
    await _pumpPage(
      tester,
      width: 1440,
      height: 1000,
      cubit: cubit,
      language: AppLanguage.english,
    );

    await tester.tap(find.text('Audience & Customers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add condition'));
    await tester.pumpAndSettle();

    expect(find.text('Match conditions'), findsOneWidget);
    expect(find.text('AND'), findsWidgets);
    expect(find.byTooltip('Remove condition'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile Arabic workspace stays usable without data', (
    tester,
  ) async {
    final cubit = await _loadedCubit(const []);
    await _pumpPage(
      tester,
      width: 390,
      height: 844,
      cubit: cubit,
      language: AppLanguage.arabic,
    );

    expect(find.text('مركز التسويق'), findsWidgets);
    expect(find.text('إيراد منسوب'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
