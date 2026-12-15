import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:admin_app/core/services/product_excel_service.dart';

enum BankDateOrder { automatic, dayFirst, monthFirst }

class BankColumnMapping {
  const BankColumnMapping({
    this.date,
    this.reference,
    this.description,
    this.amount,
    this.credit,
    this.debit,
    this.currency,
    this.balance,
    this.dateOrder = BankDateOrder.automatic,
  });

  final int? date;
  final int? reference;
  final int? description;
  final int? amount;
  final int? credit;
  final int? debit;
  final int? currency;
  final int? balance;
  final BankDateOrder dateOrder;

  bool get hasAmount => amount != null || credit != null || debit != null;

  BankColumnMapping copyWith({
    int? date,
    int? reference,
    int? description,
    int? amount,
    int? credit,
    int? debit,
    int? currency,
    int? balance,
    BankDateOrder? dateOrder,
    bool clearDate = false,
    bool clearReference = false,
    bool clearDescription = false,
    bool clearAmount = false,
    bool clearCredit = false,
    bool clearDebit = false,
    bool clearCurrency = false,
    bool clearBalance = false,
  }) => BankColumnMapping(
    date: clearDate ? null : date ?? this.date,
    reference: clearReference ? null : reference ?? this.reference,
    description: clearDescription ? null : description ?? this.description,
    amount: clearAmount ? null : amount ?? this.amount,
    credit: clearCredit ? null : credit ?? this.credit,
    debit: clearDebit ? null : debit ?? this.debit,
    currency: clearCurrency ? null : currency ?? this.currency,
    balance: clearBalance ? null : balance ?? this.balance,
    dateOrder: dateOrder ?? this.dateOrder,
  );
}

class BankStatementRowPreview {
  const BankStatementRowPreview({
    required this.rowNumber,
    required this.transactionAt,
    required this.reference,
    required this.description,
    required this.currency,
    required this.amountMinor,
    required this.balanceMinor,
    required this.errors,
    required this.duplicate,
  });

  final int rowNumber;
  final DateTime? transactionAt;
  final String? reference;
  final String? description;
  final String currency;
  final int? amountMinor;
  final int? balanceMinor;
  final List<String> errors;
  final bool duplicate;

  bool get valid => errors.isEmpty;

  Map<String, Object?> toRpcJson() => {
    'row_number': rowNumber,
    'transaction_at': transactionAt?.toUtc().toIso8601String(),
    'reference': reference,
    'description': description,
    'currency_code': currency,
    'amount_minor': amountMinor,
    'balance_minor': balanceMinor,
  };
}

class BankStatementPreview {
  const BankStatementPreview({
    required this.fileName,
    required this.sha256,
    required this.headers,
    required this.rawRows,
    required this.mapping,
    required this.rows,
    required this.defaultCurrency,
  });

  final String fileName;
  final String sha256;
  final List<String> headers;
  final List<List<String>> rawRows;
  final BankColumnMapping mapping;
  final List<BankStatementRowPreview> rows;
  final String defaultCurrency;

  int get duplicateCount => rows.where((row) => row.duplicate).length;
  int get invalidCount => rows.where((row) => !row.valid).length;
  bool get canImport => rows.isNotEmpty && invalidCount == 0;

  factory BankStatementPreview.decode({
    required String fileName,
    required Uint8List bytes,
    required String defaultCurrency,
  }) {
    if (bytes.length > 10 * 1024 * 1024) {
      throw const FormatException('statement_file_too_large');
    }
    final extension = fileName.split('.').last.toLowerCase();
    final matrix = extension == 'xlsx'
        ? ProductExcelService.parseWorkbook(bytes)
        : extension == 'csv'
        ? parseCsv(utf8.decode(bytes, allowMalformed: false))
        : throw const FormatException('statement_file_type');
    if (matrix.length < 2 || matrix.length > 5001) {
      throw const FormatException('statement_row_count');
    }
    final headers = matrix.first.map((value) => value.trim()).toList();
    if (headers.isEmpty || headers.length > 100) {
      throw const FormatException('statement_headers');
    }
    final raw = matrix
        .skip(1)
        .where((row) => row.any((cell) => cell.trim().isNotEmpty))
        .map((row) => List<String>.from(row))
        .toList(growable: false);
    if (raw.isEmpty || raw.length > 5000) {
      throw const FormatException('statement_row_count');
    }
    final digest = crypto.sha256.convert(bytes).toString();
    final mapping = suggestMapping(headers);
    return BankStatementPreview(
      fileName: fileName.split(RegExp(r'[/\\]')).last,
      sha256: digest,
      headers: headers,
      rawRows: raw,
      mapping: mapping,
      rows: validate(raw, mapping, defaultCurrency),
      defaultCurrency: defaultCurrency,
    );
  }

