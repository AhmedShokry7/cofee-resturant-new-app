import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/presentation/manager/visual_editor_cubit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:admin_app/shared/widgets/admin_page_frame.dart';
import 'package:admin_app/shared/widgets/admin_state_view.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/preview_panel.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/studio_canvas.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/component_tree_panel.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/studio_single_row_toolbar.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_right_inspector.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_theme_tokens.dart';

enum _Pane { layers, canvas, properties }

class VisualEditorPage extends StatefulWidget {
  const VisualEditorPage({
    super.key,
    this.cubit,
    this.onOpenAssistant,
    this.canPublish = true,
    this.imagePermissions = const <String>{},
  });

  final VisualEditorCubit? cubit;
  final VoidCallback? onOpenAssistant;
  final bool canPublish;
  final Set<String> imagePermissions;

  @override
  State<VisualEditorPage> createState() => _VisualEditorPageState();
}

class _VisualEditorPageState extends State<VisualEditorPage> {
  late final VisualEditorCubit _cubit;
  late final bool _ownsCubit;
  _Pane _pane = _Pane.canvas;
  PreviewDevice _device = PreviewDevice.phone;
  bool _interactive = false;
  bool _saving = false;
  bool _saved = false;
  int _reloadToken = 0;
  PageConflict? _lastShownConflict;

  Future<void> _showConflictDialog(PageConflict conflict) async {
    if (!mounted) return;
    final decision = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(S.visualEditorConflictTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              S.visualEditorConflictBody(
                conflict.pageId,
                conflict.serverRevision,
                conflict.knownRevision,
              ),
            ),
            const SizedBox(height: 12),
            Text(S.visualEditorConflictOptions),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('reload'),
            child: Text(S.visualEditorConflictLoadServer),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('force'),
            child: Text(S.visualEditorConflictForceSave),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (decision == 'reload') {
      await _cubit.reloadConflictedFromServer();
    } else if (decision == 'force') {
      await _cubit.forceSaveConflicted();
    }
  }

  @override
  void initState() {
    super.initState();
    _ownsCubit = widget.cubit == null;
    _cubit = widget.cubit ?? VisualEditorCubit();
    _cubit.initialize();
  }

