import 'dart:typed_data';

String hrEmployeeDocumentContentType(String fileName, Uint8List bytes) {
  final extension = fileName.contains('.')
      ? fileName.split('.').last.toLowerCase()
      : '';
  final actualType = _signatureType(bytes);
  final expectedType = switch (extension) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    _ => throw const FormatException(
      'Only PDF, JPEG and PNG documents are supported.',
    ),
  };
  if (actualType != expectedType) {
    throw const FormatException(
      'The document contents do not match the selected file type.',
    );
  }
  return expectedType;
}

String? _signatureType(Uint8List bytes) {
  if (bytes.length >= 5 &&
      bytes[0] == 0x25 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x44 &&
      bytes[3] == 0x46 &&
      bytes[4] == 0x2d) {
    return 'application/pdf';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff) {
    return 'image/jpeg';
  }
  const pngSignature = <int>[0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (bytes.length >= pngSignature.length) {
    var matches = true;
    for (var index = 0; index < pngSignature.length; index++) {
      if (bytes[index] != pngSignature[index]) {
        matches = false;
        break;
      }
    }
    if (matches) return 'image/png';
  }
  return null;
}
