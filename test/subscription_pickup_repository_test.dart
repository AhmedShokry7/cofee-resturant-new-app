import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_pickup_repository.dart';

Map<String, dynamic> ticket(Map<String, dynamic> body) => {
  'id': 'request-1',
  'request_number': 'SUB-1',
  'subscription_id': body['p_subscription_id'],
  'branch_id': body['p_branch_id'],
  'branch_name_ar': 'الفرع',
  'branch_name_en': 'Branch',
  'pickup_date': body['p_pickup_date'],
  'status': 'pending',
  'quantity': 3,
  'remaining_cups': 7,
  'cups_reserved': 3,
  'created_at': '2026-12-24T12:00:00Z',
  'lines': <dynamic>[],
};
Future<dynamic> send(SubscriptionPickupRepository repo) => repo.submit(
  subscriptionId: 'subscription-1',
  branchId: 'branch-1',
  pickupDate: '2026-12-25',
  lines: [
    {'product_id': 'product-1', 'quantity': 3},
  ],
  note: ' Less ice ',
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'persists exact intent before sending; no payment or amount; clears on ack',
    () async {
      late SubscriptionPickupRepository repo;
      repo = SubscriptionPickupRepository(
        customerIdProvider: () => 'owner',
        rpc: (name, body) async {
          expect(name, 'place_subscription_pickup_request');
          final pending = await repo.pending('subscription-1');
          expect(pending!.body, body);
          expect(body.keys.toSet(), {
            'p_subscription_id',
            'p_branch_id',
            'p_lines',
            'p_pickup_date',
            'p_idempotency_key',
            'p_customer_note',
          });
          expect(body['p_pickup_date'], '2026-12-25');
          expect(body['p_customer_note'], 'Less ice');
          return ticket(body);
        },
      );
      final result = await send(repo);
      expect(result.quantity, 3);
      expect(await repo.pending('subscription-1'), isNull);
    },
  );

  test(
    'unknown ack survives restart and resolves without another write',
    () async {
      Map<String, dynamic>? accepted;
      final first = SubscriptionPickupRepository(
        customerIdProvider: () => 'owner',
        rpc: (name, body) async {
          accepted = Map.of(body);
          throw TimeoutException('unknown ack');
        },
      );
      await expectLater(send(first), throwsA(isA<TimeoutException>()));
      expect(await first.pending('subscription-1'), isNotNull);
      final names = <String>[];
      final restarted = SubscriptionPickupRepository(
        customerIdProvider: () => 'owner',
        rpc: (name, body) async {
          names.add(name);
          expect(body['p_idempotency_key'], accepted!['p_idempotency_key']);
          return ticket(accepted!);
        },
      );
      await restarted.resume('subscription-1');
      expect(names, ['my_subscription_pickup_request']);
      expect(await restarted.pending('subscription-1'), isNull);
    },
  );

  test(
    'unaccepted retry resends immutable body/key; ignores edited new intent',
    () async {
      final bodies = <Map<String, dynamic>>[];
      var attempt = 0;
      final repo = SubscriptionPickupRepository(
        customerIdProvider: () => 'owner',
        rpc: (name, body) async {
          if (name == 'my_subscription_pickup_request') return null;
          bodies.add(Map.of(body));
          if (attempt++ == 0) throw TimeoutException('offline');
          return ticket(body);
        },
      );
      await expectLater(send(repo), throwsA(isA<TimeoutException>()));
      await repo.submit(
        subscriptionId: 'subscription-1',
        branchId: 'other-branch',
        pickupDate: '2099-01-01',
        lines: [
          {'product_id': 'other', 'quantity': 99},
        ],
      );
      expect(bodies, hasLength(2));
      expect(bodies[1], bodies[0]);
    },
  );

  test(
    'concurrent separate repository instances share one submission',
    () async {
      final gate = Completer<dynamic>();
      var writes = 0;
      Map<String, dynamic>? command;
      Future<dynamic> rpc(String name, Map<String, dynamic> body) async {
        writes++;
        command = body;
        return gate.future;
      }

      final a = SubscriptionPickupRepository(
        customerIdProvider: () => 'owner',
        rpc: rpc,
      );
      final b = SubscriptionPickupRepository(
        customerIdProvider: () => 'owner',
        rpc: rpc,
      );
      final first = send(a), second = send(b);
      await Future<void>.delayed(Duration.zero);
      expect(writes, 1);
      gate.complete(ticket(command!));
      expect((await first).id, (await second).id);
    },
  );

  for (final code in ['22023', '23514', '42501']) {
    test(
      'definitive $code rejects atomically and clears local intent',
      () async {
        final repo = SubscriptionPickupRepository(
          customerIdProvider: () => 'owner',
          rpc: (_, _) async =>
              throw PostgrestException(message: 'rejected', code: code),
        );
        await expectLater(send(repo), throwsA(isA<PostgrestException>()));
        expect(await repo.pending('subscription-1'), isNull);
      },
    );
  }
  test(
    'account switch preserves old owner intent and isolates next customer',
    () async {
      var owner = 'owner-a';
      final gate = Completer<dynamic>();
      Map<String, dynamic>? command;
      final repo = SubscriptionPickupRepository(
        customerIdProvider: () => owner,
        rpc: (_, body) {
          command = body;
          return gate.future;
        },
      );
      final sending = send(repo);
      final assertion = expectLater(sending, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      owner = 'owner-b';
      gate.complete(ticket(command!));
      await assertion;
      expect(await repo.pending('subscription-1'), isNull);
      owner = 'owner-a';
      expect(await repo.pending('subscription-1'), isNotNull);
    },
  );
  test('malformed acknowledgment keeps intent for recovery', () async {
    final repo = SubscriptionPickupRepository(
      customerIdProvider: () => 'owner',
      rpc: (_, _) async => {},
    );
    await expectLater(send(repo), throwsA(isA<TypeError>()));
    expect(await repo.pending('subscription-1'), isNotNull);
  });
}
