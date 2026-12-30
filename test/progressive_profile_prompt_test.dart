import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/views/widgets/progressive_profile_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = AuthUser(
  id: 'profile-prompt-customer',
  name: null,
  email: 'customer@privaterelay.appleid.com',
  emailVerified: false,
  contactPhone: null,
  phoneVerified: false,
);

class _ProfileRepository
    implements AuthRepository, ProgressiveProfileRepository {
  String? savedName;
  String? savedPhone;
  int saveCalls = 0;

  @override
  Future<AuthUser?> currentUser() async => _user;

  @override
  Future<AuthUser> saveProgressiveProfile({
    String? fullName,
    String? contactPhone,
  }) async {
    saveCalls++;
    savedName = fullName;
    savedPhone = contactPhone;
    return AuthUser(
      id: _user.id,
      name: fullName,
      email: _user.email,
      emailVerified: _user.emailVerified,
      contactPhone: contactPhone,
      phoneVerified: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} was not expected');
}

Future<void> _openPrompt(
  WidgetTester tester, {
  required _ProfileRepository repository,
  required AppLanguage language,
  AuthUser user = _user,
}) async {
  AppLocale.instance.debugSet(language);
  await tester.pumpWidget(
    RepositoryProvider<AuthRepository>.value(
      value: repository,
      child: MaterialApp(
        builder: (context, child) => Directionality(
          textDirection: language == AppLanguage.arabic
              ? TextDirection.rtl
              : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const ValueKey('open-profile-prompt'),
              onPressed: () =>
                  unawaited(ProgressiveProfilePrompt.maybeShow(context, user)),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open-profile-prompt')));
  await tester.pumpAndSettle();
}

Future<void> _openRequiredPrompt(
  WidgetTester tester, {
  required _ProfileRepository repository,
}) async {
  AppLocale.instance.debugSet(AppLanguage.english);
  await tester.pumpWidget(
    RepositoryProvider<AuthRepository>.value(
      value: repository,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => unawaited(
                ProgressiveProfilePrompt.requireContactPhone(context),
              ),
              child: const Text('Open required phone'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open required phone'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppLocale.instance.debugSet(AppLanguage.english);
  });

  testWidgets('profile prompt shows verification states and can be skipped', (
    tester,
  ) async {
    final repository = _ProfileRepository();
    await _openPrompt(
      tester,
      repository: repository,
      language: AppLanguage.english,
    );

    expect(find.text(S.completeProfileTitle), findsOneWidget);
    expect(find.text(_user.email!), findsOneWidget);
    expect(find.text(S.emailUnverifiedLabel), findsOneWidget);
    expect(find.text(S.profileContactUnverified), findsOneWidget);
    expect(repository.saveCalls, 0);

    await tester.tap(find.text(S.profileCompletionSkip));
    await tester.pumpAndSettle();

    expect(
      await SharedPref.getValue(key: 'profile_completion_skipped_${_user.id}'),
      'true',
    );
    await tester.tap(find.byKey(const ValueKey('open-profile-prompt')));
    await tester.pumpAndSettle();
    expect(find.text(S.completeProfileTitle), findsNothing);
    expect(repository.saveCalls, 0);
  });

  testWidgets('a returning customer with a complete name skips onboarding', (
    tester,
  ) async {
    await _openPrompt(
      tester,
      repository: _ProfileRepository(),
      language: AppLanguage.english,
      user: const AuthUser(
        id: 'returning-customer',
        name: 'Dana Al-Salem',
        email: 'dana@example.test',
        emailVerified: true,
      ),
    );

    expect(find.text(S.completeProfileTitle), findsNothing);
  });

  testWidgets('invalid contact is rejected and valid contact is normalized', (
    tester,
  ) async {
    final repository = _ProfileRepository();
    await _openPrompt(
      tester,
      repository: repository,
      language: AppLanguage.english,
    );
    final fields = find.byType(TextField);

    await tester.enterText(fields.at(0), 'Dana Al-Salem');
    await tester.enterText(fields.at(1), '1234');
    await tester.tap(find.text(S.profileCompletionSave));
    await tester.pumpAndSettle();
    expect(find.text(S.validPhoneNumber), findsOneWidget);
    expect(repository.saveCalls, 0);

    await tester.enterText(fields.at(1), '050 123 4567');
    await tester.tap(find.text(S.profileCompletionSave));
    await tester.pumpAndSettle();
    expect(repository.savedName, 'Dana Al-Salem');
    expect(repository.savedPhone, '+966501234567');
    expect(repository.saveCalls, 1);
  });

  testWidgets('Arabic profile completion remains right-to-left', (
    tester,
  ) async {
    await _openPrompt(
      tester,
      repository: _ProfileRepository(),
      language: AppLanguage.arabic,
    );

    expect(find.text(S.completeProfileTitle), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text(S.completeProfileTitle))),
      TextDirection.rtl,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'required checkout contact cannot be skipped and saves unverified',
    (tester) async {
      final repository = _ProfileRepository();
      await _openRequiredPrompt(tester, repository: repository);

      expect(find.text(S.checkoutAddContactPhone), findsOneWidget);
      expect(find.text(S.profileCompletionSkip), findsNothing);
      await tester.tap(find.text(S.profileCompletionSave));
      await tester.pumpAndSettle();
      expect(repository.saveCalls, 0);

      await tester.enterText(find.byType(TextField).last, '050 123 4567');
      await tester.tap(find.text(S.profileCompletionSave));
      await tester.pumpAndSettle();
      expect(repository.savedPhone, '+966501234567');
      expect(repository.saveCalls, 1);
    },
  );
}
