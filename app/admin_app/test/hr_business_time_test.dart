import 'package:flutter_test/flutter_test.dart';
import 'package:admin_app/features/hr/self_service/data/hr_business_time.dart';

void main() {
  test('formats wall-clock values with the configured IANA zone', () {
    expect(
      businessWallTimeInput(DateTime.utc(2026, 12, 20, 8, 15), 'Asia/Riyadh'),
      '2026-12-20 08:15:00 Asia/Riyadh',
    );
    expect(
      () => businessWallTimeInput(DateTime.utc(2026, 12, 20, 8), ' '),
      throwsFormatException,
    );
  });

  test('parses HR wall-clock text without device-zone conversion', () {
    final value = parseBusinessWallTime('2026-12-20 08:15');

    expect(value, DateTime.utc(2026, 12, 20, 8, 15));
    expect(parseBusinessWallTime(null), isNull);
    expect(
      parseBusinessWallTime('2026-12-20T08:15:00'),
      DateTime.utc(2026, 12, 20, 8, 15),
    );
  });
}
