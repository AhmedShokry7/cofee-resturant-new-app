import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/hr/documents/hr_employee_document.dart';
import 'package:admin_app/features/hr/documents/hr_employee_document_file_validator.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';

abstract interface class HrEmployeeDocumentStorage {
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required String cacheControl,
  });

  Future<void> remove({required String bucket, required String path});

  Future<String> createSignedUrl({
    required String bucket,
    required String path,
    required int expiresInSeconds,
  });
}

class _SupabaseHrEmployeeDocumentStorage implements HrEmployeeDocumentStorage {
  const _SupabaseHrEmployeeDocumentStorage(this._client);

  final SupabaseClient _client;

  @override
  Future<void> upload({
    required String bucket,
    required String path,
    required Uint8List bytes,
    required String contentType,
    required String cacheControl,
  }) async {
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            cacheControl: cacheControl,
            upsert: false,
          ),
        );
  }

  @override
  Future<void> remove({required String bucket, required String path}) async {
    await _client.storage.from(bucket).remove([path]);
  }

  @override
  Future<String> createSignedUrl({
    required String bucket,
    required String path,
    required int expiresInSeconds,
  }) => _client.storage.from(bucket).createSignedUrl(path, expiresInSeconds);
}

class SupabaseHrEmployeeDocumentsRepository
    implements HrEmployeeDocumentsRepository {
  SupabaseHrEmployeeDocumentsRepository({
    SupabaseClient? client,
    HrEmployeeDocumentStorage? storage,
  }) : _client = client ?? SupabaseService.client,
       _storage =
           storage ??
           _SupabaseHrEmployeeDocumentStorage(client ?? SupabaseService.client);

  static const _bucket = 'hr-private-documents';
  static const _legacyBucket = 'hr-employee-documents';
  static const _privateBuckets = {_bucket, _legacyBucket};
  static const _maxBytes = 20 * 1024 * 1024;
  static const _signedUrlSeconds = 90;
  // Keep cached responses from extending access beyond a signed URL expiry.
  static const _privateDocumentCacheControl = '0';

  final SupabaseClient _client;
  final HrEmployeeDocumentStorage _storage;

  @override
  Future<List<HrEmployeeDocument>> load(String staffId) async {
    final raw = await _client.rpc<Object?>(
      'admin_hr_employee_documents',
      params: {'p_staff_id': staffId},
    );
    final sourceRows = switch (raw) {
      List<dynamic> rows => rows,
      Map<dynamic, dynamic> value when value['documents'] is List =>
        value['documents'] as List<dynamic>,
      _ => null,
    };
    if (sourceRows == null) {
      throw const FormatException('Invalid employee document history');
    }

    final rows = sourceRows
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    rows.sort(_compareDocumentsNewestFirst);

    return rows
        .map((row) {
          final key = _documentKey(row);
          final createdAt = row['uploaded_at'] ?? row['created_at'];
          final title = '${row['title'] ?? ''}'.trim();
          final normalized = <String, dynamic>{
            ...row,
            'document_key': key,
            'file_name': _fileName(row, title),
            'uploaded_at': createdAt,
          };
          return HrEmployeeDocument.fromJson(normalized);
        })
        .toList(growable: false);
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
  }) async {
    if (bytes.isEmpty || bytes.length > _maxBytes) {
      throw StateError('The document must be between 1 byte and 20 MB.');
    }
    if (documentKey.trim().isEmpty || documentKey.trim().length > 60) {
      throw const FormatException(
        'Document category must be 1 to 60 characters.',
      );
    }
    if ((sourceReference ?? '').trim().isNotEmpty) {
      throw UnsupportedError(
        'The connected HR document API does not store source references.',
      );
    }
    final safeTitle = title.trim();
    if (safeTitle.isEmpty || safeTitle.length > 120) {
      throw const FormatException(
        'Document title must be 1 to 120 characters.',
      );
    }
    final contentType = hrEmployeeDocumentContentType(fileName, bytes);

    final started = await _client.rpc<Object?>(
      'admin_hr_begin_employee_document',
      params: {
        'p_staff_id': staffId,
        'p_title': safeTitle,
        'p_category': documentKey,
        'p_contract_id': null,
        'p_content_type': contentType,
        'p_size_bytes': bytes.length,
      },
    );
    if (started is! Map || started['id'] is! String) {
      throw const FormatException('Invalid employee document upload ticket');
    }

    final documentId = started['id'] as String;
    if (started['bucket'] != _bucket || started['object_path'] is! String) {
      await _cancelUpload(documentId);
      throw const FormatException('Invalid employee document upload ticket');
    }
    final bucket = started['bucket'] as String;
    final path = started['object_path'] as String;
    if (!_isUploadPathForStaff(path, staffId)) {
      await _cancelUpload(documentId);
      throw const FormatException('Invalid employee document storage path');
    }

    var objectUploaded = false;
    var documentCompleted = false;
    try {
      await _storage.upload(
        bucket: bucket,
        path: path,
        bytes: bytes,
        contentType: contentType,
        cacheControl: _privateDocumentCacheControl,
      );
      objectUploaded = true;
      await _client.rpc<Object?>(
        'admin_hr_complete_employee_document',
        params: {'p_id': documentId},
      );
      documentCompleted = true;

      if (expiresOn != null) {
        await _client.rpc<Object?>(
          'admin_hr_set_employee_document_expiry',
          params: {'p_id': documentId, 'p_expires_on': _date(expiresOn)},
        );
      }
    } catch (_) {
      if (!documentCompleted) {
        if (objectUploaded) {
          try {
            await _storage.remove(bucket: bucket, path: path);
          } catch (_) {
            // Cleanup is best-effort. The server's upload state and Storage
            // policies still prevent an incomplete object from being read.
          }
        }
        await _cancelUpload(documentId);
      }
      rethrow;
    }
  }

  @override
  Future<Uri> access(String documentId) async {
    final raw = await _client.rpc<Object?>(
      'admin_hr_employee_document_path',
      params: {'p_id': documentId},
    );
    if (raw is! Map ||
        !_privateBuckets.contains(raw['bucket']) ||
        raw['object_path'] is! String) {
      throw const FormatException('Invalid private employee document access');
    }
    final bucket = raw['bucket'] as String;
    final path = raw['object_path'] as String;
    if (!_isDocumentPath(path)) {
      throw const FormatException('Invalid employee document storage path');
    }
    final signed = await _storage.createSignedUrl(
      bucket: bucket,
      path: path,
      expiresInSeconds: _signedUrlSeconds,
    );
    final uri = Uri.tryParse(signed);
    if (uri == null || !uri.hasScheme) {
      throw const FormatException('Invalid private document URL');
    }
    return uri;
  }

  @override
  Future<void> archive(String documentId) async {
    await _client.rpc<Object?>(
      'admin_hr_archive_employee_document',
      params: {'p_id': documentId},
    );
  }

  Future<void> _cancelUpload(String documentId) async {
    try {
      await _client.rpc<Object?>(
        'admin_hr_cancel_employee_document_upload',
        params: {'p_id': documentId},
      );
    } catch (_) {
      // Preserve the first failure. The incomplete row remains visible to
      // authorized HR for recovery if server cleanup cannot be confirmed.
    }
  }

  static String _documentKey(Map<String, dynamic> row) {
    final key = '${row['document_key'] ?? row['category'] ?? 'other'}'.trim();
    return key.isEmpty ? 'other' : key;
  }

  static String _fileName(Map<String, dynamic> row, String title) {
    final supplied = '${row['file_name'] ?? ''}'.trim();
    if (supplied.isNotEmpty) return supplied;
    final extension = switch ('${row['content_type'] ?? ''}') {
      'application/pdf' => 'pdf',
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      _ => 'file',
    };
    final base = title.isEmpty ? 'document' : title;
    return base.toLowerCase().endsWith('.$extension')
        ? base
        : '$base.$extension';
  }

  static int _compareDocumentsNewestFirst(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
  ) {
    final aDate = DateTime.tryParse(
      '${a['uploaded_at'] ?? a['created_at'] ?? ''}',
    );
    final bDate = DateTime.tryParse(
      '${b['uploaded_at'] ?? b['created_at'] ?? ''}',
    );
    if (aDate != null && bDate != null) {
      final byDate = bDate.compareTo(aDate);
      if (byDate != 0) return byDate;
    }
    return '${b['id'] ?? ''}'.compareTo('${a['id'] ?? ''}');
  }

  static bool _isUploadPathForStaff(String path, String staffId) =>
      path.startsWith('$staffId/') &&
      RegExp(r'^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}$').hasMatch(path);

  static bool _isDocumentPath(String path) => RegExp(
    r'^[0-9a-fA-F-]{36}/[0-9a-fA-F-]{36}(\.(pdf|jpg|jpeg|png))?$',
    caseSensitive: false,
  ).hasMatch(path);

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
