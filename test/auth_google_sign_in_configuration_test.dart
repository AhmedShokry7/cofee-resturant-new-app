// The Google Sign-In configuration this repository ships, asserted rather than
// remembered.
//
// Why this exists as a test and not only as a note: an Android device once
// returned `code=canceled` after Credential Manager failed to match the app
// package/signing certificate. The Dart error path is covered in
// test/auth_google_sign_in_test.dart. This file checks the OAuth client IDs,
// signing fingerprints and provider requirements that the app build alone
// cannot discover.
//
// The evidence measured on 2026-11-01 and 2026-11-02 below is historical; the
// old Google project/client values in those notes are not the current Zurich
// runtime configuration. A GET-only probe on 2026-12-28 confirmed the current
// Zurich Web client and callback and rejected a one-digit-changed control.
// On 2026-12-29 the emulator's registered Google account signed in through
// the native Android SDK and Zurich Auth. Home/profile, session restoration
// after force-stop, and logout were observed. Android's server audience is
// the legacy-project Web client, saved as Zurich's second accepted ID.
//
// Historical evidence and current client registrations are recorded in
// tool/google_sign_in_setup.json because a test cannot reach the Google Cloud
// console:
//   * The historical cancellation probe and current successful native session
//     are separately recorded in tool/google_sign_in_setup.json.
//   * GET https://webzzasosevzymftgszn.supabase.co/auth/v1/authorize?provider=google
//     -> 302 accounts.google.com?client_id=496541472556-j23g42irr9r93rmeuo078513nj6skiu7…
//     (re-run it with `dart run tool/check_google_sign_in_config.dart --probe`.)
//     That is historical Seoul evidence, not the current Zurich login route.
//   * Google itself accepts that client with the Supabase callback registered
//     on it, and answers `invalid_client` for the same id with one digit
//     changed - the check discriminates, it does not merely load a page.
//   * Android's registered package/signing certificates and its Web server
//     audience share Google project 496541472556. The Zurich Firebase push
//     project is separate and no login path reads default_web_client_id.
//   * ./gradlew :app:printSigningFingerprints prints both certificates and
//     compares them with the record.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/config/app_config.dart';

