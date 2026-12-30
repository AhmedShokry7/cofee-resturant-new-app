import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/data/visual_editor_image_asset_repository.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/properties_inspector_panel.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_image_asset_picker.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_theme_tokens.dart';

import 'studio_pickers.dart';

/// مفتش الخصائص للمكوّن المحدد. عناصر التحرير تأتي من سجلّ ذلك المكوّن؛
/// لا تُعرض أي عناصر تحكم عامة وهمية.
class VisualEditorRightInspector extends StatelessWidget {
  const VisualEditorRightInspector({
    super.key,
    required this.selectedComponent,
    required this.onPropertyChanged,
    required this.onResetProperty,
    this.onPropertiesChanged,
    required this.imagePermissions,
  });

  final EditableComponent? selectedComponent;
  final void Function({
    required String componentId,
    required String propertyKey,
    required dynamic value,
  })
  onPropertyChanged;
  final void Function({
    required String componentId,
    required String propertyKey,
  })
  onResetProperty;
  final void Function({
    required String componentId,
    required Map<String, dynamic> values,
  })?
  onPropertiesChanged;
  final Set<String> imagePermissions;
  @override
  Widget build(BuildContext context) {
    final component = selectedComponent;
    final shown = component?.properties['visible'] != false;
    final muted = VisualEditorTokens.textMuted(context);
    final accent = VisualEditorTokens.accent(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              Container(
                width: AppSizes.px40,
                height: AppSizes.px40,
                decoration: BoxDecoration(
                  color: VisualEditorTokens.accentSurface(context),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Icon(
                  component == null
                      ? AppIcons.tune
                      : studioIcon(component.componentType),
                  size: AppSizes.px20,
                  color: accent,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.visualEditorProperties,
                      style: AppFonts.medium12(context).copyWith(color: muted),
                    ),
                    if (component != null)
                      Text(
                        studioTypeTitle(component.componentType),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.semiBold16(context),
                      ),
                  ],
                ),
              ),
              if (component != null &&
                  component.allowedOperations.contains('hide'))
                Tooltip(
                  message: shown ? S.visualEditorHide : S.visualEditorShow,
                  child: MergeSemantics(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (MediaQuery.textScalerOf(context).scale(14) <=
                            18) ...[
                          Text(
                            shown ? S.inspectorVisible : S.inspectorHidden,
                            style: AppFonts.medium12(context)
                                .copyWith(color: shown ? accent : muted),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Switch(
                          value: shown,
                          onChanged: (value) => onPropertyChanged(
                            componentId: component.componentId,
                            propertyKey: 'visible',
                            value: value,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Divider(
          height: AppSizes.px1,
          color: VisualEditorTokens.border(context),
        ),
        if (component == null)
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  S.visualEditorSelectElement,
                  textAlign: TextAlign.center,
                  style: AppFonts.regular14(context).copyWith(color: muted),
                ),
              ),
            ),
          )
        else
          Expanded(
            child: PropertiesInspectorPanel(
              key: ValueKey(component.componentId),
              component: component,
              showHeader: false,
              onPropertyChanged: onPropertyChanged,
              onResetProperty: onResetProperty,
              onPropertiesChanged: onPropertiesChanged,
              onBrowseImages: () => showVisualEditorImageAssetPicker(
                context: context,
                repository: VisualEditorImageAssetRepository(),
                permissions: imagePermissions,
              ),
            ),
          ),
      ],
    );
  }
}
