import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/features/hr/documents/hr_employee_document_file_validator.dart';

void main() {
  test('recognizes supported document signatures', () {
    expect(
      hrEmployeeDocumentContentType(
        'contract.pdf',
        Uint8List.fromList('%PDF-1.7'.codeUnits),
      ),
      'application/pdf',
    );
    expect(
      hrEmployeeDocumentContentType(
        'identity.jpeg',
        Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0]),
      ),
      'image/jpeg',
    );
    expect(
      hrEmployeeDocumentContentType(
        'certificate.png',
        Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
      ),
      'image/png',
    );
  });

  test('rejects extension mismatch and unsupported active file types', () {
    expect(
      () => hrEmployeeDocumentContentType(
        'identity.pdf',
        Uint8List.fromList([0xff, 0xd8, 0xff]),
      ),
      throwsFormatException,
    );
    expect(
      () => hrEmployeeDocumentContentType(
        'payload.html',
        Uint8List.fromList('<script>'.codeUnits),
      ),
      throwsFormatException,
    );
  });
}
