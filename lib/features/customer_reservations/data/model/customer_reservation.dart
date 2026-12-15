import 'package:new_coffee/core/data/db_values.dart';
import 'package:new_coffee/core/locale/app_locale.dart';

class CustomerReservation {
  const CustomerReservation({
    required this.id,
    required this.branchId,
    this.tableId,
    this.spaceName,
    this.branchNameAr,
    this.branchNameEn,
    this.occasionName,
    this.occasionType,
    required this.status,
    required this.source,
    required this.reservedFor,
    this.requestedEndAt,
    this.reservedUntil,
    this.partySize,
    this.customerNote,
    this.adminNote,
    this.cancellationReason,
    this.reservationType = 'table',
    this.createdAt,
    this.customerCanCancel = true,
  });

  final String id;
  final String branchId;
  final String? tableId;
  final String? spaceName;
  final String? branchNameAr;
  final String? branchNameEn;

  /// Branch name in the current app language; falls back to the other
  /// language when the current one is missing, so a branch never shows
  /// the wrong-language name while a translation exists.
  String? get branchName {
    final localized = pickText((
      ar: branchNameAr ?? '',
      en: branchNameEn ?? '',
    ), isArabic: AppLocale.instance.isArabic);
    return localized.isEmpty ? null : localized;
  }

  final String? occasionName;
  final String? occasionType;
  final String status;
  final String source;
  final DateTime reservedFor;
  final DateTime? requestedEndAt;
  final DateTime? reservedUntil;
  final int? partySize;
  final String? customerNote;
  final String? adminNote;
  final String? cancellationReason;
  final String reservationType;
  final DateTime? createdAt;
  final bool customerCanCancel;

  factory CustomerReservation.fromJson(Map<String, dynamic> json) {
    return CustomerReservation(
      id: Db.text(json['id']),
      branchId: Db.text(json['branch_id']),
      tableId: Db.textOrNull(json['table_id']),
      spaceName: Db.textOrNull(json['table_name']),
      branchNameAr:
          Db.textOrNull(json['branch_name_ar']) ??
          Db.textOrNull(json['branch_name']),
      branchNameEn:
          Db.textOrNull(json['branch_name_en']) ??
          Db.textOrNull(json['branch_name']),
      occasionName: Db.textOrNull(json['occasion_name']),
      occasionType: Db.textOrNull(json['occasion_type']),
      status: Db.text(json['status'], 'pending'),
      source: Db.text(json['source'], 'customer'),
      reservedFor: Db.asDateTime(json['reserved_for']),
      requestedEndAt: Db.asDateTimeOrNull(
        json['requested_end_at'] ?? json['reserved_until'],
      ),
      reservedUntil: Db.asDateTimeOrNull(json['reserved_until']),
      partySize: json['party_size'] == null
          ? null
          : Db.asInt(json['party_size']),
      customerNote: Db.textOrNull(json['customer_note'] ?? json['note']),
      adminNote: Db.textOrNull(json['admin_note']),
      cancellationReason: Db.textOrNull(json['cancellation_reason']),
      reservationType: Db.text(json['reservation_type'], 'table'),
      createdAt: Db.asDateTimeOrNull(json['created_at']),
      customerCanCancel: json['customer_can_cancel'] != false,
    );
  }
}
