import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';
import 'package:new_coffee/features/subscriptions/data/repositories/subscription_repository.dart';
import 'package:new_coffee/features/subscriptions/presentation/manager/subscription_consume/subscription_consume_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

/// The counter screen a cashier uses to spend cups from a subscription.
class CashierSubscriptionConsumePage extends StatefulWidget {
  const CashierSubscriptionConsumePage({super.key});

  static const routeName = '/cashier-subscription-consume';

  @override
  State<CashierSubscriptionConsumePage> createState() =>
      _CashierSubscriptionConsumePageState();
}

class _CashierSubscriptionConsumePageState
    extends State<CashierSubscriptionConsumePage> {
  final _tokenController = TextEditingController();
  final _productController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');

  @override
  void dispose() {
    _tokenController.dispose();
    _productController.dispose();
    _quantityController.dispose();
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
        productController: _productController,
        quantityController: _quantityController,
      ),
    );
  }
}

class _ConsumeForm extends StatelessWidget {
  const _ConsumeForm({
    required this.tokenController,
    required this.productController,
    required this.quantityController,
  });

  final TextEditingController tokenController;
  final TextEditingController productController;
  final TextEditingController quantityController;

  @override
  Widget build(BuildContext context) {
    final branchId = context.watch<BranchCubit>().state.selected?.id ?? '';
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(
          S.consumeSubscription,
          page: 'cashier_subscription',
          label: 'consumeSubscription',
        ),
      ),
      body: Padding(
        padding: EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            TextField(
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              controller: tokenController,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.inputTextColor),
              decoration: InputDecoration(labelText: S.qrTokenLabel),
            ),
            TextField(
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              controller: productController,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.inputTextColor),
              decoration: InputDecoration(labelText: S.productIdLabel),
            ),
            TextField(
              spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
              controller: quantityController,
              keyboardType: TextInputType.number,
              style: AppFonts.regular14(context)
                  .copyWith(color: AppColor.inputTextColor),
              decoration: InputDecoration(labelText: S.quantity),
            ),
            SizedBox(height: AppSpacing.md),
            BlocBuilder<SubscriptionConsumeCubit, SubscriptionConsumeState>(
              builder: (context, state) => Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: CustomFilledButton(
                      onPressed: state.isSubmitting
                          ? null
                          : () => context
                                .read<SubscriptionConsumeCubit>()
                                .consume(
                                  token: tokenController.text,
                                  branchId: branchId,
                                  productId: productController.text,
                                  quantityText: quantityController.text,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}
