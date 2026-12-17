import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/semantic_colors.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/manager/orders/orders_cubit.dart';
import 'package:new_coffee/core/theme/tokens.dart';

class OrdersTabs extends StatelessWidget {
  const OrdersTabs({super.key});

  @override
  Widget build(BuildContext context) {
    final current = context.watch<OrdersCubit>().state.status;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColor.borderColor)),
      ),
      child: Row(
        children: OrderStatus.values
            .map(
              (status) => Expanded(
                child: Semantics(
                  button: true,
                  selected: current == status,
                  label: status.label,
                  excludeSemantics: true,
                  onTap: () => context.read<OrdersCubit>().selectStatus(status),
                  // InkWell still handles pointer and keyboard input. This
                  // single outer node supplies the same action to AT without
                  // exposing a second unnamed tap target.
                  child: Material(
                    color: AppColor.transparent,
                    child: InkWell(
                      onTap: () =>
                          context.read<OrdersCubit>().selectStatus(status),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSizes.px48,
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.symmetric(
                                vertical: AppSpacing.md,
                              ),
                              child: Text(
                                status.label,
                                textAlign: TextAlign.center,
                                style: AppFonts.medium16(context).copyWith(
                                  color: current == status
                                      ? context.customerPrimary
                                      : context.customerOnSurfaceVariant,
                                ),
                              ),
                            ),
                            Container(
                              height: AppSpacing.xs,
                              decoration: BoxDecoration(
                                color: current == status
                                    ? context.customerPrimary
                                    : AppColor.transparent,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(AppRadius.r8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
