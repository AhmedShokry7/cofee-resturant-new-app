import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/hr/documents/hr_employee_document.dart';
import 'package:admin_app/features/hr/documents/hr_employee_document_file_validator.dart';
import 'package:admin_app/features/hr/documents/hr_employee_documents_repository.dart';

class SupabaseHrEmployeeDocumentsRepository
    implements HrEmployeeDocumentsRepository {
  SupabaseHrEmployeeDocumentsRepository([SupabaseClient? client])
    : _client = client ?? SupabaseService.client;

  static const _bucket = 'hr-employee-documents';
  static const _maxBytes = 10 * 1024 * 1024;
  final SupabaseClient _client;

  @override
  Future<List<HrEmployeeDocument>> load(String staffId) async {
    final raw = await _client.rpc<Object?>(
      'admin_hr_employee_documents',
      params: {'p_staff_id': staffId},
    );
    if (raw is! Map || raw['documents'] is! List) {
      throw const FormatException('Invalid employee document history');
    }
    return (raw['documents'] as List)
        .whereType<Map>()
        .map(
          (row) => HrEmployeeDocument.fromJson(Map<String, dynamic>.from(row)),
        )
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
      throw StateError('The document must be between 1 byte and 10 MB.');
    }
    final extension = _extension(fileName);
    final contentType = hrEmployeeDocumentContentType(fileName, bytes);
    final path =
        '$staffId/${_uuid()}.${extension == 'jpeg' ? 'jpg' : extension}';
    await _client.storage
        .from(_bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
    try {
      await _client.rpc<Object?>(
        'admin_hr_register_employee_document',
        params: {
          'p_staff_id': staffId,
          'p_document_key': documentKey,
          'p_title': title.trim(),
          'p_file_name': fileName,
          'p_content_type': contentType,
          'p_size_bytes': bytes.length,
          'p_storage_path': path,
          'p_expires_on': expiresOn == null ? null : _date(expiresOn),
          'p_source_reference': sourceReference?.trim() ?? '',
        },
      );
    } catch (_) {
      // The Storage policy permits cleanup only while no metadata row refers to
      // this object. If the RPC committed but its response was lost, deletion
      // is rejected and the retained document remains recoverable in history.
      try {
        await _client.storage.from(_bucket).remove([path]);
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<Uri> access(String documentId) async {
    final raw = await _client.rpc<Object?>(
      'admin_hr_employee_document_access',
      params: {'p_document_id': documentId},
    );
    if (raw is! Map || raw['storage_path'] is! String) {
      throw const FormatException('Invalid employee document access result');
    }
    final signed = await _client.storage
        .from(_bucket)
        .createSignedUrl('${raw['storage_path']}', 90);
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
      params: {'p_document_id': documentId},
    );
  }

  String _extension(String fileName) =>
      fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';

  String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  String _uuid() {
    final random = Random.secure();
    final time = DateTime.now().microsecondsSinceEpoch
        .toRadixString(16)
        .padLeft(16, '0')
        .substring(0, 16);
    final entropy = List.generate(
      4,
      (_) => random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
    ).join();
    final hex = '$time$entropy';
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '4${hex.substring(13, 16)}-8${hex.substring(17, 20)}-'
        '${hex.substring(20, 32)}';
  }
}
