import 'package:admin_app/core/services/supabase_service.dart';
import 'package:admin_app/features/payments/data/models/moyasar_control_status.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MoyasarReliabilityItem {
  const MoyasarReliabilityItem({
    required this.paymentId,
    required this.kind,
    required this.status,
    required this.amount,
    required this.currency,
    this.settlementCurrency,
    required this.updatedAt,
    this.orderId,
  });

  final String paymentId;
  final String? orderId;
  final String kind;
  final String status;
  final num amount;
  final String currency;
  final String? settlementCurrency;
  final DateTime? updatedAt;

  factory MoyasarReliabilityItem.fromJson(Map<String, dynamic> json) =>
      MoyasarReliabilityItem(
        paymentId: (json['payment_id'] ?? '').toString(),
        orderId: json['order_id']?.toString(),
        kind: (json['kind'] ?? '').toString(),
        status: (json['status'] ?? '').toString(),
        amount: (json['amount'] as num?) ?? 0,
        currency: (json['currency_code'] ?? 'SAR').toString(),
        updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()),
      );
}

class MoyasarReliabilityRepository {
  MoyasarReliabilityRepository({SupabaseClient? client})
    : _client = client ?? SupabaseService.client;

  final SupabaseClient _client;

  Future<MoyasarControlStatus> loadControlStatus() async {
    final response = await _client.functions.invoke('moyasar-admin-status');
    final value = response.data;
    if (response.status < 200 || response.status >= 300) {
      throw StateError('Payment runtime status unavailable');
    }
    if (value is! Map) throw StateError('Invalid payment control status');
    return MoyasarControlStatus.fromJson(Map<String, dynamic>.from(value));
  }

  Future<void> setSuspension({
    required bool suspended,
    required bool expectedSuspended,
    required String reason,
  }) async {
    await _client.rpc(
      'admin_set_moyasar_suspension',
      params: {'p_suspended': suspended, 'p_expected_suspended': expectedSuspended, 'p_reason': reason.trim()},
    );
  }

  Future<void> setMethod({
    required String code,
    required bool enabled,
    required bool expectedEnabled,
    required String reason,
  }) async {
    await _client.rpc(
      'admin_set_moyasar_method',
      params: {'p_code': code, 'p_enabled': enabled, 'p_expected_enabled': expectedEnabled, 'p_reason': reason.trim()},
    );
  }

