import 'dart:async';

import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_pickup_request.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_pickup_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';
import 'package:new_coffee/shared/widgets/auth_guard.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/db_image.dart';
import 'package:new_coffee/shared/widgets/empty_state.dart';

class SubscriptionPickupPage extends StatefulWidget {
  const SubscriptionPickupPage({
    super.key,
    required this.subscription,
    this.repository,
    this.preferredBranchId,
    this.liveUpdates = true,
  });
  final CustomerSubscription subscription;
  final SubscriptionPickupRepository? repository;
  final String? preferredBranchId;
  final bool liveUpdates;
  @override
  State<SubscriptionPickupPage> createState() => _SubscriptionPickupPageState();
}

class _SubscriptionPickupPageState extends State<SubscriptionPickupPage>
    with WidgetsBindingObserver {
  late final _repository = widget.repository ?? SubscriptionPickupRepository();
  late int _available = widget.subscription.availableCups;
  late int _reserved = widget.subscription.cupsReserved;
  final _note = NoComposingUnderlineController();
  final Map<String, int> _quantities = {};
  final Map<String, int> _planAllowedByProduct = {};
  final Map<String, int> _usedByProduct = {};
  List<Map<String, dynamic>> _branches = [], _products = [];
  List<SubscriptionPickupRequest> _history = [];
  SubscriptionPickupRequest? _ticket;
  PendingSubscriptionPickup? _pending;
  String? _branchId, _error, _historyError;
  bool _loading = true, _productsLoading = false, _submitting = false;
  bool _restoreOpenRequest = true;
  int _generation = 0, _productsGeneration = 0, _historyGeneration = 0;
  RealtimeChannel? _channel;
  Timer? _debounce;
  final Set<String> _completionReturns = {};
  int get _quantity => _quantities.values.fold(0, (a, b) => a + b);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_load());
    if (widget.liveUpdates && SupabaseService.isReady) {
      _channel = SupabaseService.client
          .channel(
            'subscription-pickup:${widget.subscription.id}:${identityHashCode(this)}',
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'subscription_pickup_requests',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'subscription_id',
              value: widget.subscription.id,
            ),
            callback: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) unawaited(_refreshHistory());
              });
            },
          )
          .subscribe((status, error) {
            if (status == RealtimeSubscribeStatus.subscribed && mounted) {
              unawaited(_refreshHistory());
            }
          });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_submitting) unawaited(_load());
  }

  @override
  void dispose() {
    ++_generation;
    ++_productsGeneration;
    ++_historyGeneration;
    WidgetsBinding.instance.removeObserver(this);
    _debounce?.cancel();
    final channel = _channel;
    if (channel != null) {
      unawaited(SupabaseService.client.removeChannel(channel));
    }
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pending = await _repository.pending(widget.subscription.id);
      if (!mounted || generation != _generation) return;
      _pending = pending;
      if (pending != null) {
        final found = await _repository.resolve(pending);
        if (!mounted || generation != _generation) return;
        if (found != null) {
          final recovered = await _repository.resume(widget.subscription.id);
          if (!mounted || generation != _generation) return;
          _ticket = recovered;
          _pending = null;
          _available = recovered.remainingCups;
          _reserved = recovered.reservedCups;
        }
      }
      final branches = await _repository.branches(widget.subscription.id);
      if (!mounted || generation != _generation) return;
      await _loadProductUsageFallback();
      if (!mounted || generation != _generation) return;
      String? preferred = _branchId;
      preferred ??= widget.preferredBranchId;
      preferred ??= context.read<BranchCubit?>()?.state.selected?.id;
      final selected =
          branches.where((b) => b['branch_id'] == preferred).firstOrNull ??
          branches.firstOrNull;
      setState(() {
        _branches = branches;
        _branchId = selected?['branch_id'] as String?;
        if (selected != null) {
          _available = (selected['remaining_cups'] as num).toInt();
          _reserved = (selected['cups_reserved'] as num).toInt();
        }
      });
      await _refreshHistory();
      if (!mounted || generation != _generation) return;
      if (_branchId != null && _ticket == null && _pending == null) {
        await _selectBranch(_branchId!);
      }
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _loading = false;
          _error = S.pickupRequestError;
        });
      }
    }
  }

  Future<void> _selectBranch(String id) async {
    final generation = ++_productsGeneration;
    setState(() {
      _branchId = id;
      _productsLoading = true;
      _error = null;
    });
    try {
      final products = await _repository.products(widget.subscription.id, id);
      if (!mounted || generation != _productsGeneration) return;
      setState(() {
        _products = products;
        _productsLoading = false;
        final allowed = products.map((p) => p['product_id']).toSet();
        _quantities.removeWhere((id, _) => !allowed.contains(id));
      });
    } catch (_) {
      if (mounted && generation == _productsGeneration) {
        setState(() {
          _productsLoading = false;
          _products = [];
          _error = S.pickupRequestError;
        });
      }
    }
  }

  Future<void> _refreshHistory() async {
    final generation = ++_historyGeneration;
    try {
      final history = await _repository.history(widget.subscription.id);
      if (!mounted || generation != _historyGeneration) return;
      final activeTicketId = _ticket?.id;
      final previousTicket = activeTicketId == null
          ? null
          : _history
                .where((request) => request.id == activeTicketId)
                .firstOrNull;
      final completedTicket = activeTicketId == null
          ? null
          : history
                .where(
                  (request) =>
                      request.id == activeTicketId &&
                      request.status == 'completed',
                )
                .firstOrNull;
      final shouldReturnToSubscription =
          previousTicket?.isOpen == true && completedTicket != null;
      setState(() {
        _history = history;
        _historyError = null;
        if (_restoreOpenRequest) {
          _restoreOpenRequest = false;
          if (_pending == null) {
            _ticket ??= history.where((request) => request.isOpen).firstOrNull;
          }
        }
        if (history.isNotEmpty) {
          _available = history.first.remainingCups;
          _reserved = history.first.reservedCups;
        }
        final ticket = _ticket;
        if (ticket != null) {
          _ticket =
              history.where((r) => r.id == ticket.id).firstOrNull ?? ticket;
        }
      });
      final completed = completedTicket;
      if (shouldReturnToSubscription &&
          completed != null &&
          mounted &&
          _completionReturns.add(completed.id)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
          Navigator.of(context).pop(true);
        });
      }
    } catch (_) {
      if (mounted && generation == _historyGeneration) {
        setState(() {
          _historyError = S.pickupRequestError;
        });
      }
    }
  }

  Future<void> _loadProductUsageFallback() async {
    SubscriptionRepository? subRepo;
    try {
      subRepo = context.read<SubscriptionRepository?>();
    } catch (_) {
      subRepo = null;
    }
    if (subRepo == null) return;
    try {
      final results = await Future.wait([
        subRepo.planProducts(widget.subscription.planId),
        subRepo.usageHistory(subscriptionId: widget.subscription.id),
      ]);
      if (!mounted) return;
      final planProducts = results[0] as List<dynamic>;
      final usage = results[1] as List<dynamic>;
      _planAllowedByProduct.clear();
      for (final p in planProducts) {
        _planAllowedByProduct[p.id as String] = p.quantity as int;
      }
      _usedByProduct.clear();
      for (final u in usage) {
        final pid = u.productId as String?;
        if (pid != null && pid.isNotEmpty) {
          _usedByProduct[pid] =
              (_usedByProduct[pid] ?? 0) + (u.quantity as int);
        }
      }
    } catch (_) {
      // Optional enrichment when RPC doesn't yet include per-product counts.
    }
  }

  int? _allowedFor(Map<String, dynamic> product) {
    final rpcAllowed = product['allowed_quantity'] as num?;
    if (rpcAllowed != null) return rpcAllowed.toInt();
    final id = product['product_id'] as String?;
    if (id != null && _planAllowedByProduct.containsKey(id)) {
      return _planAllowedByProduct[id];
    }
    return null;
  }

  int _remainingFor(Map<String, dynamic> product) {
    final rpcRemaining = product['remaining_quantity'] as num?;
    if (rpcRemaining != null) {
      return rpcRemaining.toInt().clamp(0, _available);
    }
    final id = product['product_id'] as String?;
    if (id != null && _planAllowedByProduct.containsKey(id)) {
      final allowed = _planAllowedByProduct[id]!;
      final used = _usedByProduct[id] ?? 0;
      var reserved = 0;
      for (final req in _history) {
        if (!req.isOpen) continue;
        for (final line in req.lines) {
          if (line.productId == id) reserved += line.quantity;
        }
      }
      return (allowed - used - reserved).clamp(0, _available);
    }
    return _available;
  }

  void _change(String id, int delta) {
    final product = _products.where((p) => p['product_id'] == id).firstOrNull;
    final maxForProduct = product == null ? _available : _remainingFor(product);
    if (_submitting ||
        _pending != null ||
        _productsLoading ||
        (delta > 0 &&
            (_quantity >= _available ||
                (_quantities[id] ?? 0) >= maxForProduct ||
                (_quantities[id] ?? 0) >= 99))) {
      return;
    }
    setState(() {
      final next = (_quantities[id] ?? 0) + delta;
      if (next <= 0) {
        _quantities.remove(id);
      } else {
        _quantities[id] = next;
      }
    });
  }

  Future<void> _submit({bool resume = false}) async {
    if (_submitting ||
        (!resume &&
            (_branchId == null || _quantity < 1 || _quantity > _available))) {
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final branch = _branches
          .where((b) => b['branch_id'] == _branchId)
          .firstOrNull;
      final request = resume
          ? await _repository.resume(widget.subscription.id)
          : await _repository.submit(
              subscriptionId: widget.subscription.id,
              branchId: _branchId!,
              pickupDate: branch!['pickup_date'] as String,
              lines: [
                for (final entry in _quantities.entries)
                  {'product_id': entry.key, 'quantity': entry.value},
              ],
              note: _note.text,
            );
      if (!mounted) return;
      setState(() {
        _ticket = request;
        _pending = null;
        _submitting = false;
        _available = request.remainingCups;
        _reserved = request.reservedCups;
      });
      await _refreshHistory();
    } catch (error) {
      PendingSubscriptionPickup? pending;
      try {
        pending = await _repository.pending(widget.subscription.id);
      } catch (_) {
        // An unreadable intent must never unlock a second submission.
        if (mounted) {
          setState(() {
            _submitting = false;
            _loading = true;
          });
          await _load();
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _pending = pending;
        _submitting = false;
        _error =
            error is PostgrestException && error.message == 'not enough cups'
            ? S.pickupRequestBalanceChanged
            : S.pickupRequestError;
      });
      if (pending == null) {
        final message = _error;
        await _load();
        if (mounted) {
          setState(() {
            _error = message;
          });
        }
      }
    }
  }

  Future<void> _cancel(SubscriptionPickupRequest request) async {
    if (_submitting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(S.pickupRequestCancelConfirm),
        actions: [
          CustomTextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(S.cancel),
          ),
          CustomFilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final updated = await _repository.cancel(request.id);
      if (!mounted) return;
      setState(() {
        if (_ticket?.id == updated.id) _ticket = updated;
        _available = updated.remainingCups;
        _reserved = updated.reservedCups;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error =
              error is PostgrestException &&
                  (error.message.contains('request update not allowed') ||
                      error.message.contains('invalid request transition'))
              ? S.pickupRequestCancelUnavailable
              : S.pickupRequestError;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
    await _refreshHistory();
  }

  String _name(Map<String, dynamic> value) =>
      value[AppLocale.instance.isArabic ? 'name_ar' : 'name_en'] as String;

  @override
  Widget build(BuildContext context) => AuthGuard(
    child: Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(S.pickupRequestTitle),
      ),
      backgroundColor: AppColor.surfaceColor,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColor.primaryColor,
                      borderRadius: BorderRadius.circular(AppRadius.r20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: AppSizes.px48,
                              height: AppSizes.px48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColor.onPrimarySurface,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.r16,
                                ),
                              ),
                              child: const Icon(
                                AppIcons.coffee,
                                size: AppIconSize.xxl,
                                color: AppColor.whiteColor,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.subscription.planName,
                                    style: AppFonts.semiBold18(context)
                                        .copyWith(color: AppColor.whiteColor),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    S.pickupRequestBalance(
                                      _available,
                                      _reserved,
                                    ),
                                    style: AppFonts.regular12(context)
                                        .copyWith(color: AppColor.whiteMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          children: [
                            Expanded(
                              child: _PickupBalanceStat(
                                label: S.remainingCount,
                                value: '$_available',
                              ),
                            ),
                            Container(
                              width: AppSizes.px1,
                              height: AppSizes.px36,
                              color: AppColor.onPrimarySurface,
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: AppSpacing.md,
                                ),
                                child: _PickupBalanceStat(
                                  label: S.subscriptionPreorderReserved,
                                  value: '$_reserved',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_pending != null) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: AppColor.cardSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.r20),
                        side: BorderSide(color: AppColor.borderColor),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(S.pickupRequestUnknown),
                            const SizedBox(height: AppSpacing.sm),
                            CustomFilledButton(
                              onPressed: _submitting
                                  ? null
                                  : () => _submit(resume: true),
                              child: Text(_submitting ? S.adding : S.retry),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else if (_ticket case final ticket?) ...[
                    SubscriptionPickupTicket(
                      request: ticket,
                      onCancel: ticket.canCancel && !_submitting
                          ? () => _cancel(ticket)
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    CustomOutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () {
                              setState(() {
                                _ticket = null;
                                _quantities.clear();
                                _note.clear();
                              });
                              unawaited(_load());
                            },
                      child: Text(S.pickupRequestNew),
                    ),
                  ] else if (_branches.isEmpty) ...[
                    EmptyState(
                      icon: AppIcons.repeat,
                      title: _error ?? S.subscriptionPreorderNoBranches,
                      actionLabel: S.retry,
                      onAction: _load,
                    ),
                  ] else ...[
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: AppColor.cardSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.r20),
                        side: BorderSide(color: AppColor.borderColor),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              S.pickupRequestIntro,
                              style: AppFonts.regular14(context)
                                  .copyWith(color: AppColor.textSecondary),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            DropdownButtonFormField<String>(
                              initialValue: _branchId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: S.subscriptionPreorderBranch,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.r12,
                                  ),
                                ),
                              ),
                              items: [
                                for (final branch in _branches)
                                  DropdownMenuItem(
                                    value: branch['branch_id'] as String,
                                    child: Text(_name(branch)),
                                  ),
                              ],
                              onChanged: _submitting
                                  ? null
                                  : (id) {
                                      if (id != null) {
                                        unawaited(_selectBranch(id));
                                      }
                                    },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColor.primarySoft,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    AppIcons.calendar,
                                    size: AppSizes.px14,
                                    color: AppColor.primaryColor,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Flexible(
                                    child: Text(
                                      S.pickupRequestToday,
                                      style: AppFonts.semiBold12(
                                        context,
                                      ).copyWith(color: AppColor.primaryColor),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (_productsLoading)
                      const Padding(
                        padding: EdgeInsets.all(AppSpacing.lg),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_products.isEmpty)
                      Card(
                        margin: EdgeInsets.zero,
                        elevation: 0,
                        color: AppColor.cardSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.r20),
                          side: BorderSide(color: AppColor.borderColor),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text(S.pickupRequestNoProducts),
                        ),
                      )
                    else ...[
                      Text(
                        S.includedProducts,
                        style: AppFonts.semiBold16(context),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final product in _products) ...[
                        _buildProductCard(context, product),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: AppColor.cardSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.r20),
                        side: BorderSide(color: AppColor.borderColor),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _note,
                              enabled: !_submitting,
                              maxLength: 500,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: S.pickupRequestNote,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.r12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      S.pickupRequestSelection(
                        _quantity,
                        _available > _quantity ? _available - _quantity : 0,
                      ),
                      style: AppFonts.semiBold14(context),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      S.pickupRequestCovered,
                      style: AppFonts.regular14(context),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CustomFilledButton(
                      onPressed:
                          !_submitting &&
                              !_productsLoading &&
                              _quantity > 0 &&
                              _quantity <= _available
                          ? () => _submit()
                          : null,
                      child: Text(_submitting ? S.adding : S.pickupRequestSend),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColor.errorColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.r12),
                        ),
                        child: Text(
                          _error!,
                          style: AppFonts.regular14(context)
                              .copyWith(color: AppColor.errorColor),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    S.pickupRequestHistory,
                    style: AppFonts.semiBold16(context),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (_historyError != null)
                    CustomTextButton(
                      onPressed: _refreshHistory,
                      child: Text('${S.pickupRequestError} ${S.retry}'),
                    ),
                  if (_history.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Text(
                        S.pickupRequestNoHistory,
                        style: AppFonts.regular14(context)
                            .copyWith(color: AppColor.textSecondary),
                      ),
                    ),
                  for (final request in _history) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: AppColor.cardSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.r20),
                        side: BorderSide(color: AppColor.borderColor),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        title: Text(
                          request.number,
                          style: AppFonts.semiBold14(context),
                        ),
                        subtitle: Text(
                          '${request.branchName}\n${request.pickupDate} · ${request.statusLabel}\n${request.quantity}',
                        ),
                        trailing: Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left
                              : Icons.chevron_right,
                          color: AppColor.textSecondary,
                        ),
                        onTap: () => setState(() {
                          _ticket = request;
                        }),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ),
            ),
    ),
  );

  Widget _buildProductCard(BuildContext context, Map<String, dynamic> product) {
    final productId = product['product_id'] as String;
    final selected = _quantities[productId] ?? 0;
    final allowed = _allowedFor(product);
    final remaining = _remainingFor(product);
    final exhausted = remaining <= 0;
    final canAdd =
        !_submitting &&
        !exhausted &&
        _quantity < _available &&
        selected < remaining &&
        selected < 99;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColor.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.r20),
        side: BorderSide(
          color: selected > 0 ? AppColor.primaryColor : AppColor.borderColor,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.r12),
                  child: Container(
                    width: AppSizes.px56,
                    height: AppSizes.px56,
                    color: AppColor.surfaceColor,
                    child: DbImage(
                      image: product['image_url'] as String?,
                      fit: BoxFit.cover,
                      width: AppSizes.px56,
                      height: AppSizes.px56,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_name(product), style: AppFonts.semiBold16(context)),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          if (allowed != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColor.surfaceColor,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Text(
                                '${S.allowedConsumption}: $allowed',
                                style: AppFonts.regular12(context)
                                    .copyWith(color: AppColor.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: exhausted
                        ? AppColor.errorColor.withValues(alpha: 0.1)
                        : AppColor.cardSurface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    exhausted
                        ? S.pickupProductExhausted
                        : '${S.remainingCount}: $remaining',
                    style: AppFonts.semiBold12(context).copyWith(
                      color: exhausted
                          ? AppColor.errorColor
                          : AppColor.primaryColor,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  decoration: BoxDecoration(
                    color: AppColor.cardSurface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: selected > 0
                          ? AppColor.primaryColor
                          : AppColor.borderColor,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomIconButton(
                        key: ValueKey('pickup-remove:$productId'),
                        tooltip:
                            '${S.subscriptionPreorderRemoveOne}: ${_name(product)}',
                        onPressed: !_submitting && selected > 0
                            ? () => _change(productId, -1)
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      Text('$selected', style: AppFonts.semiBold16(context)),
                      CustomIconButton(
                        key: ValueKey('pickup-add:$productId'),
                        tooltip:
                            '${S.subscriptionPreorderAddOne}: ${_name(product)}',
                        onPressed: canAdd ? () => _change(productId, 1) : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickupBalanceStat extends StatelessWidget {
  const _PickupBalanceStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: AppFonts.regular12(context).copyWith(color: AppColor.whiteMuted),
      ),
      const SizedBox(height: AppSpacing.xxs),
      Text(
        value,
        style: AppFonts.bold20(context).copyWith(color: AppColor.whiteColor),
      ),
    ],
  );
}

class SubscriptionPickupTicket extends StatelessWidget {
  const SubscriptionPickupTicket({
    super.key,
    required this.request,
    this.onCancel,
  });
  final SubscriptionPickupRequest request;
  final VoidCallback? onCancel;
  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: AppColor.cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.r20),
        side: BorderSide(color: AppColor.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    request.number,
                    style: AppFonts.semiBold20(context),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColor.primarySoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      request.statusLabel,
                      style: AppFonts.semiBold12(context)
                          .copyWith(color: AppColor.primaryColor),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${request.branchName} · ${request.pickupDate}',
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final line in request.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: Text(
                  '${line.quantity} × ${line.name}',
                  style: AppFonts.semiBold14(context),
                ),
              ),
            if (request.note.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                request.note,
                style: AppFonts.regular12(context)
                    .copyWith(color: AppColor.textSecondary),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              S.pickupRequestCovered,
              style: AppFonts.regular12(context)
                  .copyWith(color: AppColor.textSecondary),
            ),
            if (onCancel != null) ...[
              const SizedBox(height: AppSpacing.sm),
              CustomTextButton(onPressed: onCancel, child: Text(S.cancel)),
            ],
          ],
        ),
      ),
    );
  }
}
