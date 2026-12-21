import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/documents/hr_employee_document.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_cubit.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';

void main() {
  test('loads versions and refreshes after upload and archive', () async {
    final repository = _Repository();
    final cubit = HrEmployeeDocumentsCubit(repository: repository);
    await cubit.load('staff-1');
    expect(cubit.state.documents, hasLength(1));
    expect(cubit.state.documents.single.status, 'active');

    final uploaded = await cubit.upload(
      staffId: 'staff-1',
      documentKey: 'employment_contract',
      title: 'Employment contract',
      fileName: 'contract.pdf',
      bytes: Uint8List.fromList([1, 2, 3]),
    );
    expect(uploaded, isTrue);
    expect(repository.uploadedStaffId, 'staff-1');
    expect(cubit.state.documents, hasLength(2));

    final uri = await cubit.access('document-2');
    expect(uri, Uri.parse('https://private.test/document-2'));
    expect(await cubit.archive('staff-1', 'document-2'), isTrue);
    expect(repository.archivedId, 'document-2');
    expect(cubit.state.documents.last.status, 'archived');
    await cubit.close();
  });

  test(
    'keeps a server failure visible when document upload is denied',
    () async {
      final repository = _Repository()..denyUpload = true;
      final cubit = HrEmployeeDocumentsCubit(repository: repository);
      final saved = await cubit.upload(
        staffId: 'staff-1',
        documentKey: 'identity',
        title: 'Identity',
        fileName: 'identity.pdf',
        bytes: Uint8List.fromList([1]),
      );
      expect(saved, isFalse);
      expect(cubit.state.saving, isFalse);
      expect(cubit.state.errorMessage, isNotNull);
      await cubit.close();
    },
  );
}

class _Repository implements HrEmployeeDocumentsRepository {
  bool denyUpload = false;
  bool _uploaded = false;
  String? uploadedStaffId;
  String? archivedId;
  bool _archived = false;

  List<HrEmployeeDocument> _documents() => [
    if (_uploaded)
      const HrEmployeeDocument(
        id: 'document-1',
        staffId: 'staff-1',
        documentKey: 'employment_contract',
        version: 1,
        title: 'Employment contract',
        fileName: 'contract-old.pdf',
        contentType: 'application/pdf',
        sizeBytes: 100,
        status: 'superseded',
        uploadedAt: null,
      ),
    HrEmployeeDocument(
      id: 'document-2',
      staffId: 'staff-1',
      documentKey: 'employment_contract',
      version: _uploaded ? 2 : 1,
      title: 'Employment contract',
      fileName: 'contract.pdf',
      contentType: 'application/pdf',
      sizeBytes: 120,
      status: _archived ? 'archived' : 'active',
      uploadedAt: DateTime.utc(2026),
    ),
  ];

  @override
  Future<List<HrEmployeeDocument>> load(String staffId) async => _documents();

  @override
  Future<void> upload({
    required String staffId,
    required String documentKey,
    required String title,
    required String fileName,
    required Uint8List bytes,
    DateTime? expiresOn,
    String? sourceReference,
  }) async {
    uploadedStaffId = staffId;
    if (denyUpload) throw StateError('Permission denied');
    _uploaded = true;
  }

  @override
  Future<Uri> access(String documentId) async =>
      Uri.parse('https://private.test/$documentId');

  @override
  Future<void> archive(String documentId) async {
    archivedId = documentId;
    _archived = true;
  }
}
