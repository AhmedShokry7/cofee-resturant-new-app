import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/features/orders/domain/entities/admin_subscription_pickup.dart';
import 'package:admin_app/features/orders/presentation/manager/subscription_pickup_cubit.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';

class SubscriptionPickupQueue extends StatelessWidget {
  const SubscriptionPickupQueue({
    super.key,
    required this.canManage,
    this.search = '',
  });
  final bool canManage;
  final String search;
  Future<void> _update(
    BuildContext context,
    AdminSubscriptionPickup request,
    String next,
  ) async {
    final cubit = context.read<AdminSubscriptionPickupCubit>();
    String? code;
    if (next == 'completed') {
      code = await showDialog<String>(
        context: context,
        builder: (_) => const _CollectionCodeDialog(),
      );
      if (code == null) return;
    } else if (next == 'cancelled') {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(S.subscriptionPickupCancelConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(S.ordersCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(S.subscriptionPickupConfirm),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    if (!context.mounted) return;
    await cubit.update(request, next, code: code);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdminSubscriptionPickupCubit, AdminSubscriptionPickupState>(
    builder: (context, state) {
      final cubit = context.read<AdminSubscriptionPickupCubit>();
      final query = search.trim().toLowerCase();
      final items = state.items
          .where(
            (r) =>
                query.isEmpty ||
                '${r.number} ${r.branchName} ${r.note} ${r.lines.map((l) => '${l.nameAr} ${l.nameEn}').join(' ')}'
                    .toLowerCase()
                    .contains(query),
          )
          .toList();
      return AdminPageFrame(
        child: RefreshIndicator(
          onRefresh: cubit.load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.md,
                      children: [
                        Text(
                          S.subscriptionPickupRequests,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        TextButton(
                          onPressed: state.loading ? null : cubit.load,
                          child: Text(S.refresh),
                        ),
                      ],
                    ),
                    Text(S.subscriptionPickupCovered),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: cubit.status,
                      decoration: InputDecoration(labelText: S.ordersStatus),
                      items: [
                        DropdownMenuItem(value: null, child: Text(S.ordersAll)),
                        for (final status in const [
                          'pending',
                          'preparing',
                          'ready',
                          'completed',
                          'cancelled',
                        ])
                          DropdownMenuItem(
                            value: status,
                            child: Text(S.subscriptionPickupStatus(status)),
                          ),
                      ],
                      onChanged: (value) {
                        cubit.setFilters(requestStatus: value);
                      },
                    ),
                    if (state.loading) const LinearProgressIndicator(),
                    if (state.error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md,
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(state.error!),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Text(
                      state.loading
                          ? S.subscriptionPickupLoading
                          : S.subscriptionPickupEmpty,
                    ),
                  ),
                )
              else
                SliverList.list(
                  children: [
                    for (final request in items)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                spacing: AppSpacing.sm,
                                children: [
                                  Text(
                                    request.number,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    S.subscriptionPickupStatus(request.status),
                                  ),
                                ],
                              ),
                              Text(
                                '${request.branchName} · ${request.pickupDate}',
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              for (final line in request.lines)
                                Text(
                                  '${line.quantity} × ${AppLocale.instance.isArabic ? line.nameAr : line.nameEn}',
                                ),
                              if (request.note.isNotEmpty) Text(request.note),
                              if (canManage && request.isOpen) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.sm,
                                  children: [
                                    FilledButton(
                                      onPressed: state.busy.contains(request.id)
                                          ? null
                                          : () => _update(
                                              context,
                                              request,
                                              switch (request.status) {
                                                'pending' => 'preparing',
                                                'preparing' => 'ready',
                                                _ => 'completed',
                                              },
                                            ),
                                      child: Text(switch (request.status) {
                                        'pending' => S.subscriptionPickupStart,
                                        'preparing' =>
                                          S.subscriptionPickupReady,
                                        _ => S.subscriptionPickupCollect,
                                      }),
                                    ),
                                    OutlinedButton(
                                      onPressed: state.busy.contains(request.id)
                                          ? null
                                          : () => _update(
                                              context,
                                              request,
                                              'cancelled',
                                            ),
                                      child: Text(S.ordersCancel),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _CollectionCodeDialog extends StatefulWidget {
  const _CollectionCodeDialog();
  @override
  State<_CollectionCodeDialog> createState() => _CollectionCodeDialogState();
}

class _CollectionCodeDialogState extends State<_CollectionCodeDialog> {
  final _input = TextEditingController();
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    constraints: const BoxConstraints(maxWidth: AppDimensions.dialogFormWidth),
    title: Text(S.subscriptionPickupCollect),
    content: TextField(
      controller: _input,
      autofocus: true,
      maxLength: 8,
      textCapitalization: TextCapitalization.characters,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[a-fA-F0-9]')),
      ],
      decoration: InputDecoration(labelText: S.subscriptionPickupCode),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(S.ordersCancel),
      ),
      FilledButton(
        key: const ValueKey('confirm-subscription-collection'),
        onPressed: _input.text.trim().length == 8
            ? () => Navigator.pop(context, _input.text.trim().toUpperCase())
            : null,
        child: Text(S.subscriptionPickupCollect),
      ),
    ],
  );
}
