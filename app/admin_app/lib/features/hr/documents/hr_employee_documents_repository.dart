import 'dart:typed_data';

import 'package:admin_app/features/hr/documents/hr_employee_document.dart';

abstract interface class HrEmployeeDocumentsRepository {
  Future<List<HrEmployeeDocument>> load(String staffId);

  Future<void> upload({
    required String staffId,
    required String documentKey,
    required String title,
    required String fileName,
    required Uint8List bytes,
    DateTime? expiresOn,
    String? sourceReference,
  });

  Future<Uri> access(String documentId);

  Future<void> archive(String documentId);
}
