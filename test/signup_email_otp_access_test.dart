import 'package:flutter_test/flutter_test.dart';

import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/data/repositories/signup_email_otp_repository.dart';

/// A repository with the signup-confirmation operations of its own.
class _SignupFake implements AuthRepository, SignupEmailOtpRepository {
  int verifySignupCalls = 0;
  int resendCalls = 0;

  @override
  Future<AuthUser> verifySignupEmailCode({
    required String email,
    required String code,
  }) async {
    verifySignupCalls++;
    return const AuthUser(id: 'user-1');
  }

  @override
  Future<void> resendSignupConfirmationCode({required String email}) async {
    resendCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A repository without them: the extension must fall back to the plain
/// email-code operations instead.
class _PlainFake implements AuthRepository {
  int verifyEmailCalls = 0;
  int sendEmailCalls = 0;

  @override
  Future<AuthUser> verifyEmailCode({
    required String email,
    required String code,
  }) async {
    verifyEmailCalls++;
    return const AuthUser(id: 'user-1');
  }

  @override
  Future<void> sendEmailCode({required String email}) async {
    sendEmailCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group(
    'SignupEmailOtpRepositoryAccess through an AuthRepository reference',
    () {
      test('verify reaches the signup implementation exactly once', () async {
        final fake = _SignupFake();
        final AuthRepository repository = fake;

        final user = await repository.verifySignupEmailCode(
          email: 'a@b.com',
          code: '123456',
        );

        expect(user.id, 'user-1');
        expect(fake.verifySignupCalls, 1);
      });

      test('resend reaches the signup implementation exactly once', () async {
        final fake = _SignupFake();
        final AuthRepository repository = fake;

        await repository.resendSignupConfirmationCode(email: 'a@b.com');

        expect(fake.resendCalls, 1);
      });

      test(
        'without signup operations it falls back to the email code',
        () async {
          final fake = _PlainFake();
          final AuthRepository repository = fake;

          await repository.verifySignupEmailCode(
            email: 'a@b.com',
            code: '123456',
          );
          await repository.resendSignupConfirmationCode(email: 'a@b.com');

          expect(fake.verifyEmailCalls, 1);
          expect(fake.sendEmailCalls, 1);
        },
      );
    },
  );
}
