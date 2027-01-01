import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_plan_product.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_usage.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/shared/utils/idempotency_key.dart';

part 'subscription_state.dart';

/// The customer's coffee subscription: the plans on sale, the active one and
/// the QR pass that spends it.
class SubscriptionCubit extends Cubit<SubscriptionState> {
  static const _failureMarker = 'failed';

  SubscriptionCubit({
    required this._repository,
    String? branchId,
    this._initialSubscriptionId,
  }) : _selectedBranchId = branchId,
       super(const SubscriptionState());

  final SubscriptionRepository _repository;

  /// The branch the plans are priced and sold for.
  ///
  /// `subscriptions.list_plans` filters on it (083), and the branch selector
  /// lives on the shell under these pages, so it is state the cubit has to hold
  /// rather than a value each read is handed.
  String? _selectedBranchId;
  String? _initialSubscriptionId;

  /// Moves the page to another branch and re-reads what that branch sells.
  ///
  /// The same branch answers without a request: a rebuild that does not change
  /// the choice must not flash the grid.
  Future<void> setBranch(String? branchId) {
    if (branchId == _selectedBranchId) return Future.value();
    _selectedBranchId = branchId;
    return load();
  }

  /// One idempotency key per intended mutation, kept until it succeeds.
  ///
  /// A fresh key on every attempt made a retry after a timeout look like a
  /// request the backend had never seen, so one tap on "Subscribe" could end
  /// with two subscriptions.
  final Map<String, String> _idempotencyKeys = {};

  String _keyFor(String intent) =>
      _idempotencyKeys.putIfAbsent(intent, IdempotencyKey.create);

  /// The newest read. Only its holder may write state, so a slow page read or a
  /// history read for a subscription the customer has already left cannot land
  /// on top of the one they are looking at.
  int _loadGeneration = 0;

  /// The plan the customer's subscription belongs to, null while the plans are
  /// not in this state.
  ///
  /// Renewing charges the plan price, and the card form shows that figure, so
  /// a caller that cannot see the plan cannot show an honest amount.
  SubscriptionPlan? get renewalPlan {
    final planId = state.subscription?.planId;
    if (planId == null) return null;
    for (final plan in state.plans) {
      if (plan.id == planId) return plan;
    }
    return null;
  }

  Future<void> load() async {
    final generation = ++_loadGeneration;
    emit(state.copyWith(loading: true, clearLoadError: true));
    try {
      final results = await Future.wait([
        _repository.plans(branchId: _selectedBranchId),
        _repository.mySubscriptions(),
      ]);
      if (isClosed || generation != _loadGeneration) return;
      final subscriptions = results[1] as List<CustomerSubscription>;
      // A new pending-payment row can be newer than the customer's usable
      // active subscription. Keep the current entitlement selected first.
      final requestedSubscription = subscriptions
          .where((item) => item.id == _initialSubscriptionId)
          .firstOrNull;
      _initialSubscriptionId = null;
      final subscription =
          requestedSubscription ??
          subscriptions.where((item) => item.isActive).firstOrNull ??
          subscriptions.where((item) => item.isPendingPayment).firstOrNull ??
          subscriptions.firstOrNull;
      emit(
        state.copyWith(
          loading: false,
          plans: results[0] as List<SubscriptionPlan>,
          subscriptions: subscriptions,
          subscription: subscription,
          clearSubscription: subscription == null,
          // A fresh read makes whatever pass is on screen unknown again.
          clearQr: true,
          clearQrError: true,
          clearUsage: true,
          clearUsageError: true,
          clearPlanProducts: true,
          clearPlanProductsError: true,
        ),
      );
      // The history and covered products belong to the subscription the
      // customer just opened the page for, so they are read here together.
      if (subscription != null) {
        await Future.wait([
          loadUsage(subscription.id),
          loadPlanProducts(subscription.planId),
        ]);
      }
    } catch (error, stackTrace) {
      if (isClosed || generation != _loadGeneration) return;
      emit(state.copyWith(loading: false, loadError: _failureMarker));
      addError(error, stackTrace);
    }
  }

  Future<void> selectSubscription(String id) async {
    final selected = state.subscriptions
        .where((item) => item.id == id)
        .firstOrNull;
    if (selected == null || selected.id == state.subscription?.id) return;
    ++_loadGeneration;
    emit(
      state.copyWith(
        subscription: selected,
        clearUsage: true,
        clearUsageError: true,
        clearPlanProducts: true,
        clearPlanProductsError: true,
        clearQr: true,
      ),
    );
    await Future.wait([
      loadUsage(selected.id),
      loadPlanProducts(selected.planId),
    ]);
  }

