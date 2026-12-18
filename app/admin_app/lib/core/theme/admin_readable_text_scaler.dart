import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Keeps small admin labels readable without overriding the device's
/// accessibility text scaling for larger text.
@immutable
class AdminReadableTextScaler extends TextScaler {
  const AdminReadableTextScaler(
    this.platformScaler, {
    this.minimumFontSize = 12,
  });

  final TextScaler platformScaler;
  final double minimumFontSize;

  @override
  double scale(double fontSize) {
    final scaledFontSize = platformScaler.scale(fontSize);
    final scaledMinimum = platformScaler.scale(minimumFontSize);
    return math.max(scaledFontSize, scaledMinimum);
  }

  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => platformScaler.textScaleFactor;

  @override
  bool operator ==(Object other) =>
      other is AdminReadableTextScaler &&
      other.platformScaler == platformScaler &&
      other.minimumFontSize == minimumFontSize;

  @override
  int get hashCode => Object.hash(platformScaler, minimumFontSize);
}