  @override
  void dispose() {
    if (_ownsCubit) _cubit.close();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_cubit.state.isDirty) return;
    setState(() => _saving = true);
    try {
      await _cubit.saveDraft();
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _saved = !_cubit.state.isDirty;
        });
      }
    }
  }

  void _select(String id) {
    _cubit.selectComponent(id);
    setState(() {
      _interactive = false;
      _pane = _Pane.properties;
    });
  }

  void _onPreviewSelection(dynamic data) {
    if (!mounted || _interactive || data is! Map) return;
    final id = data['componentId'];
    if (id is! String ||
        _cubit.state.findComponent(id)?.pageId != _cubit.previewPageId) {
      return;
    }
    _cubit.handleElementSelected(data);
    setState(() => _pane = _Pane.properties);
  }

  void _changeScreen(String value) {
    _cubit.loadPage(value);
    setState(() {
      _interactive = false;
      _pane = _Pane.canvas;
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<VisualEditorCubit>.value(
      value: _cubit,
      child: BlocConsumer<VisualEditorCubit, VisualEditorState>(
        listener: (context, state) {
          final conflict = state.conflict;
          if (conflict != null && conflict != _lastShownConflict) {
            _lastShownConflict = conflict;
            _showConflictDialog(conflict);
          } else if (conflict == null) {
            _lastShownConflict = null;
          }
        },
        builder: (context, state) {
          if (state.status == VisualEditorStatus.failure) {
            return AdminFailureView(
              message: state.errorMessage,
              onRetry: _cubit.initialize,
            );
          }
          if (state.status != VisualEditorStatus.ready) {
            return const AdminLoadingView();
          }
          return CallbackShortcuts(
            bindings: {
              for (final control in [true, false])
                SingleActivator(
                  LogicalKeyboardKey.keyS,
                  control: control,
                  meta: !control,
                ): _save,
            },
            child: Focus(
              autofocus: true,
              skipTraversal: true,
              child: AdminPageFrame(
                fillAvailableWidth: true,
                child: Material(
                  color: VisualEditorTokens.surface(context),
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    side: BorderSide(color: VisualEditorTokens.border(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      StudioSingleRowToolbar(
                        onOpenAssistant: widget.onOpenAssistant,
                        state: state,
                        cubit: _cubit,
                        canPublish: widget.canPublish,
                        imagePermissions: widget.imagePermissions,
                        onPageChanged: _changeScreen,
                        saving: _saving,
                        saved: _saved,
                        onSave: _save,
                      ),
                      if (state.errorMessage != null && !state.hasConflict)
                        Material(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Row(
                            children: [
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    state.errorMessage!,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppFonts.medium12(context).copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onErrorContainer,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: S.close,
                                onPressed: _cubit.dismissError,
                                icon: const Icon(
                                  AppIcons.cancel01,
                                  size: AppSizes.px18,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) =>
                              _workspace(state, constraints),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _workspace(VisualEditorState state, BoxConstraints constraints) {
    final wide =
        constraints.maxWidth >= AppDimensions.editorWide &&
        MediaQuery.textScalerOf(context).scale(14) <= 18;
    // Keep the same preview mounted when switching panes so the customer
    // app retains its navigation, scroll position and message channel.
    return Column(
      children: [
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (wide || _pane == _Pane.layers)
                PositionedDirectional(
                  start: 0,
                  top: 0,
                  bottom: 0,
                  width: wide
                      ? AppDimensions.editorLayersWidth
                      : constraints.maxWidth,
                  child: StudioLayers(
                    key: ValueKey(state.previewPageId),
                    state: state,
                    cubit: _cubit,
                    onSelect: _select,
                    onAdded: () => setState(() {
                      _interactive = false;
                      _pane = _Pane.properties;
                    }),
                  ),
                ),
              PositionedDirectional(
                key: const ValueKey('studio-canvas'),
                top: 0,
                bottom: 0,
                start: wide ? AppDimensions.editorLayersWidth : 0,
                end: wide ? AppDimensions.editorInspectorWidth : 0,
                child: Visibility(
                  visible: wide || _pane == _Pane.canvas,
                  maintainState: true,
                  child: TickerMode(
                    enabled: wide || _pane == _Pane.canvas,
                    child: StudioCanvas(
                      state: state,
                      cubit: _cubit,
                      device: _device,
                      interactive: _interactive,
                      reloadToken: _reloadToken,
                      onDevice: (device) => setState(() => _device = device),
                      onInteractive: (value) =>
                          setState(() => _interactive = value),
                      onReload: () => setState(() => _reloadToken++),
                      onSelection: _onPreviewSelection,
                    ),
                  ),
                ),
              ),
              if (wide || _pane == _Pane.properties)
                PositionedDirectional(
                  end: 0,
                  top: 0,
                  bottom: 0,
                  width: wide
                      ? AppDimensions.editorInspectorWidth
                      : constraints.maxWidth,
                  child: VisualEditorRightInspector(
                    selectedComponent: state.selectedComponent,
                    imagePermissions: widget.imagePermissions,
                    onPropertyChanged: _cubit.updateProperty,
                    onResetProperty: _cubit.resetProperty,
                    onPropertiesChanged: _cubit.updateProperties,
                  ),
                ),
            ],
          ),
        ),
        if (!wide && constraints.maxHeight >= 2 * AppSizes.px48) _navigation(),
      ],
    );
  }

  Widget _navigation() {
    final labels = [
      S.visualEditorLayers,
      S.studioPreview,
      S.visualEditorProperties,
    ];
    const icons = [
      AppIcons.layers01,
      AppIcons.smartPhone01,
      AppIcons.settings01,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: VisualEditorTokens.border(context)),
        ),
      ),
      child: Row(
        children: [
          for (final pane in _Pane.values)
            Expanded(
              child: Semantics(
                selected: _pane == pane,
                child: Tooltip(
                  message: labels[pane.index],
                  child: TextButton(
                    onPressed: () => setState(() => _pane = pane),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, AppSizes.px48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      foregroundColor: _pane == pane
                          ? VisualEditorTokens.accent(context)
                          : VisualEditorTokens.textMuted(context),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icons[pane.index], size: AppSizes.px18),
                        Text(
                          labels[pane.index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.medium12(context).copyWith(
                            color: _pane == pane
                                ? VisualEditorTokens.accent(context)
                                : VisualEditorTokens.textMuted(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
