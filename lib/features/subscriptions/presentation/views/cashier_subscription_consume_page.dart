import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/no_composing_underline_controller.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/menu/data/model/product_model.dart';
import 'package:new_coffee/features/menu/data/repositories/product_repository.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/manager/subscription_consume/subscription_consume_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

/// The counter screen a cashier uses to spend cups from a subscription.
///
/// Flow: paste the customer's QR token, verify the subscription and its
/// remaining balance (server-side, read-only), then pick the product from
/// the branch menu and the quantity, and deduct. The deduction itself is
/// the existing `consume_subscription_qr` RPC — one transaction that writes
/// the usage row, increments the used cups and burns the single-use token —
/// so it lands in the customer's usage history and the admin dashboard at
/// once. Nothing here writes or computes a balance locally.
class CashierSubscriptionConsumePage extends StatefulWidget {
  const CashierSubscriptionConsumePage({super.key});

  static const routeName = '/cashier-subscription-consume';

  @override
  State<CashierSubscriptionConsumePage> createState() =>
      _CashierSubscriptionConsumePageState();
}

class _CashierSubscriptionConsumePageState
    extends State<CashierSubscriptionConsumePage> {
  final _tokenController = NoComposingUnderlineController();
  String? _productId;
  int _quantity = 1;

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SubscriptionConsumeCubit(
        repository: context.read<SubscriptionRepository>(),
      ),
      child: _ConsumeForm(
        tokenController: _tokenController,
        productId: _productId,
        quantity: _quantity,
        onProductChanged: (id) => setState(() => _productId = id),
        onQuantityChanged: (value) =>
            setState(() => _quantity = value.clamp(1, 99)),
      ),
    );
  }
}

class _ConsumeForm extends StatelessWidget {
  const _ConsumeForm({
    required this.tokenController,
    required this.productId,
    required this.quantity,
    required this.onProductChanged,
    required this.onQuantityChanged,
  });

  final TextEditingController tokenController;
  final String? productId;
  final int quantity;
  final ValueChanged<String?> onProductChanged;
  final ValueChanged<int> onQuantityChanged;

  @override
  Widget build(BuildContext context) {
    final branchId = context.watch<BranchCubit>().state.selected?.id ?? '';
    final products = context.read<ProductRepository>();
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(
          S.consumeSubscription,
          page: 'cashier_subscription',
          label: 'consumeSubscription',
        ),
      ),
      body: BlocBuilder<SubscriptionConsumeCubit, SubscriptionConsumeState>(
        builder: (context, state) {
          final busy = state.isSubmitting || state.isVerifying;
          final preview = state.preview;
          final canDeduct =
              !busy &&
              preview != null &&
              productId != null &&
              quantity <= preview.availableCups;
          return ListView(
            padding: EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                S.cashierConsumeHint,
                style: AppFonts.regular14(context)
                    .copyWith(color: AppColor.textSecondary),
              ),
              SizedBox(height: AppSpacing.lg),
              TextField(
                spellCheckConfiguration:
                    const SpellCheckConfiguration.disabled(),
                controller: tokenController,
                style: AppFonts.regular14(context)
                    .copyWith(color: AppColor.inputTextColor),
                decoration: InputDecoration(labelText: S.qrTokenLabel),
              ),
              SizedBox(height: AppSpacing.md),
              CustomFilledButton(
                onPressed: busy || tokenController.text.trim().isEmpty
                    ? null
                    : () => context.read<SubscriptionConsumeCubit>().preview(
                        token: tokenController.text,
                        branchId: branchId,
                      ),
                child: Text(
                  state.isVerifying ? S.loading : S.verifySubscriptionQr,
                ),
              ),
              if (preview != null) ...[
                SizedBox(height: AppSpacing.md),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.verified_outlined,
                              color: AppColor.primaryColor,
                            ),
                            SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                S.subscriptionQrVerified,
                                style: AppFonts.semiBold16(context),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: AppSpacing.sm),
                        _PreviewRow(
                          label: S.customerName,
                          value: preview.customerName,
                        ),
                        _PreviewRow(
                          label: S.subscriptionPlan,
                          value: preview.planName,
                        ),
                        _PreviewRow(
                          label: S.availableCups,
                          value: '${preview.availableCups}',
                        ),
                        _PreviewRow(
                          label: S.cupsUsed,
                          value: '${preview.cupsUsed}',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              SizedBox(height: AppSpacing.lg),
              FutureBuilder<List<ProductModel>>(
                future: products.getProducts(branchId: branchId),
                builder: (context, snapshot) {
                  final items = snapshot.data ?? const <ProductModel>[];
                  return DropdownButtonFormField<String>(
                    initialValue: items.any((p) => p.id == productId)
                        ? productId
                        : null,
                    decoration: InputDecoration(labelText: S.product),
                    items: [
                      for (final product in items)
                        DropdownMenuItem(
                          value: product.id,
                          child: Text(product.name),
                        ),
                    ],
                    onChanged: busy ? null : onProductChanged,
                  );
                },
              ),
              SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Text(S.quantity, style: AppFonts.semiBold14(context)),
                  const Spacer(),
                  CustomIconButton(
                    tooltip: S.subscriptionPreorderRemoveOne,
                    onPressed: busy || quantity <= 1
                        ? null
                        : () => onQuantityChanged(quantity - 1),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$quantity', style: AppFonts.semiBold16(context)),
                  CustomIconButton(
                    tooltip: S.subscriptionPreorderAddOne,
                    onPressed:
                        busy ||
                            (preview != null &&
                                quantity >= preview.availableCups)
                        ? null
                        : () => onQuantityChanged(quantity + 1),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: CustomFilledButton(
                  onPressed: !canDeduct || productId == null
                      ? null
                      : () => context.read<SubscriptionConsumeCubit>().consume(
                          token: tokenController.text,
                          branchId: branchId,
                          productId: productId!,
                          quantityText: '$quantity',
                        ),
                  child: DesignText(
                    S.deduct,
                    page: 'cashier_subscription',
                    label: 'deduct',
                  ),
                ),
              ),
              if (state.message != null) ...[
                SizedBox(height: AppSpacing.md),
                Text(state.messageCopy!),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: AppSpacing.xxs),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppFonts.regular14(context)
                .copyWith(color: AppColor.textSecondary),
          ),
        ),
        Text(value, style: AppFonts.semiBold14(context)),
      ],
    ),
  );
}
