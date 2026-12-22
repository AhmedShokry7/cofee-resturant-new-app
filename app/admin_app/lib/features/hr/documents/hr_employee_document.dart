class HrEmployeeDocument {
  const HrEmployeeDocument({
    required this.id,
    required this.staffId,
    required this.documentKey,
    this.version,
    required this.title,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    required this.status,
    required this.uploadedAt,
    this.expiresOn,
    this.sourceReference,
    this.uploadedByName,
    this.archivedAt,
    this.archivedByName,
  });

  final String id;
  final String staffId;
  final String documentKey;
  final int? version;
  final String title;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final String status;
  final DateTime? uploadedAt;
  final DateTime? expiresOn;
  final String? sourceReference;
  final String? uploadedByName;
  final DateTime? archivedAt;
  final String? archivedByName;

  factory HrEmployeeDocument.fromJson(Map<String, dynamic> json) =>
      HrEmployeeDocument(
        id: '${json['id'] ?? ''}',
        staffId: '${json['staff_id'] ?? ''}',
        documentKey: '${json['document_key'] ?? ''}',
        version: _positiveInt(json['version_no']),
        title: '${json['title'] ?? ''}',
        fileName: '${json['file_name'] ?? ''}',
        contentType: '${json['content_type'] ?? ''}',
        sizeBytes: _int(json['size_bytes']),
        status: '${json['status'] ?? ''}',
        uploadedAt: DateTime.tryParse('${json['uploaded_at'] ?? ''}'),
        expiresOn: DateTime.tryParse('${json['expires_on'] ?? ''}'),
        sourceReference: _text(json['source_reference']),
        uploadedByName: _text(json['uploaded_by_name']),
        archivedAt: DateTime.tryParse('${json['archived_at'] ?? ''}'),
        archivedByName: _text(json['archived_by_name']),
      );
}

int? _positiveInt(Object? value) {
  final parsed = value is num ? value.toInt() : int.tryParse('$value');
  return parsed != null && parsed > 0 ? parsed : null;
}

int _int(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

String? _text(Object? value) {
  final text = value == null ? '' : '$value'.trim();
  return text.isEmpty ? null : text;
}
