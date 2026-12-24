import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:new_coffee/core/locale/app_locale.dart';
import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/theme/app_icons.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/subscriptions/data/model/customer_subscription.dart';
import 'package:new_coffee/features/subscriptions/data/model/subscription_pickup_request.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_pickup_repository.dart';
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
  final _note = TextEditingController();
  final Map<String, int> _quantities = {};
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
    } catch (_) {
      if (mounted && generation == _historyGeneration) {
        setState(() {
          _historyError = S.pickupRequestError;
        });
      }
    }
  }

  void _change(String id, int delta) {
    if (_submitting ||
        _pending != null ||
        _productsLoading ||
        (delta > 0 &&
            (_quantity >= _available || (_quantities[id] ?? 0) >= 99))) {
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
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = S.pickupRequestError;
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Text(
                    widget.subscription.planName,
                    style: AppFonts.semiBold20(context),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(S.pickupRequestBalance(_available, _reserved)),
                  const SizedBox(height: AppSpacing.md),
                  if (_pending != null) ...[
                    Text(S.pickupRequestUnknown),
                    CustomFilledButton(
                      onPressed: _submitting
                          ? null
                          : () => _submit(resume: true),
                      child: Text(_submitting ? S.adding : S.retry),
                    ),
                  ] else if (_ticket case final ticket?) ...[
                    SubscriptionPickupTicket(
                      request: ticket,
                      onCancel: ticket.canCancel && !_submitting
                          ? () => _cancel(ticket)
                          : null,
                    ),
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
                    Text(S.pickupRequestIntro),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      initialValue: _branchId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: S.subscriptionPreorderBranch,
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
                              if (id != null) unawaited(_selectBranch(id));
                            },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(S.pickupRequestToday),
                    const SizedBox(height: AppSpacing.md),
                    if (_productsLoading)
                      const Center(child: CircularProgressIndicator())
                    else if (_products.isEmpty)
                      Text(S.pickupRequestNoProducts)
                    else
                      for (final product in _products)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    DbImage(
                                      image: product['image_url'] as String?,
                                      width: AppSizes.px48,
                                      height: AppSizes.px48,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        _name(product),
                                        style: AppFonts.semiBold16(context),
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    CustomIconButton(
                                      key: ValueKey(
                                        'pickup-remove:${product['product_id']}',
                                      ),
                                      tooltip:
                                          '${S.subscriptionPreorderRemoveOne}: ${_name(product)}',
                                      onPressed:
                                          !_submitting &&
                                              (_quantities[product['product_id']] ??
                                                      0) >
                                                  0
                                          ? () => _change(
                                              product['product_id'] as String,
                                              -1,
                                            )
                                          : null,
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                    ),
                                    Text(
                                      '${_quantities[product['product_id']] ?? 0}',
                                    ),
                                    CustomIconButton(
                                      key: ValueKey(
                                        'pickup-add:${product['product_id']}',
                                      ),
                                      tooltip:
                                          '${S.subscriptionPreorderAddOne}: ${_name(product)}',
                                      onPressed:
                                          !_submitting &&
                                              _quantity < _available &&
                                              (_quantities[product['product_id']] ??
                                                      0) <
                                                  99
                                          ? () => _change(
                                              product['product_id'] as String,
                                              1,
                                            )
                                          : null,
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    const SizedBox(height: AppSpacing.md),
                    TextField(
                      controller: _note,
                      enabled: !_submitting,
                      maxLength: 500,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: S.pickupRequestNote,
                      ),
                    ),
                    Text(
                      S.pickupRequestSelection(
                        _quantity,
                        _available > _quantity ? _available - _quantity : 0,
                      ),
                    ),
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
                    Semantics(liveRegion: true, child: Text(_error!)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    S.pickupRequestHistory,
                    style: AppFonts.semiBold16(context),
                  ),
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
                      child: Text(S.pickupRequestNoHistory),
                    ),
                  for (final request in _history)
                    Card(
                      child: ListTile(
                        title: Text(request.number),
                        subtitle: Text(
                          '${request.branchName}\n${request.pickupDate} · ${request.statusLabel}\n${request.quantity}',
                        ),
                        onTap: () => setState(() {
                          _ticket = request;
                        }),
                      ),
                    ),
                ],
              ),
            ),
    ),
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
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(request.number, style: AppFonts.semiBold20(context)),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: Text(
              request.statusLabel,
              style: AppFonts.semiBold16(context),
            ),
          ),
          Text('${request.branchName} · ${request.pickupDate}'),
          const SizedBox(height: AppSpacing.md),
          for (final line in request.lines)
            Text('${line.quantity} × ${line.name}'),
          if (request.note.isNotEmpty) Text(request.note),
          const SizedBox(height: AppSpacing.md),
          Text(S.pickupRequestCovered),
          if (request.status == 'ready' && request.pickupCode != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(S.pickupRequestCode),
            SelectableText(
              request.pickupCode!,
              textDirection: TextDirection.ltr,
              style: AppFonts.semiBold20(context),
            ),
          ],
          if (onCancel != null)
            CustomTextButton(onPressed: onCancel, child: Text(S.cancel)),
        ],
      ),
    ),
  );
}
