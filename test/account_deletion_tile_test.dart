import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/profile/data/repositories/account_deletion_repository.dart';
import 'package:new_coffee/features/profile/presentation/views/widgets/account_deletion_tile.dart';

void main() {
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
      MaterialApp(home: AccountDeletionTile(repository: repository)),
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
      MaterialApp(home: AccountDeletionTile(repository: repository)),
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
      MaterialApp(home: AccountDeletionTile(repository: repository)),
    );
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(reads, 2);
    expect(find.text(S.deleteAccountPending), findsOneWidget);
  });
}
