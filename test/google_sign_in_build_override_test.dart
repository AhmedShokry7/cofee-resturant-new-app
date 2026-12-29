import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/config/app_config.dart';

void main() {
  test('Google OAuth client IDs accept isolated build-time overrides', () {
    const webOverride = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    const androidOverride = String.fromEnvironment(
      'GOOGLE_ANDROID_SERVER_CLIENT_ID',
    );
    const iosOverride = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

    expect(AppConfig.googleServerClientId, isNotEmpty);
    expect(AppConfig.googleAndroidServerClientId, isNotEmpty);
    expect(AppConfig.googleIosClientId, isNotEmpty);
    if (webOverride.isNotEmpty) {
      expect(AppConfig.googleServerClientId, webOverride);
    }
    if (iosOverride.isNotEmpty) {
      expect(AppConfig.googleIosClientId, iosOverride);
    }
    if (androidOverride.isNotEmpty) {
      expect(AppConfig.googleAndroidServerClientId, androidOverride);
    }
  });
}
