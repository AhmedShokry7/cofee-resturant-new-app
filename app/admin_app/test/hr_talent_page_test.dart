import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/hr/talent/hr_talent_page.dart';
import 'package:admin_app/features/hr/talent/hr_talent_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'hr_compact_layout_support.dart';

Future<void> _captureTalent(
  WidgetTester tester, {
  required bool rtl,
  required ThemeData theme,
  required Size size,
  required double scale,
  required String golden,
}) async {
  await loadHrVisualFonts(tester);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = _TalentRepo({
    'branches': [
      {'id': 'b1', 'name_ar': 'الرياض', 'name_en': 'Riyadh'},
      {'id': 'b2', 'name_ar': 'جدة', 'name_en': 'Jeddah'},
    ],
    'requisitions': [
      {
        'id': 'r1',
        'branch_id': 'b1',
        'title': 'مشرف مقهى',
        'department': 'العمليات',
        'status': 'open',
        'candidate_count': 2,
      },
      {
        'id': 'r2',
        'branch_id': 'b2',
        'title': 'Barista',
        'department': 'Cafe',
        'status': 'draft',
        'candidate_count': 0,
      },
    ],
    'candidates': [
      {
        'id': 'c1',
        'branch_id': 'b1',
        'full_name': 'أحمد سالم',
        'email': 'ahmed@example.test',
        'phone': '0500000000',
        'stage': 'interview',
        'requisition_title': 'مشرف مقهى',
      },
      {
        'id': 'c2',
        'branch_id': 'b1',
        'full_name': 'Sara Noor',
        'email': 'sara@example.test',
        'phone': '0550000000',
        'stage': 'offer',
        'requisition_title': 'مشرف مقهى',
      },
    ],
    'onboarding_tasks': [],
    'employees': [],
  });
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
      ),
      home: Scaffold(
        body: HrTalentPage(
          canReadRecruitment: true,
          canManageRecruitment: false,
          canApproveRecruitment: false,
          canReadOnboarding: false,
          canManageOnboarding: false,
          repository: repo,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await expectLater(find.byType(HrTalentPage), matchesGoldenFile(golden));
  expect(tester.takeException(), isNull);
}

class _TalentRepo implements HrTalentRepository {
  _TalentRepo(this.data, {this.organization = const {}});
  final Map<String, dynamic> data;
  final Map<String, dynamic> organization;
  String? requestedBranch;
  @override
  Future<Map<String, dynamic>> load({String? branchId}) async {
    requestedBranch = branchId;
    return data;
  }

  @override
  Future<void> addCandidate(Map<String, dynamic> values) async {}
  @override
  Future<void> moveCandidate(Map<String, dynamic> values) async {}
  @override
  Future<void> saveOnboardingTask(Map<String, dynamic> values) async {}
  @override
  Future<void> saveRequisition(Map<String, dynamic> values) async {}
  @override
  Future<void> setRequisitionStatus(String id, String status) async {}
  @override
  Future<Map<String, dynamic>> loadOrganization({String? branchId}) async =>
      organization;
  @override
  Future<void> saveOrganizationUnit(Map<String, dynamic> values) async {}
  @override
  Future<void> saveOrganizationPosition(Map<String, dynamic> values) async {}
  @override
  Future<void> assignOrganizationPosition(Map<String, dynamic> values) async {}
}

void main() {
  testWidgets('talent realistic mobile Arabic dark enlarged text visual', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await _captureTalent(
      tester,
      rtl: true,
      theme: ThemeClass.dark(),
      size: const Size(390, 844),
      scale: 2,
      golden: 'goldens/hr_talent_mobile_ar_dark_200.png',
    );
  });

  testWidgets('talent realistic desktop English light visual', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await _captureTalent(
      tester,
      rtl: false,
      theme: ThemeClass.light(),
      size: const Size(1440, 900),
      scale: 1,
      golden: 'goldens/hr_talent_desktop_en_light.png',
    );
  });

  testWidgets('recruitment approval controls are separate from management', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    final repo = _TalentRepo({
      'branches': [],
      'requisitions': [
        {
          'id': 'r1',
          'title': 'Barista',
          'department': 'Cafe',
          'status': 'draft',
          'candidate_count': 0,
        },
      ],
      'candidates': [],
      'onboarding_tasks': [],
      'employees': [],
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrTalentPage(
            canReadRecruitment: true,
            canManageRecruitment: false,
            canApproveRecruitment: true,
            canReadOnboarding: false,
            canManageOnboarding: false,
            repository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Approve & open'), findsOneWidget);
    expect(find.text('New requisition'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding only exposes its own tab and compact RTL fits', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      hrCompactRtlTestApp(
        HrTalentPage(
          canReadRecruitment: false,
          canManageRecruitment: false,
          canApproveRecruitment: false,
          canReadOnboarding: true,
          canManageOnboarding: false,
          repository: _TalentRepo({
            'branches': [],
            'onboarding_tasks': [],
            'employees': [],
          }),
        ),
        theme: ThemeClass.dark(),
        textScaler: const TextScaler.linear(2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('التجهيز الوظيفي'), findsOneWidget);
    expect(find.text('الوظائف والمرشحون'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('load errors offer a retry action', (tester) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrTalentPage(
            canReadRecruitment: true,
            canManageRecruitment: false,
            canApproveRecruitment: false,
            canReadOnboarding: false,
            canManageOnboarding: false,
            repository: _FailureRepo(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Could not load people workspace'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('organization readers see structure without management actions', (
    tester,
  ) async {
    AppLocale.instance.debugSet(AppLanguage.english);
    addTearDown(() => AppLocale.instance.debugSet(AppLanguage.english));
    final repo = _TalentRepo(
      const {},
      organization: {
        'units': [
          {
            'id': 'u1',
            'name_en': 'Operations',
            'name_ar': 'العمليات',
            'code': 'OPS',
            'status': 'active',
          },
        ],
        'positions': [
          {
            'id': 'p1',
            'unit_id': 'u1',
            'title_en': 'Branch manager',
            'title_ar': 'مدير فرع',
            'assigned_count': 1,
            'planned_headcount': 2,
            'status': 'open',
          },
        ],
        'assignments': [],
        'employees': [],
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrTalentPage(
            canReadRecruitment: false,
            canManageRecruitment: false,
            canApproveRecruitment: false,
            canReadOnboarding: false,
            canManageOnboarding: false,
            canReadOrganization: true,
            canManageOrganization: false,
            repository: repo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Organization'), findsOneWidget);
    expect(find.text('Operations'), findsOneWidget);
    await tester.tap(find.text('Operations'));
    await tester.pumpAndSettle();
    expect(find.text('Branch manager'), findsOneWidget);
    expect(find.text('Organization unit'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _FailureRepo extends _TalentRepo {
  _FailureRepo() : super(const {});
  @override
  Future<Map<String, dynamic>> load({String? branchId}) async =>
      throw StateError('offline');
}
