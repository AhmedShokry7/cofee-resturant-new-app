import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/design/presentation/manager/design/design_state.dart';

abstract final class BrandShortcut {
  static const _channel = MethodChannel('customer/brand_shortcut');
  static bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> supported() => _invoke('supported');

  static Future<bool> update(DesignState state, {bool pin = false}) async {
    if (!state.isLoaded && !state.design.theme.hasBrand) return false;
    return _invoke(pin ? 'pin' : 'sync', {
      'name': state.brandName(AppLocale.instance.isArabic) ?? S.appName,
      'image': state.logoUrl,
    });
  }

  static Future<bool> _invoke(
    String method, [
    Map<String, String?>? data,
  ]) async {
    if (!android) return false;
    try {
      return await _channel.invokeMethod<bool>(method, data) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
