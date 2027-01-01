class HrObligationSummary {
  const HrObligationSummary({
    required this.overdue,
    required this.next30,
    required this.next90,
    required this.cents30,
    required this.cents90,
  });
  final int overdue;
  final int next30;
  final int next90;
  final int cents30;
  final int cents90;

  factory HrObligationSummary.fromRows(
    List<Map<String, dynamic>> rows,
    DateTime today,
  ) {
    final start = DateTime(today.year, today.month, today.day);
    final day30 = start.add(const Duration(days: 30));
    final day90 = start.add(const Duration(days: 90));
    var overdue = 0, next30 = 0, next90 = 0, cents30 = 0, cents90 = 0;
    for (final row in rows) {
      if (const {'paid', 'verified', 'cancelled'}.contains(row['status'])) {
        continue;
      }
      final due = DateTime.tryParse('${row['due_on'] ?? ''}');
      if (due == null) continue;
      if (due.isBefore(start)) overdue++;
      if (!due.isAfter(day90)) {
        next90++;
        cents90 += _cents(row['confirmed_amount'] ?? row['expected_amount']);
      }
      if (!due.isAfter(day30)) {
        next30++;
        cents30 += _cents(row['confirmed_amount'] ?? row['expected_amount']);
      }
    }
    return HrObligationSummary(
      overdue: overdue,
      next30: next30,
      next90: next90,
      cents30: cents30,
      cents90: cents90,
    );
  }
}

/// Calendar-day distance that is stable across daylight-saving transitions.
/// Obligation dates are date-only values, not instants in time.
int daysUntilObligation(DateTime dueDate, DateTime today) => DateTime.utc(
  dueDate.year,
  dueDate.month,
  dueDate.day,
).difference(DateTime.utc(today.year, today.month, today.day)).inDays;

int _cents(Object? amount) {
  final text = '$amount';
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(text);
  if (match == null) return 0;
  return int.parse(match[1]!) * 100 +
      int.parse((match[2] ?? '').padRight(2, '0'));
}
