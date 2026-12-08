import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';

/// Responsive two-pane composition shared by Admin master/detail workspaces.
///
/// Below the page-canvas breakpoint, the list and detail panes stack so both
/// keep a readable width and remain reachable by vertical scrolling.
class AdminMasterDetailLayout extends StatelessWidget {
  const AdminMasterDetailLayout({
    super.key,
    required this.listPane,
    required this.detailPane,
    this.listWidth = AppDimensions.masterDetailListWidth,
  });

  final Widget listPane;
  final Widget detailPane;
  final double listWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < AppBreakpoints.pageCanvas) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            listPane,
            const SizedBox(height: AppSpacing.md),
            detailPane,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: listWidth, child: listPane),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: detailPane),
        ],
      );
    },
  );
}
