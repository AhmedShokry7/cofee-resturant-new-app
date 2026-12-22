import 'package:admin_app/core/feedback/admin_toastification.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/search/admin_search_controller.dart';
import 'package:admin_app/features/dashboard/presentation/manager/admin_dashboard_cubit.dart';
import 'package:admin_app/features/dashboard/presentation/manager/admin_dashboard_state.dart';
import 'package:admin_app/features/dashboard/presentation/widgets/dashboard_page_body.dart';
import 'package:admin_app/features/dashboard/presentation/widgets/dashboard_target_prompt.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';

/// صفحة لوحة التحكم: مسار وحياتها فقط.
///
/// تقرأ الأرقام عند الفتح والعودة للواجهة، وتستقبل تغييرات الطلبات الحية، ثم
/// تمرّر اسم الموظف وصلاحية الهدف من الجلسة: لا بطاقة تقرأ حالة الدخول.
class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.searchController,
    required this.staffName,
    required this.canManageTarget,
    required this.canAddProduct,
    this.cubit,
    this.isShown = true,
  });

  static const String routeName = '/dashboard';

  final AdminSearchController searchController;

  /// اسم الموظف من جلسته، و`canManageTarget` صدقه على كتابة هدف الشهر.
  final String staffName;
  final bool canManageTarget;
  final bool canAddProduct;
  final AdminDashboardCubit? cubit;
  final bool isShown;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  late final AdminDashboardCubit _cubit;
  late final bool _ownsCubit;

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? AdminDashboardCubit();
    _cubit.setShown(widget.isShown);
    WidgetsBinding.instance.addObserver(this);
    if (_ownsCubit) {
      if (widget.isShown) _cubit.load();
      _cubit.startLiveUpdates();
    }
    widget.searchController.bind(_cubit.search);
  }

  /// The shell keeps this page alive. A fresh widget rebinds its search and
  /// tells the cubit when the board becomes visible so it can refresh metrics.
  @override
  void didUpdateWidget(DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.searchController, widget.searchController)) {
      oldWidget.searchController.bind(null);
    }
    widget.searchController.bind(_cubit.search);
    if (widget.isShown != oldWidget.isShown) {
      _cubit.setShown(widget.isShown);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.isShown && state == AppLifecycleState.resumed) {
      unawaited(_cubit.load());
    }
  }

  @override
  void dispose() {
    widget.searchController.bind(null);
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsCubit) {
      unawaited(_cubit.close());
    }
    super.dispose();
  }

  /// يفتح حوار الهدف ويخبر الأدمن حين تكون القاعدة هي التي كتبت الرقم.
  Future<void> _editTarget() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await promptDashboardTarget(context: context, cubit: _cubit)) return;
    if (!mounted) return;
    messenger
      ..clearSnackBars()
      ..showAppToast(SnackBar(content: Text(S.dashboardTargetSaved)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AdminDashboardCubit>.value(
      value: _cubit,
      child: BlocBuilder<AdminDashboardCubit, AdminDashboardState>(
        builder: (_, state) {
          if (state.isLoading && !state.hasMetrics) {
            return const AdminLoadingView();
          }
          if (state.isFailure && !state.hasMetrics) {
            return AdminFailureView(
              message: state.errorMessage ?? S.couldNotLoadDashboard,
              onRetry: _cubit.load,
            );
          }
          return DashboardPageBody(
            state: state,
            staffName: widget.staffName,
            canManageTarget: widget.canManageTarget,
            canAddProduct: widget.canAddProduct,
            onRefresh: _cubit.load,
            onRangeChanged: _cubit.setSalesRange,
            onEditTarget: _editTarget,
          );
        },
      ),
    );
  }
}
