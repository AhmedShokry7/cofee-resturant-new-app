import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:admin_app/features/visual_editor/domain/preview_protocol.dart';

import 'preview_panel.dart';
import 'visual_editor_theme_tokens.dart';

class StudioCanvas extends StatefulWidget {
  const StudioCanvas({
    super.key,
    required this.state,
    required this.cubit,
    required this.device,
    required this.interactive,
    required this.reloadToken,
    required this.onDevice,
    required this.onInteractive,
    required this.onReload,
    required this.onSelection,
  });
  final VisualEditorState state;
  final VisualEditorCubit cubit;
  final PreviewDevice device;
  final bool interactive;
  final int reloadToken;
  final ValueChanged<PreviewDevice> onDevice;
  final ValueChanged<bool> onInteractive;
  final VoidCallback onReload;
  final ValueChanged<dynamic> onSelection;
  @override
  State<StudioCanvas> createState() => _StudioCanvasState();
}

class _StudioCanvasState extends State<StudioCanvas> {
  bool _local = !PreviewPanel.liveSupported;

  String _size(PreviewDevice d) => '${d.width.round()} × ${d.height.round()}';

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cubit = widget.cubit;
    final device = widget.device;
    final muted = VisualEditorTokens.textMuted(context);
    final accent = VisualEditorTokens.accent(context);
    final border = BorderSide(color: VisualEditorTokens.border(context));
    final status = _local
        ? S.studioLocal
        : switch (state.previewConnection) {
            PreviewConnection.connecting => S.studioConnecting,
            PreviewConnection.connected =>
              state.previewUpdatesPending == 0 ? S.studioLive : S.studioSyncing,
            _ => S.visualEditorPreviewDisconnected,
          };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: VisualEditorTokens.canvas(context),
        border: Border(left: border, right: border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final small =
              constraints.maxWidth < AppBreakpoints.cardGrid ||
              MediaQuery.textScalerOf(context).scale(14) > 17;
          final low = constraints.maxHeight < AppDimensions.editorLayersWidth;
          return Column(
            children: [
              if (constraints.maxHeight > AppSizes.px64)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: VisualEditorTokens.surface(context),
                    border: Border(bottom: border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: PopupMenuButton<PreviewDevice>(
                            tooltip: S.studioDevice,
                            initialValue: device,
                            onSelected: widget.onDevice,
                            itemBuilder: (_) => [
                              for (final d in PreviewDevice.values)
                                PopupMenuItem(
                                  value: d,
                                  child: Row(
                                    children: [
                                      Icon(d.icon, size: AppSizes.px18),
                                      const SizedBox(width: AppSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          S.studioName(d.name, d.label),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      Text(
                                        _size(d),
                                        textDirection: TextDirection.ltr,
                                        style: AppFonts.regular12(context),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                              ),
                              child: SizedBox(
                                height: AppSizes.px48,
                                child: Row(
                                  children: [
                                    Icon(
                                      device.icon,
                                      size: AppSizes.px18,
                                      color: muted,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Flexible(
                                      child: Text(
                                        small
                                            ? _size(device)
                                            : S.studioName(
                                                device.name,
                                                device.label,
                                              ),
                                        textDirection: small
                                            ? TextDirection.ltr
                                            : null,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppFonts.medium12(context),
                                      ),
                                    ),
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
                        IconButton(
                          tooltip: S.visualEditorPreviewLanguage,
                          icon: const Icon(
                            AppIcons.translate,
                            size: AppSizes.px18,
                          ),
                          onPressed: cubit.togglePreviewLanguage,
                        ),
                        IconButton(
                          tooltip: S.visualEditorPreviewTheme,
                          icon: Icon(
                            state.previewThemeMode == PreviewThemeMode.dark
                                ? AppIcons.moon01
                                : AppIcons.sun03,
                            size: AppSizes.px18,
                          ),
                          onPressed: cubit.togglePreviewThemeMode,
                        ),
                        if (PreviewPanel.liveSupported && !small)
                          IconButton(
                            tooltip: S.refresh,
                            icon: const Icon(
                              AppIcons.refresh,
                              size: AppSizes.px18,
                            ),
                            onPressed: widget.onReload,
                          ),
                        for (final preview in [false, true])
                          Semantics(
                            selected: widget.interactive == preview,
                            child: IconButton(
                              tooltip: preview ? S.studioPreview : S.studioEdit,
                              onPressed: () => widget.onInteractive(preview),
                              style: IconButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                                backgroundColor: widget.interactive == preview
                                    ? VisualEditorTokens.accentSurface(context)
                                    : null,
                                foregroundColor: widget.interactive == preview
                                    ? accent
                                    : muted,
                              ),
                              icon: Icon(
                                preview ? AppIcons.eye : AppIcons.edit01,
                                size: AppSizes.px18,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: CustomPaint(
                  painter: _Grid(VisualEditorTokens.canvasDot(context)),
                  child: Padding(
                    padding: EdgeInsets.all(
                      low ? AppSpacing.xs : AppSpacing.lg,
                    ),
                    child: PreviewPanel(
                      pageId: state.previewPageId,
                      sessionId: state.sessionId,
                      zoom: 1,
                      device: device,
                      isInteractiveMode: widget.interactive,
                      components: state.getComponentsForPage(
                        state.previewPageId,
                      ),
                      theme: cubit.theme,
                      selectedComponentId: widget.interactive
                          ? null
                          : state.selectedComponentId,
                      reloadToken: widget.reloadToken,
                      previewLanguage: state.previewLanguage,
                      previewThemeMode: state.previewThemeMode,
                      onConnectionChanged: (connection, reason) => cubit
                          .updatePreviewConnection(connection, reason: reason),
                      onLocalChanged: (value) {
                        if (!mounted) return;
                        cubit.setLocalPreview(value);
                        if (_local != value) setState(() => _local = value);
                      },
                      onElementSelected: widget.onSelection,
                      onPreviewReady: cubit.handlePreviewReady,
                      onPreviewError: cubit.handlePreviewError,
                      onPropertyUpdated: cubit.handlePropertyUpdated,
                      onTreeUpdated: cubit.handleTreeUpdated,
                      takePreviewMessages: cubit.takePreviewMessages,
                    ),
                  ),
                ),
              ),
              if (!low)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _local
                            ? AppIcons.smartPhone01
                            : state.previewConnection ==
                                  PreviewConnection.connected
                            ? AppIcons.checkmarkCircle01
                            : AppIcons.alert,
                        size: AppSizes.px16,
                        color: _local ? muted : accent,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Tooltip(
                          message: _local
                              ? status
                              : state.previewStatusMessage ?? status,
                          child: Text(
                            status,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.medium12(context)
                                .copyWith(color: muted),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Text(
                        state.previewLanguage.code,
                        style: AppFonts.semiBold12(context)
                            .copyWith(color: muted),
                      ),
                      if (PreviewPanel.liveSupported && small)
                        IconButton(
                          tooltip: S.refresh,
                          icon: const Icon(
                            AppIcons.refresh,
                            size: AppSizes.px18,
                          ),
                          onPressed: widget.onReload,
                        ),
                      if (!small) ...[
                        const SizedBox(width: AppSpacing.md),
                        Text(
                          _size(device),
                          textDirection: TextDirection.ltr,
                          style: AppFonts.regular12(context)
                              .copyWith(color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Grid extends CustomPainter {
  const _Grid(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = AppSpacing.sm; y < size.height; y += AppSpacing.xl) {
      for (var x = AppSpacing.sm; x < size.width; x += AppSpacing.xl) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Grid oldDelegate) => oldDelegate.color != color;
}
