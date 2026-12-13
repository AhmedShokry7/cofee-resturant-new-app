import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/staff/data/repositories/account_deletion_requests_repository.dart';
import 'package:admin_app/features/staff/presentation/widgets/account_deletion_requests_dialog.dart';

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));

  testWidgets(
    'reject action disables the row until request and refresh finish',
    (tester) async {
      final actionStarted = Completer<void>();
      final releaseAction = Completer<void>();
      final repository = _FakeAccountDeletionRequestsRepository(
        rejectHandler: (_) {
          actionStarted.complete();
          return releaseAction.future;
        },
      );

      await _openDialog(tester, repository);
      final rejectButton = _iconButtonWithTooltip(S.rejectDeletion);
      tester.widget<IconButton>(rejectButton).onPressed!.call();
      await tester.pump();
      await actionStarted.future;

      expect(repository.rejectCalls, 1);
      expect(
        tester
            .widget<IconButton>(_iconButtonWithTooltip(S.rejectDeletion))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(_iconButtonWithTooltip(S.processDeletion))
            .onPressed,
        isNull,
      );
      tester.widget<IconButton>(rejectButton).onPressed?.call();
      expect(repository.rejectCalls, 1);

      releaseAction.complete();
      await _pumpUntilEnabled(tester, S.rejectDeletion);
      expect(repository.loadCalls, 2);
    },
  );

  testWidgets('process action prevents a duplicate call', (tester) async {
    final actionStarted = Completer<void>();
    final releaseAction = Completer<void>();
    final repository = _FakeAccountDeletionRequestsRepository(
      processHandler: (_) {
        actionStarted.complete();
        return releaseAction.future;
      },
    );

    await _openDialog(tester, repository);
    final processButton = _iconButtonWithTooltip(S.processDeletion);
    tester.widget<IconButton>(processButton).onPressed!.call();
    await tester.pump();
    await actionStarted.future;

    expect(repository.processCalls, 1);
    expect(
      tester
          .widget<IconButton>(_iconButtonWithTooltip(S.processDeletion))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<IconButton>(_iconButtonWithTooltip(S.rejectDeletion))
          .onPressed,
      isNull,
    );
    tester.widget<IconButton>(processButton).onPressed?.call();
    expect(repository.processCalls, 1);

    releaseAction.complete();
    await _pumpUntilEnabled(tester, S.processDeletion);
    expect(repository.processCalls, 1);
  });

  testWidgets('closing during a status load does not update disposed state', (
    tester,
  ) async {
    final loadStarted = Completer<void>();
    final releaseLoad = Completer<List<Map<String, dynamic>>>();
    final repository = _FakeAccountDeletionRequestsRepository(
      loadHandler: () {
        loadStarted.complete();
        return releaseLoad.future;
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showAccountDeletionRequestsDialog(
                context,
                repository: repository,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await loadStarted.future;
    await tester.tap(find.text(S.close));
    await tester.pumpAndSettle();

    releaseLoad.complete(_requestRows);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

const _requestRows = <Map<String, dynamic>>[
  {
    'id': 'request-1',
    'user_id': 'customer-1',
    'status': 'pending',
    'created_at': '2026-12-13T00:00:00Z',
    'attempt_count': 0,
  },
];

class _FakeAccountDeletionRequestsRepository
    implements AccountDeletionRequestsRepository {
  _FakeAccountDeletionRequestsRepository({
    this._loadHandler,
    this._rejectHandler,
    this._processHandler,
  });

  final Future<List<Map<String, dynamic>>> Function()? _loadHandler;
  final Future<void> Function(String id)? _rejectHandler;
  final Future<void> Function(String id)? _processHandler;
  int loadCalls = 0;
  int rejectCalls = 0;
  int processCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> load() async {
    loadCalls++;
    return _loadHandler?.call() ?? _requestRows;
  }

  @override
  Future<void> reject(String id) async {
    rejectCalls++;
    await _rejectHandler?.call(id);
  }

  @override
  Future<void> process(String id) async {
    processCalls++;
    await _processHandler?.call(id);
  }
}

Future<void> _openDialog(
  WidgetTester tester,
  AccountDeletionRequestsRepository repository,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showAccountDeletionRequestsDialog(
              context,
              repository: repository,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _iconButtonWithTooltip(String tooltip) => find
    .ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton))
    .first;

Future<void> _pumpUntilEnabled(WidgetTester tester, String tooltip) async {
  for (var attempt = 0; attempt < 30; attempt++) {
    await tester.pump(const Duration(milliseconds: 100));
    final button = _iconButtonWithTooltip(tooltip);
    if (button.evaluate().isNotEmpty &&
        tester.widget<IconButton>(button).onPressed != null) {
      return;
    }
  }
  fail('Action $tooltip did not return to an enabled state.');
}
