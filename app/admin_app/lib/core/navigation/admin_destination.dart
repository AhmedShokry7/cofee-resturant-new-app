import 'package:material_ui/material_ui.dart';

class AdminDestination {
  const AdminDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.searchHint,
    this.permission,
    this.anyPermissions = const <String>[],
    this.requiredPermissions = const <String>[],
    this.section,
    this.tables = const <String>[],
    this.immersive = false,
    this.primary = false,
    this.visibleInMore = true,
  });

  final String id;
  final String label;
  final IconData icon;

  /// Placeholder shown in the shared app bar while this page is active.
  final String searchHint;

  final String? permission;

  /// Any one of these permissions grants access when a feature has multiple
  /// read/manage permissions for the same screen.
  final List<String> anyPermissions;

  /// Permissions that must all be present in addition to [permission].
  final List<String> requiredPermissions;

  /// Group this destination belongs to inside the sidebar.
  final String? section;

  /// The database tables that back this feature.
  final List<String> tables;

  /// Whether the page needs the whole width on smaller screens.
  ///
  /// A workspace page such as the counter trades the permanent sidebar for a
  /// drawer, so its secondary panel still fits beside the main one.
  final bool immersive;

  /// Whether this destination belongs in the main admin navigation.
  final bool primary;

  /// Whether secondary destinations should appear in the More directory.
  /// Legacy feature routes can stay permission-checkable for workspace tabs
  /// while remaining hidden as separate navigation destinations.
  final bool visibleInMore;
}
