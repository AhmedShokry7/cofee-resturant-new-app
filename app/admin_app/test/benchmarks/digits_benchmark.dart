import 'package:flutter/foundation.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/utils/localized_digits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Arabic formatting workload', () {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    final values = List.generate(10000, (i) => 'طلب #$i • 1,234.50%');
    final samples = <int>[];
    for (var run = 0; run < 12; run++) {
      final watch = Stopwatch()..start();
      final result = values.map(localizeDigits).toList();
      watch.stop();
      expect(result.last, 'طلب #٩٩٩٩ • ١٬٢٣٤٫٥٠٪');
      if (run >= 3) samples.add(watch.elapsedMicroseconds);
    }
    samples.sort();
    debugPrint('Formatting microseconds $samples');
  });
}
