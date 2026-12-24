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
  Object? writeError;
  bool loseNextAcknowledgement = false;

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
    if (writeError != null) throw writeError!;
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
      if (loseNextAcknowledgement) {
        loseNextAcknowledgement = false;
        throw TimeoutException('Acknowledgement lost after acceptance');
      }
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
    'a background server read preserves a locally added unsent product',
    () async {
      repo._lines = const [
        CartLine(productId: '1', quantity: 1, unitPrice: 25),
      ];
      cubit = build();
      await cubit.settled;
      repo.holdWrites = true;
      cubit.add(latte);
      await cubit.persistenceSettled;
      final refresh = cubit.load();
      await Future<void>.delayed(Duration.zero);
      final visibleWhileSaving = cubit.state.items
          .map((item) => item.product.id)
          .toList();
      repo.release();
      await refresh;
      expect(visibleWhileSaving, unorderedEquals(['1', '3']));
      expect(
        cubit.state.items.map((item) => item.product.id),
        unorderedEquals(['1', '3']),
      );
    },
  );

  test('an addition made during a server read cannot be replaced by its older snapshot', () async {
    repo._lines = const [CartLine(productId: '1', quantity: 1, unitPrice: 25)];
    cubit = build();
    await cubit.settled;
    final gate = Completer<void>();
    repo.fetchGate = gate;
    repo.holdWrites = true;
    final refresh = cubit.load();
    await Future<void>.delayed(Duration.zero);
    cubit.add(latte);
    await cubit.persistenceSettled;
    gate.complete();
    await refresh;
    expect(
      cubit.state.items.map((item) => item.product.id),
      unorderedEquals(['1', '3']),
    );
    repo.release();
  });

  test('failed save followed by background reload retains the product and later persists it once', () async {
    repo._lines = const [CartLine(productId: '1', quantity: 1, unitPrice: 25)];
    cubit = build();
    await cubit.settled;
    repo.writeError = StateError('temporary save failure');
    cubit.add(latte);
    await cubit.flushServerSync();
    await cubit.load();
    expect(cubit.state.error, isNotNull);
    expect(
      cubit.state.items.map((item) => item.product.id),
      unorderedEquals(['1', '3']),
    );
    expect(cubit.hasPendingServerChanges, isTrue);
    repo.writeError = null;
    await cubit.load();
    expect(cubit.hasPendingServerChanges, isFalse);
    expect(cubit.state.error, isNull);
    expect(
      repo._lines.map((line) => (line.productId, line.quantity)),
      unorderedEquals([('1', 1), ('3', 1)]),
    );
    expect(repo.writes, hasLength(1));
  });

  test('reload after a lost save acknowledgement replays the receipt without doubling quantities', () async {
    cubit = build();
    await cubit.settled;
    repo.loseNextAcknowledgement = true;
    cubit.add(latte);
    await cubit.flushServerSync();
    expect(cubit.hasPendingServerChanges, isTrue);
    expect(repo._lines.single.quantity, 1);
    await cubit.load();
    expect(cubit.hasPendingServerChanges, isFalse);
    expect(cubit.state.items.single.quantity, 1);
    expect(repo._lines.single.quantity, 1);
    expect(repo.writes, hasLength(1));
  });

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

  test(
    'switching branch adopts its revision even when the lines match',
    () async {
      cubit = build();
      await cubit.settled;
      cubit.add(latte);
      await cubit.flushServerSync();
      repo.setServerRevisionForTesting(17);
      final gate = Completer<void>();
      repo.fetchGate = gate;
      final change = cubit.setBranch('branch-2');
      await Future<void>.delayed(Duration.zero);
      expect(cubit.isBranchChanging, isTrue);
      gate.complete();
      await change;
      expect(cubit.isBranchChanging, isFalse);
      expect(cubit.state.isLoading, isFalse);
      expect(cubit.serverRevision, 17);
      expect(repo.writes, hasLength(1));
    },
  );

  test('switching branch preserves freshly server-loaded lines when the device cache is empty', () async {
    repo._lines = const [
      CartLine(productId: '1', quantity: 1, unitPrice: 25),
      CartLine(productId: '3', quantity: 1, unitPrice: 35),
    ];
    repo._revision = 7;
    cubit = build();
    await cubit.settled;
    expect(cubit.state.items, hasLength(2));
    final original = cubit.state.items
        .map((i) => (i.product.id, i.quantity))
        .toList();
    await cubit.setBranch('branch-2');
    expect(cubit.state.items.map((i) => (i.product.id, i.quantity)), original);
    expect(repo._lines, hasLength(2));
    expect(
      repo.writes,
      isEmpty,
      reason:
          'A cache miss must not enqueue deletion of the visible server cart.',
    );
  });

  test('a newer server cart replaces stale cached quantities when carried to an empty branch', () async {
    SharedPreferences.setMockInitialValues({
      CartCubit.storageKeyFor('user-a'): jsonEncode([
        {'productId': '1', 'quantity': 5},
      ]),
    });
    repo._lines = const [
      CartLine(productId: '1', quantity: 1, unitPrice: 25),
      CartLine(productId: '3', quantity: 1, unitPrice: 35),
    ];
    cubit = build();
    await cubit.settled;
    repo._lines = const [];
    repo._revision = 42;
    await cubit.setBranch('branch-2');
    expect(cubit.state.items.map((i) => (i.product.id, i.quantity)), [
      ('1', 1),
      ('3', 1),
    ]);
    expect(repo._lines.map((i) => (i.productId, i.quantity)), [
      ('1', 1),
      ('3', 1),
    ]);
    expect(repo.writes, hasLength(1));
    expect(cubit.serverRevision, 43);
    await cubit.setBranch('branch-3');
    expect(cubit.state.items, hasLength(2));
    expect(repo.writes, hasLength(1));
  });

  test('first branch cannot import an old server product after clear and one new addition', () async {
    repo._lines = const [CartLine(productId: '1', quantity: 1, unitPrice: 25)];
    cubit = CartCubit(
      cartRepository: repo,
      catalogRepository: const MockProductRepository(),
      branchId: null,
      userIdProvider: () => identity,
      serverWritesEnabled: true,
    );
    addTearDown(cubit.close);
    await cubit.settled;
    cubit.clear();
    cubit.add(latte);
    await cubit.persistenceSettled;
    await cubit.setBranch('branch-1');
    expect(cubit.state.items.map((line) => line.product.id), ['3']);
    expect(repo._lines.map((line) => line.productId), ['3']);
  });

  test('a branchless explicit empty cart survives restart and first branch selection', () async {
    repo._lines = const [CartLine(productId: '1', quantity: 1, unitPrice: 25)];
    final first = CartCubit(
      cartRepository: repo,
      catalogRepository: const MockProductRepository(),
      branchId: null,
      userIdProvider: () => identity,
      serverWritesEnabled: true,
    );
    await first.settled;
    first.clear();
    await first.persistenceSettled;
    await first.close();
    cubit = CartCubit(
      cartRepository: repo,
      catalogRepository: const MockProductRepository(),
      branchId: null,
      userIdProvider: () => identity,
      serverWritesEnabled: true,
    );
    addTearDown(cubit.close);
    await cubit.settled;
    await cubit.setBranch('branch-1');
    expect(cubit.state.items, isEmpty);
    expect(repo._lines, isEmpty);
  });

  test(
    'an immediate startup clear supersedes a cached unassigned cart intent',
    () async {
      final first = CartCubit(
        cartRepository: repo,
        catalogRepository: const MockProductRepository(),
        userIdProvider: () => identity,
        serverWritesEnabled: true,
      );
      await first.settled;
      first.add(latte);
      await first.persistenceSettled;
      await first.close();
      repo._lines = const [
        CartLine(productId: '1', quantity: 1, unitPrice: 25),
      ];
      cubit = CartCubit(
        cartRepository: repo,
        catalogRepository: const MockProductRepository(),
        branchId: 'branch-1',
        userIdProvider: () => identity,
        serverWritesEnabled: true,
      );
      addTearDown(cubit.close);
      cubit.clear();
      await cubit.settled;
      await cubit.flushServerSync();
      expect(cubit.state.items, isEmpty);
      expect(repo._lines, isEmpty);
    },
  );

  test('edits during first branch preparation produce only the latest desired cart', () async {
    repo._lines = const [CartLine(productId: '1', quantity: 1, unitPrice: 25)];
    cubit = CartCubit(
      cartRepository: repo,
      catalogRepository: const MockProductRepository(),
      userIdProvider: () => identity,
      serverWritesEnabled: true,
    );
    addTearDown(cubit.close);
    await cubit.settled;
    cubit.clear();
    cubit.add(latte);
    final gate = Completer<void>();
    repo.fetchGate = gate;
    final selection = cubit.setBranch('branch-1');
    while (repo.fetches == 0) {
      await Future<void>.delayed(Duration.zero);
    }
    cubit.clear();
    cubit.add(latte);
    cubit.add(latte);
    gate.complete();
    await selection;
    await cubit.flushServerSync();
    expect(cubit.state.items.map((i) => (i.product.id, i.quantity)), [
      ('3', 2),
    ]);
    expect(repo._lines.map((i) => (i.productId, i.quantity)), [('3', 2)]);
    expect(cubit.hasPendingServerChanges, isFalse);
  });

  test('first branch keeps products added before selection without doubling server lines', () async {
    repo._lines = const [CartLine(productId: '1', quantity: 1, unitPrice: 25)];
    repo._revision = 4;
    cubit = CartCubit(
      cartRepository: repo,
      catalogRepository: const MockProductRepository(),
      branchId: null,
      userIdProvider: () => identity,
      serverWritesEnabled: true,
    );
    addTearDown(cubit.close);
    await cubit.settled;
    cubit.add(
      const ProductModel(id: '1', name: 'Espresso', price: 25, image: 'x'),
    );
    cubit.add(latte);
    await cubit.persistenceSettled;
    await cubit.setBranch('branch-1');
    expect(
      cubit.state.items.map((i) => i.product.id),
      unorderedEquals(['1', '3']),
    );
    expect(cubit.state.items.every((i) => i.quantity == 1), isTrue);
    expect(repo.writes, hasLength(1));
    expect(repo._lines.map((i) => i.productId), unorderedEquals(['1', '3']));
    expect(cubit.serverRevision, 5);
    expect(cubit.hasPendingServerChanges, isFalse);
  });

  test(
    'flushing an already synced cart preserves the resolved product snapshot',
    () async {
      cubit = build();
      await cubit.settled;
      cubit.add(latte);
      await cubit.flushServerSync();
      final items = cubit.state.items;
      final revision = cubit.serverRevision;
      final emissions = <CartState>[];
      final subscription = cubit.stream.listen(emissions.add);
      addTearDown(subscription.cancel);

      await cubit.flushServerSync();
      await cubit.flushServerSync();
      await Future<void>.delayed(Duration.zero);

      expect(identical(cubit.state.items, items), isTrue);
      expect(emissions, isEmpty);
      expect(cubit.serverRevision, revision);
      expect(repo.writes, hasLength(1));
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
