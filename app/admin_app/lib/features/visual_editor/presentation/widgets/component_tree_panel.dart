import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';

import 'studio_pickers.dart';
import 'visual_editor_theme_tokens.dart';

int siblingIndexForFlatReorder({
  required List<EditableComponent> components,
  required int oldIndex,
  required int newIndex,
}) {
  final moving = components[oldIndex];
  return components.asMap().entries.where((entry) {
    if (entry.key == oldIndex || entry.value.parentId != moving.parentId) {
      return false;
    }
    final indexAfterRemoval = entry.key > oldIndex ? entry.key - 1 : entry.key;
    return indexAfterRemoval < newIndex;
  }).length;
}

class StudioLayers extends StatelessWidget {
  const StudioLayers({
    super.key,
    required this.state,
    required this.cubit,
    required this.onSelect,
    required this.onAdded,
  });
  final VisualEditorState state;
  final VisualEditorCubit cubit;
  final ValueChanged<String> onSelect;
  final VoidCallback onAdded;

  Future<void> _delete(BuildContext context, String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(S.visualEditorDelete),
        content: Text(S.visualEditorDeleteComponentConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: FilledButton.styleFrom(backgroundColor: AppColor.errorColor),
            child: Text(S.visualEditorDelete),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) cubit.deleteComponent(id);
  }

  @override
  Widget build(BuildContext context) {
    final pageId = state.previewPageId;
    final components = state.getComponentsForPage(pageId);
    return ComponentTreePanel(
      pageId: pageId,
      components: components,
      selectedComponentId: state.selectedComponentId,
      language: state.previewLanguage,
      onSelect: onSelect,
      onReorder: cubit.reorderComponent,
      onDuplicate: cubit.duplicateComponent,
      onDelete: (id) => _delete(context, id),
      onToggleVisibility: cubit.toggleComponentVisibility,
      onAdd: (parent) async {
        final type = await pickStudioElement(
          context,
          pageId,
          components,
          parent: parent,
        );
        if (!context.mounted || type == null) return;
        cubit.addComponent(
          pageId: pageId,
          componentType: type,
          parentId: parent?.componentId,
        );
        onAdded();
      },
    );
  }
}

class ComponentTreePanel extends StatefulWidget {
  const ComponentTreePanel({
    super.key,
    required this.pageId,
    required this.components,
    required this.selectedComponentId,
    required this.onSelect,
    required this.onReorder,
    required this.onDelete,
    required this.onDuplicate,
    required this.onToggleVisibility,
    this.onAdd,
    this.language = PreviewLanguage.arabic,
  });

  final PreviewLanguage language;
  final ValueChanged<EditableComponent?>? onAdd;
  final String pageId;
  final List<EditableComponent> components;
  final String? selectedComponentId;
  final void Function(String componentId) onSelect;
  final void Function(String componentId, int newIndex) onReorder;
  final void Function(String componentId) onDelete;
  final void Function(String componentId) onDuplicate;
  final void Function(String componentId) onToggleVisibility;
  @override
  State<ComponentTreePanel> createState() => _ComponentTreePanelState();
}

class _ComponentTreePanelState extends State<ComponentTreePanel> {
  final _filter = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nodes = widget.components;
    final filtered = _query.isEmpty
        ? nodes
        : nodes
              .where(
                (node) =>
                    '${studioTypeTitle(node.componentType)} ${node.componentType} ${node.properties.values.join(' ')}'
                        .toLowerCase()
                        .contains(_query),
              )
              .toList();
    final depths = <String, int>{};
    for (final node in nodes) {
      depths[node.componentId] = node.parentId == null
          ? 0
          : (depths[node.parentId] ?? 0) + 1;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Row(
            children: [
              Icon(
                AppIcons.layers01,
                size: AppSizes.px18,
                color: VisualEditorTokens.accent(context),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  S.visualEditorLayers,
                  style: AppFonts.semiBold16(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${filtered.length}',
                style: AppFonts.medium14(context)
                    .copyWith(color: VisualEditorTokens.textMuted(context)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: TextField(
            controller: _filter,
            style: AppFonts.regular14(context),
            decoration: InputDecoration(
              hintText: S.studioFindLayer,
              isDense: true,
              filled: true,
              fillColor: VisualEditorTokens.surfaceSecondary(context),
              prefixIcon: const Icon(AppIcons.search01, size: AppSizes.px18),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: S.close,
                      onPressed: () {
                        _filter.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(AppIcons.cancel01, size: AppSizes.px16),
                    ),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    nodes.isEmpty
                        ? S.visualEditorNoComponents
                        : S.visualEditorNoComponentsFound,
                    style: AppFonts.regular14(context),
                  ),
                )
              : ReorderableListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  buildDefaultDragHandles: false,
                  itemCount: filtered.length,
                  onReorderItem: (oldIndex, newIndex) {
                    if (_query.isNotEmpty) return;
                    final target = siblingIndexForFlatReorder(
                      components: nodes,
                      oldIndex: oldIndex,
                      newIndex: newIndex,
                    );
                    if (target != nodes[oldIndex].index) {
                      widget.onReorder(nodes[oldIndex].componentId, target);
                    }
                  },
                  itemBuilder: (context, index) {
                    final node = filtered[index];
                    return _LayerRow(
                      key: ValueKey(node.componentId),
                      node: node,
                      panel: widget,
                      index: index,
                      depth: depths[node.componentId]!,
                      allowReorder: _query.isEmpty && node.canReorder,
                    );
                  },
                ),
        ),
        if (widget.onAdd != null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: OutlinedButton.icon(
              key: const ValueKey('studio-add'),
              onPressed: () => widget.onAdd!(null),
              icon: const Icon(AppIcons.add01, size: AppSizes.px18),
              label: Text(S.studioAdd),
            ),
          ),
      ],
    );
  }
}

class _LayerRow extends StatelessWidget {
  const _LayerRow({
    super.key,
    required this.node,
    required this.panel,
    required this.index,
    required this.depth,
    required this.allowReorder,
  });
  final EditableComponent node;
  final ComponentTreePanel panel;
  final int index;
  final int depth;
  final bool allowReorder;

