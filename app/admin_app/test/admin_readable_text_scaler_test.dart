import 'package:admin_app/core/theme/admin_readable_text_scaler.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AdminReadableTextScaler', () {
    test('raises small labels to the readable minimum', () {
      const scaler = AdminReadableTextScaler(TextScaler.noScaling);

      expect(scaler.scale(9), 12);
      expect(scaler.scale(11), 12);
    });

    test('keeps larger text and platform accessibility scaling', () {
      const scaler = AdminReadableTextScaler(TextScaler.linear(1.5));

      expect(scaler.scale(14), 21);
      expect(scaler.scale(10), 18);
    });
  });
}
