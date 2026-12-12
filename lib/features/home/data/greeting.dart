import 'package:new_coffee/core/constant/app_images.dart';
import 'package:new_coffee/core/locale/app_strings.dart';

String getGreeting(DateTime time) {
  final hour = time.hour;
  if (hour < 12) return S.goodMorning;
  if (hour < 17) return S.goodAfternoon;
  return S.goodEvening;
}

bool isDaytime(DateTime time) => time.hour >= 6 && time.hour < 17;

/// أيقونة جنب كلمة التحية تتبع كلمة التحية نفسها لا حد النهار العام:
/// شمس مع «صباح الخير» وقمر مع «مساء الخير» (بعد الظهر والمساء)،
/// فلا يظهر قمرٌ مع صباح ولا شمسٌ مع مساء في أي وقت.
String greetingIconAsset(DateTime time) =>
    time.hour < 12 ? AppImages.sun : AppImages.moon;

String? firstNameOf(String? fullName) {
  final parts = (fullName ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  return parts.isEmpty ? null : parts.first;
}
