DateTime nextObligationDueDate({
  required DateTime dueDate,
  DateTime? paidDate,
  required int coverageMonths,
}) {
  if (coverageMonths < 1 || coverageMonths > 60) {
    throw ArgumentError.value(coverageMonths, 'coverageMonths');
  }
  final anchor = paidDate ?? dueDate;
  final monthIndex = anchor.year * 12 + anchor.month - 1 + coverageMonths;
  final year = monthIndex ~/ 12;
  final month = monthIndex % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, anchor.day.clamp(1, lastDay));
}
