import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:admin_app/features/loyalty/data/loyalty_points_excel_service.dart';
import 'package:admin_app/features/loyalty/domain/entities/admin_loyalty_member.dart';

class LoyaltyPointsAdjustmentDraft {
  const LoyaltyPointsAdjustmentDraft({
    required this.rowNumber,
    required this.member,
    required this.pointsDelta,
    this.note,
  });

  final int rowNumber;
  final AdminLoyaltyMember member;
  final int pointsDelta;
  final String? note;
}

class LoyaltyPointsExcelRowError {
  const LoyaltyPointsExcelRowError({
    required this.rowNumber,
    required this.reason,
    this.customer,
  });

  final int rowNumber;
  final String reason;
  final String? customer;
}

class LoyaltyPointsExcelImport {
  const LoyaltyPointsExcelImport({
    required this.rowCount,
    required this.adjustments,
    required this.errors,
  });

  final int rowCount;
  final List<LoyaltyPointsAdjustmentDraft> adjustments;
  final List<LoyaltyPointsExcelRowError> errors;
}

/// Maps existing loyalty members to and from a points-adjustment workbook.
class LoyaltyPointsExcelMapper {
  LoyaltyPointsExcelMapper._();

  static List<List<String>> toRows(Iterable<AdminLoyaltyMember> members) => [
    LoyaltyPointsExcelService.headers,
    for (final member in members)
      <String>[
        member.userId,
        member.displayName,
        member.phone ?? '',
        member.email ?? '',
        '${member.pointsBalance}',
        '${member.lifetimePoints}',
        _tierLabel(member.tier),
        '',
        '',
      ],
  ];

  static LoyaltyPointsExcelImport fromRows(
    List<List<String>> rows, {
    required List<AdminLoyaltyMember> members,
  }) {
    if (rows.isEmpty) {
      return const LoyaltyPointsExcelImport(
        rowCount: 0,
        adjustments: <LoyaltyPointsAdjustmentDraft>[],
        errors: <LoyaltyPointsExcelRowError>[],
      );
    }

    final columns = <String, int>{};
    final header = rows.first;
    for (var index = 0; index < header.length; index++) {
      final key = _canonicalHeader(header[index]);
      if (key != null) columns[key] = index;
    }
    if (!columns.containsKey('points adjustment')) {
      throw FormatException(S.missingExcelColumn(_headerLabel('points adjustment')));
    }
    if (!columns.containsKey('customer id') &&
        !columns.containsKey('phone number') &&
        !columns.containsKey('email')) {
      throw FormatException(S.loyaltyExcelIdentifierRequired);
    }

    final byId = <String, AdminLoyaltyMember>{
      for (final member in members) member.userId: member,
    };
    final byPhone = <String, List<AdminLoyaltyMember>>{};
    final byEmail = <String, List<AdminLoyaltyMember>>{};
    for (final member in members) {
      final phone = _normalizePhone(member.phone ?? '');
      if (phone.isNotEmpty) {
        byPhone.putIfAbsent(phone, () => <AdminLoyaltyMember>[]).add(member);
      }
      final email = _normalizeEmail(member.email ?? '');
      if (email.isNotEmpty) {
        byEmail.putIfAbsent(email, () => <AdminLoyaltyMember>[]).add(member);
      }
    }

    final adjustments = <LoyaltyPointsAdjustmentDraft>[];
    final errors = <LoyaltyPointsExcelRowError>[];
    final seenMemberIds = <String>{};
    var rowCount = 0;

    for (var index = 1; index < rows.length; index++) {
      final row = rows[index];
      if (row.every((value) => value.trim().isEmpty)) continue;
      rowCount++;
      final rowNumber = index + 1;
      final rawDelta = _value(row, columns, 'points adjustment').trim();
      if (rawDelta.isEmpty) continue;

      final pointsDelta = _parseDelta(rawDelta);
      final customer = _firstNonEmpty([
        _value(row, columns, 'customer name'),
        _value(row, columns, 'phone number'),
        _value(row, columns, 'email'),
        _value(row, columns, 'customer id'),
      ]);
      if (pointsDelta == null ||
          pointsDelta < -1000000 ||
          pointsDelta > 1000000) {
        errors.add(
          LoyaltyPointsExcelRowError(
            rowNumber: rowNumber,
            customer: customer,
            reason: S.loyaltyExcelInvalidAdjustment,
          ),
        );
        continue;
      }
      if (pointsDelta == 0) continue;

      final identity = _resolveMember(
        row,
        columns,
        byId: byId,
        byPhone: byPhone,
        byEmail: byEmail,
      );
      if (identity.member == null) {
        errors.add(
          LoyaltyPointsExcelRowError(
            rowNumber: rowNumber,
            customer: customer,
            reason: identity.error ?? S.loyaltyExcelMemberNotFound,
          ),
        );
        continue;
      }

      final member = identity.member!;
      if (!seenMemberIds.add(member.userId)) {
        errors.add(
          LoyaltyPointsExcelRowError(
            rowNumber: rowNumber,
            customer: customer,
            reason: S.loyaltyExcelDuplicateMember,
          ),
        );
        continue;
      }

      final note = _value(row, columns, 'note').trim();
      if (note.length > 500) {
        errors.add(
          LoyaltyPointsExcelRowError(
            rowNumber: rowNumber,
            customer: customer,
            reason: S.loyaltyExcelNoteTooLong,
          ),
        );
        continue;
      }
      adjustments.add(
        LoyaltyPointsAdjustmentDraft(
          rowNumber: rowNumber,
          member: member,
          pointsDelta: pointsDelta,
          note: note.isEmpty ? null : note,
        ),
      );
    }

    return LoyaltyPointsExcelImport(
      rowCount: rowCount,
      adjustments: adjustments,
      errors: errors,
    );
  }

