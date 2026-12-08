import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/shared/widgets/admin_page_header.dart';

class CustomerPageHeader extends StatelessWidget {
  const CustomerPageHeader({super.key});

  @override
  Widget build(BuildContext context) =>
      AdminPageHeader(title: S.customers, subtitle: S.customersDescription);
}
