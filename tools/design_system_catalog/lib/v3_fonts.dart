import 'package:flutter/services.dart';

/// Registers the exact four font files shipped by the customer app under its
/// existing family name for this separate Widgetbook package.
Future<void> loadV3AppFonts() async {
  final loader = FontLoader('IBM Plex Sans Arabic')
    ..addFont(rootBundle.load('packages/new_coffee/assets/fonts/IBMPlexSansArabic-Regular.ttf'))
    ..addFont(rootBundle.load('packages/new_coffee/assets/fonts/IBMPlexSansArabic-Medium.ttf'))
    ..addFont(rootBundle.load('packages/new_coffee/assets/fonts/IBMPlexSansArabic-SemiBold.ttf'))
    ..addFont(rootBundle.load('packages/new_coffee/assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  await loader.load();
}
