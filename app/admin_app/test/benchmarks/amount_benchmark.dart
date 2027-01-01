import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final language in AppLanguage.values) {
    test('prices and quantities in ${language.name}', () {
      AppLocale.instance.debugSet(language);
      final samples = <int>[];
      for (var run = 0; run < 25; run++) {
        final watch = Stopwatch()..start();
        final labels = List.generate(
          10000,
          (i) => '${formatAmount(i / 10)} ${formatCount(i)}',
        );
        watch.stop();
        expect(
          labels.last,
          language.isArabic ? '٩٩٩٫٩٠ ٩٬٩٩٩' : '999.90 9,999',
        );
        if (run >= 5) samples.add(watch.elapsedMicroseconds);
      }
      samples.sort();
      debugPrint(
        '${language.name} median us ${(samples[9] + samples[10]) / 2}, p95 ${samples[18]}',
      );
    });
  }
}
