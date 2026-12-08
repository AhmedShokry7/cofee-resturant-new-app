import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';

void main() {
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
