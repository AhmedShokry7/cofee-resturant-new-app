import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/auth/data/model/auth_form_rules.dart';

void main() {
  group('contact phone normalization', () {
    test('Saudi mobile formats normalize to the same E.164 value', () {
      const expected = '+966501234567';
      expect(AuthFormRules.e164Of('050 123 4567'), expected);
      expect(AuthFormRules.e164Of('50-123-4567'), expected);
      expect(AuthFormRules.e164Of('+966 50 123 4567'), expected);
      expect(AuthFormRules.e164Of('00966 50 123 4567'), expected);
      expect(AuthFormRules.e164Of('٠٥٠١٢٣٤٥٦٧'), expected);
      expect(AuthFormRules.e164Of('۰۵۰۱۲۳۴۵۶۷'), expected);
    });

    test('malformed, empty and overlong numbers are rejected', () {
      expect(AuthFormRules.e164Of('not a phone'), isNull);
      expect(AuthFormRules.e164Of(''), isNull);
      expect(AuthFormRules.e164Of('+966000000000'), isNull);
      expect(AuthFormRules.e164Of('+1234567890123456'), isNull);
      expect(AuthFormRules.e164Of('+111111111'), isNull);
    });
  });
}
