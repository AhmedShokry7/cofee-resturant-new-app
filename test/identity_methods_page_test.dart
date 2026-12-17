import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/auth/data/repositories/identity_linking_repository.dart';
import 'package:new_coffee/features/profile/presentation/views/identity_methods_page.dart';

class _FakeIdentityRepository implements IdentityLinkingRepository {
  final List<AuthIdentityMethod> methods = [
    const AuthIdentityMethod(
      identityId: 'email-id',
      userId: 'canonical-user',
      provider: 'email',
    ),
    const AuthIdentityMethod(
      identityId: 'google-id',
      userId: 'canonical-user',
      provider: 'google',
    ),
  ];
  int loads = 0;
  int proofRequests = 0;
  int proofVerifications = 0;
  String? linkedProvider;
  bool? linkConsent;
  String? unlinkedId;
  bool failLoad = false;

  @override
  Future<List<AuthIdentityMethod>> linkedIdentityMethods() async {
    loads++;
    if (failLoad) throw StateError('offline');
    return List.of(methods);
  }

  @override
  Future<IdentityReauthenticationChannel>
  requestIdentityReauthentication() async {
    proofRequests++;
    return IdentityReauthenticationChannel.email;
  }

  @override
  Future<void> verifyIdentityReauthentication({required String code}) async {
    proofVerifications++;
    if (code != '123456') throw StateError('invalid code');
  }

  @override
  Future<void> linkIdentity({
    required String provider,
    required bool consentGiven,
  }) async {
    linkedProvider = provider;
    linkConsent = consentGiven;
    methods.add(
      AuthIdentityMethod(
        identityId: '$provider-id',
        userId: 'canonical-user',
        provider: provider,
      ),
    );
  }

  @override
  Future<void> unlinkIdentity({required String identityId}) async {
    unlinkedId = identityId;
    methods.removeWhere((method) => method.identityId == identityId);
  }
}

void main() {
  setUp(() {
    AppLocale.instance.debugSet(AppLanguage.english);
    SupabaseService.debugSetSignedIn(true);
  });
  tearDown(() {
    SupabaseService.debugReset();
  });

  Future<void> pumpPage(
    WidgetTester tester,
    _FakeIdentityRepository repository, {
    bool enabled = true,
    TextDirection direction = TextDirection.ltr,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: direction,
          child: IdentityMethodsPage(repository: repository, enabled: enabled),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('feature remains unavailable without configured manual linking', (
    tester,
  ) async {
    final repository = _FakeIdentityRepository();
    await pumpPage(tester, repository, enabled: false);

    expect(find.text(S.identityMethodsUnavailable), findsOneWidget);
    expect(repository.loads, 0);
    expect(find.text(S.identityMethodsLink), findsNothing);
  });

  testWidgets(
    'linking requires explicit consent, verified code, and callback',
    (tester) async {
      final repository = _FakeIdentityRepository();
      await pumpPage(tester, repository);

      expect(find.text(S.identityMethodEmailPassword), findsOneWidget);
      expect(find.text(S.continueWithGoogle), findsOneWidget);
      final linkApple = find.text(
        '${S.identityMethodsLink} ${S.continueWithApple}',
      );
      final linkButton = find.ancestor(
        of: linkApple,
        matching: find.byType(OutlinedButton),
      );
      expect(tester.widget<OutlinedButton>(linkButton).onPressed, isNull);
      expect(repository.proofRequests, 0);

      await tester.tap(find.text(S.identityMethodsConsent));
      await tester.pumpAndSettle();
      final button = tester.widget<OutlinedButton>(linkButton);
      expect(button.onPressed, isNotNull);
      button.onPressed!.call();
      await tester.pumpAndSettle();
      expect(repository.proofRequests, 1);
      expect(find.text(S.identityMethodsCodeSent), findsOneWidget);

      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      final verifyButton = find.ancestor(
        of: find.text(S.identityMethodsContinue),
        matching: find.byType(FilledButton),
      );
      final verify = tester.widget<FilledButton>(verifyButton).onPressed;
      expect(verify, isNotNull);
      verify!.call();
      await tester.pumpAndSettle();

      expect(repository.proofVerifications, 1);
      expect(repository.linkedProvider, 'apple');
      expect(repository.linkConsent, isTrue);
      expect(repository.loads, 2);
      expect(repository.methods.map((method) => method.userId).toSet(), {
        'canonical-user',
      });
    },
  );

  testWidgets(
    'failed reads show retry and preserve Arabic right-to-left layout',
    (tester) async {
      final repository = _FakeIdentityRepository()..failLoad = true;
      AppLocale.instance.debugSet(AppLanguage.arabic);
      await pumpPage(tester, repository, direction: TextDirection.rtl);

      expect(find.text(S.identityMethodsLoadFailed), findsOneWidget);
      expect(find.text(S.retry), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
