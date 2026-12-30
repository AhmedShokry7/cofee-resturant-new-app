import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/features/visual_editor/domain/design_document_codec.dart';

import 'visual_editor_theme_tokens.dart';

String studioPageTitle(String id) =>
    S.studioName(id, EditorPages.findById(id)?.label ?? id);

String studioTypeTitle(String type) {
  final entry = ComponentRegistry.get(type);
  return entry == null ? type : S.studioName(type, entry.displayName);
}

IconData studioIcon(String type) => switch (type) {
  'image' ||
  'welcomeHero' ||
  'bannerCarousel' ||
  'promoBanner' ||
  'onboardingSlide' => AppIcons.image01,
  'header' => AppIcons.home01,
  'searchBar' => AppIcons.search01,
  'productGrid' || 'categoryList' => AppIcons.gridView,
  'productStrip' => AppIcons.shoppingBag01,
  'bundleList' => AppIcons.package,
  'column' || 'row' || 'nativeBody' => AppIcons.layers01,
  'text' ||
  'heading' ||
  'nativeLabel' ||
  'welcomeTitle' ||
  'authTitle' => AppIcons.edit01,
  'button' || 'welcomeCta' => AppIcons.sent,
  'splashSettings' => AppIcons.smartPhone01,
  _ => AppIcons.dashboardSquare01,
};

String studioLayerText(EditableComponent node, PreviewLanguage language) {
  final first = language == PreviewLanguage.arabic ? 'ar' : 'en';
  for (final base in [
    'title',
    'text',
    'label',
    'question',
    'hint',
    'placeholder',
    'subtitle',
  ]) {
    for (final key in ['${base}_$first', base, '${base}_ar', '${base}_en']) {
      final value = node.properties[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
  }
  return '';
}

typedef _Choice = ({
  String id,
  String title,
  String group,
  IconData icon,
  String search,
});

Future<String?> pickStudioScreen(BuildContext context, String current) {
  const groups = ['store', 'start', 'payment', 'account'];
  return showDialog<String>(
    context: context,
    builder: (_) => _Picker(
      title: S.studioScreen,
      hint: S.studioFindScreen,
      selected: current,
      choices: [
        for (final (i, category) in editorPageCategories.indexed)
          for (final id in category.$3)
            if (EditorPages.findById(id) case final page?)
              (
                id: id,
                title: studioPageTitle(id),
                group: S.studioName(groups[i], category.$1),
                icon: const [
                  AppIcons.store01,
                  AppIcons.smartPhone01,
                  AppIcons.shoppingCart01,
                  AppIcons.settings01,
                ][i],
                search: '${page.label} $id',
              ),
      ],
    ),
  );
}

Future<String?> pickStudioElement(
  BuildContext context,
  String pageId,
  List<EditableComponent> nodes, {
  EditableComponent? parent,
}) {
  final available = ComponentRegistry.getForPage(pageId).where(
    (entry) =>
        DesignDocumentCodec.canNest(
          childType: entry.componentType,
          parentType: parent?.componentType,
        ) &&
        !((entry.category == 'screen' &&
                    entry.componentType != 'onboardingSlide' ||
                pageId == 'categories' &&
                    entry.componentType == 'categoryList') &&
            nodes.any((node) => node.componentType == entry.componentType)),
  );
  final groups = {
    'content': S.visualEditorCategoryContent,
    'layout': S.visualEditorCategoryLayout,
    'restaurant': S.visualEditorCategoryRestaurant,
    'screen': S.visualEditorCategoryScreen,
    'navigation': S.visualEditorCategoryNavigation,
  };
  return showDialog<String>(
    context: context,
    builder: (_) => _Picker(
      title: parent == null ? S.studioAdd : S.studioAddInside,
      hint: S.visualEditorSearchComponents,
      choices: [
        for (final category in {
          ...groups.keys,
          ...available.map((e) => e.category),
        })
          for (final entry in available.where((e) => e.category == category))
            (
              id: entry.componentType,
              title: studioTypeTitle(entry.componentType),
              group: groups[category] ?? S.visualEditorOtherElements,
              icon: studioIcon(entry.componentType),
              search: '${entry.componentType} ${entry.displayName}',
            ),
      ],
    ),
  );
}

class _Picker extends StatefulWidget {
  const _Picker({
    required this.title,
    required this.hint,
    required this.choices,
    this.selected,
  });
  final String title;
  final String hint;
  final String? selected;
  final List<_Choice> choices;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final results = widget.choices
        .where(
          (c) => '${c.title} ${c.search} ${c.group}'.toLowerCase().contains(
            _query,
          ),
        )
        .toList();
    final accent = VisualEditorTokens.accent(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.lg),
      child: SizedBox(
        width: AppDimensions.dialogPickerWidth,
        height: AppDimensions.editorPickerHeight,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppFonts.semiBold18(context),
                    ),
                  ),
                  IconButton(
                    tooltip: S.close,
                    icon: const Icon(AppIcons.cancel01, size: AppSizes.px18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                autofocus: true,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  prefixIcon: const Icon(
                    AppIcons.search01,
                    size: AppSizes.px18,
                  ),
                ),
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                onSubmitted: (_) {
                  if (results.isNotEmpty) {
                    Navigator.of(context).pop(results.first.id);
                  }
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: results.isEmpty
                    ? Center(child: Text(S.visualEditorNoComponentsFound))
                    : ListView.builder(
                        itemCount: results.length,
                        itemBuilder: (context, i) {
                          final c = results[i];
                          final selected = c.id == widget.selected;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (i == 0 || c.group != results[i - 1].group)
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Text(
                                    c.group,
                                    style: AppFonts.semiBold12(context)
                                        .copyWith(
                                          color: VisualEditorTokens.textMuted(
                                            context,
                                          ),
                                        ),
                                  ),
                                ),
                              ListTile(
                                key: ValueKey('studio-choice-${c.id}'),
                                selected: selected,
                                selectedColor: accent,
                                selectedTileColor:
                                    VisualEditorTokens.accentSurface(context),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                                leading: Icon(c.icon, size: AppSizes.px18),
                                title: Text(
                                  c.title,
                                  style: AppFonts.medium14(context),
                                ),
                                trailing: selected
                                    ? Icon(
                                        AppIcons.tick01,
                                        color: accent,
                                        size: AppSizes.px18,
                                      )
                                    : null,
                                onTap: () => Navigator.of(context).pop(c.id),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
