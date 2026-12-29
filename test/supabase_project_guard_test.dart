import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/config/app_config.dart';
import 'package:new_coffee/core/services/supabase_service.dart';

void main() {
  tearDown(SupabaseService.debugReset);

  test('only the canonical Zurich API origin is accepted', () {
    expect(
      AppConfig.isZurichProjectUrl('https://rvmrcmxktkfjaknohopv.supabase.co'),
      isTrue,
    );
    expect(
      AppConfig.isZurichProjectUrl('https://webzzasosevzymftgszn.supabase.co'),
      isFalse,
    );
    expect(
      AppConfig.isZurichProjectUrl(
        'https://rvmrcmxktkfjaknohopv.supabase.co.attacker.invalid',
      ),
      isFalse,
    );
    expect(
      AppConfig.isZurichProjectUrl('http://rvmrcmxktkfjaknohopv.supabase.co'),
      isFalse,
    );
    expect(
      AppConfig.isZurichProjectUrl(
        'https://rvmrcmxktkfjaknohopv.supabase.co/?redirect=elsewhere',
      ),
      isFalse,
    );
  });

  test(
    'a Seoul build override fails before any HTTP client is created',
    () async {
      if (AppConfig.isZurichProject) {
        return;
      }

      var networkClientCreated = false;
      await HttpOverrides.runZoned(
        () async {
          await expectLater(SupabaseService.init(), throwsStateError);
        },
        createHttpClient: (_) {
          networkClientCreated = true;
          throw StateError('Unexpected HTTP client creation');
        },
      );
      expect(networkClientCreated, isFalse);
      expect(SupabaseService.isReady, isFalse);
    },
  );
}
