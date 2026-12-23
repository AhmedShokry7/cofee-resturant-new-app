/// Formats a wall-clock value for PostgreSQL to interpret with its own IANA
/// database. This keeps client and database timezone-data versions aligned at
/// the point where the `timestamptz` RPC argument is parsed.
String businessWallTimeInput(DateTime wallTime, String businessTimeZone) {
  final zone = businessTimeZone.trim();
  if (zone.isEmpty || zone.contains(RegExp(r'\s'))) {
    throw const FormatException('Invalid business time zone');
  }
  final date =
      '${wallTime.year.toString().padLeft(4, '0')}-'
      '${wallTime.month.toString().padLeft(2, '0')}-'
      '${wallTime.day.toString().padLeft(2, '0')}';
  final time =
      '${wallTime.hour.toString().padLeft(2, '0')}:'
      '${wallTime.minute.toString().padLeft(2, '0')}:'
      '${wallTime.second.toString().padLeft(2, '0')}';
  return '$date $time $zone';
}

/// Parses the wall-clock text emitted by `hr.fmt_ts` without interpreting it
/// in the device's time zone. The returned UTC `DateTime` is a component
/// container only; it is not a UTC instant.
DateTime? parseBusinessWallTime(Object? value) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty) return null;
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?$',
  ).firstMatch(text);
  if (match == null) return null;
  try {
    return DateTime.utc(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
      int.parse(match[4] ?? '0'),
      int.parse(match[5] ?? '0'),
      int.parse(match[6] ?? '0'),
    );
  } on FormatException {
    return null;
  }
}
