import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/app_version.dart';

void main() {
  test('theme compatibility version matches the customer package version', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(pubspec);

    expect(match, isNotNull);
    expect(match!.group(1), AppVersion.current);
  });

  test('semantic app versions accept only numeric major.minor.patch', () {
    for (final value in ['0.0.0', '1.0.0', '12.4.108']) {
      expect(AppVersion.isValid(value), isTrue, reason: value);
    }
    for (final value in [
      '',
      '1.0',
      '1.0.0.1',
      '01.0.0',
      '1.00.0',
      '1.0.0-beta',
      '1000000000.0.0',
    ]) {
      expect(AppVersion.isValid(value), isFalse, reason: value);
    }
  });

  test('minimum compatibility compares numeric version components', () {
    expect(AppVersion.isAtLeast('1.10.0', '1.2.0'), isTrue);
    expect(AppVersion.isAtLeast('2.0.0', '1.99.99'), isTrue);
    expect(AppVersion.isAtLeast('1.2.10', '1.2.2'), isTrue);
    expect(AppVersion.isAtLeast('1.2.0', '1.2.0'), isTrue);
    expect(AppVersion.isAtLeast('1.1.99', '1.2.0'), isFalse);
    expect(AppVersion.isAtLeast('invalid', '1.0.0'), isFalse);
  });
}