  BankStatementPreview remap(BankColumnMapping value, String currency) =>
      BankStatementPreview(
        fileName: fileName,
        sha256: sha256,
        headers: headers,
        rawRows: rawRows,
        mapping: value,
        rows: validate(rawRows, value, currency),
        defaultCurrency: currency,
      );

  static BankColumnMapping suggestMapping(List<String> headers) {
    int? index(Set<String> aliases) {
      final normalized = headers.map(_normalizeHeader).toList();
      final found = normalized.indexWhere(aliases.contains);
      return found < 0 ? null : found;
    }

    return BankColumnMapping(
      date: index({
        'date',
        'transactiondate',
        'bookingdate',
        'valuedate',
        'تاريخ',
        'تاريخالعملية',
        'تاريخالحركة',
        'تاريخالقيد',
      }),
      reference: index({
        'reference',
        'transactionreference',
        'transactionid',
        'ref',
        'رقمالمرجع',
        'رقمالعملية',
        'المرجع',
      }),
      description: index({
        'description',
        'details',
        'narrative',
        'memo',
        'الوصف',
        'البيان',
        'تفاصيل',
        'الشرح',
      }),
      amount: index({'amount', 'transactionamount', 'المبلغ', 'قيمةالعملية'}),
      credit: index({
        'credit',
        'deposit',
        'creditamount',
        'إيداع',
        'دائن',
        'المبلغالدائن',
        'الإيداع',
      }),
      debit: index({
        'debit',
        'withdrawal',
        'debitamount',
        'سحب',
        'مدين',
        'المبلغالمدين',
        'الخصم',
      }),
      currency: index({'currency', 'currencycode', 'العملة', 'رمزالعملة'}),
      balance: index({'balance', 'runningbalance', 'الرصيد', 'الرصيدالجاري'}),
    );
  }

  static List<BankStatementRowPreview> validate(
    List<List<String>> rows,
    BankColumnMapping mapping,
    String defaultCurrency,
  ) {
    final seen = <String>{};
    final output = <BankStatementRowPreview>[];
    String cell(List<String> row, int? column) =>
        column == null || column < 0 || column >= row.length
        ? ''
        : row[column].trim();
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      final errors = <String>[];
      DateTime? date;
      try {
        date = parseBankDate(cell(row, mapping.date), order: mapping.dateOrder);
      } on FormatException {
        errors.add('date');
      }
      if (mapping.date == null) errors.add('date_mapping');
      if (!mapping.hasAmount) errors.add('amount_mapping');
      final currency = cell(row, mapping.currency).toUpperCase().isEmpty
          ? defaultCurrency.toUpperCase()
          : cell(row, mapping.currency).toUpperCase();
      int? amount;
      try {
        if (mapping.amount != null) {
          amount = parseMinorUnits(cell(row, mapping.amount), currency);
        } else {
          final credit = cell(row, mapping.credit);
          final debit = cell(row, mapping.debit);
          if (credit.isNotEmpty && debit.isNotEmpty) {
            final creditMinor = credit.isEmpty
                ? 0
                : parseMinorUnits(credit, currency);
            final debitMinor = debit.isEmpty
                ? 0
                : parseMinorUnits(debit, currency);
            if (creditMinor != 0 && debitMinor != 0) {
              throw const FormatException('amount');
            }
            amount = creditMinor > 0 ? creditMinor : -debitMinor;
          } else if (credit.isNotEmpty) {
            amount = parseMinorUnits(credit, currency).abs();
          } else if (debit.isNotEmpty) {
            amount = -parseMinorUnits(debit, currency).abs();
          } else {
            throw const FormatException('amount');
          }
        }
        if (amount == 0) throw const FormatException('amount');
      } on FormatException {
        errors.add('amount');
      }
      int? balance;
      final rawBalance = cell(row, mapping.balance);
      if (rawBalance.isNotEmpty) {
        try {
          balance = parseMinorUnits(rawBalance, currency);
        } on FormatException {
          errors.add('balance');
        }
      }
      if (!RegExp(r'^[A-Z]{3}$').hasMatch(currency)) errors.add('currency');
      final reference = cell(row, mapping.reference);
      final description = cell(row, mapping.description);
      final isDuplicate =
          date != null &&
          amount != null &&
          (reference.isNotEmpty || balance != null) &&
          !seen.add('$date|$currency|$amount|$reference|$balance');
      output.add(
        BankStatementRowPreview(
          rowNumber: index + 2,
          transactionAt: date,
          reference: reference.isEmpty ? null : reference,
          description: description.isEmpty ? null : description,
          currency: currency,
          amountMinor: amount,
          balanceMinor: balance,
          errors: errors,
          duplicate: isDuplicate,
        ),
      );
    }
    return output;
  }
}