  @override
  Widget build(BuildContext context) {
    final id = node.componentId;
    final selected = panel.selectedComponentId == id;
    final hidden = node.properties['visible'] == false;
    final muted = VisualEditorTokens.textMuted(context);
    final accent = VisualEditorTokens.accent(context);
    final iconColor = selected ? accent : muted;
    final preview = studioLayerText(node, panel.language);
    final label = studioTypeTitle(node.componentType);
    final image = node.properties['imageUrl'] ?? node.properties['image_url'];
    final siblings = panel.components.where((e) => e.parentId == node.parentId);
    final choices = <(IconData, String, VoidCallback)>[
      if (panel.onAdd != null &&
          (ComponentRegistry.get(node.componentType)
                  ?.allowedChildTypes
                  .isNotEmpty ??
              false))
        (AppIcons.add01, S.studioAddInside, () => panel.onAdd!(node)),
      if (allowReorder && node.index > 0)
        (
          AppIcons.arrowUp01,
          S.studioUp,
          () => panel.onReorder(id, node.index - 1),
        ),
      if (allowReorder && node.index < siblings.length - 1)
        (
          AppIcons.arrowDown01,
          S.studioDown,
          () => panel.onReorder(id, node.index + 1),
        ),
      if (node.canDuplicate)
        (AppIcons.copy01, S.visualEditorDuplicate, () => panel.onDuplicate(id)),
      if (node.canDelete)
        (AppIcons.delete01, S.visualEditorDelete, () => panel.onDelete(id)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Material(
        color: selected
            ? VisualEditorTokens.accentSurface(context)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Semantics(
          selected: selected,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => panel.onSelect(id),
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: AppSpacing.sm * depth.clamp(0, 4),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSizes.px48),
                child: Row(
                  children: [
                    if (allowReorder)
                      ReorderableDragStartListener(
                        index: index,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.lg,
                              horizontal: AppSpacing.xs,
                            ),
                            child: Icon(
                              AppIcons.menu01,
                              size: AppSizes.px14,
                              color: muted,
                            ),
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: AppSpacing.md),
                    if (image is String && image.isNotEmpty)
                      AdminNetworkThumb(
                        imageUrl: image,
                        size: AppSizes.px28,
                        fit: BoxFit.cover,
                      )
                    else
                      Icon(
                        studioIcon(node.componentType),
                        size: AppSizes.px18,
                        color: iconColor,
                      ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.sm,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.medium14(context).copyWith(
                                color: hidden
                                    ? muted
                                    : selected
                                    ? accent
                                    : VisualEditorTokens.text(context),
                                decoration: hidden
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                            if (preview.isNotEmpty)
                              Text(
                                preview,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFonts.regular12(context)
                                    .copyWith(color: muted),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (node.allowedOperations.contains('hide'))
                      IconButton(
                        tooltip: hidden
                            ? S.visualEditorShow
                            : S.visualEditorHide,
                        iconSize: AppSizes.px16,
                        onPressed: () => panel.onToggleVisibility(id),
                        icon: Icon(
                          hidden ? AppIcons.eyeOff : AppIcons.eye,
                          color: iconColor,
                        ),
                      ),
                    if (choices.isNotEmpty)
                      Semantics(
                        container: true,
                        child: PopupMenuButton<int>(
                          tooltip: S.visualEditorMoreActions,
                          icon: Icon(
                            AppIcons.moreHorizontal,
                            size: AppSizes.px18,
                            color: iconColor,
                          ),
                          onSelected: (i) => choices[i].$3(),
                          itemBuilder: (_) => [
                            for (final (i, c) in choices.indexed)
                              PopupMenuItem(
                                value: i,
                                child: Row(
                                  children: [
                                    Icon(c.$1, size: AppSizes.px18),
                                    const SizedBox(width: AppSpacing.md),
                                    Flexible(child: Text(c.$2)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
