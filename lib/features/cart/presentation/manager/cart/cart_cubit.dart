import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_copy.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/observability/safe_diagnostics.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/marketing/data/marketing_event_recorder.dart';
import 'package:new_coffee/features/cart/data/model/cart_line.dart';
import 'package:new_coffee/features/cart/data/model/cart_mutation.dart';
import 'package:new_coffee/features/cart/data/model/cart_snapshot.dart';
import 'package:new_coffee/features/cart/data/repositories/cart_repository.dart';
import 'package:new_coffee/features/customer_bundles/data/repositories/customer_bundle_repository.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/batch_product_repository.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/shared/utils/idempotency_key.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthChangeEvent,
        AuthState,
        PostgresChangeEvent,
        PostgresChangeFilter,
        PostgresChangeFilterType,
        PostgrestException,
        RealtimeChannel,
        RealtimeSubscribeStatus;

part 'cart_state.dart';
part 'cart_line_mapper.dart';

/// Owns the customer-facing cart.
///
/// The device copy is namespaced per account ([storageKeyFor]), so two
/// customers sharing one device never see each other's lines: switching
/// accounts reloads that account's own cart. A guest cart is adopted into the
/// account once, on the first load after sign-in, then cleared.
///
/// For a signed-in customer the server owns the cart. Every change is written
/// to the customer's per-branch server cart and every load reads it back, so
/// the same account sees the same cart on every device. The device copy stays
/// as an offline fallback and as the place where a bundle wrapper lives; it is
/// never presented as confirmed server data while the server cannot be
/// reached, and a change the server has not accepted yet is pushed again
/// instead of being dropped.
class CartCubit extends Cubit<CartState> {
  CartCubit({
    required this._cartRepository,
    required this._catalogRepository,
    this.branchId,
    String? Function()? userIdProvider,
    MarketingEventRecorder? marketingEventRecorder,
    this._serverWritesEnabled = !const bool.fromEnvironment(
      'NEW_COFFEE_READ_ONLY_PROFILE',
    ),
  }) : _userIdProvider = userIdProvider ?? _defaultUserId,
       _marketingEvents =
           marketingEventRecorder ?? const SupabaseMarketingEventRecorder(),
       super(const CartState(items: [], isLoading: true)) {
    _identity = _userIdProvider();
    if (SupabaseService.isReady) {
      _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen(
        _onAuthStateChanged,
      );
      _openCartRealtime(_identity);
    }
    load();
  }

  final CartRepository _cartRepository;
  final CatalogRepository _catalogRepository;
  final String? Function() _userIdProvider;
  final bool _serverWritesEnabled;
  final MarketingEventRecorder _marketingEvents;

  /// Branch whose catalogue rows apply to restored lines.
  String? branchId;

  StreamSubscription<AuthState>? _authSubscription;
  RealtimeChannel? _cartRealtimeChannel;
  Timer? _cartRealtimeRefreshTimer;
  Timer? _cartRealtimeRetryTimer;
  int _cartRealtimeGeneration = 0;
  int _cartRealtimeRetryAttempt = 0;
  static int _cartRealtimeChannelSequence = 0;

  /// Device key for one account's cart. `null` is the signed-out guest cart.
  /// Never share a key across accounts: that leaks one customer's lines
  /// into another's.
  static String storageKeyFor(String? userId) => 'cart_v1_${userId ?? 'guest'}';

  static String? _defaultUserId() => SupabaseService.isReady
      ? SupabaseService.client.auth.currentUser?.id
      : null;

  /// Which storage slot the restored lines come from.
  String? get _userId => _userIdProvider();
  String get _key => storageKeyFor(_userId);

  /// Key of the flag that records "the device cart still has to reach the
  /// server". It lives next to the cart itself so the two always describe the
  /// same account.

  /// Identity whose lines are currently in state. Null means guest.
  ///
  /// Seeded from the same source the storage key uses, so the very first load
  /// is not mistaken for a transition: the constructor state is an empty cart,
  /// which is exactly what a guest identity looks like.
  String? _identity;

  /// Monotonic id of the newest load. Only the load holding the latest number
  /// may write state.
  ///
  /// Needed because an identity transition emits immediately, while a load that
  /// started under the previous identity is still in flight and would otherwise
  /// land afterwards and restore the previous customer's lines.
  int _loadGeneration = 0;
  int _localEditGeneration = 0;
  bool _hasUnassignedCartIntent = false;
  Object? _branchPreparation;

  /// Records that the signed-in customer changed and drops whatever the
  /// previous one had on screen.
  ///
  /// Emits immediately rather than waiting for the next load, so the previous
  /// customer's lines are never visible during the transition or after a failed
  /// read. Only in-memory state is dropped: the per-account storage slots are
  /// untouched, so switching back restores that customer's own cart.
  ///
  /// Returns true when this really was a different identity. An ordinary
  /// refresh, a branch change or a token rotation leaves the data alone.
  @visibleForTesting
  bool applyIdentityTransition(String? identity) {
    if (identity == _identity) return false;
    _identity = identity;
    _pendingMutations.clear();
    _pendingMutationsIdentity = identity;
    _pendingMutationsRestored = false;
    _hasUnassignedCartIntent = false;
    ++_localEditGeneration;
    _serverSnapshot = null;
    // Invalidate anything already in flight under the previous identity.
    _loadGeneration++;
    // A queued write describes the previous identity's cart. Letting it run
    // would write that cart into the account that just signed in.
    _syncTimer?.cancel();
    _syncTimer = null;
    if (state.items.isNotEmpty) {
      // The new account's lines are not known yet, so this is a load in
      // progress and not an empty cart.
      emit(const CartState(items: [], isLoading: true));
    }
    return true;
  }

  /// The cart is namespaced per account, so it reloads exactly when the
  /// account behind [_userId] changes.
  ///
  /// `signedIn` may be a different customer entirely, whose lines live under a
  /// different key, and `signedOut` must leave nothing of the signed-in cart on
  /// screen. `passwordRecovery` is grouped with `signedIn` on purpose: GoTrue
  /// emits it *instead of* `signedIn` when a recovery link establishes the
  /// session, and this app supports exactly that flow, so skipping it would
  /// leave the previous customer's lines on screen. `initialSession` is ignored
  /// on purpose: the auth stream replays its latest event to every new
  /// listener, and the constructor load above already read that session, so
  /// honouring it here would load twice. The guest adoption below is a write and
  /// is guarded separately by [_adoptingGuestCart], so no two loads can ever
  /// claim the same guest lines. `tokenRefreshed` rotates a token and leaves the
  /// account, therefore the cart, untouched; `userUpdated` changes a profile,
  /// not the cart.
  @visibleForTesting
  bool shouldReloadOnAuthEvent(AuthState auth) =>
      auth.event == AuthChangeEvent.signedIn ||
      auth.event == AuthChangeEvent.passwordRecovery ||
      auth.event == AuthChangeEvent.signedOut;

  void _onAuthStateChanged(AuthState auth) {
    if (!shouldReloadOnAuthEvent(auth)) return;
    final changed = applyIdentityTransition(auth.session?.user.id);
    if (changed) _openCartRealtime(_identity);
    load();
  }

