import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:new_coffee/features/orders/data/model/order_status.dart';
import 'package:new_coffee/features/orders/presentation/manager/orders/orders_cubit.dart';
import 'package:new_coffee/shared/widgets/page_tabs.dart';

class OrdersTabs extends StatelessWidget {
  const OrdersTabs({super.key, required this.onSelected});

  final ValueChanged<OrderStatus> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = context.watch<OrdersCubit>().state.status;
    return PageTabs(
      labels: [for (final status in OrderStatus.values) status.label],
      selectedIndex: OrderStatus.values.indexOf(current),
      onSelected: (index) => onSelected(OrderStatus.values[index]),
    );
  }
}
