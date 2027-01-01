import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/data/visual_editor_image_asset_repository.dart';

import 'source_editor_dialog.dart';
import 'studio_pickers.dart';
import 'visual_editor_image_asset_picker.dart';
import 'visual_editor_theme_tokens.dart';
import 'visual_editor_toolbar.dart';

/// Project actions stay visible even with a narrow viewport or large type.
class StudioSingleRowToolbar extends StatelessWidget {
  const StudioSingleRowToolbar({
    super.key,
    required this.state,
    required this.cubit,
    required this.canPublish,
    required this.imagePermissions,
    required this.onPageChanged,
    required this.saving,
    required this.saved,
    required this.onSave,
    this.onOpenAssistant,
  });
  final VisualEditorState state;
  final VisualEditorCubit cubit;
  final bool canPublish;
  final Set<String> imagePermissions;
  final ValueChanged<String> onPageChanged;
  final bool saving;
  final bool saved;
  final VoidCallback onSave;
  final VoidCallback? onOpenAssistant;

  Future<void> _choosePage(BuildContext context) async {
    final result = await pickStudioScreen(context, state.previewPageId);
    if (context.mounted && result != null) onPageChanged(result);
  }

  Future<void> _chooseImage(BuildContext context) async {
    final url = await showVisualEditorImageAssetPicker(
      context: context,
      repository: VisualEditorImageAssetRepository(),
      permissions: imagePermissions,
    );
    if (!context.mounted || url == null || url.isEmpty) return;
    cubit.addComponent(
      pageId: state.previewPageId,
      componentType: 'image',
      imageUrl: url,
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = VisualEditorTokens.textMuted(context);
    final accent = VisualEditorTokens.accent(context);
    final title = studioPageTitle(state.previewPageId);
    final status = saving
        ? S.saving
        : state.isDirty
        ? S.studioUnsaved
        : saved && cubit.currentPageHasDraft
        ? S.studioSavedDraft
        : cubit.currentPageHasDraft
        ? S.studioSaved
        : S.studioUnchanged;
    final statusColor = state.isDirty
        ? Theme.of(context).brightness == Brightness.dark
              ? AppColor.adminWarningSurface
              : AppColor.adminWarning
        : accent;
    final history = [
      (AppIcons.undo, S.visualEditorUndo, cubit.canUndo ? cubit.undo : null),
      (AppIcons.redo, S.visualEditorRedo, cubit.canRedo ? cubit.redo : null),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: VisualEditorTokens.border(context)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final available =
              constraints.maxWidth /
              MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);
          final brand = available >= AppBreakpoints.wideLayout;
          final actions = available >= AppBreakpoints.cardGrid;
          final identity = available >= AppBreakpoints.adminDesktopShell;
          final compact = available < AppBreakpoints.wideLayout + AppSizes.px96;
          final menu = <(IconData, String, VoidCallback?)>[
            if (!actions) ...history,
            if (onOpenAssistant != null)
              (AppIcons.sparkles, S.adminAssistantOpen, onOpenAssistant),
            if (!identity)
              (
                AppIcons.paintBrush,
                S.studioIdentity,
                () => showVisualEditorThemeStudio(context, cubit),
              ),
            if (!identity)
              (
                AppIcons.folder01,
                S.visualEditorTemplates,
                () => showVisualEditorTemplates(context, cubit),
              ),
            if (EditorPages.findById(state.previewPageId)!.allowedComponentTypes
                .contains('image'))
              (
                AppIcons.imageAdd01,
                S.visualEditorImageLibrary,
                () => _chooseImage(context),
              ),
            (
              AppIcons.time01,
              S.visualEditorVersions,
              () => showVisualEditorVersions(
                context,
                cubit,
                canPublish: canPublish,
              ),
            ),
            (
              AppIcons.edit01,
              S.studioJson,
              () => showVisualEditorJsonEditor(context, cubit),
            ),
            (
              AppIcons.delete01,
              S.visualEditorDiscard,
              saving ? null : () => confirmVisualEditorDiscard(context, cubit),
            ),
          ];
          final saveAction = state.isDirty && !saving ? onSave : null;
          final saveIcon = saving
              ? const SizedBox.square(
                  dimension: AppSizes.px18,
                  child: CircularProgressIndicator(strokeWidth: AppSpacing.xxs),
                )
              : const Icon(AppIcons.upload01, size: AppSizes.px18);
          final badge = Semantics(
            liveRegion: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  state.isDirty ? AppIcons.clock01 : AppIcons.checkmarkCircle01,
                  size: AppSizes.px14,
                  color: statusColor,
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    status,
                    style: AppFonts.medium12(context)
                        .copyWith(color: statusColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
          return Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.xs : AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              key: const ValueKey('studio-toolbar-row'),
              children: [
                if (brand) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: VisualEditorTokens.accentSurface(context),
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Icon(
                        AppIcons.layers01,
                        size: AppSizes.px20,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(S.studioTitle, style: AppFonts.semiBold16(context)),
                      badge,
                    ],
                  ),
                  const SizedBox(width: AppSpacing.xxl),
                ],
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppDimensions.editorLayersWidth,
                      ),
                      child: Material(
                        shape: RoundedRectangleBorder(
                          side: BorderSide(
                            color: VisualEditorTokens.border(context),
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        color: VisualEditorTokens.surfaceSecondary(context),
                        child: InkWell(
                          key: const ValueKey('studio-tool-pages'),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: () => _choosePage(context),
                          child: Tooltip(
                            message: S.studioScreen,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: compact
                                    ? AppSpacing.sm
                                    : AppSpacing.md,
                                vertical: AppSpacing.xs,
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: AppSizes.px36,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (actions) ...[
                                      Icon(
                                        AppIcons.smartPhone01,
                                        size: AppSizes.px18,
                                        color: muted,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                    ],
                                    Flexible(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppFonts.semiBold14(context),
                                          ),
                                          if (!brand) badge,
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Icon(
                                      AppIcons.arrowDown01,
                                      size: AppSizes.px16,
                                      color: muted,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (actions)
                  for (final (icon, label, run) in history)
                    IconButton(
                      tooltip: label,
                      onPressed: run,
                      icon: Icon(icon, size: AppSizes.px18),
                    ),
                if (identity) ...[
                  IconButton(
                    tooltip: S.visualEditorTemplates,
                    onPressed: () => showVisualEditorTemplates(context, cubit),
                    icon: const Icon(AppIcons.folder01, size: AppSizes.px18),
                  ),
                  TextButton.icon(
                    key: const ValueKey('studio-tool-identity'),
                    onPressed: () =>
                        showVisualEditorThemeStudio(context, cubit),
                    icon: const Icon(AppIcons.paintBrush, size: AppSizes.px18),
                    label: Text(S.studioIdentity),
                  ),
                ],
                PopupMenuButton<int>(
                  key: const ValueKey('studio-tool-more'),
                  tooltip: S.visualEditorMoreActions,
                  icon: const Icon(
                    AppIcons.moreHorizontal,
                    size: AppSizes.px20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    side: BorderSide(color: VisualEditorTokens.border(context)),
                  ),
                  position: PopupMenuPosition.under,
                  onSelected: (index) => menu[index].$3?.call(),
                  itemBuilder: (context) => [
                    for (final (index, item) in menu.indexed) ...[
                      if (index == menu.length - 1) const PopupMenuDivider(),
                      PopupMenuItem(
                        value: index,
                        enabled: item.$3 != null,
                        child: Row(
                          children: [
                            Icon(
                              item.$1,
                              size: AppSizes.px18,
                              color: item.$3 == null
                                  ? Theme.of(context).disabledColor
                                  : index == menu.length - 1
                                  ? Theme.of(context).colorScheme.error
                                  : accent,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Flexible(
                              child: Text(
                                item.$2,
                                style:
                                    index == menu.length - 1 && item.$3 != null
                                    ? TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error,
                                      )
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                if (!compact) const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  key: const ValueKey('studio-tool-save'),
                  child: compact
                      ? IconButton(
                          tooltip: S.visualEditorSaveDraft,
                          onPressed: saveAction,
                          icon: saveIcon,
                        )
                      : OutlinedButton.icon(
                          onPressed: saveAction,
                          icon: saveIcon,
                          label: Text(S.visualEditorSaveDraft),
                        ),
                ),
                SizedBox(width: compact ? AppSpacing.xs : AppSpacing.sm),
                Tooltip(
                  message: canPublish
                      ? S.visualEditorPublish
                      : S.studioNoPublish,
                  child: SizedBox(
                    key: const ValueKey('studio-tool-publish'),
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColor.whiteColor,
                        backgroundColor: AppColor.primaryColor,
                        disabledBackgroundColor:
                            VisualEditorTokens.surfaceSecondary(context),
                        disabledForegroundColor: muted,
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? AppSpacing.sm : AppSpacing.lg,
                        ),
                        minimumSize: const Size(AppSizes.px48, AppSizes.px42),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      onPressed: canPublish && !saving && !state.hasConflict
                          ? () => publishVisualEditor(context, cubit)
                          : null,
                      icon: available < AppBreakpoints.cardGrid
                          ? null
                          : const Icon(AppIcons.sent, size: AppSizes.px18),
                      label: Text(S.visualEditorPublish),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