import '../tool/check_google_sign_in_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final report = checkGoogleSignInConfig(Directory.current);
  final record = jsonDecode(
    File(GoogleSignInSetup.relativePath).readAsStringSync(),
  ) as Map<String, dynamic>;

  GoogleSignInFinding findingCalled(String name) => report.findings.firstWhere(
    (finding) => finding.name == name,
    orElse: () => throw StateError(
      'No check named "$name". Findings: '
      '${report.findings.map((finding) => finding.name).toList()}',
    ),
  );

  group('what the configuration files say', () {
    test('the check reads this repository', () {
      expect(report.applicationId, 'com.example.new_coffee');
      expect(report.firebaseProjectNumber, '307455761880');
      expect(report.findings, hasLength(11));
    });

    test('the app requests the Zurich Web client as the ID token audience', () {
      // The public authorize probe and the compiled config use the same Zurich
      // Web client, which is the ID token audience Supabase verifies.
      expect(report.serverClientProject, '307455761880');
    });

    test('the saved provider audience is still an explicit gate', () {
      final failures = report.failures.map((finding) => finding.name).toList();
      expect(failures, <String>[
        if (record['playAppSigningCertificate']?['sha1'] == null)
          'The Google Play App Signing SHA-1 is verified',
        if (record['zurichSupabaseGoogleProvider']?['acceptedClientIdsVerified'] !=
            true)
          'Zurich Supabase accepts the Web, iOS, and Android client IDs',
        if (record['zurichGoogleOAuthConsentScreen']?['publishingStatus'] !=
            'In production')
          'Zurich OAuth consent is available to users beyond the test list',
        if (record['zurichSupabaseGoogleProvider']?['skipNonceCheckEnabledVerified'] !=
            true)
          'Skip nonce check is enabled in the Zurich Google provider',
      ], reason: report.findings.map((f) => '${f.name}: ${f.detail}').join('\n'));
    });

    test('the login is not handed the push project\'s client by accident', () {
      // Two different projects are only safe while the client id comes from the
      // dart-define. `default_web_client_id` is the resource generated from
      // google-services.json, and if anything ever reads it, the login would be
      // pointed at the FCM project and every device would refuse it.
      final noResourceClient = findingCalled(
        'The login does not read its client id from generated resources',
      );
      expect(noResourceClient.passed, isTrue, reason: noResourceClient.detail);
    });

    test('Android uses native Google Sign-In and reuses its existing clients', () {
      final localClients = findingCalled(
        'Existing Android OAuth clients cover the local debug and release keys',
      );
      expect(localClients.passed, isTrue, reason: localClients.detail);
      expect(localClients.detail, contains('496541472556'));
      final repository = File(
        'lib/features/auth/data/repositories/supabase_auth_repository.dart',
      ).readAsStringSync();
      expect(repository, contains('GoogleSignIn.instance.authenticate()'));
      expect(repository, contains('signInWithIdToken('));
      expect(repository, isNot(contains('_signInWithGoogleOAuth')));
    });

    test(
      'provider client IDs keep Zurich Web first and include native IDs',
      () {
        final provider =
            record['zurichSupabaseGoogleProvider'] as Map<String, dynamic>;
        final clients = (provider['acceptedClientIdsExpected'] as List<dynamic>)
            .cast<String>();
        final ios = record['iosOAuthClient'] as Map<String, dynamic>;
        final certificates = (record['signingCertificates'] as List<dynamic>)
            .cast<Map<String, dynamic>>();

        expect(clients.first, report.serverClientId);
        expect(
          clients[1],
          record['historicalPreZurichConfiguration']?['webClientId'],
        );
        expect(clients, contains(ios['clientId']));
        for (final certificate in certificates) {
          expect(clients, contains(certificate['androidOAuthClientId']));
        }
        expect(provider['webClientMustRemainFirst'], isTrue);
        expect(provider['acceptedClientIdsVerified'], isFalse);
        expect(provider['acceptedClientIdsFreshReadback'], <String>[
          report.serverClientId!,
          record['historicalPreZurichConfiguration']?['webClientId'] as String,
        ]);
        expect(provider['androidWebAudienceSavedAndReadBack'], isTrue);
      },
    );

    test('the authorized nonce setting was read back remotely', () {
      final provider =
          record['zurichSupabaseGoogleProvider'] as Map<String, dynamic>;
      final gate = findingCalled(
        'Skip nonce check is enabled in the Zurich Google provider',
      );
      expect(provider['skipNonceCheckAuthorized'], isTrue);
      expect(provider['skipNonceCheckEnabledVerified'], isTrue);
      expect(gate.passed, isTrue);
    });

    test('Testing has one owner while public consent URLs remain missing', () {
      final consent =
          record['zurichGoogleOAuthConsentScreen'] as Map<String, dynamic>;
      final gate = findingCalled(
        'Zurich OAuth consent is available to users beyond the test list',
      );
      expect(consent['publishingStatus'], 'Testing');
      expect(consent['testUserCount'], 1);
      expect(consent['homePageUrlConfigured'], isFalse);
      expect(consent['privacyPolicyUrlConfigured'], isFalse);
      expect(gate.passed, isFalse);
    });

    test('the Play App Signing fingerprint stays explicitly unverified', () {
      final gate = findingCalled(
        'The Google Play App Signing SHA-1 is verified',
      );
      final playSigning =
          record['playAppSigningCertificate'] as Map<String, dynamic>;
      expect(playSigning['verified'], isFalse);
      expect(playSigning['sha1'], isNull);
      expect(gate.passed, isFalse, reason: '${gate.detail}\n${gate.fix}');
    });

    test('the record says what the console has to be told', () {
      // The record is the only place the required values are written down, so
      // it has to agree with the files the build actually ships.
      expect(record['packageName'], report.applicationId);
      expect(record['authProjectNumber'], report.serverClientProject);
      expect(
        (record['firebaseProjectForPushOnly']
            as Map<String, dynamic>)['projectNumber'],
        report.firebaseProjectNumber,
      );
      expect(
        record['webClientId'],
        report.serverClientId,
        reason: 'the recorded client has to be the one compiled in',
      );
    });

    test('both signing certificates are recorded, and only in public form', () {
      final certificates = (record['signingCertificates'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(certificates.map((c) => c['kind']).toSet(), {'debug', 'release'});
      final sha1 = RegExp(r'^([0-9A-F]{2}:){19}[0-9A-F]{2}$');
      for (final certificate in certificates) {
        expect(
          sha1.hasMatch(certificate['sha1'] as String),
          isTrue,
          reason: '${certificate['kind']} SHA-1 is not a fingerprint',
        );
      }
      // A record is not a place for a client secret or a private key.
      expect(
        record.keys.where(
          (key) =>
              key.toLowerCase().contains('secret') ||
              key.toLowerCase().contains('password') ||
              key.toLowerCase().contains('private'),
        ),
        isEmpty,
      );
    });

    test(
      'a rule with nothing to inspect stays not applicable, never failed',
      () {
        // A missing record used to print "clients without a fingerprint: 0",
        // which reads like a broken count rather than a missing registration.
        for (final finding in report.findings.where((f) => f.passed == null)) {
          expect(
            finding.failed,
            isFalse,
            reason: '${finding.name} is unusable and must not be counted twice',
          );
          expect(
            finding.detail,
            isNotEmpty,
            reason: 'an unusable result has to say why it is unusable',
          );
        }
      },
    );
  });

  group('the fingerprints retained for a native client migration', () {
    test('the gradle task prints them and compares them with the record', () {
      // Registering the wrong SHA-1 is the same dead end as registering none,
      // and a renewed keystore changes the answer silently. So the number has
      // to come from the certificate the build actually uses, and be checked
      // against the record the suite trusts.
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      expect(gradle, contains('printSigningFingerprints'));
      expect(
        gradle,
        contains('Debug signing certificate'),
        reason:
            'the debug certificate is what an emulator is handed, so it '
            'has to be printed next to the release one',
      );
      expect(
        gradle,
        contains('google_sign_in_setup.json'),
        reason: 'the printed fingerprints must be checked against the record',
      );
    });
  });

  test('iOS Google client and callback match the registered bundle', () {
    final iosClient = record['iosOAuthClient'] as Map<String, dynamic>;
    final clientId = iosClient['clientId'] as String;
    final reversedClientId = iosClient['reversedClientId'] as String;
    final bundleId = iosClient['bundleId'] as String;
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();

    expect(clientId, startsWith('${iosClient['projectNumber']}-'));
    expect(AppConfig.googleIosClientId, clientId);
    expect(
      reversedClientId,
      'com.googleusercontent.apps.${clientId.replaceFirst('.apps.googleusercontent.com', '')}',
    );
    expect(project, contains('PRODUCT_BUNDLE_IDENTIFIER = $bundleId;'));
    expect(
      RegExp(r'<key>GIDClientID</key>\s*<string>([^<]+)</string>')
          .firstMatch(plist)
          ?.group(1),
      clientId,
    );
    expect(plist, contains('<key>CFBundleURLTypes</key>'));
    expect(plist, contains('<string>$reversedClientId</string>'));
  });
}
