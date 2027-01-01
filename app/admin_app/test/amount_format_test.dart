import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'grouping preserves negative amounts, rounding and localized separators',
    () {
      final original = AppLocale.instance.language;
      addTearDown(() => AppLocale.instance.debugSet(original));
      AppLocale.instance.debugSet(AppLanguage.english);
      expect(formatCount(-100), '-100');
      expect(formatCount(-10000000), '-10,000,000');
      expect(formatAmount(-999.5), '-999.50');
      expect(formatAmount(999.999), '1,000.00');
      expect(formatAmount(123456.25), '123,456.25');
      AppLocale.instance.debugSet(AppLanguage.arabic);
      expect(formatAmount(-1234567.5), '-١٬٢٣٤٬٥٦٧٫٥٠');
      expect(formatCount(1000), '١٬٠٠٠');
    },
  );
}
