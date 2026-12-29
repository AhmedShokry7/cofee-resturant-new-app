import 'package:new_coffee/shared/widgets/design_text.dart';
import 'package:material_ui/material_ui.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/features/orders/data/orders_realtime_feed.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/orders/data/repositories/order_repository.dart';
import 'package:new_coffee/features/orders/presentation/manager/orders/orders_cubit.dart';
import 'package:new_coffee/features/orders/presentation/views/widgets/orders_page_body.dart';
import 'package:new_coffee/shared/widgets/app_back_button.dart';

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key});

  static const routeName = "ordersRoute";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: DesignText(S.myOrders, page: 'orders', label: 'myOrders'),
      ),
      body: BlocProvider(
        create: (context) {
          final cubit = OrdersCubit(
            repository: context.read<OrdersRepository>(),
          );
          if (SupabaseService.isReady &&
              SupabaseService.client.auth.currentUser != null) {
            cubit.startLiveUpdates(
              CustomerOrdersRealtimeFeed(client: SupabaseService.client),
            );
          }
          return cubit;
        },
        child: const OrdersPageBody(),
      ),
    );
  }
}
