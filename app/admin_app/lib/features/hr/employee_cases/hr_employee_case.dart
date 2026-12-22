class HrEmployeeCaseRecord {
  const HrEmployeeCaseRecord({
    required this.id,
    required this.staffId,
    required this.recordType,
    required this.recordedOn,
    required this.title,
    required this.details,
    required this.sourceReference,
    required this.status,
    required this.resolutionNote,
    required this.createdBy,
    required this.createdByName,
    required this.closedBy,
    required this.closedByName,
    required this.closedAt,
  });

  final String id;
  final String staffId;
  final String recordType;
  final DateTime recordedOn;
  final String title;
  final String details;
  final String sourceReference;
  final String status;
  final String resolutionNote;
  final String? createdBy;
  final String? createdByName;
  final String? closedBy;
  final String? closedByName;
  final DateTime? closedAt;

  factory HrEmployeeCaseRecord.fromJson(Map<String, dynamic> json) =>
      HrEmployeeCaseRecord(
        id: json['id']?.toString() ?? '',
        staffId: json['staff_id']?.toString() ?? '',
        recordType: json['record_type']?.toString() ?? '',
        recordedOn: DateTime.parse(json['recorded_on'].toString()),
        title: json['title']?.toString() ?? '',
        details: json['details']?.toString() ?? '',
        sourceReference: json['source_reference']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        resolutionNote: json['resolution_note']?.toString() ?? '',
        createdBy: json['created_by']?.toString(),
        createdByName: json['created_by_name']?.toString(),
        closedBy: json['closed_by']?.toString(),
        closedByName: json['closed_by_name']?.toString(),
        closedAt: json['closed_at'] == null
            ? null
            : DateTime.tryParse(json['closed_at'].toString()),
      );
}

class HrEmployeeCaseHistory {
  const HrEmployeeCaseHistory({
    required this.requestedBy,
    required this.records,
  });

  final String? requestedBy;
  final List<HrEmployeeCaseRecord> records;
}
