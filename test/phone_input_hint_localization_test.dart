import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';

void main() {
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.arabic));

  test('phone input hint has the standard Arabic copy', () {
    AppLocale.instance.debugSet(AppLanguage.arabic);
    expect(S.phoneHint, 'رقم الهاتف');
    expect(S.phoneNumberHint, S.phoneHint);
  });

  test('phone input hint has the standard English copy', () {
    AppLocale.instance.debugSet(AppLanguage.english);
    expect(S.phoneHint, 'Phone number');
    expect(S.phoneNumberHint, S.phoneHint);
  });
}
