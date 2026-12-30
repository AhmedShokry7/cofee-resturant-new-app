import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/shell/presentation/models/admin_shell_layout_data.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_app_bar.dart';
import 'package:admin_app/features/shell/presentation/widgets/admin_sidebar.dart';

/// The wide screen shell: a permanent navigation panel beside the content.
///
/// A workspace page that needs the whole width asks for a collapsed sidebar;
/// the panel moves into a drawer then, so navigation stays one tap away.
class AdminDesktopLayout extends StatefulWidget {
  const AdminDesktopLayout({
    super.key,
    required this.data,
    required this.content,
    this.collapseSidebar = false,
    this.fullWidthContent = false,
    this.compactNavigation = false,
  });

  final AdminShellLayoutData data;
  final Widget content;
  final bool collapseSidebar;
  final bool fullWidthContent;
  final bool compactNavigation;

  @override
  State<AdminDesktopLayout> createState() => _AdminDesktopLayoutState();
}

class _AdminDesktopLayoutState extends State<AdminDesktopLayout> {
  bool _navigationExpanded = false;

  @override
  Widget build(BuildContext context) {
    final compact = widget.compactNavigation && !_navigationExpanded;
    final sidebar = AdminSidebar(
      session: widget.data.session,
      destinations: widget.data.destinations,
      selectedId: widget.data.selectedId,
      badges: widget.data.badges,
      compact: compact,
      onToggleCompact: widget.compactNavigation
          ? () => setState(() => _navigationExpanded = !_navigationExpanded)
          : null,
      onSelected: widget.collapseSidebar
          ? (id) {
              Navigator.of(context).pop();
              widget.data.onSelected(id);
            }
          : widget.data.onSelected,
      onSignOut: widget.collapseSidebar
          ? () {
              Navigator.of(context).pop();
              widget.data.onSignOut();
            }
          : widget.data.onSignOut,
    );

    final body = widget.fullWidthContent
        ? SizedBox(width: double.infinity, child: widget.content)
        : Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimensions.contentMaxWidth,
              ),
              child: widget.content,
            ),
          );

    if (widget.collapseSidebar) {
      // The drawer belongs to the same Scaffold as the menu button, otherwise
      // the button has nothing to open.
      return Scaffold(
        drawer: Drawer(child: sidebar),
        appBar: AdminAppBar(
          title: widget.data.title,
          searchHint: widget.data.searchHint,
          searchController: widget.data.searchController,
          searchTextController: widget.data.searchTextController,
          appBarActions: widget.data.appBarActions,
          isCompact: false,
          leading: const _SidebarMenuButton(),
        ),
        body: body,
      );
    }

    return Scaffold(
      body: Row(
        children: [
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppMotion.fast,
            curve: AppMotion.standard,
            width: compact
                ? AppDimensions.posNavigationRailWidth
                : AppDimensions.sidebarWidth,
            child: sidebar,
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Scaffold(
              appBar: AdminAppBar(
                title: widget.data.title,
                searchHint: widget.data.searchHint,
                searchController: widget.data.searchController,
                searchTextController: widget.data.searchTextController,
                appBarActions: widget.data.appBarActions,
                isCompact: false,
              ),
              body: body,
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens the navigation drawer of a workspace page.
class _SidebarMenuButton extends StatelessWidget {
  const _SidebarMenuButton();

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (context) => IconButton(
        tooltip: S.menu,
        icon: const Icon(AppIcons.menu01),
        onPressed: () => Scaffold.of(context).openDrawer(),
      ),
    );
  }
}
