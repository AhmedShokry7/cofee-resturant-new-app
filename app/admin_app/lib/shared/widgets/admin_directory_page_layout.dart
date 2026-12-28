import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';

/// Gives data-directory pages the full height available in the admin shell.
/// Short viewports keep the header scrollable; taller viewports let the
/// directory expand to the bottom edge of the page.
///
/// Below [AppBreakpoints.adminDesktopShell] — every phone and tablet, the
/// same cutoff the orders page and the shell itself use — the whole page is
/// one scroll: the header, the metrics and the directory move together and
/// the directory keeps a bounded height for its own list. Only a wide
/// desktop window pins the header and lets the directory scroll on its own.
class AdminDirectoryPageLayout extends StatelessWidget {
  const AdminDirectoryPageLayout({
    super.key,
    required this.sections,
    required this.directory,
  });

  final List<Widget> sections;
  final Widget directory;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (!constraints.hasBoundedHeight ||
          constraints.maxHeight < 720 ||
          constraints.maxWidth < AppBreakpoints.adminDesktopShell) {
        final directoryHeight = constraints.hasBoundedHeight
            ? (constraints.maxHeight - 240).clamp(420.0, 840.0).toDouble()
            : 560.0;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...sections,
              SizedBox(height: directoryHeight, child: directory),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...sections,
          Expanded(child: directory),
        ],
      );
    },
  );
}