  /// Invalidates the visible cart when the same account changes it on another
  /// device. Realtime only wakes a fresh, owner-scoped snapshot read; the
  /// subscription never carries or writes cart contents.
  void _openCartRealtime(String? userId) {
    _cartRealtimeGeneration++;
    final generation = _cartRealtimeGeneration;
    _cartRealtimeRetryTimer?.cancel();
    _cartRealtimeRetryTimer = null;
    final previous = _cartRealtimeChannel;
    _cartRealtimeChannel = null;
    if (previous != null) unawaited(_removeCartRealtimeChannel(previous));
    if (userId == null ||
        userId.isEmpty ||
        !SupabaseService.isReady ||
        SupabaseService.client.auth.currentUser?.id != userId) {
      return;
    }
    try {
      final channel = SupabaseService.client
          .channel('customer-cart-live-${_cartRealtimeChannelSequence++}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'orders',
            table: 'carts',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'user_id',
              value: userId,
            ),
            callback: (_) => _queueCartRealtimeRefresh(generation),
          );
      _cartRealtimeChannel = channel;
      channel.subscribe((status, _) {
        if (isClosed ||
            generation != _cartRealtimeGeneration ||
            !identical(channel, _cartRealtimeChannel)) {
          return;
        }
        switch (status) {
          case RealtimeSubscribeStatus.subscribed:
            _cartRealtimeRetryAttempt = 0;
            // Cover a cart change that landed between the initial snapshot
            // request and the channel becoming active.
            _queueCartRealtimeRefresh(generation);
          case RealtimeSubscribeStatus.channelError:
          case RealtimeSubscribeStatus.timedOut:
          case RealtimeSubscribeStatus.closed:
            _scheduleCartRealtimeRetry(generation);
        }
      });
    } catch (error) {
      if (kDebugMode) {
        SafeDiagnostics.recordFailure(
          operation: 'cart.realtime_subscribe',
          error: error,
        );
      }
      _scheduleCartRealtimeRetry(generation);
    }
  }

  void _queueCartRealtimeRefresh(int generation) {
    if (isClosed || generation != _cartRealtimeGeneration) return;
    _cartRealtimeRefreshTimer?.cancel();
    _cartRealtimeRefreshTimer = Timer(const Duration(milliseconds: 300), () {
      _cartRealtimeRefreshTimer = null;
      if (!isClosed && generation == _cartRealtimeGeneration) {
        unawaited(load());
      }
    });
  }

  /// Simulates the owner-filtered realtime invalidation in cart sync tests.
  @visibleForTesting
  void refreshAfterRemoteCartChange() =>
      _queueCartRealtimeRefresh(_cartRealtimeGeneration);

  void _scheduleCartRealtimeRetry(int generation) {
    if (isClosed ||
        generation != _cartRealtimeGeneration ||
        _cartRealtimeRetryTimer != null ||
        _identity == null) {
      return;
    }
    final seconds = 1 << _cartRealtimeRetryAttempt.clamp(0, 4);
    _cartRealtimeRetryAttempt = (_cartRealtimeRetryAttempt + 1).clamp(0, 4);
    _cartRealtimeRetryTimer = Timer(Duration(seconds: seconds), () {
      _cartRealtimeRetryTimer = null;
      if (!isClosed && generation == _cartRealtimeGeneration) {
        _openCartRealtime(_identity);
      }
    });
  }

  Future<void> _removeCartRealtimeChannel(RealtimeChannel channel) async {
    if (!SupabaseService.isReady) return;
    try {
      await SupabaseService.client.removeChannel(channel);
    } catch (_) {
      // A closed or replaced realtime channel needs no additional recovery.
    }
  }

  void _closeCartRealtime() {
    _cartRealtimeGeneration++;
    _cartRealtimeRefreshTimer?.cancel();
    _cartRealtimeRefreshTimer = null;
    _cartRealtimeRetryTimer?.cancel();
    _cartRealtimeRetryTimer = null;
    final channel = _cartRealtimeChannel;
    _cartRealtimeChannel = null;
    if (channel != null) unawaited(_removeCartRealtimeChannel(channel));
  }

  /// Lines one cart can hold, from the shared [CartLimits] contract.
  static const _maxItems = CartLimits.maxLines;

  /// Guards guest adoption: concurrent loads must not adopt the same guest
  /// lines twice (quantities would double), and a retry must not replay them.
  bool _adoptingGuestCart = false;

  /// While guest lines are being merged, account persistence is deferred so an
  /// interrupted adoption cannot leave a partially written account cart.
  bool _suppressPersist = false;

  /// While guest lines are being merged, the server write is deferred too, so
  /// the merge reaches the server as one cart instead of one write per line.
  bool _suppressServerSync = false;

  /// Rapid cart edits are coalesced into a single server write.
  ///
  /// A customer stepping through quantities would otherwise spend the server's
  /// write budget on taps instead of on real changes.
  static const _syncDebounce = Duration(milliseconds: 700);

  Timer? _syncTimer;

  /// Tail of the queue that serialises server writes.
  Future<void> _writeChain = Future<void>.value();
  (String?, int, String?)? _queuedSync;

  /// The newest load, so a caller can wait for it.
  Future<void>? _pendingLoad;
  String? _pendingLoadScope;
  final List<CartMutation> _pendingMutations = <CartMutation>[];
  String? _pendingMutationsIdentity;
  bool _pendingMutationsRestored = false;
  CartSnapshot? _serverSnapshot;
  Future<void> _persistChain = Future<void>.value();
  bool _lastPersistenceSucceeded = true;
  int _branchChangeGeneration = 0;
  bool _isBranchChanging = false;

  /// Current server version, when a versioned repository has read this branch.
  int? get serverRevision => _serverSnapshot?.revision;
  bool get hasPendingServerChanges => _pendingMutations.isNotEmpty;
  bool get requiresServerSync => _canWriteToServer;
  bool get isBranchChanging => _isBranchChanging;
  bool get isRefreshingSnapshot => _pendingLoad != null;

  /// Records the server revision returned by a cart-scoped validation that
  /// synchronized the same line snapshot.
  void acceptServerRevision(int revision) {
    final snapshot = _serverSnapshot;
    if (snapshot == null || revision < snapshot.revision) return;
    _serverSnapshot = CartSnapshot(
      cartId: snapshot.cartId,
      revision: revision,
      lines: snapshot.lines,
    );
  }

  Future<void> load() {
    if (isClosed) return Future<void>.value();
    final scope = '${_userId ?? 'guest'}|${branchId?.trim() ?? 'base'}';
    final pending = _pendingLoad;
    if (pending != null && _pendingLoadScope == scope) return pending;
    // A reconnect/resume read clears the server revision too. Preserve the
    // visible lines, but announce the read before that revision is invalidated.
    emit(CartState(items: state.items, isLoading: true));
    late final Future<void> future;
    future = _load(readServer: true).whenComplete(() {
      if (identical(_pendingLoad, future)) {
        _pendingLoad = null;
        _pendingLoadScope = null;
        if (!isClosed) {
          emit(
            CartState(
              items: state.items,
              error: state.error,
              isLoading: _isBranchChanging,
            ),
          );
        }
      }
    });
    _pendingLoad = future;
    _pendingLoadScope = scope;
    return future;
  }

  /// Completes when the newest load has finished.
  ///
  /// The constructor starts a load without awaiting it, so a caller that has
  /// to observe the result — a test, or a screen that opens right after the
  /// app started — needs a handle on it.
  @visibleForTesting
  Future<void> get settled => _pendingLoad ?? Future<void>.value();

  /// Completes after the currently queued local cart writes have settled.
  ///
  /// Cart actions update UI state synchronously and persist in the background.
  /// Callers that must observe the device snapshot can await this barrier.
  Future<void> get persistenceSettled => _persistChain;

  /// Writes the cart to the server right now instead of waiting for the
  /// debounce window to close.
  Future<void> flushServerSync() => _syncToServer();

  // Only an explicit retry can re-read an unchanged cart after a failed quote.
  Future<void> refreshSnapshotForQuote() async {
    if (!_canReadFromServer || hasPendingServerChanges || isClosed) return;
    final generation = _loadGeneration;
    final identity = _userId;
    final branch = branchId!.trim();
    final previous = _serverSnapshot;
    bool unchanged() =>
        !isClosed &&
        generation == _loadGeneration &&
        identity == _userId &&
        branchId?.trim() == branch &&
        identical(previous, _serverSnapshot) &&
        !hasPendingServerChanges;
    final fresh = await _cartRepository.fetchSnapshot(branchId: branch);
    if (fresh == null || !unchanged()) {
      throw StateError('Cart snapshot unavailable.');
    }
    if (fresh.revision == previous?.revision &&
        fresh.cartId == previous?.cartId) {
      return;
    }
    final entries = mergeServerLines(
      fresh.lines,
      _entriesForItems(state.items),
    );
    final items = await _resolveItems(entries, () async => {});
    if (!unchanged()) throw StateError('Cart changed during quote refresh.');
    _serverSnapshot = fresh;
    emit(CartState(items: items));
  }

  /// Restores the cart.
  ///
  /// For a signed-in customer with a branch the server owns the result: the
  /// server cart replaces the device copy. A change the server has not
  /// accepted yet is pushed first, because the device is then the newer of the
  /// two and the server would otherwise answer with the older cart. When the
  /// server cannot be reached the device copy is kept and the failure is
  /// reported, so an old cache is never shown as confirmed server data.
  Future<void> _load({required bool readServer}) async {
    final generation = ++_loadGeneration;
    final editGeneration = _localEditGeneration;
    if (readServer) _serverSnapshot = null;
    try {
      final raw = await SharedPref.getValue(key: _key);
      if (isClosed) return;
      Map<String, ProductModel>? productsById;
      Future<Map<String, ProductModel>> catalog() async {
        final cached = productsById;
        if (cached != null) return cached;
        // Cart restoration knows its product IDs, so the resolver will fetch
        // exactly those IDs in one batch instead of downloading a 200-row
        // catalogue page and then issuing per-item fallbacks.
        productsById = <String, ProductModel>{};
        return productsById!;
      }

      // An empty storage slot is a real answer: this account's cart is empty.
      // Skipping the emit used to leave the previous account's lines on screen
      // because nothing replaced them. Resolving zero entries never touches the
      // catalogue, so an empty cart still costs no request.
      final cachedEntries = (raw == null || raw.isEmpty)
          ? const <Map<String, dynamic>>[]
          : decodeCartEntries(raw);
      await _restorePendingMutations(raw);

      Object? serverError;
      List<CartLine>? serverLines;
      // The lines above were read from the previous identity's slot; a
      // transition that happened meanwhile must not let them be written into
      // the new account's cart.
      if (generation != _loadGeneration) return;
      if (readServer && _canWriteToServer && _pendingMutations.isNotEmpty) {
        // A server read cannot replace durable local intent that has not been
        // acknowledged. Replay the same pinned operations first; never overlay
        // unknown outcomes as deltas, which could apply an addition twice.
        if (state.items.isEmpty && cachedEntries.isNotEmpty) {
          final restored = await _resolveItems(cachedEntries, catalog);
          if (isClosed ||
              generation != _loadGeneration ||
              editGeneration != _localEditGeneration) {
            return;
          }
          emit(CartState(items: restored, isLoading: true));
        }
        await _syncToServer();
        if (isClosed || generation != _loadGeneration) return;
        if (_pendingMutations.isNotEmpty) {
          emit(
            CartState(
              items: state.items,
              error: state.error ?? AppCopy.cartSyncFailed,
            ),
          );
          return;
        }
      }
      if (readServer && _canWriteToServer && _hasUnassignedCartIntent) {
        await _replaceBranchContents(
          state.items.isEmpty && editGeneration == _localEditGeneration
              ? cachedEntries
              : _entriesForItems(state.items),
          branchId!.trim(),
          () => !isClosed && generation == _loadGeneration,
        );
        return;
      }
      if (readServer && _canReadFromServer) {
        try {
          final snapshot = await _cartRepository.fetchSnapshot(
            branchId: branchId!.trim(),
          );
          if (isClosed ||
              generation != _loadGeneration ||
              editGeneration != _localEditGeneration) {
            return;
          }
          _serverSnapshot = snapshot;
          serverLines = snapshot?.lines;
        } catch (error) {
          serverError = error;
        }
      }
      if (isClosed) return;
      // A newer load, or a newer identity, already owns the state.
      if (generation != _loadGeneration ||
          editGeneration != _localEditGeneration) {
        return;
      }

      final entries = serverLines == null
          ? cachedEntries
          : mergeServerLines(serverLines, cachedEntries);
      final items = await _resolveItems(entries, catalog);
      if (isClosed) return;
      if (generation != _loadGeneration ||
          editGeneration != _localEditGeneration) {
        return;
      }
      // Emitted whatever the result is: an empty cart is an answer, and the
      // load flag has to clear for it too, or the page would spin on a skeleton
      // for a customer who genuinely has nothing in the cart.
      emit(
        CartState(
          items: items,
          error: serverError == null ? null : AppCopy.couldNotLoadCart,
          isLoading: false,
        ),
      );
      if (serverError != null) addError(serverError);

      // One-time adoption: a guest cart becomes the account's cart on the
      // first load after sign-in, then the guest slot is cleared so a later
      // sign-out starts empty instead of replaying old lines. The slot is
      // claimed before processing so overlapping loads cannot adopt twice
      // (quantities would double), and a retry never replays adopted lines.
      if (_userId != null && !_adoptingGuestCart) {
        _adoptingGuestCart = true;
        _suppressPersist = true;
        _suppressServerSync = true;
        String? guestRaw;
        List<Map<String, dynamic>> guestEntries = const [];
        final preAdoptionItems = List<CartItem>.from(state.items);
        try {
          guestRaw = await SharedPref.getValue(key: storageKeyFor(null));
          guestEntries = guestRaw == null || guestRaw.isEmpty
              ? const <Map<String, dynamic>>[]
              : decodeCartEntries(guestRaw);
          if (guestEntries.isNotEmpty) {
            // Claim the guest slot first so concurrent/retried loads cannot
            // adopt the same lines twice.
            await SharedPref.setValue(
              key: storageKeyFor(null),
              value: jsonEncode([]),
            );

            bool aborted = false;
            for (final entry in guestEntries) {
              if (isClosed ||
                  generation != _loadGeneration ||
                  _identity != _userId) {
                aborted = true;
                break;
              }

              if (entry['isBundle'] == true) {
                final bundleId =
                    entry['bundleId']?.toString() ??
                    entry['productId']?.toString() ??
                    '';
                if (bundleId.isEmpty) continue;
                final components = <CartBundleComponent>[];
                final rawComponents = entry['bundleComponents'];
                if (rawComponents is List) {
                  for (final raw in rawComponents) {
                    if (raw is Map) {
                      components.add(
                        CartBundleComponent.fromJson(
                          Map<String, dynamic>.from(raw),
                        ),
                      );
                    }
                  }
                }
                if (isClosed ||
                    generation != _loadGeneration ||
                    _identity != _userId) {
                  aborted = true;
                  break;
                }
                final guestImage =
                    entry['bundleImage']?.toString().trim() ?? '';
                final image = guestImage.isEmpty
                    ? await _bundleFallbackImage(components, catalog)
                    : guestImage;
                final customerBundleId = entry['customerBundleId']?.toString();
                final price =
                    (entry['bundlePrice'] as num?)?.toDouble() ??
                    (entry['unitPrice'] as num?)?.toDouble() ??
                    0;
                if (customerBundleId != null && customerBundleId.isNotEmpty) {
                  addPersonalBundle(
                    customerBundleId: customerBundleId,
                    title: entry['bundleTitle']?.toString() ?? '',
                    image: image,
                    price: price,
                    components: components,
                    quantity: entry['quantity'] as int? ?? 1,
                  );
                } else {
                  addBundle(
                    bundleId: bundleId,
                    titleAr: entry['bundleNameAr']?.toString(),
                    titleEn: entry['bundleNameEn']?.toString(),
                    title: entry['bundleTitle']?.toString() ?? '',
                    titleCopy: AppCopy.bundleLabel,
                    image: image,
                    price: price,
                    components: components,
                    quantity: entry['quantity'] as int? ?? 1,
                    note: entry['note'] as String? ?? '',
                    optionValueIds:
                        (entry['optionValueIds'] as List?)
                            ?.map((e) => e.toString())
                            .toList() ??
                        const <String>[],
                  );
                }
                continue;
              }

              final guestProductId = entry['productId']?.toString() ?? '';
              if (guestProductId.isEmpty) continue;
              final product =
                  (await catalog())[guestProductId] ??
                  await _catalogRepository.getById(
                    guestProductId,
                    branchId: branchId,
                  );
              if (isClosed ||
                  generation != _loadGeneration ||
                  _identity != _userId) {
                aborted = true;
                break;
              }
              if (product == null) continue;
              add(
                product,
                quantity: entry['quantity'] as int? ?? 1,
                note: entry['note'] as String? ?? '',
                optionValueIds:
                    (entry['optionValueIds'] as List?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    const <String>[],
                unitPrice: (entry['unitPrice'] as num?)?.toDouble(),
                bundleId: entry['bundleId']?.toString(),
              );
            }

            if (aborted ||
                isClosed ||
                generation != _loadGeneration ||
                _identity != _userId) {
              aborted = true;
            }

            if (aborted) {
              // Restore the claimed guest slot. The account slot was not
              // persisted during adoption because persistence was suppressed.
              await SharedPref.setValue(
                key: storageKeyFor(null),
                value: guestRaw ?? jsonEncode(guestEntries),
              );
              if (!isClosed &&
                  generation == _loadGeneration &&
                  _identity == _userId) {
                emit(CartState(items: preAdoptionItems));
              }
            } else {
              // One authoritative write after all lines have merged.
              _suppressPersist = false;
              _enqueueCartMutation(preAdoptionItems, state.items);
              await _persist();
              // The merged cart has to reach the server as well.
            }
          }
        } catch (error, stackTrace) {
          // Restore the guest slot; do not overwrite the account slot because
          // adoption never persisted it.
          bool restored = false;
          try {
            await SharedPref.setValue(
              key: storageKeyFor(null),
              value: guestRaw ?? jsonEncode(guestEntries),
            );
            restored = true;
          } catch (restoreError, restoreStackTrace) {
            if (!isClosed) {
              addError(restoreError, restoreStackTrace);
            }
          }
          if (!restored) {
            // Report that recovery itself failed.
            if (!isClosed) {
              addError(StateError('Guest cart restoration failed'), stackTrace);
            }
          }
          if (!isClosed &&
              generation == _loadGeneration &&
              _identity == _userId) {
            // The customer reads a sentence about the cart, never the
            // exception; the cause still goes to addError below.
            emit(
              CartState(items: preAdoptionItems, error: AppCopy.cartSyncFailed),
            );
          }
          if (!isClosed) {
            addError(error, stackTrace);
          }
        } finally {
          _suppressPersist = false;
          _suppressServerSync = false;
          _adoptingGuestCart = false;
        }
        if (!isClosed &&
            generation == _loadGeneration &&
            _identity == _userId) {
          _scheduleServerSync();
        }
      }
    } catch (error, stackTrace) {
      // Best-effort: start with an empty cart rather than crash, but keep
      // the failure visible so a sync problem is recoverable.
      if (!isClosed) {
        emit(CartState(items: state.items, error: AppCopy.couldNotLoadCart));
        addError(error, stackTrace);
      }
    }
  }

  /// Whether the cart can be written to and read from the server right now.
  bool get _canReadFromServer =>
      _userId != null && (branchId?.trim() ?? '').isNotEmpty;

  bool get _canWriteToServer => _serverWritesEnabled && _canReadFromServer;

  /// Points the cart at another branch.
  ///
  /// The cart belongs to the customer, not to the branch: the lines stay, only
  /// the prices and the availability follow the new branch. The very first
  /// branch is different — there the server holds the cart for that branch,
  /// so it is restored only when no current local cart intent exists. Every
  /// deliberate selection carries the visible cart exactly; old branch rows
  /// must not introduce products the customer did not add.
  Future<void> setBranch(String? branchId) async {
    if (branchId == this.branchId) return Future.value();
    final generation = ++_branchChangeGeneration;
    final identity = _userId;
    _isBranchChanging = true;
    final previous = this.branchId;
    emit(CartState(items: state.items, isLoading: true));
    bool current() =>
        !isClosed &&
        generation == _branchChangeGeneration &&
        identity == _userId;
    try {
      final pending = _pendingLoad;
      if (pending != null) await pending;
      if (!current()) return;
      final visibleItems = List<CartItem>.of(state.items);
      this.branchId = branchId;
      final firstBranch = previous == null || previous.trim().isEmpty;
      if (firstBranch && visibleItems.isEmpty && !_hasUnassignedCartIntent) {
        await load();
        return;
      }
      final targetBranchId = branchId?.trim();
      if (targetBranchId == null || targetBranchId.isEmpty) {
        _serverSnapshot = null;
        return;
      }
      // A server-restored cart can be newer than (or absent from) device
      // storage. Reprice the visible cart instead of reloading a stale cache
      // and turning a cache miss into deletion of the target server cart.
      ++_loadGeneration;
      _pendingLoad = null;
      _pendingLoadScope = null;
      _serverSnapshot = null;
      await _replaceBranchContents(
        _entriesForItems(visibleItems),
        targetBranchId,
        current,
      );
    } catch (error, stackTrace) {
      if (current()) {
        emit(CartState(items: state.items, error: AppCopy.cartSyncFailed));
        addError(error, stackTrace);
      }
    } finally {
      if (!isClosed && generation == _branchChangeGeneration) {
        _isBranchChanging = false;
        emit(CartState(items: state.items, error: state.error));
      }
    }
  }

  Future<void> _replaceBranchContents(
    List<Map<String, dynamic>> entries,
    String targetBranchId,
    bool Function() current,
  ) async {
    final preparation = Object();
    _branchPreparation = preparation;
    _hasUnassignedCartIntent = true;
    try {
      // Persist the carried intent before any network request. Edits during
      // preparation update this same durable cart, not a competing delta.
      if (state.items.isNotEmpty || entries.isEmpty) await _persist();
      final edits = _localEditGeneration;
      final resolved = await _resolveItems(entries, () async => {});
      if (!current()) return;
      if (edits == _localEditGeneration) {
        emit(CartState(items: resolved, isLoading: true));
      }
      if (_canWriteToServer) {
        // Finish already-pinned operations before comparing the target. An
        // unknown acknowledgement must replay its receipt, never be doubled.
        if (_pendingMutations.isNotEmpty) await _syncToServer();
        if (!current() || _pendingMutations.isNotEmpty) return;
        final target = await _cartRepository.fetchSnapshot(
          branchId: targetBranchId,
        );
        if (!current() || target == null) return;
        final changes = cartDeltasBetween(
          target.lines,
          serverLinesForItems(state.items),
        );
        _serverSnapshot = target;
        if (changes.isNotEmpty) {
          _pendingMutations.add(
            CartMutation(
              id: IdempotencyKey.create(),
              branchId: targetBranchId,
              changes: changes,
            ),
          );
        }
      }
      await _persist();
    } finally {
      if (identical(_branchPreparation, preparation)) _branchPreparation = null;
    }
    if (!current()) return;
    await _syncToServer();
    if (current() && _pendingMutations.isEmpty) {
      _hasUnassignedCartIntent = false;
      await _persist();
    }
  }

  void add(
    ProductModel product, {
    int quantity = 1,
    String note = '',
    List<String> optionValueIds = const [],
    double? unitPrice,
    String? bundleId,
  }) {
    final previousItems = state.items;
    final items = [...state.items];
    final optionIds = [
      for (final id in optionValueIds)
        if (id.trim().isNotEmpty) id,
    ]..sort();
    final index = items.indexWhere(
      (item) =>
          item.product.id == product.id &&
          item.note == note &&
          sameOptionIds(item.optionValueIds, optionIds),
    );
    if (index == -1 && items.length >= _maxItems) {
      // The device slot and the restored list both stop at this many lines, so
      // a line added past the cap would sit on screen and disappear on the next
      // restart. The customer is told the line was not taken.
      emit(CartState(items: state.items, error: AppCopy.cartLineLimitReached));
      return;
    }
    if (index == -1) {
      items.add(
        CartItem(
          product: product,
          quantity: quantity.clamp(1, CartLimits.maxQuantity),
          note: note,
          optionValueIds: optionIds,
          unitPrice: unitPrice,
          bundleId: bundleId,
        ),
      );
    } else {
      items[index] = items[index].copyWith(
        quantity: (items[index].quantity + quantity).clamp(
          1,
          CartLimits.maxQuantity,
        ),
        // A re-add updates the price (and bundle membership) on both sides,
        // matching the server's ON CONFLICT update.
        unitPrice: unitPrice,
        bundleId: bundleId,
      );
    }
    emit(CartState(items: items));
    _onCartChanged(previousItems: previousItems);
    _recordCartEvent(
      'product_added_to_cart',
      product.id,
      quantity: quantity.clamp(1, CartLimits.maxQuantity),
    );
  }

  /// Adds an entire bundle as a single cart line.
  ///
  /// The bundle keeps its own identity, name, image and price; its components
  /// are retained for checkout expansion but never become separate cart lines.
  void addBundle({
    required String bundleId,
    required String title,
    String? titleAr,
    String? titleEn,
    AppCopy? titleCopy,
    required String image,
    required double price,
    required List<CartBundleComponent> components,
    int quantity = 1,
    String note = '',
    List<String> optionValueIds = const [],
  }) {
    final previousItems = state.items;
    final items = [...state.items];
    final optionIds = [
      for (final id in optionValueIds)
        if (id.trim().isNotEmpty) id,
    ]..sort();
    final product = ProductModel(
      id: 'bundle:$bundleId',
      name: title,
      nameAr: titleAr,
      nameEn: titleEn,
      nameCopy: titleCopy,
      price: price,
      image: image,
    );
    final index = items.indexWhere(
      (item) =>
          item.isBundle &&
          item.bundleId == bundleId &&
          item.note == note &&
          sameOptionIds(item.optionValueIds, optionIds),
    );
    if (index == -1 && items.length >= _maxItems) {
      emit(CartState(items: state.items, error: AppCopy.cartLineLimitReached));
      return;
    }
    if (index == -1) {
      items.add(
        CartItem(
          product: product,
          quantity: quantity.clamp(1, CartLimits.maxQuantity),
          note: note,
          optionValueIds: optionIds,
          unitPrice: price,
          bundleId: bundleId,
          bundleComponents: components,
        ),
      );
    } else {
      items[index] = items[index].copyWith(
        quantity: (items[index].quantity + quantity).clamp(
          1,
          CartLimits.maxQuantity,
        ),
        unitPrice: price,
        bundleComponents: components,
      );
    }
    emit(CartState(items: items));
    _onCartChanged(previousItems: previousItems);
    _recordCartEvent(
      'product_added_to_cart',
      bundleId,
      quantity: quantity.clamp(1, CartLimits.maxQuantity),
      itemKind: 'bundle',
    );
  }

  /// Adds a customer's saved product list as one visible cart row while its
  /// components remain ordinary, branch-priced products on the server.
  void addPersonalBundle({
    required String customerBundleId,
    required String title,
    required String image,
    required double price,
    required List<CartBundleComponent> components,
    int quantity = 1,
  }) {
    if (components.isEmpty) return;
    final previousItems = state.items;
    final items = [...state.items];
    final index = items.indexWhere(
      (item) => item.customerBundleId == customerBundleId && item.isBundle,
    );
    if (index == -1 && items.length >= _maxItems) {
      emit(CartState(items: state.items, error: AppCopy.cartLineLimitReached));
      return;
    }
    final product = ProductModel(
      id: 'personal-bundle:$customerBundleId',
      name: title,
      nameAr: title,
      price: price,
      image: image,
    );
    if (index == -1) {
      items.add(
        CartItem(
          product: product,
          quantity: quantity.clamp(1, CartLimits.maxQuantity),
          unitPrice: price,
          customerBundleId: customerBundleId,
          bundleComponents: components,
        ),
      );
    } else {
      items[index] = items[index].copyWith(
        quantity: (items[index].quantity + quantity).clamp(
          1,
          CartLimits.maxQuantity,
        ),
        unitPrice: price,
        bundleComponents: components,
      );
    }
    emit(CartState(items: items));
    _onCartChanged(previousItems: previousItems);
    _recordCartEvent(
      'product_added_to_cart',
      'saved_bundle',
      quantity: quantity.clamp(1, CartLimits.maxQuantity),
      itemKind: 'saved_bundle',
    );
  }

  /// Kept for callers that only know a product. The cart page and stepper now
  /// use the line-specific variants below, so different notes/options for the
  /// same product are no longer conflated.
  void increment(String productId) => _changeQuantityForProduct(productId, 1);

  void decrement(String productId) => _changeQuantityForProduct(productId, -1);

  void remove(String productId) {
    final previousItems = state.items;
    final removed = state.items
        .where((item) => item.product.id == productId)
        .toList(growable: false);
    if (removed.isEmpty) return;
    emit(
      CartState(
        items: state.items
            .where((item) => item.product.id != productId)
            .toList(),
      ),
    );
    _onCartChanged(previousItems: previousItems);
    for (final item in removed) {
      _recordCartEvent(
        'product_removed_from_cart',
        item.isBundle
            ? (item.bundleId ?? item.customerBundleId ?? 'bundle')
            : item.product.id,
        quantity: item.quantity,
        itemKind: item.isBundle ? 'bundle' : 'product',
      );
    }
  }

  void incrementLine(String lineId) => _changeQuantity(lineId, 1);

  void decrementLine(String lineId) => _changeQuantity(lineId, -1);

  void removeLine(String lineId) {
    final previousItems = state.items;
    final matches = state.items.where((item) => item.lineId == lineId);
    if (matches.isEmpty) return;
    final removed = matches.first;
    emit(
      CartState(
        items: state.items.where((item) => item.lineId != lineId).toList(),
      ),
    );
    _onCartChanged(previousItems: previousItems);
    _recordCartEvent(
      'product_removed_from_cart',
      removed.isBundle
          ? (removed.bundleId ?? removed.customerBundleId ?? 'bundle')
          : removed.product.id,
      quantity: removed.quantity,
      itemKind: removed.isBundle ? 'bundle' : 'product',
    );
  }

  /// A newer cart can arrive during 3DS. Never turn its contents into a
  /// deletion, or send a second removal after server-side reconciliation.
  void completePurchase(List<CartItem> purchased, {required bool reconciled}) {
    if (isClosed ||
        hasPendingServerChanges ||
        cartDeltasBetween(
          serverLinesForItems(purchased),
          serverLinesForItems(state.items),
        ).isNotEmpty) {
      return;
    }
    if (!reconciled) {
      clear();
      unawaited(flushServerSync().catchError((_) {}));
      return;
    }
    _syncTimer?.cancel();
    _syncTimer = null;
    _serverSnapshot = null;
    emit(const CartState(items: []));
    unawaited(_persist());
    // Keep any later edits made on another device. This read cannot write a
    // stale empty cart back over a newer server revision.
    unawaited(
      refreshSnapshotForQuote()
          .timeout(const Duration(seconds: 15))
          .then((_) => _persist())
          .catchError((_) {}),
    );
  }

  void clear() {
    final previousItems = state.items;
    emit(const CartState(items: []));
    _onCartChanged(previousItems: previousItems);
  }

  @override
  Future<void> close() async {
    _authSubscription?.cancel();
    _authSubscription = null;
    _closeCartRealtime();
    _syncTimer?.cancel();
    _syncTimer = null;
    await super.close();
  }

  /// A cart change: persist its semantic operation before scheduling sync.
  void _onCartChanged({required List<CartItem> previousItems}) {
    ++_localEditGeneration;
    if ((branchId?.trim() ?? '').isEmpty || _branchPreparation != null) {
      _hasUnassignedCartIntent = true;
    }
    if (!_suppressServerSync && _branchPreparation == null) {
      _enqueueCartMutation(previousItems, state.items);
    }
    unawaited(_persist());
    if (_suppressServerSync) return;
    if (_branchPreparation != null) return;
    _scheduleServerSync();
  }

  void _enqueueCartMutation(
    List<CartItem> previousItems,
    List<CartItem> nextItems,
  ) {
    if (!_serverWritesEnabled || !_canWriteToServer) return;
    final changes = cartDeltasBetween(
      serverLinesForItems(previousItems),
      serverLinesForItems(nextItems),
    );
    if (changes.isEmpty) return;
    _pendingMutationsIdentity = _userId;
    _pendingMutations.add(
      CartMutation(
        id: IdempotencyKey.create(),
        branchId: branchId!.trim(),
        changes: changes,
      ),
    );
  }

  void _recordCartEvent(
    String eventType,
    String productId, {
    required int quantity,
    String itemKind = 'product',
  }) {
    if (_suppressServerSync || _userId == null) return;
    final branch = branchId?.trim();
    if (branch == null || branch.isEmpty) return;
    unawaited(
      _marketingEvents.record(
        eventType: eventType,
        branchId: branch,
        properties: {
          'product_id': productId,
          'quantity': quantity,
          'item_kind': itemKind,
        },
      ),
    );
  }

  void _scheduleServerSync() {
    if (_suppressServerSync) return;
    if (!_canWriteToServer) return;
    final identity = _userId;
    _syncTimer?.cancel();
    _syncTimer = Timer(_syncDebounce, () {
      // The account may have changed while the window was open.
      if (_userId != identity) return;
      unawaited(_syncToServer());
    });
  }

  /// Writes the current cart to the server.
  ///
  /// A failure is reported, never swallowed: the customer keeps the lines on
  /// the device, the pending flag stays set so the next attempt pushes them
  /// again, and the error reaches the screen.
  ///
  /// Writes are queued: two changes can never reach the server out of order,
  /// which would let an older cart overwrite a newer one.
  Future<void> _syncToServer() {
    final identity = _userId;
    final key = (identity, _loadGeneration, _pendingMutations.lastOrNull?.id);
    if (_queuedSync == key) return _writeChain;
    _queuedSync = key;
    final next = _writeChain.then((_) async {
      try {
        if (_loadGeneration == key.$2) await _writeNow(identity);
      } finally {
        if (_queuedSync == key) _queuedSync = null;
      }
    });
    _writeChain = next;
    return next;
  }

  Future<void> _writeNow(String? identity) async {
    _syncTimer?.cancel();
    _syncTimer = null;
    if (isClosed) return;
    if (_userId != identity) return;
    if (!_canWriteToServer) return;
    try {
      final hadPendingMutations = _pendingMutations.isNotEmpty;
      await _drainVersionedMutations(identity);
      // A checkout barrier with nothing to write already has a resolved cart.
      // Re-fetching its products here delayed every quote/coupon and emitted
      // an unnecessary cart refresh while those operations were in flight.
      if (hadPendingMutations &&
          _pendingMutations.isEmpty &&
          _branchPreparation == null) {
        final snapshot = _serverSnapshot;
        if (snapshot != null && !isClosed && _userId == identity) {
          final entries = mergeServerLines(
            snapshot.lines,
            _entriesForItems(state.items),
          );
          final products = await _resolveItems(entries, () async => {});
          if (!isClosed &&
              _userId == identity &&
              _pendingMutations.isEmpty &&
              identical(snapshot, _serverSnapshot)) {
            emit(CartState(items: products));
          }
        }
      }
      if (isClosed || _userId != identity) return;
      if (!isClosed && state.error != null) {
        emit(CartState(items: state.items));
      }
    } catch (error, stackTrace) {
      if (_userId != identity) return;
      if (!isClosed) {
        emit(CartState(items: state.items, error: AppCopy.cartSyncFailed));
        addError(error, stackTrace);
      }
    }
  }

  Future<void> _drainVersionedMutations(String? identity) async {
    if (!_serverWritesEnabled) return;
    await _persistChain;
    if (!_lastPersistenceSucceeded) {
      throw StateError('Cart changes could not be saved on this device.');
    }

    var conflicts = 0;
    while (_pendingMutations.isNotEmpty) {
      if (isClosed || _userId != identity) return;
      var mutation = _pendingMutations.first;
      bool stillCurrent() =>
          !isClosed &&
          _userId == identity &&
          identical(_pendingMutations.firstOrNull, mutation);
      CartSnapshot? base;
      if (mutation.requestLines == null || mutation.expectedRevision == null) {
        base = mutation.branchId == (branchId?.trim() ?? '')
            ? _serverSnapshot
            : null;
        base ??= await _cartRepository.fetchSnapshot(
          branchId: mutation.branchId,
        );
        if (!stillCurrent()) return;
        if (base == null) throw StateError('Cart snapshot is unavailable.');
        final requestLines = applyCartDeltas(base.lines, mutation.changes);
        mutation = CartMutation(
          id: mutation.id,
          branchId: mutation.branchId,
          changes: mutation.changes,
          expectedRevision: base.revision,
          requestLines: requestLines,
        );
        _pendingMutations[0] = mutation;
        await _persist();
        if (!_lastPersistenceSucceeded) {
          throw StateError('Pending cart operation could not be saved.');
        }
      }

      try {
        if (!stillCurrent()) return;
        final accepted = await _cartRepository.replaceSnapshot(
          branchId: mutation.branchId,
          expectedRevision: mutation.expectedRevision!,
          operationId: mutation.id,
          lines: mutation.requestLines!,
        );
        if (!stillCurrent()) return;
        if (mutation.branchId == (branchId?.trim() ?? '')) {
          _serverSnapshot = accepted;
        }
        _pendingMutations.removeAt(0);
        await _persist();
        if (!_lastPersistenceSucceeded) {
          // Keep the operation in this process as well. The server receipt
          // makes retry after process restart safe even if this write fails.
          _pendingMutations.insert(0, mutation);
          throw StateError('Cart sync acknowledgement could not be saved.');
        }
        conflicts = 0;
      } on PostgrestException catch (error) {
        final bundle = RegExp(r'^bundle ([0-9a-fA-F-]+) has no price$')
            .firstMatch(error.message)
            ?.group(1);
        if (error.code != '23514' ||
            bundle == null ||
            !stillCurrent() ||
            _pendingMutations.length < 2 ||
            !mutation.isUndoneBundleAddition(_pendingMutations[1], bundle)) {
          rethrow;
        }
        final pair = _pendingMutations.take(2).toList();
        _pendingMutations.removeRange(0, 2);
        await _persist();
        if (isClosed || _userId != identity) return;
        if (!_lastPersistenceSucceeded) {
          _pendingMutations.insertAll(0, pair);
          rethrow;
        }
        conflicts = 0;
      } on CartRevisionConflict {
        if (!stillCurrent()) return;
        // A definitive rejection invalidates the pinned request even when
        // the following snapshot read fails. Keep the same operation ID.
        mutation = CartMutation(
          id: mutation.id,
          branchId: mutation.branchId,
          changes: mutation.changes,
        );
        _pendingMutations[0] = mutation;
        if (mutation.branchId == (branchId?.trim() ?? '')) {
          _serverSnapshot = null;
        }
        await _persist();
        if (!stillCurrent()) return;
        if (!_lastPersistenceSucceeded || ++conflicts > 1) rethrow;
        // A known rejected CAS did not apply the operation. Rebase only its
        // semantic deltas over a fresh server snapshot and pin the next exact
        // request before sending. Network-unknown outcomes are never rebased.
        final fresh = await _cartRepository.fetchSnapshot(
          branchId: mutation.branchId,
        );
        if (!stillCurrent()) return;
        if (fresh == null) rethrow;
        final rebased = CartMutation(
          id: mutation.id,
          branchId: mutation.branchId,
          changes: mutation.changes,
          expectedRevision: fresh.revision,
          requestLines: applyCartDeltas(fresh.lines, mutation.changes),
        );
        _pendingMutations[0] = rebased;
        if (rebased.branchId == (branchId?.trim() ?? '')) {
          _serverSnapshot = fresh;
        }
        await _persist();
        if (!_lastPersistenceSucceeded) {
          throw StateError('Rebased cart operation could not be saved.');
        }
      }
    }
  }

  void _changeQuantityForProduct(String productId, int delta) {
    final previousItems = state.items;
    final items = [...previousItems];
    final index = items.indexWhere((item) => item.product.id == productId);
    _applyQuantity(items, index, delta, previousItems);
  }

  void _changeQuantity(String lineId, int delta) {
    final previousItems = state.items;
    final items = [...previousItems];
    final index = items.indexWhere((item) => item.lineId == lineId);
    _applyQuantity(items, index, delta, previousItems);
  }

  void _applyQuantity(
    List<CartItem> items,
    int index,
    int delta,
    List<CartItem> previousItems,
  ) {
    if (index == -1) return;
    final quantity = (items[index].quantity + delta).clamp(
      0,
      CartLimits.maxQuantity,
    );
    if (quantity <= 0) {
      final removed = items.removeAt(index);
      _recordCartEvent(
        'product_removed_from_cart',
        removed.isBundle
            ? (removed.bundleId ?? removed.customerBundleId ?? 'bundle')
            : removed.product.id,
        quantity: removed.quantity,
        itemKind: removed.isBundle ? 'bundle' : 'product',
      );
    } else {
      items[index] = items[index].copyWith(quantity: quantity);
      final changed = items[index];
      _recordCartEvent(
        'cart_updated',
        changed.isBundle
            ? (changed.bundleId ?? changed.customerBundleId ?? 'bundle')
            : changed.product.id,
        quantity: changed.quantity,
        itemKind: changed.isBundle ? 'bundle' : 'product',
      );
    }
    emit(CartState(items: items));
    _onCartChanged(previousItems: previousItems);
  }

  Future<List<CartItem>> _resolveItems(
    List<Map<String, dynamic>> entries,
    Future<Map<String, ProductModel>> Function() catalog,
  ) async {
    if (entries.isEmpty) return const [];
    final productsById = await catalog();
    final requestedIds = <String>{};
    for (final entry in entries) {
      if (entry['isBundle'] == true) {
        final rawComponents = entry['bundleComponents'];
        if (rawComponents is List) {
          for (final raw in rawComponents) {
            if (raw is Map) {
              final id = raw['productId']?.toString() ?? '';
              if (id.isNotEmpty) requestedIds.add(id);
            }
          }
        }
      } else {
        final id = entry['productId']?.toString() ?? '';
        if (id.isNotEmpty) requestedIds.add(id);
      }
    }
    final missingIds = requestedIds
        .where((id) => !productsById.containsKey(id))
        .toList(growable: false);
    if (missingIds.isNotEmpty) {
      try {
        final missingProducts = await getProductsByIds(
          _catalogRepository,
          missingIds,
          branchId: branchId,
        );
        productsById.addAll({
          for (final product in missingProducts) product.id: product,
        });
      } catch (error, stackTrace) {
        addError(error, stackTrace);
      }
    }

    final items = <CartItem>[];
    for (final entry in entries) {
      if (entry['isBundle'] == true) {
        final customerBundleId = entry['customerBundleId']?.toString();
        final bundleId =
            entry['bundleId']?.toString() ??
            entry['productId']?.toString() ??
            '';
        if (bundleId.isEmpty) continue;
        final titleAr = entry['bundleNameAr']?.toString();
        final titleEn = entry['bundleNameEn']?.toString();
        final title = entry['bundleTitle']?.toString() ?? '';
        final price =
            (entry['bundlePrice'] as num?)?.toDouble() ??
            (entry['unitPrice'] as num?)?.toDouble() ??
            0.0;
        final quantity =
            (entry['quantity'] as num?)?.toInt().clamp(
              1,
              CartLimits.maxQuantity,
            ) ??
            1;
        final components = <CartBundleComponent>[];
        final rawComponents = entry['bundleComponents'];
        if (rawComponents is List) {
          for (final raw in rawComponents) {
            if (raw is Map) {
              components.add(
                CartBundleComponent.fromJson(Map<String, dynamic>.from(raw)),
              );
            }
          }
        }
        var image = entry['bundleImage']?.toString().trim() ?? '';
        if (customerBundleId != null && customerBundleId.isNotEmpty) {
          try {
            final savedBundle = await CustomerBundleRepository().getBundle(
              customerBundleId,
            );
            final savedImage = savedBundle?.imageUrl?.trim();
            if (savedImage != null && savedImage.isNotEmpty) {
              image = savedImage;
            }
          } catch (_) {
            // Keep the locally stored URL as an offline fallback.
          }
        }
        if (image.isEmpty) {
          image = await _bundleFallbackImage(components, catalog);
        }
        final product = ProductModel(
          id: customerBundleId != null && customerBundleId.isNotEmpty
              ? 'personal-bundle:$customerBundleId'
              : 'bundle:$bundleId',
          name: title,
          nameAr:
              titleAr ??
              (customerBundleId != null && customerBundleId.isNotEmpty
                  ? title
                  : null),
          nameEn: titleEn,
          nameCopy: AppCopy.bundleLabel,
          price: price,
          image: image,
        );
        items.add(
          CartItem(
            product: product,
            quantity: quantity,
            note: entry['note']?.toString() ?? '',
            optionValueIds: _optionIds(entry['optionValueIds']),
            unitPrice: price,
            bundleId: customerBundleId != null && customerBundleId.isNotEmpty
                ? null
                : bundleId,
            customerBundleId:
                customerBundleId != null && customerBundleId.isNotEmpty
                ? customerBundleId
                : null,
            bundleComponents: components,
          ),
        );
        if (items.length >= _maxItems) break;
        continue;
      }
      final productId = entry['productId']?.toString();
      if (productId == null || productId.isEmpty) continue;
      final product = productsById[productId];
      // Preserve unavailable lines on a branch switch instead of silently
      // dropping them; the customer can review before checkout.
      final resolvedProduct =
          product ??
          (branchId == null || branchId!.trim().isEmpty
              ? null
              : ProductModel(
                  id: productId,
                  nameCopy: AppCopy.productUnavailable,
                  price: (entry['unitPrice'] as num?)?.toDouble() ?? 0,
                  image: '',
                ));
      if (resolvedProduct == null) continue;
      final productToUse = resolvedProduct;

      final quantity =
          (entry['quantity'] as num?)?.toInt().clamp(
            1,
            CartLimits.maxQuantity,
          ) ??
          1;
      items.add(
        CartItem(
          product: productToUse,
          quantity: quantity,
          note: entry['note']?.toString() ?? '',
          optionValueIds: _optionIds(entry['optionValueIds']),
          unitPrice: (entry['unitPrice'] as num?)?.toDouble(),
          bundleId: entry['bundleId']?.toString(),
        ),
      );
      if (items.length >= _maxItems) break;
    }
    return items;
  }

  /// Picture for a bundle line whose own `image_url` column is empty.
  ///
  /// `catalog.bundles.image_url` is nullable and usually unset, and every
  /// bundle screen outside the cart already borrows the first component's
  /// picture. Reusing the same rule here means a restored cart line shows the
  /// same picture the customer just saw, instead of the "no image" tile.
  Future<String> _bundleFallbackImage(
    List<CartBundleComponent> components,
    Future<Map<String, ProductModel>> Function() catalog,
  ) async {
    final productsById = await catalog();
    final missingIds = components
        .map((component) => component.productId)
        .where((id) => !productsById.containsKey(id))
        .toSet()
        .toList(growable: false);
    if (missingIds.isNotEmpty) {
      final missingProducts = await getProductsByIds(
        _catalogRepository,
        missingIds,
        branchId: branchId,
      );
      productsById.addAll({
        for (final product in missingProducts) product.id: product,
      });
    }
    for (final component in components) {
      final product = productsById[component.productId];
      final image = product?.displayImageUrl;
      if (image != null && image.trim().isNotEmpty) return image.trim();
    }
    return '';
  }

  static List<String> _optionIds(dynamic raw) {
    if (raw is List) {
      final ids = <String>[
        for (final value in raw)
          if (value?.toString().trim().isNotEmpty ?? false) value.toString(),
      ]..sort();
      return ids;
    }
    return const [];
  }

  Future<void> _persist() async {
    if (_suppressPersist) return;
    final completion = Completer<bool>();
    _persistChain = _persistChain.then((_) async {
      try {
        final entries = _entriesForItems(state.items);
        final value = _userId == null
            ? jsonEncode(entries)
            : jsonEncode(<String, dynamic>{
                'format': 'cart-sync-v2',
                if (_hasUnassignedCartIntent) 'unassigned_intent': true,
                'entries': entries,
                'pending_operations': [
                  for (final operation in _pendingMutations) operation.toJson(),
                ],
              });
        completion.complete(
          await SharedPref.setValueConfirmed(key: _key, value: value),
        );
      } catch (_) {
        completion.complete(false);
      }
    });
    _lastPersistenceSucceeded = await completion.future;
    if (!_lastPersistenceSucceeded) {
      emit(CartState(items: state.items, error: AppCopy.cartSyncFailed));
    }
  }

  List<Map<String, dynamic>> _entriesForItems(List<CartItem> items) => [
    for (final item in items.take(_maxItems))
      {
        'productId': item.product.id,
        'quantity': item.quantity,
        if (item.note.isNotEmpty) 'note': item.note,
        if (item.optionValueIds.isNotEmpty)
          'optionValueIds': item.optionValueIds,
        if (item.unitPrice != null) 'unitPrice': item.unitPrice,
        if (item.bundleId != null && item.bundleId!.isNotEmpty)
          'bundleId': item.bundleId,
        if (item.customerBundleId != null)
          'customerBundleId': item.customerBundleId,
        if (item.isBundle) 'isBundle': true,
        if (item.isBundle) 'bundleTitle': item.product.name,
        if (item.product.nameAr != null) 'bundleNameAr': item.product.nameAr,
        if (item.product.nameEn != null) 'bundleNameEn': item.product.nameEn,
        if (item.isBundle) 'bundleImage': item.product.image,
        if (item.isBundle) 'bundlePrice': item.product.price,
        if (item.isBundle)
          'bundleComponents': item.bundleComponents
              .map((component) => component.toJson())
              .toList(),
      },
  ];

  Future<void> _restorePendingMutations(String? raw) async {
    final identity = _userId;
    if (_pendingMutationsRestored && _pendingMutationsIdentity == identity) {
      return;
    }
    final current = _pendingMutationsIdentity == identity
        ? List<CartMutation>.of(_pendingMutations)
        : const <CartMutation>[];
    _pendingMutations.clear();
    _pendingMutationsIdentity = identity;
    _pendingMutationsRestored = true;
    if (identity == null) return;
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['format'] == 'cart-sync-v2') {
        _hasUnassignedCartIntent =
            _hasUnassignedCartIntent || decoded['unassigned_intent'] == true;
        final operations = decoded['pending_operations'];
        if (operations is List) {
          for (final operation in operations) {
            if (operation is! Map) continue;
            final parsed = CartMutation.fromJson(
              Map<String, dynamic>.from(operation),
            );
            if (parsed.id.isNotEmpty &&
                parsed.branchId.isNotEmpty &&
                !current.any((operation) => operation.id == parsed.id)) {
              _pendingMutations.add(parsed);
            }
          }
        }
      }
    }
    _pendingMutations.addAll(current);
  }
}
