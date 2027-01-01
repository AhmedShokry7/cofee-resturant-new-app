import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/theme_class.dart';
import 'package:admin_app/features/hr/documents/hr_employee_document.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_panel.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.arabic));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets('shows a private empty state and write action when authorized', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeDocumentsPanel(
            staffId: 'staff-1',
            canWrite: true,
            repository: _Repository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(HrEmployeeStrings.uploadDocument), findsOneWidget);
    expect(find.text(HrEmployeeStrings.noDocuments), findsOneWidget);
    expect(find.text(HrEmployeeStrings.documentsPrivateHelp), findsOneWidget);
  });

  testWidgets('read-only viewer does not get the document upload action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeDocumentsPanel(
            staffId: 'staff-1',
            canWrite: false,
            repository: _Repository(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(HrEmployeeStrings.uploadDocument), findsNothing);
    expect(find.text(HrEmployeeStrings.noDocuments), findsOneWidget);
  });

  testWidgets('viewer without document scope sees a permission state', (
    tester,
  ) async {
    final repository = _Repository();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HrEmployeeDocumentsPanel(
            staffId: 'staff-1',
            canRead: false,
            canWrite: true,
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(HrEmployeeStrings.documentsRestricted), findsOneWidget);
    expect(find.text(HrEmployeeStrings.uploadDocument), findsNothing);
    expect(repository.loadCalls, 0);
  });

  testWidgets(
    'employee document actions stay readable and usable in compact RTL at 200%',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();
      final repository = _Repository(
        documents: [
          HrEmployeeDocument(
            id: 'doc-1',
            staffId: 'staff-1',
            documentKey: 'employment_contract',
            version: 1,
            title: 'عقد العمل',
            fileName: 'contract.pdf',
            contentType: 'application/pdf',
            sizeBytes: 2048,
            status: 'active',
            uploadedAt: DateTime(2026, 12, 20),
            uploadedByName: 'مدير الموارد البشرية',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeClass.light(),
          locale: const Locale('ar'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          ),
          home: Scaffold(
            body: HrEmployeeDocumentsPanel(
              staffId: 'staff-1',
              canWrite: true,
              repository: repository,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(HrEmployeeStrings.uploadDocument), findsOneWidget);
      expect(find.text('عقد العمل'), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets('employee documents meet dark-theme accessibility guidance', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    final repository = _Repository(
      documents: [
        HrEmployeeDocument(
          id: 'doc-1',
          staffId: 'staff-1',
          documentKey: 'employment_contract',
          version: 1,
          title: 'عقد العمل',
          fileName: 'contract.pdf',
          contentType: 'application/pdf',
          sizeBytes: 2048,
          status: 'active',
          uploadedAt: DateTime(2026, 12, 20),
          uploadedByName: 'مدير الموارد البشرية',
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeClass.dark(),
        locale: const Locale('ar'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: Scaffold(
          body: HrEmployeeDocumentsPanel(
            staffId: 'staff-1',
            canWrite: true,
            repository: repository,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(HrEmployeeStrings.uploadDocument), findsOneWidget);
    expect(find.text('عقد العمل'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}

class _Repository implements HrEmployeeDocumentsRepository {
  _Repository({this.documents = const []});

  final List<HrEmployeeDocument> documents;
  int loadCalls = 0;

  @override
  Future<List<HrEmployeeDocument>> load(String staffId) async {
    loadCalls++;
    return documents;
  }

  @override
  Future<void> upload({
    required String staffId,
    required String documentKey,
    required String title,
    required String fileName,
    required Uint8List bytes,
    DateTime? expiresOn,
    String? sourceReference,
  }) async {}

  @override
  Future<Uri> access(String documentId) async =>
      Uri.parse('https://private.test');

  @override
  Future<void> archive(String documentId) async {}
}
