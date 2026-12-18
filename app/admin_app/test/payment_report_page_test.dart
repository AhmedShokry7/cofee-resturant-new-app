import 'package:admin_app/features/payments/presentation/widgets/payment_report_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('alerts use a stable cursor and expose no raw server errors', (
    tester,
  ) async {
    final seen = <int?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentEventsPage(
          fetch: (cursor) async {
            seen.add(cursor);
            if (seen.length == 1) throw StateError('sensitive diagnostic');
            if (cursor != null) return [];
            return List.generate(
              51,
              (i) => {
                'id': 100 - i,
                'source_name': 'refund',
                'state': 'pending',
                'recorded_at': '2026-12-14T10:00:00Z',
              },
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('sensitive diagnostic'), findsNothing);
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byType(TextButton), 500);
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();
    expect(seen, [null, null, 51]);
  });
  test('export rejects missing rows and changed refunds per currency', () {
    const summary = [
      {'scope': 1, 'currency_code': 'SAR'},
      {
        'scope': 3,
        'currency_code': 'SAR',
        'transactions': 2,
        'gross_minor': 1200,
        'refunded_minor': 200,
      },
    ];
    const paid = {
      'status': 'captured',
      'currency_code': 'SAR',
      'amount_minor': 1200,
      'refunded_minor': 200,
    };
    const failed = {
      'status': 'failed',
      'currency_code': 'SAR',
      'amount_minor': 1200,
      'refunded_minor': 0,
    };
    verifyPaymentExport(summary, [paid, failed]);
    expect(() => verifyPaymentExport(summary, [paid]), throwsStateError);
    expect(
      () => verifyPaymentExport(summary, [
        {...paid, 'refunded_minor': 201},
        failed,
      ]),
      throwsStateError,
    );
    expect(
      () => verifyPaymentExport(summary, [
        paid,
        {...failed, 'currency_code': 'USD'},
      ]),
      throwsStateError,
    );
  });
  test('minor units retain sign and leading zero', () {
    expect(formatMinor(-5), '-0.05');
    expect(formatMinor(1001), '10.01');
  });
  testWidgets('overview separates captured gross from refunded money', (
    tester,
  ) async {
    final calls = <Map>[];
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentReportPage(
          fetch: (args) async {
            calls.add(args);
            return {
              'summary': [
                {
                  'scope': 3,
                  'currency_code': 'SAR',
                  'gross_minor': 1000,
                  'refunded_minor': 300,
                  'successful': 1,
                  'transactions': 2,
                  'failed': 1,
                  'pending': 0,
                  'unresolved_refunds': 0,
                },
              ],
              'rows': [],
            };
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('7.00'), findsOneWidget);
    expect(find.textContaining('50.0%'), findsOneWidget);
    expect(calls.single['p_offset'], 0);
  });
}