  static ({AdminLoyaltyMember? member, String? error}) _resolveMember(
    List<String> row,
    Map<String, int> columns, {
    required Map<String, AdminLoyaltyMember> byId,
    required Map<String, List<AdminLoyaltyMember>> byPhone,
    required Map<String, List<AdminLoyaltyMember>> byEmail,
  }) {
    final id = _value(row, columns, 'customer id').trim();
    final phone = _normalizePhone(_value(row, columns, 'phone number'));
    final email = _normalizeEmail(_value(row, columns, 'email'));
    final phoneMatches = phone.isEmpty ? null : byPhone[phone];
    final emailMatches = email.isEmpty ? null : byEmail[email];

    if (id.isNotEmpty) {
      final member = byId[id];
      if (member == null) {
        return (member: null, error: S.loyaltyExcelMemberNotFound);
      }
      if ((phone.isNotEmpty && _normalizePhone(member.phone ?? '') != phone) ||
          (email.isNotEmpty && _normalizeEmail(member.email ?? '') != email)) {
        return (member: null, error: S.loyaltyExcelIdentityMismatch);
      }
      return (member: member, error: null);
    }

    if (phoneMatches != null && phoneMatches.length > 1 ||
        emailMatches != null && emailMatches.length > 1) {
      return (member: null, error: S.loyaltyExcelAmbiguousMember);
    }
    if (phone.isNotEmpty && email.isNotEmpty) {
      if (phoneMatches == null || emailMatches == null) {
        return (member: null, error: S.loyaltyExcelMemberNotFound);
      }
      if (phoneMatches.single.userId != emailMatches.single.userId) {
        return (member: null, error: S.loyaltyExcelIdentityMismatch);
      }
      return (member: phoneMatches.single, error: null);
    }
    if (phone.isNotEmpty) {
      final matches = phoneMatches;
      if (matches == null) {
        return (member: null, error: S.loyaltyExcelMemberNotFound);
      }
      return (member: matches.single, error: null);
    }
    if (email.isNotEmpty) {
      final matches = emailMatches;
      if (matches == null) {
        return (member: null, error: S.loyaltyExcelMemberNotFound);
      }
      return (member: matches.single, error: null);
    }
    return (member: null, error: S.loyaltyExcelIdentifierRequired);
  }

  static String _value(
    List<String> row,
    Map<String, int> columns,
    String key,
  ) {
    final index = columns[key];
    if (index == null || index >= row.length) return '';
    return row[index];
  }

  static String? _canonicalHeader(String raw) {
    final value = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return const <String, String>{
          'customer id': 'customer id',
          'customer name': 'customer name',
          'phone': 'phone number',
          'phone number': 'phone number',
          'mobile': 'phone number',
          'email': 'email',
          'email address': 'email',
          'current points balance': 'current points balance',
          'points balance': 'current points balance',
          'lifetime points earned': 'lifetime points',
          'lifetime points': 'lifetime points',
          'membership tier': 'tier',
          'tier': 'tier',
          'points adjustment': 'points adjustment',
          'adjustment': 'points adjustment',
          'note': 'note',
          'المعرّف': 'customer id',
          'معرّف العميل': 'customer id',
          'معرف العميل': 'customer id',
          'اسم العميل': 'customer name',
          'رقم الهاتف': 'phone number',
          'الهاتف': 'phone number',
          'البريد الإلكتروني': 'email',
          'البريد الالكتروني': 'email',
          'رصيد النقاط الحالي': 'current points balance',
          'رصيد النقاط': 'current points balance',
          'إجمالي النقاط المكتسبة': 'lifetime points',
          'اجمالي النقاط المكتسبة': 'lifetime points',
          'مستوى العضوية': 'tier',
          'تعديل النقاط': 'points adjustment',
          'فرق النقاط': 'points adjustment',
          'ملاحظة': 'note',
        }[value];
  }

  static String _headerLabel(String key) => key == 'points adjustment'
      ? (LoyaltyPointsExcelService.headers[7])
      : key;

  static int? _parseDelta(String value) {
    final normalized = normalizeDigits(
      value.trim().replaceAll(',', '').replaceAll('٬', '').replaceAll('−', '-'),
    );
    return int.tryParse(normalized);
  }

  static String _normalizeEmail(String value) => value.trim().toLowerCase();

  static String _normalizePhone(String value) => normalizeDigits(
    value.trim(),
  ).replaceAll(RegExp(r'[^0-9]'), '');

  static String _firstNonEmpty(Iterable<String> values) => values
      .map((value) => value.trim())
      .firstWhere((value) => value.isNotEmpty, orElse: () => '');

  static String _tierLabel(String value) => switch (value) {
    'bronze' => S.loyaltyTierBronze,
    'silver' => S.loyaltyTierSilver,
    'gold' => S.loyaltyTierGold,
    'platinum' => S.loyaltyTierPlatinum,
    _ => value,
  };
}