int parseMinorUnits(String input, String currency) {
  var value = _normalizeDigits(input.trim())
      .replaceAll('٫', '.')
      .replaceAll('٬', '')
      .replaceAll(',', '')
      .replaceAll(
        RegExp(r'\s|ر\.س|SAR|ر\.ع|د\.ك|د\.ب|OMR|KWD|BHD', caseSensitive: false),
        '',
      );
  var negative = false;
  if (value.startsWith('(') && value.endsWith(')')) {
    negative = true;
    value = value.substring(1, value.length - 1);
  }
  if (value.startsWith('-') || value.startsWith('−')) {
    negative = true;
    value = value.substring(1);
  } else if (value.startsWith('+')) {
    value = value.substring(1);
  }
  if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value)) {
    throw const FormatException('invalid_money');
  }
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
  final decimals = three.contains(currency.toUpperCase())
      ? 3
      : zero.contains(currency.toUpperCase())
      ? 0
      : 2;
  final parts = value.split('.');
  final whole = BigInt.parse(parts[0]);
  var fraction = parts.length == 1 ? '' : parts[1];
  if (fraction.length > decimals &&
      fraction.substring(decimals).split('').any((digit) => digit != '0')) {
    throw const FormatException('currency_precision');
  }
  fraction = fraction
      .substring(0, fraction.length.clamp(0, decimals).toInt())
      .padRight(decimals, '0');
  final factor = BigInt.from(10).pow(decimals);
  final minor =
      whole * factor +
      (fraction.isEmpty ? BigInt.zero : BigInt.parse(fraction));
  final signed = negative ? -minor : minor;
  if (signed < BigInt.from(-9007199254740991) ||
      signed > BigInt.from(9007199254740991)) {
    throw const FormatException('money_overflow');
  }
  return signed.toInt();
}

DateTime parseBankDate(
  String input, {
  BankDateOrder order = BankDateOrder.automatic,
}) {
  final value = _normalizeDigits(input.trim());
  final iso = DateTime.tryParse(value);
  if (iso != null) return iso;
  final match = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$')
      .firstMatch(value);
  if (match == null) throw const FormatException('invalid_date');
  final first = int.parse(match.group(1)!);
  final second = int.parse(match.group(2)!);
  if (first <= 12 && second <= 12 && order == BankDateOrder.automatic) {
    throw const FormatException('ambiguous_date');
  }
  final day = first > 12
      ? first
      : second > 12
      ? second
      : order == BankDateOrder.monthFirst
      ? second
      : first;
  final month = first > 12
      ? second
      : second > 12
      ? first
      : order == BankDateOrder.monthFirst
      ? first
      : second;
  final date = DateTime(int.parse(match.group(3)!), month, day);
  if (date.month != month || date.day != day) {
    throw const FormatException('invalid_date');
  }
  return date;
}

List<List<String>> parseCsv(String input) {
  final source = input.startsWith('\uFEFF') ? input.substring(1) : input;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < source.length; i++) {
    final char = source[i];
    if (quoted) {
      if (char == '"' && i + 1 < source.length && source[i + 1] == '"') {
        cell.write('"');
        i++;
      } else if (char == '"') {
        quoted = false;
      } else {
        cell.write(char);
      }
    } else if (char == '"' && cell.isEmpty) {
      quoted = true;
    } else if (char == ',') {
      row.add(cell.toString());
      cell.clear();
    } else if (char == '\n' || char == '\r') {
      row.add(cell.toString());
      cell.clear();
      if (row.any((value) => value.isNotEmpty)) rows.add(row);
      row = <String>[];
      if (char == '\r' && i + 1 < source.length && source[i + 1] == '\n') i++;
    } else {
      cell.write(char);
    }
  }
  if (quoted) throw const FormatException('unterminated_csv_quote');
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}

String _normalizeHeader(String value) =>
    _normalizeDigits(value.toLowerCase())
        .replaceAll(RegExp(r'[\s_\-()（）:/]+'), '');

String _normalizeDigits(String value) {
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final output = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final easternIndex = eastern.indexOf(char);
    final persianIndex = persian.indexOf(char);
    output.write(
      easternIndex >= 0
          ? easternIndex
          : persianIndex >= 0
          ? persianIndex
          : char,
    );
  }
  return output.toString();
}
