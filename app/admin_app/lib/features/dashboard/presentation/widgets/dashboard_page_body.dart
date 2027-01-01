import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/dashboard/presentation/manager/admin_dashboard_state.dart';
import 'package:admin_app/features/dashboard/presentation/utils/dashboard_visible_rows.dart';
import 'package:admin_app/features/dashboard/presentation/widgets/dashboard_board_panels.dart';
import 'package:admin_app/features/dashboard/presentation/widgets/dashboard_header.dart';
import 'package:admin_app/shared/widgets/admin_inline_error.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';

/// تركيب لوحة التحكم: ترويسة، ثم إنذار القراءة الفاشلة، ثم اللوحات.
///
/// الصفحة تبني ولا تحسب: كل رقم يصل كما جمعته القاعدة، وكل نسبة تأتي من
/// `DashboardInsights`، والبحث يمرّ من `DashboardVisibleRows`. ترتيب اللوحات
/// وظهورها التدريجي مكانهما `DashboardBoardPanels`.
class DashboardPageBody extends StatefulWidget {
  const DashboardPageBody({
    super.key,
    required this.state,
    required this.staffName,
    required this.canManageTarget,
    required this.canAddProduct,
    required this.onRefresh,
    required this.onRangeChanged,
    required this.onEditTarget,
  });

  final AdminDashboardState state;
  final String staffName;
  final bool canManageTarget;
  final bool canAddProduct;
  final VoidCallback onRefresh;
  final ValueChanged<int> onRangeChanged;
  final VoidCallback onEditTarget;

  @override
  State<DashboardPageBody> createState() => _DashboardPageBodyState();
}

class _DashboardPageBodyState extends State<DashboardPageBody> {
  Record? _inputs;
  late DashboardBoardPanels _panels;

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    // The header owns refresh progress. Keep charts and lists mounted with
    // the same widget while only the header or error message changes.
    final inputs = (
      state.metrics,
      state.query,
      state.salesRangeDays,
      state.isSavingTarget,
      widget.canManageTarget,
      widget.onRangeChanged,
      widget.onEditTarget,
      AppLocale.instance.language,
    );
    if (_inputs != inputs) {
      _inputs = inputs;
      _panels = DashboardBoardPanels(
        state: state,
        rows: DashboardVisibleRows(state.metrics, state.query),
        canManageTarget: widget.canManageTarget,
        onRangeChanged: widget.onRangeChanged,
        onEditTarget: widget.onEditTarget,
      );
    }
    return AdminPageFrame(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DashboardHeader(
              staffName: widget.staffName,
              canAddProduct: widget.canAddProduct,
              refreshing: state.isLoading,
              onRefresh: widget.onRefresh,
            ),
            if (state.errorMessage != null) ...[
              const SizedBox(height: AppSizes.px8),
              // الأرقام بقيت على الشاشة والإنذار فوقها: قراءة فاشلة واحدة
              // لا تمحو ما قرئ قبلها، لكنها لا تُترك بلا خبر.
              AdminInlineError(
                message: state.errorMessage!,
                onRetry: widget.onRefresh,
              ),
            ],
            const SizedBox(height: AppSizes.px14),
            _panels,
          ],
        ),
      ),
    );
  }
}
