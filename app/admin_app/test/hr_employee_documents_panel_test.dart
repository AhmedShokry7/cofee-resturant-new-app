import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/documents/hr_employee_document.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_panel.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';
import 'package:admin_app/features/hr/presentation/strings/hr_employee_strings.dart';

void main() {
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
}

class _Repository implements HrEmployeeDocumentsRepository {
  @override
  Future<List<HrEmployeeDocument>> load(String staffId) async => const [];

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
