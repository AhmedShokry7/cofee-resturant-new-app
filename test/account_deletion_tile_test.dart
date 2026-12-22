import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toastification/toastification.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/auth/data/repositories/identity_linking_repository.dart';
import 'package:new_coffee/features/profile/data/repositories/account_deletion_repository.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/account_deletion_tile.dart';

import 'support/toastification_test_setup.dart';

class _IdentityRepository implements IdentityLinkingRepository {
  final calls = <String>[];

  @override
  Future<List<AuthIdentityMethod>> linkedIdentityMethods() async => const [];

  @override
  Future<IdentityReauthenticationChannel>
  requestIdentityReauthentication() async {
    calls.add('request');
    return IdentityReauthenticationChannel.email;
  }

  @override
  Future<void> verifyIdentityReauthentication({required String code}) async {
    calls.add('verify:$code');
  }

  @override
  Future<void> linkIdentity({
    required String provider,
    required bool consentGiven,
  }) async => throw UnimplementedError();

  @override
  Future<void> unlinkIdentity({required String identityId}) async =>
      throw UnimplementedError();
}

void main() {
  setUp(resetToastificationForTest);
  tearDown(resetToastificationForTest);

  testWidgets('refreshes deletion status when the app resumes', (tester) async {
    var reads = 0;
    final repository = AccountDeletionRepository(
      currentUserId: () => 'customer-1',
      rpc: (name, _) async {
        expect(name, 'my_account_deletion_request');
        reads++;
        return {'status': reads == 1 ? 'pending' : 'completed'};
      },
    );

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(home: AccountDeletionTile(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(find.text(S.deleteAccountPending), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(reads, 2);
    expect(find.text(S.deleteAccountCompleted), findsOneWidget);
  });

  testWidgets('ignores an older status response after a newer refresh', (
    tester,
  ) async {
    final firstRead = Completer<dynamic>();
    var reads = 0;
    final repository = AccountDeletionRepository(
      currentUserId: () => 'customer-1',
      rpc: (name, _) {
        expect(name, 'my_account_deletion_request');
        reads++;
        if (reads == 1) return firstRead.future;
        return Future<dynamic>.value({'status': 'processing'});
      },
    );

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(home: AccountDeletionTile(repository: repository)),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(S.deleteAccountProcessing), findsOneWidget);

    firstRead.complete({'status': 'pending'});
    await tester.pumpAndSettle();
    expect(find.text(S.deleteAccountProcessing), findsOneWidget);
    expect(find.text(S.deleteAccountPending), findsNothing);
  });

  testWidgets('keeps the last known status when a resume refresh fails', (
    tester,
  ) async {
    var reads = 0;
    final repository = AccountDeletionRepository(
      currentUserId: () => 'customer-1',
      rpc: (name, _) async {
        expect(name, 'my_account_deletion_request');
        reads++;
        if (reads == 1) return {'status': 'pending'};
        throw StateError('temporary read failure');
      },
    );

    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(home: AccountDeletionTile(repository: repository)),
      ),
    );
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(reads, 2);
    expect(find.text(S.deleteAccountPending), findsOneWidget);
  });

  testWidgets('requires verified-method reauthentication before deletion RPC', (
    tester,
  ) async {
    final identity = _IdentityRepository();
    final calls = <String>[];
    final processed = <String>[];
    final repository = AccountDeletionRepository(
      currentUserId: () => 'customer-1',
      rpc: (name, _) async {
        calls.add(name);
        return name == 'my_account_deletion_request' ? null : 'request-1';
      },
      processRequest: (requestId) async => processed.add(requestId),
    );
    await tester.pumpWidget(
      ToastificationWrapper(
        child: MaterialApp(
          home: Scaffold(
            body: AccountDeletionTile(
              repository: repository,
              identityRepository: identity,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.deleteAccountTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.deleteAccountTitle).last);
    await tester.pumpAndSettle();

    expect(identity.calls, ['request']);
    expect(find.byType(TextField), findsOneWidget);
    expect(calls, ['my_account_deletion_request']);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.identityMethodsContinue));
    await tester.pumpAndSettle();

    expect(identity.calls, ['request', 'verify:123456']);
    expect(calls, ['my_account_deletion_request', 'request_account_deletion']);
    expect(processed, ['request-1']);
    expect(find.text(S.deleteAccountDeleted), findsOneWidget);
  });
}