  Future<List<Map<String, dynamic>>> loadControlAudit() async {
    final rows = await _client.rpc('admin_moyasar_control_audit');
    if (rows is! List) throw StateError('Invalid payment control audit');
    return [
      for (final row in rows)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  Future<List<MoyasarReliabilityItem>> load() async {
    final response = await _client.rpc('admin_moyasar_reliability_queue');
    if (response is! List) throw StateError('Invalid payment recovery queue');
    return [
      for (final row in response)
        if (row is Map)
          MoyasarReliabilityItem.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<MoyasarSettlementRow>> loadSettlements({
    int offset = 0,
    DateTime? dateFrom,
    DateTime? dateToExclusive,
    String? branchId,
  }) async {
    final response = await _client.rpc(
      'admin_moyasar_settlement_report',
      params: {
        'p_limit': 500,
        'p_offset': offset,
        'p_date_from': dateFrom?.toUtc().toIso8601String(),
        'p_date_to': dateToExclusive?.toUtc().toIso8601String(),
        'p_branch_id': branchId,
      },
    );
    if (response is! List) throw StateError('Invalid settlement report');
    return [
      for (final row in response)
        if (row is Map)
          MoyasarSettlementRow.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<List<MoyasarSettlementRow>> exportSettlements({
    DateTime? dateFrom,
    DateTime? dateToExclusive,
    String? branchId,
  }) async {
    final rows = <MoyasarSettlementRow>[];
    // Keep export memory and RPC work bounded. Never return a truncated report.
    for (var pageNumber = 0; pageNumber <= 100; pageNumber++) {
      final page = await loadSettlements(
        offset: rows.length,
        dateFrom: dateFrom,
        dateToExclusive: dateToExclusive,
        branchId: branchId,
      );
      if (page.length > 500 || rows.length + page.length > 50000) {
        throw StateError('Narrow the settlement export date range.');
      }
      rows.addAll(page);
      if (page.length < 500) return rows;
    }
    throw StateError('Settlement export did not terminate.');
  }

  Future<List<MoyasarUnsettledPayment>> loadUnsettled() async {
    final response = await _client.rpc('admin_moyasar_unsettled_payments');
    if (response is! List) throw StateError('Invalid unsettled payment report');
    return [
      for (final row in response)
        if (row is Map)
          MoyasarUnsettledPayment.fromJson(Map<String, dynamic>.from(row)),
    ];
  }

  Future<void> requestRecheck(String paymentId) async {
    await _client.rpc(
      'admin_request_moyasar_recheck',
      params: {'p_payment_id': paymentId},
    );
  }
}

class MoyasarSettlementRow {
  const MoyasarSettlementRow({
    required this.settlementId,
    required this.paymentId,
    required this.status,
    required this.lineType,
    required this.currency,
    required this.paymentAmountMinor,
    required this.netAmountMinor,
    required this.feeMinor,
    required this.taxMinor,
    required this.openIssues,
    this.settlementCurrency,
    this.branchId,
    this.branchCode,
    this.branchNameAr,
    this.branchNameEn,
    this.settlementAt,
    this.settlementNetMinor,
    this.settlementFeeMinor,
    this.settlementTaxMinor,
    this.settlementCount,
    this.openIssueKinds = const [],
    this.orderId,
    this.transactedAt,
  });

  final String settlementId;
  final String paymentId;
  final String? orderId;
  final String status;
  final String lineType;
  final String currency;
  final String? settlementCurrency;
  final int paymentAmountMinor;
  final int netAmountMinor;
  final int feeMinor;
  final int taxMinor;
  final int openIssues;
  final String? branchId;
  final String? branchCode;
  final String? branchNameAr;
  final String? branchNameEn;
  final DateTime? settlementAt;
  final int? settlementNetMinor;
  final int? settlementFeeMinor;
  final int? settlementTaxMinor;
  final int? settlementCount;
  final List<String> openIssueKinds;

  String get settlementCurrencyCode =>
      settlementCurrency?.trim().isNotEmpty == true
      ? settlementCurrency!.trim()
      : currency;
  final DateTime? transactedAt;

  String amountText(int minor) => formatMoyasarMinor(minor, currency);
  String settlementAmountText(int minor) =>
      formatMoyasarMinor(minor, settlementCurrencyCode);

  factory MoyasarSettlementRow.fromJson(Map<String, dynamic> row) =>
      MoyasarSettlementRow(
        settlementId: (row['settlement_id'] ?? '').toString(),
        paymentId: (row['payment_id'] ?? '').toString(),
        orderId: row['order_id']?.toString(),
        status: (row['settlement_status'] ?? '').toString(),
        lineType: (row['line_type'] ?? '').toString(),
        currency: (row['currency_code'] ?? '').toString(),
        settlementCurrency: row['settlement_currency']?.toString(),
        paymentAmountMinor: (row['payment_amount_minor'] as num?)?.toInt() ?? 0,
        netAmountMinor: (row['settlement_amount_minor'] as num?)?.toInt() ?? 0,
        feeMinor: (row['fee_minor'] as num?)?.toInt() ?? 0,
        taxMinor: (row['tax_minor'] as num?)?.toInt() ?? 0,
        openIssues: (row['open_issues'] as num?)?.toInt() ?? 0,
        branchId: row['branch_id']?.toString(),
        branchCode: row['branch_code']?.toString(),
        branchNameAr: row['branch_name_ar']?.toString(),
        branchNameEn: row['branch_name_en']?.toString(),
        settlementAt: DateTime.tryParse(
          (row['provider_created_at'] ?? '').toString(),
        ),
        settlementNetMinor: (row['settlement_amount_minor'] as num?)?.toInt(),
        settlementFeeMinor: (row['settlement_fee_minor'] as num?)?.toInt(),
        settlementTaxMinor: (row['settlement_tax_minor'] as num?)?.toInt(),
        settlementCount: (row['settlement_count'] as num?)?.toInt(),
        openIssueKinds: [
          for (final value in (row['open_issue_kinds'] as List? ?? const []))
            value.toString(),
        ],
        transactedAt: DateTime.tryParse(
          (row['transacted_at'] ?? '').toString(),
        ),
      );
}

String formatMoyasarMinor(int minor, String currency) {
  const three = {'BHD', 'IQD', 'JOD', 'KWD', 'LYD', 'OMR', 'TND'};
  const zero = {
    'BIF',
    'CLP',
    'DJF',
    'GNF',
    'ISK',
    'JPY',
    'KMF',
    'KRW',
    'PYG',
    'RWF',
    'UGX',
    'VND',
    'VUV',
    'XAF',
    'XOF',
    'XPF',
  };
  final code = currency.toUpperCase();
  final decimals = three.contains(code)
      ? 3
      : zero.contains(code)
      ? 0
      : 2;
  final factor = decimals == 3
      ? 1000
      : decimals == 0
      ? 1
      : 100;
  return (minor / factor).toStringAsFixed(decimals);
}

class MoyasarUnsettledPayment {
  const MoyasarUnsettledPayment({
    required this.paymentId,
    required this.amount,
    required this.currency,
    required this.createdAt,
    this.orderId,
  });
  final String paymentId;
  final String? orderId;
  final num amount;
  final String currency;
  final DateTime? createdAt;

  factory MoyasarUnsettledPayment.fromJson(Map<String, dynamic> row) =>
      MoyasarUnsettledPayment(
        paymentId: (row['payment_id'] ?? '').toString(),
        orderId: row['order_id']?.toString(),
        amount: (row['amount'] as num?) ?? 0,
        currency: (row['currency_code'] ?? '').toString(),
        createdAt: DateTime.tryParse((row['created_at'] ?? '').toString()),
      );
}
