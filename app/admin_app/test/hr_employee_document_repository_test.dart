import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/documents/supabase_hr_employee_documents_repository.dart';

import 'helpers/stub_supabase_client.dart';

const _staffId = '6d500000-0000-4000-8000-000000000003';
const _documentId = '6d500000-0000-4000-8000-000000000004';
const _path = '$_staffId/$_documentId';

void main() {
  test(
    'maps the connected document RPC array without inventing versions',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_employee_documents': [
            {
              'id': _documentId,
              'staff_id': _staffId,
              'title': 'Employment contract',
              'category': 'employment_contract',
              'content_type': 'application/pdf',
              'size_bytes': 250,
              'status': 'ready',
              'created_at': '2026-12-21T12:00:00Z',
            },
            {
              'id': '6d500000-0000-4000-8000-000000000005',
              'staff_id': _staffId,
              'title': 'Employment contract',
              'category': 'employment_contract',
              'content_type': 'application/pdf',
              'size_bytes': 200,
              'status': 'ready',
              'created_at': '2026-12-20T12:00:00Z',
            },
            {
              'id': '6d500000-0000-4000-8000-000000000006',
              'staff_id': _staffId,
              'title': 'Identity',
              'category': 'identity',
              'content_type': 'image/jpeg',
              'size_bytes': 100,
              'status': 'archived',
              'created_at': '2026-12-19T12:00:00Z',
            },
          ],
        },
      );
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: _Storage(),
      );

      final documents = await repository.load(_staffId);

      expect(client.events, ['rpc:admin_hr_employee_documents']);
      expect(client.params['admin_hr_employee_documents'], {
        'p_staff_id': _staffId,
      });
      expect(documents.map((document) => document.version), [null, null, null]);
      expect(documents.map((document) => document.status), [
        'ready',
        'ready',
        'archived',
      ]);
      expect(documents.first.fileName, 'Employment contract.pdf');
    },
  );

  test(
    'keeps version history only when the database returns version fields',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_employee_documents': {
            'documents': [
              {
                'id': _documentId,
                'staff_id': _staffId,
                'document_key': 'employment_contract',
                'version_no': 2,
                'title': 'Employment contract',
                'file_name': 'contract-v2.pdf',
                'content_type': 'application/pdf',
                'size_bytes': 250,
                'status': 'active',
                'uploaded_at': '2026-12-21T12:00:00Z',
              },
            ],
          },
        },
      );
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: _Storage(),
      );

      final documents = await repository.load(_staffId);

      expect(documents.single.version, 2);
      expect(documents.single.status, 'active');
      expect(documents.single.fileName, 'contract-v2.pdf');
    },
  );

  test(
    'uploads through the private bucket and completes the server ticket',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_begin_employee_document': {
            'id': _documentId,
            'bucket': 'hr-private-documents',
            'object_path': _path,
          },
        },
      );
      final storage = _Storage();
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: storage,
      );

      await repository.upload(
        staffId: _staffId,
        documentKey: 'employment_contract',
        title: 'Employment contract',
        fileName: 'contract.pdf',
        bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2d]),
        expiresOn: DateTime(2027, 12, 31),
      );

      expect(client.events, [
        'rpc:admin_hr_begin_employee_document',
        'rpc:admin_hr_complete_employee_document',
        'rpc:admin_hr_set_employee_document_expiry',
      ]);
      expect(client.params['admin_hr_begin_employee_document'], {
        'p_staff_id': _staffId,
        'p_title': 'Employment contract',
        'p_category': 'employment_contract',
        'p_contract_id': null,
        'p_content_type': 'application/pdf',
        'p_size_bytes': 5,
      });
      expect(client.params['admin_hr_complete_employee_document'], {
        'p_id': _documentId,
      });
      expect(client.params['admin_hr_set_employee_document_expiry'], {
        'p_id': _documentId,
        'p_expires_on': '2027-12-31',
      });
      expect(storage.uploadedBucket, 'hr-private-documents');
      expect(storage.uploadedPath, _path);
      expect(storage.uploadedContentType, 'application/pdf');
      expect(storage.uploadedCacheControl, '0');
      expect(storage.removedPath, isNull);
    },
  );

  test(
    'removes an incomplete object and cancels its upload ticket on failure',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_begin_employee_document': {
            'id': _documentId,
            'bucket': 'hr-private-documents',
            'object_path': _path,
          },
        },
        errors: {
          'admin_hr_complete_employee_document': StateError('network failed'),
        },
      );
      final storage = _Storage();
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: storage,
      );

      await expectLater(
        repository.upload(
          staffId: _staffId,
          documentKey: 'identity',
          title: 'Identity',
          fileName: 'identity.pdf',
          bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2d]),
        ),
        throwsStateError,
      );

      expect(storage.removedPath, _path);
      expect(
        client.events.last,
        'rpc:admin_hr_cancel_employee_document_upload',
      );
      expect(client.params['admin_hr_cancel_employee_document_upload'], {
        'p_id': _documentId,
      });
    },
  );

  test(
    'creates a short lived signed URL through the private path RPC',
    () async {
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_employee_document_path': {
            'bucket': 'hr-private-documents',
            'object_path': _path,
          },
        },
      );
      final storage = _Storage()..signedUrl = 'https://files.example/signed';
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: storage,
      );

      final uri = await repository.access(_documentId);

      expect(uri, Uri.parse('https://files.example/signed'));
      expect(client.params['admin_hr_employee_document_path'], {
        'p_id': _documentId,
      });
      expect(storage.signedBucket, 'hr-private-documents');
      expect(storage.signedPath, _path);
      expect(storage.signedTtl, 90);
    },
  );

  test(
    'keeps legacy local document objects in their original private bucket',
    () async {
      const legacyPath = '$_staffId/$_documentId.pdf';
      final client = StubSupabaseFunctions(
        responses: {
          'admin_hr_employee_document_path': {
            'bucket': 'hr-employee-documents',
            'object_path': legacyPath,
          },
        },
      );
      final storage = _Storage();
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: storage,
      );

      await repository.access(_documentId);

      expect(storage.signedBucket, 'hr-employee-documents');
      expect(storage.signedPath, legacyPath);
    },
  );

  test('archives with the deployed p_id contract', () async {
    final client = StubSupabaseFunctions();
    final repository = SupabaseHrEmployeeDocumentsRepository(
      client: client,
      storage: _Storage(),
    );

    await repository.archive(_documentId);

    expect(client.events, ['rpc:admin_hr_archive_employee_document']);
    expect(client.params['admin_hr_archive_employee_document'], {
      'p_id': _documentId,
    });
  });

  test(
    'does not silently discard source references unsupported by the server',
    () async {
      final client = StubSupabaseFunctions();
      final repository = SupabaseHrEmployeeDocumentsRepository(
        client: client,
        storage: _Storage(),
      );

      await expectLater(
        repository.upload(
          staffId: _staffId,
          documentKey: 'other',
          title: 'Other',
          fileName: 'other.pdf',
          bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2d]),
          sourceReference: 'approved-policy-14',
        ),
        throwsUnsupportedError,
      );
      expect(client.events, isEmpty);
    },
  );
}

class _Storage implements HrEmployeeDocumentStorage {
  String? uploadedBucket;
  String? uploadedPath;
  String? uploadedContentType;
  String? uploadedCacheControl;
  String? removedPath;
  String? signedBucket;
  String? signedPath;
  int? signedTtl;
  String signedUrl = 'https://files.example/signed';

  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required String cacheControl,
  }) async {
    uploadedBucket = bucket;
    uploadedPath = path;
    uploadedContentType = contentType;
    uploadedCacheControl = cacheControl;
  }

  @override
  Future<void> remove({required String bucket, required String path}) async {
    removedPath = path;
  }

  @override
  Future<String> createSignedUrl({
    required String bucket,
    required String path,
    required int expiresInSeconds,
  }) async {
    signedBucket = bucket;
    signedPath = path;
    signedTtl = expiresInSeconds;
    return signedUrl;
  }
}
