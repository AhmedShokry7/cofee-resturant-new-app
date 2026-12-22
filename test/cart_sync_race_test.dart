import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_mutation.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/features/cart/presentation/manager/cart/cart_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';

import 'support/mock_product_repository.dart';

/// A cart backend that records every write and can be held open, so the
/// ordering and the identity carried by each write can be observed.
class RecordingCartRepository implements CartRepository {
  final List<List<CartLine>> writes = <List<CartLine>>[];
  final List<String> writeIdentities = <String>[];
  final List<Completer<void>> _gates = <Completer<void>>[];
  final Map<String, CartSnapshot> _receipts = {};
  List<CartLine> _lines = const [];
  int _revision = 0;
  int _inFlight = 0;
  int maxConcurrentWrites = 0;
  int fetches = 0;
  Completer<void>? fetchGate;

  /// When true every write waits for [release] before answering.
  bool holdWrites = false;

  String Function()? identityOf;

  /// Simulates the server replacing/resetting an active cart after checkout.
  void setServerRevisionForTesting(int revision) => _revision = revision;

  void release() {
    for (final gate in _gates) {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  Future<CartSnapshot?> fetchSnapshot({required String branchId}) async {
    fetches++;
    final held = fetchGate;
    if (held != null) {
      fetchGate = null;
      await held.future;
    }
    return CartSnapshot(
      cartId: 'cart-1',
      revision: _revision,
      lines: List<CartLine>.unmodifiable(_lines),
    );
  }

  @override
  Future<CartSnapshot> replaceSnapshot({
    required String branchId,
    required int expectedRevision,
    required String operationId,
    required List<CartLine> lines,
  }) async {
    final receipt = _receipts[operationId];
    if (receipt != null) return receipt;
    if (expectedRevision != _revision) {
      throw CartRevisionConflict(expectedRevision, _revision);
    }
    writes.add(List<CartLine>.of(lines));
    writeIdentities.add(identityOf?.call() ?? '');
    _inFlight++;
    if (_inFlight > maxConcurrentWrites) maxConcurrentWrites = _inFlight;
    try {
      if (holdWrites) {
        final gate = Completer<void>();
        _gates.add(gate);
        await gate.future;
      }
      _lines = List<CartLine>.of(lines);
      _revision++;
      final snapshot = CartSnapshot(
        cartId: 'cart-1',
        revision: _revision,
        lines: List<CartLine>.unmodifiable(_lines),
      );
      _receipts[operationId] = snapshot;
      return snapshot;
    } finally {
      _inFlight--;
    }
  }
}

void main() {
  const latte = ProductModel(
    id: '3',
    name: 'Latte',
    category: 'Hot Coffee',
    description: 'd',
    price: 35,
    image: 'x',
  );

  late RecordingCartRepository repo;
  test('only an exact unsent undo cancels a rejected bundle addition', () {
    CartMutation change(int delta, {int? revision}) => CartMutation(
      id: 'op-$delta',
      branchId: 'branch',
      expectedRevision: revision,
      changes: [
        for (final product in ['a', 'b'])
          CartLineDelta(
            line: CartLine(
              productId: product,
              quantity: 30,
              note: '',
              optionValueIds: const [],
              bundleId: 'bundle',
            ),
            quantityDelta: delta,
          ),
      ],
    );
    final add = change(30, revision: 4);
    expect(add.isUndoneBundleAddition(change(-30), 'bundle'), isTrue);
    expect(add.isUndoneBundleAddition(change(-29), 'bundle'), isFalse);
    expect(
      add.isUndoneBundleAddition(change(-30, revision: 4), 'bundle'),
      isFalse,
    );
    expect(add.isUndoneBundleAddition(change(-30), 'other'), isFalse);
  });
  late String identity;
  late CartCubit cubit;

  CartCubit build({bool serverWritesEnabled = true}) {
    final built = CartCubit(
      cartRepository: repo,
      catalogRepository: MockProductRepository(),
      branchId: 'branch-1',
      userIdProvider: () => identity,
      serverWritesEnabled: serverWritesEnabled,
    );
    addTearDown(built.close);
    return built;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    repo = RecordingCartRepository()..identityOf = () => identity;
    identity = 'user-a';
  });

  test(
    'duplicate flushes share one rebase and one accepted operation',
    () async {
      cubit = build();
      await cubit.settled;
      repo._revision = 4;
      cubit.add(latte);
      final first = cubit.flushServerSync();
      expect(identical(first, cubit.flushServerSync()), isTrue);
      await first;
      expect(repo.writes, hasLength(1));
      expect(cubit.serverRevision, 5);
      expect(cubit.hasPendingServerChanges, isFalse);
    },
  );

  test(
    'startup hydration and shell refresh share one in-flight read',
    () async {
      final gate = Completer<void>();
      repo.fetchGate = gate;
      cubit = build();
      final startup = cubit.settled;
      final shellRefresh = cubit.load();

      await Future<void>.delayed(Duration.zero);
      expect(repo.fetches, 1);

      gate.complete();
      await startup;
      await shellRefresh;
      expect(repo.fetches, 1);
    },
  );

  test('a queued write never outlives an account switch', () async {
    cubit = build();
    await cubit.settled;

    cubit.add(latte);
    // The customer signs in as somebody else before the debounce closed.
    identity = 'user-b';
    cubit.applyIdentityTransition('user-b');

    await Future<void>.delayed(const Duration(milliseconds: 900));

    // The stale timer must not write the new account's empty cart.
    expect(repo.writes, isEmpty);
  });

  test(
    'read-only profiling fetches the cart but never replays pending writes',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        CartCubit.storageKeyFor('user-a'): jsonEncode({
          'format': 'cart-sync-v2',
          'entries': [],
          'pending_operations': [
            {
              'id': 'operation-1',
              'branch_id': 'branch-1',
              'changes': [
                {
                  'line': {
                    'product_id': '3',
                    'quantity': 1,
                    'note': '',
                    'option_value_ids': [],
                  },
                  'quantity_delta': 1,
                },
              ],
            },
          ],
        }),
      });

      cubit = build(serverWritesEnabled: false);
      await cubit.settled;

      expect(repo.fetches, 1);
      expect(repo.writes, isEmpty);
    },
  );

  test('two cart changes never reach the server out of order', () async {
    cubit = build();
    await cubit.settled;

    repo.holdWrites = true;
    cubit.add(latte, quantity: 1);
    final first = cubit.flushServerSync();
    cubit.add(latte, quantity: 1);
    final second = cubit.flushServerSync();

    await Future<void>.delayed(Duration.zero);
    expect(repo.maxConcurrentWrites, 1);
    repo.holdWrites = false;
    repo.release();
    await Future.wait([first, second]);

    expect(repo.maxConcurrentWrites, 1);
    expect(repo.writes.length, greaterThanOrEqualTo(1));
    expect(repo.writes.last.single.quantity, 2);
  });
}