  /// The cups already spent, read apart from the subscription so a failed
  /// side list cannot blank the page the customer is paying for.
  Future<void> loadUsage(String subscriptionId) async {
    final generation = _loadGeneration;
    try {
      final usage = await _repository.usageHistory(
        subscriptionId: subscriptionId,
      );
      // The names are a second read, so the answer is only held while this
      // subscription is still the one on screen.
      final named = await _namedUsage(usage);
      if (isClosed || generation != _loadGeneration) return;
      emit(state.copyWith(usage: named, clearUsageError: true));
    } catch (error, stackTrace) {
      if (isClosed || generation != _loadGeneration) return;
      emit(state.copyWith(usageError: _failureMarker));
      addError(error, stackTrace);
    }
  }

  /// Names the usage rows using the products the plan covers.
  ///
  /// The history RPC answers with `product_id` only, so a row would otherwise
  /// be labelled with its redemption method. A failed or partial product read
  /// must not lose the history that did arrive, so the rows are returned as
  /// they are.
  Future<List<SubscriptionUsage>> _namedUsage(
    List<SubscriptionUsage> usage,
  ) async {
    if (!usage.any((entry) => entry.productId != null)) {
      return usage;
    }
    final planId = state.subscription?.planId;
    if (planId == null || planId.isEmpty) return usage;
    try {
      final products = await _repository.planProducts(planId);
      final names = {for (final p in products) p.id: p.name};
      return [
        for (final entry in usage)
          if (names[entry.productId] != null)
            entry.copyWith(productName: names[entry.productId])
          else
            entry,
      ];
    } catch (_) {
      return usage;
    }
  }

  Future<void> loadPlanProducts(String planId) async {
    try {
      final products = await _repository.planProducts(planId);
      if (isClosed) return;
      emit(
        state.copyWith(planProducts: products, clearPlanProductsError: true),
      );
    } catch (error, stackTrace) {
      if (isClosed) return;
      emit(state.copyWith(planProductsError: _failureMarker));
      addError(error, stackTrace);
    }
  }

  /// Starts a subscription and returns the row the server created.
  ///
  /// The answer is the return value, not [SubscriptionState.subscription]: the
  /// state can still hold a subscription the customer already had, and paying
  /// for a new plan against that id would charge the wrong one.
  Future<CustomerSubscription?> subscribe(
    SubscriptionPlan plan, {
    required bool autoRenew,
  }) async {
    final branchId = _selectedBranchId;
    if (state.isMutating || branchId == null || branchId.isEmpty) return null;
    emit(state.copyWith(isMutating: true, clearActionError: true));
    final intent = 'subscribe:${plan.id}';
    try {
      final subscription = await _repository.subscribe(
        planId: plan.id,
        branchId: branchId,
        idempotencyKey: _keyFor(intent),
        autoRenew: autoRenew,
      );
      _idempotencyKeys.remove(intent);
      if (isClosed) return null;
      // The pass belongs to the subscription that is being replaced.
      emit(
        state.copyWith(
          isMutating: false,
          subscription: subscription,
          subscriptions: [
            subscription,
            ...state.subscriptions.where((item) => item.id != subscription.id),
          ],
          clearQr: true,
        ),
      );
      return subscription;
    } catch (error, stackTrace) {
      if (isClosed) return null;
      emit(state.copyWith(isMutating: false, actionError: _failureMarker));
      addError(error, stackTrace);
      return null;
    }
  }

  /// Renews and returns the row the server created, or null.
  ///
  /// A renewal is a new subscription with a new id, and the caller has to be
  /// able to tell that apart from the one it already had — charging the old id
  /// would pay off a cycle that is already spent.
  Future<CustomerSubscription?> renew() async {
    final current = state.subscription;
    final branchId = _selectedBranchId;
    if (current == null || branchId == null || branchId.isEmpty) return null;
    if (state.isMutating) return null;
    emit(state.copyWith(isMutating: true, clearActionError: true));
    final intent = 'renew:${current.id}';
    try {
      final subscription = await _repository.renew(
        subscriptionId: current.id,
        branchId: branchId,
        paymentReference: 'pending-payment',
        idempotencyKey: _keyFor(intent),
      );
      _idempotencyKeys.remove(intent);
      if (isClosed) return null;
      emit(
        state.copyWith(
          isMutating: false,
          subscription: subscription,
          subscriptions: [
            subscription,
            ...state.subscriptions.where((item) => item.id != subscription.id),
          ],
          clearQr: true,
        ),
      );
      return subscription;
    } catch (error, stackTrace) {
      if (isClosed) return null;
      emit(state.copyWith(isMutating: false, actionError: _failureMarker));
      addError(error, stackTrace);
      return null;
    }
  }

