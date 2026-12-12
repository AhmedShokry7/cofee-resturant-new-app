import 'package:new_coffee/core/locale/app_locale.dart';

class Formatters {
  Formatters._();

  /// Price in the brand currency (SAR). Never a foreign symbol: the catalogue
  /// prices in this app are Saudi riyals, so rendering `$` would charge the
  /// customer in the wrong currency at a glance.
  /// بلا كسور صفرية: 150.00 تُعرض 150، و24.65 تبقى كما هي.
  static String _amount(double value) {
    final fixed = value.toStringAsFixed(2);
    return fixed.endsWith('.00') ? fixed.substring(0, fixed.length - 3) : fixed;
  }

  static String price(double value, [String currencyCode = 'SAR']) {
    final amount = _amount(value);
    if (AppLocale.instance.isArabic) return '$amount ر.س';
    if (currencyCode.trim().isEmpty || currencyCode == 'SAR') {
      return '$amount SAR';
    }
    return '$amount ${currencyCode.trim()}';
  }

  /// Bare monetary amount (`25` أو `24.65`) without any currency code
  /// or symbol. Pair with [CurrencyIcon] (see `PriceLabel`) for visual
  /// price displays; [price] stays the text form for prose, slider
  /// labels and messages.
  static String amount(double value) => _amount(value);

  /// عدد منتجات بصيغة جمع سليمة: منتج واحد، منتجان،
  /// 3–10 منتجات، وما فوقها منتجًا؛ والإنجليزية بعددية بسيطة.
  static String productsCountLabel(int count) {
    if (!AppLocale.instance.isArabic) {
      return count == 1 ? '1 product' : '$count products';
    }
    return switch (count) {
      1 => 'منتج واحد',
      2 => 'منتجان',
      >= 3 && <= 10 => '$count منتجات',
      _ => '$count منتجًا',
    };
  }

  static String date(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return "$day/$month/${value.year}";
  }
}
