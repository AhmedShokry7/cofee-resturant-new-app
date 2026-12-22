import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/features/orders/domain/entities/admin_order.dart';
import 'package:admin_app/features/orders/presentation/manager/admin_order_cubit.dart';
import 'package:admin_app/features/orders/presentation/manager/admin_order_detail_controller.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_actions.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_detail_app_bar.dart';
import 'package:admin_app/features/orders/presentation/widgets/order_detail_body.dart';

/// The whole content of one order, editable by the admin while the backend
/// still allows it.
class OrderDetailsPage extends StatefulWidget {
  const OrderDetailsPage({
    super.key,
    required this.order,
    this.cubit,
    this.navigationOrders = const [],
    this.canManage = true,
    this.canManageDelivery = false,
  });

  final AdminOrder order;
  final AdminOrderCubit? cubit;
  final List<AdminOrder> navigationOrders;

  /// False for a role that may read orders but not change them.
  final bool canManage;
  final bool canManageDelivery;

  @override
  State<OrderDetailsPage> createState() => _OrderDetailsPageState();
}

class _OrderDetailsPageState extends State<OrderDetailsPage> {
  late final AdminOrderCubit _cubit;
  late final bool _ownsCubit;
  late final OrderDetailController _controller;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminOrderCubit();
    _controller = OrderDetailController(
      cubit: _cubit,
      order: widget.order,
      canManage: widget.canManage,
    )..loadProducts();
    // القائمة تُرسم من مصفوفة الانتقالات في القاعدة، فتُقرأ قبل أن يفتح الموظف
    // قائمة الحالات.
    _cubit.loadStatusRules();
    // Opening the order is what takes it out of the unread counter. Changing
    // its status does not, and neither does merely listing it.
    _cubit.markOrderViewed(widget.order.id);
  }

  @override
  void dispose() {
    _controller.dispose();
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Future<void> _selectOrder(String orderId) async {
    try {
      final found = await _controller.openOrder(orderId);
      if (!found) {
        if (mounted) _showMessage(S.orderNotFound);
        return;
      }
      _cubit.markOrderViewed(orderId);
    } catch (_) {
      if (mounted) _showMessage(S.orderActionFailed);
    }
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context)
          .showAppToast(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final order = _controller.order;
        final narrow =
            MediaQuery.sizeOf(context).width < AppBreakpoints.pageCanvas;
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                OrderDetailAppBar(
                  orderNumber: order.orderNumber,
                  onBack: () => Navigator.maybePop(context),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.pageHorizontalInset(
                        MediaQuery.sizeOf(context).width,
                      ),
                      vertical: narrow
                          ? AppDimensions.pageFrameInnerTopNarrow
                          : AppDimensions.pageFrameInnerTopWide,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppDimensions.detailMaxContentWidth,
                        ),
                        child: OrderDetailBody(
                          controller: _controller,
                          canManageDelivery: widget.canManageDelivery,
                          navigationOrders: widget.navigationOrders,
                          onSelectOrder: _selectOrder,
                          onStatusChanged: (value) =>
                              value == 'cancelled' &&
                                  order.paymentStatus == 'paid' &&
                                  order.refundMethod != null
                              ? refundAndCancelOrder(
                                  context,
                                  _controller,
                                  order.refundMethod!,
                                )
                              : changeOrderStatus(context, _controller, value),
                          onRefundAndCancel: () => refundAndCancelOrder(
                            context,
                            _controller,
                            order.refundMethod!,
                          ),
                          onPartialRefund: () =>
                              partialRefundOrder(context, _controller),
                          onRemoveItem: (itemId) =>
                              removeOrderLine(context, _controller, itemId),
                          onAddProduct: () =>
                              addProductToOrder(context, _controller),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
