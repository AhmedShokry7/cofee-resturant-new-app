import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';

void main() {
  group('progressive profile completeness', () {
    test('missing name is independent of account verification and phone', () {
      const user = AuthUser(
        id: 'auth-uuid',
        email: 'relay@privaterelay.appleid.com',
        emailVerified: true,
        phone: null,
        contactPhone: null,
      );

      expect(user.needsOptionalNameCompletion, isTrue);
      expect(user.email, 'relay@privaterelay.appleid.com');
      expect(user.emailVerified, isTrue);
      expect(user.phoneVerified, isFalse);
    });

    test('existing customer name avoids repeat onboarding without contact', () {
      const user = AuthUser(
        id: 'auth-uuid',
        name: 'Customer Name',
        email: 'customer@example.com',
        contactPhone: null,
      );

      expect(user.needsOptionalNameCompletion, isFalse);
      expect(user.contactPhone, isNull);
      expect(user.phoneVerified, isFalse);
    });

    test('blank provider name remains incomplete instead of inventing one', () {
      const user = AuthUser(id: 'auth-uuid', name: '   ');

      expect(user.needsOptionalNameCompletion, isTrue);
    });
  });
}
