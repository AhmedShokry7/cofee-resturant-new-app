import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

void main() {
  group('DbImage fit settings', () {
    test('valid saved values map to their BoxFit values', () {
      expect(DbImage.fitFromName('contain'), BoxFit.contain);
      expect(DbImage.fitFromName('cover'), BoxFit.cover);
      expect(DbImage.fitFromName('fitWidth'), BoxFit.fitWidth);
      expect(DbImage.fitFromName('fitHeight'), BoxFit.fitHeight);
      expect(DbImage.fitFromName('none'), BoxFit.none);
      expect(DbImage.fitFromName('scaleDown'), BoxFit.scaleDown);
      expect(DbImage.fitFromName('fill'), BoxFit.fill);
    });

    test('unknown or absent saved values retain fill as the fallback', () {
      expect(DbImage.fitFromName(null), BoxFit.fill);
      expect(DbImage.fitFromName('invalid'), BoxFit.fill);
    });

    test('an explicit fit is honored by default', () {
      const image = DbImage(
        image: 'https://example.test/image.png',
        fit: BoxFit.contain,
      );
      expect(image.fit, BoxFit.contain);
    });
  });
  group('DbImage same-origin check', () {
    const configured = 'https://project.supabase.co';

    test('accepts paths on the same HTTPS origin', () {
      expect(
        DbImage.hasSameHttpOrigin(
          'https://project.supabase.co/storage/v1/object/public/menu/latte.png',
          configured,
        ),
        isTrue,
      );
    });

    test('rejects a hostname with the trusted host as a prefix', () {
      expect(
        DbImage.hasSameHttpOrigin(
          'https://project.supabase.co.attacker.example/menu/latte.png',
          configured,
        ),
        isFalse,
      );
    });

    test('rejects a subdomain with the trusted host as a suffix', () {
      expect(
        DbImage.hasSameHttpOrigin(
          'https://attacker.project.supabase.co/menu/latte.png',
          configured,
        ),
        isFalse,
      );
    });

    test('rejects scheme and non-default port differences', () {
      expect(
        DbImage.hasSameHttpOrigin(
          'http://project.supabase.co/menu/latte.png',
          configured,
        ),
        isFalse,
      );
      expect(
        DbImage.hasSameHttpOrigin(
          'https://project.supabase.co:8443/menu/latte.png',
          configured,
        ),
        isFalse,
      );
    });

    test('rejects malformed, relative, and credential-bearing URLs', () {
      expect(DbImage.hasSameHttpOrigin('not a URL', configured), isFalse);
      expect(
        DbImage.hasSameHttpOrigin('/storage/menu.png', configured),
        isFalse,
      );
      expect(
        DbImage.hasSameHttpOrigin(
          'https://user:password@project.supabase.co/menu/latte.png',
          configured,
        ),
        isFalse,
      );
    });
  });
}