  Future<CustomerSubscription?> changePlan(
    SubscriptionPlan plan, {
    required String eventKind,
  }) async {
    final current = state.subscription;
    final branchId = _selectedBranchId;
    if (current == null ||
        branchId == null ||
        branchId.isEmpty ||
        (eventKind != 'upgrade' && eventKind != 'downgrade') ||
        state.isMutating) {
      return null;
    }
    emit(state.copyWith(isMutating: true, clearActionError: true));
    final intent = '$eventKind:${current.id}:${plan.id}';
    try {
      final changed = await _repository.changePlan(
        subscriptionId: current.id,
        planId: plan.id,
        branchId: branchId,
        eventKind: eventKind,
        idempotencyKey: _keyFor(intent),
      );
      _idempotencyKeys.remove(intent);
      if (isClosed) return null;
      emit(
        state.copyWith(
          isMutating: false,
          subscription: changed,
          subscriptions: [
            changed,
            ...state.subscriptions.where((item) => item.id != changed.id),
          ],
          clearQr: true,
        ),
      );
      return changed;
    } catch (error, stackTrace) {
      if (isClosed) return null;
      emit(state.copyWith(isMutating: false, actionError: _failureMarker));
      addError(error, stackTrace);
      return null;
    }
  }

  /// Turns the auto-renew preference on or off, answering whether it landed.
  Future<bool> setAutoRenew(bool enabled) async {
    final current = state.subscription;
    if (current == null) return false;
    try {
      await _repository.setAutoRenew(
        subscriptionId: current.id,
        enabled: enabled,
      );
      if (isClosed) return false;
      emit(state.copyWith(subscription: current.copyWith(autoRenew: enabled)));
      return true;
    } catch (error, stackTrace) {
      if (isClosed) return false;
      // The preference is one switch on a page of facts: it fails on its own
      // line, and the subscription stays where the customer left it.
      emit(state.copyWith(actionError: _failureMarker));
      addError(error, stackTrace);
      return false;
    }
  }

  /// Cancels, and reports whether the subscription is gone.
  Future<bool> cancel() async {
    final current = state.subscription;
    if (current == null) return false;
    if (state.isMutating) return false;
    emit(state.copyWith(isMutating: true, clearActionError: true));
    try {
      await _repository.cancel(subscriptionId: current.id);
      _idempotencyKeys.remove('renew:${current.id}');
      if (isClosed) return false;
      final cancelled = current.copyWith(status: 'cancelled');
      emit(
        state.copyWith(
          isMutating: false,
          subscriptions: [
            for (final item in state.subscriptions)
              if (item.id == current.id) cancelled else item,
          ],
          subscription: cancelled,
          // A cancelled subscription has no pass to show.
          clearQr: true,
        ),
      );
      return true;
    } catch (error, stackTrace) {
      if (isClosed) return false;
      emit(state.copyWith(isMutating: false, actionError: _failureMarker));
      addError(error, stackTrace);
      return false;
    }
  }

  /// Makes a single-use pass, and reports whether there is one to show.
  Future<bool> showQr() async {
    final current = state.subscription;
    if (current == null) return false;
    if (state.isMutating) return false;
    emit(state.copyWith(isMutating: true, clearQrError: true));
    try {
      final token = await _repository.generateQrToken(
        subscriptionId: current.id,
      );
      if (isClosed) return false;
      // The numbers are a second way to redeem the same pass, never a
      // requirement for it: if they cannot be read, the QR alone is shown.
      String? numericCode;
      try {
        numericCode = await _repository.qrNumericCode(token);
      } catch (_) {
        numericCode = null;
      }
      if (isClosed) return false;
      emit(
        state.copyWith(
          isMutating: false,
          qrToken: token,
          qrNumericCode: numericCode,
          clearQrNumericCode: numericCode == null,
        ),
      );
      return true;
    } catch (error, stackTrace) {
      if (isClosed) return false;
      // Whatever token was on screen belongs to a request that just failed: it
      // is single-use and five minutes old, so leaving it up invites a scan of
      // a pass the cashier will refuse.
      emit(
        state.copyWith(
          isMutating: false,
          clearQr: true,
          qrError: _failureMarker,
        ),
      );
      addError(error, stackTrace);
      return false;
    }
  }
}
