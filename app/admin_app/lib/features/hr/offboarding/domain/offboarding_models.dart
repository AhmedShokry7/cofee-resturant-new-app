class HrOffboardingPerson {
  const HrOffboardingPerson({
    required this.staffId,
    required this.name,
    required this.email,
  });

  final String staffId;
  final String name;
  final String email;

  factory HrOffboardingPerson.fromJson(Map<String, dynamic> json) =>
      HrOffboardingPerson(
        staffId: '${json['staff_id'] ?? ''}',
        name: '${json['full_name'] ?? ''}',
        email: '${json['email'] ?? ''}',
      );
}

class HrOffboardingStep {
  const HrOffboardingStep({
    required this.code,
    required this.status,
    this.ownerStaffId,
    this.ownerName,
    this.dueOn,
    this.note = '',
    this.doneByName,
    this.doneAt,
  });

  final String code;
  final String status;
  final String? ownerStaffId;
  final String? ownerName;
  final DateTime? dueOn;
  final String note;
  final String? doneByName;
  final DateTime? doneAt;

  factory HrOffboardingStep.fromJson(Map<String, dynamic> json) =>
      HrOffboardingStep(
        code: '${json['code'] ?? ''}',
        status: '${json['status'] ?? 'pending'}',
        ownerStaffId: _optional(json['owner_staff_id']),
        ownerName: _optional(json['owner_name']),
        dueOn: _date(json['due_on']),
        note: '${json['note'] ?? ''}',
        doneByName: _optional(json['done_by_name']),
        doneAt: _date(json['done_at']),
      );
}

class HrOffboardingCase {
  const HrOffboardingCase({
    required this.caseId,
    required this.staffId,
    required this.staffName,
    required this.status,
    required this.employmentStatus,
    required this.steps,
    this.lastWorkingOn,
    this.settlementNote = '',
    this.requestedByName,
    this.finalizedByName,
    this.finalizedAt,
    this.cancelledNote = '',
    this.createdAt,
    this.settlements = const [],
    this.viewerStaffId,
  });

  final String caseId;
  final String staffId;
  final String staffName;
  final String status;
  final String employmentStatus;
  final DateTime? lastWorkingOn;
  final String settlementNote;
  final String? requestedByName;
  final String? finalizedByName;
  final DateTime? finalizedAt;
  final String cancelledNote;
  final DateTime? createdAt;
  final List<HrOffboardingStep> steps;
  final List<HrEmployeeSettlement> settlements;
  final String? viewerStaffId;

  bool get isOpen => status == 'open';
  bool get isClosed => status == 'closed';
  HrOffboardingStep? step(String code) {
    for (final item in steps) {
      if (item.code == code) return item;
    }
    return null;
  }

  factory HrOffboardingCase.fromJson(Map<String, dynamic> json) =>
      HrOffboardingCase(
        caseId: '${json['case_id'] ?? ''}',
        staffId: '${json['staff_id'] ?? ''}',
        staffName: '${json['staff_name'] ?? ''}',
        status: '${json['status'] ?? 'open'}',
        employmentStatus: '${json['employment_status'] ?? ''}',
        lastWorkingOn: _date(json['last_working_on']),
        settlementNote: '${json['settlement_note'] ?? ''}',
        requestedByName: _optional(json['requested_by_name']),
        finalizedByName: _optional(json['finalized_by_name']),
        finalizedAt: _date(json['finalized_at']),
        cancelledNote: '${json['cancelled_note'] ?? ''}',
        createdAt: _date(json['created_at']),
        steps: json['steps'] is List
            ? (json['steps'] as List)
                  .whereType<Map>()
                  .map(
                    (row) => HrOffboardingStep.fromJson(
                      Map<String, dynamic>.from(row),
                    ),
                  )
                  .toList(growable: false)
            : const [],
        settlements: json['settlements'] is List
            ? (json['settlements'] as List)
                  .whereType<Map>()
                  .map(
                    (row) => HrEmployeeSettlement.fromJson(
                      Map<String, dynamic>.from(row),
                    ),
                  )
                  .toList(growable: false)
            : const [],
        viewerStaffId: _optional(json['viewer_staff_id']),
      );
}

class HrSettlementPolicyOption {
  const HrSettlementPolicyOption({
    required this.id,
    required this.version,
    required this.currencyCode,
    required this.ruleDescription,
    required this.sourceReference,
  });

  final String id;
  final int version;
  final String currencyCode;
  final String ruleDescription;
  final String sourceReference;

  factory HrSettlementPolicyOption.fromJson(Map<String, dynamic> json) =>
      HrSettlementPolicyOption(
        id: '${json['id'] ?? ''}',
        version: int.tryParse('${json['version'] ?? ''}') ?? 0,
        currencyCode: '${json['currency_code'] ?? ''}',
        ruleDescription: '${json['rule_description'] ?? ''}',
        sourceReference: '${json['source_reference'] ?? ''}',
      );
}

class HrEmployeeSettlement {
  const HrEmployeeSettlement({
    required this.id,
    required this.version,
    required this.currencyCode,
    required this.items,
    required this.totalCredits,
    required this.totalDeductions,
    required this.netAmount,
    required this.note,
    required this.status,
    required this.preparedBy,
    required this.preparedByName,
    required this.reviewedBy,
    required this.reviewedByName,
    required this.reviewNote,
    required this.paidByName,
    required this.paidOn,
    required this.paymentReference,
  });

  final String id;
  final int version;
  final String currencyCode;
  final List<Map<String, dynamic>> items;
  final double totalCredits;
  final double totalDeductions;
  final double netAmount;
  final String note;
  final String status;
  final String? preparedBy;
  final String? preparedByName;
  final String? reviewedBy;
  final String? reviewedByName;
  final String reviewNote;
  final String? paidByName;
  final DateTime? paidOn;
  final String paymentReference;

  factory HrEmployeeSettlement.fromJson(Map<String, dynamic> json) =>
      HrEmployeeSettlement(
        id: '${json['id'] ?? ''}',
        version: int.tryParse('${json['version'] ?? ''}') ?? 0,
        currencyCode: '${json['currency_code'] ?? ''}',
        items: json['items'] is List
            ? (json['items'] as List)
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList(growable: false)
            : const [],
        totalCredits: double.tryParse('${json['total_credits'] ?? ''}') ?? 0,
        totalDeductions:
            double.tryParse('${json['total_deductions'] ?? ''}') ?? 0,
        netAmount: double.tryParse('${json['net_amount'] ?? ''}') ?? 0,
        note: '${json['note'] ?? ''}',
        status: '${json['status'] ?? ''}',
        preparedBy: _optional(json['prepared_by']),
        preparedByName: _optional(json['prepared_by_name']),
        reviewedBy: _optional(json['reviewed_by']),
        reviewedByName: _optional(json['reviewed_by_name']),
        reviewNote: '${json['review_note'] ?? ''}',
        paidByName: _optional(json['paid_by_name']),
        paidOn: _date(json['paid_on']),
        paymentReference: '${json['payment_reference'] ?? ''}',
      );
}

String? _optional(Object? value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}

DateTime? _date(Object? value) => value == null
    ? null
    : value is DateTime
    ? value
    : DateTime.tryParse(value.toString());
