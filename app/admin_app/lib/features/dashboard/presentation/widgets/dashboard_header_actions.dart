import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/navigation/admin_navigator.dart';
import 'package:admin_app/shared/widgets/admin_create_button.dart';
import 'package:admin_app/shared/widgets/admin_refresh_action.dart';

/// زر العمل الأخضر في زاوية ترويسة اللوحة.
///
/// يذهب إلى قسم المنتجات حيث يُضاف المنتج فعلًا، لا يفتح نافذة من اللوحة:
/// القشرة تملك قائمة الأقسام، فاللوحة تعير يدها `AdminNavigator` بدل أن
/// تخترع مسارًا. وخارج القشرة لا يد تُستعار، فيختفي الزر — زرٌّ لا يفتح
/// شيئًا أسوأ من غيابه.
class DashboardAddProductButton extends StatelessWidget {
  const DashboardAddProductButton({super.key, required this.canAdd});

  /// `admin_save_product` يطلب `catalog.product.write`؛ من لا يملكها يرى لوحات
  /// اللوحة لا يدًا تُخدعه بمسار لا كتابة فيه.
  final bool canAdd;

  @override
  Widget build(BuildContext context) {
    final select = AdminNavigator.maybeOf(context);
    if (!canAdd ||
        select == null ||
        AdminNavigator.maybeCanSelect(context, 'products') == false) {
      return const SizedBox.shrink();
    }
    return AdminCreateButton(
      key: const Key('dashboard-add-product'),
      label: S.addProduct,
      onPressed: () => select('products'),
    );
  }
}

/// إعادة قراءة اللوحة — الزر المشترك [AdminRefreshAction] نفسه بمفتاح
/// الاختبار القديم، فاللوحة لا تملك تنفيذًا خاصًا.
class DashboardRefreshButton extends StatelessWidget {
  const DashboardRefreshButton({
    super.key,
    required this.refreshing,
    required this.onRefresh,
  });

  final bool refreshing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => AdminRefreshAction(
    key: const Key('dashboard-refresh'),
    busy: refreshing,
    onRefresh: onRefresh,
  );
}
