import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/constants/app_images.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_theme_tokens.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';
import 'package:admin_app/shared/widgets/admin_network_thumb.dart';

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

/// أنواع العناصر القابلة للإضافة السريعة من شريط الإضافة
const _quickAddTypes = [
  ('text', 'نص', Icons.text_fields),
  ('heading', 'عنوان', Icons.title),
  ('button', 'زر', Icons.smart_button_outlined),
  ('image', 'صورة', Icons.image_outlined),
  ('spacer', 'مسافة', Icons.space_bar),
  ('divider', 'فاصل', Icons.horizontal_rule),
];

/// استخراج نص معاينة من خصائص المكوّن حسب نوعه
String? _imagePreviewUrl(EditableComponent component) {
  final properties = component.properties;
  final directUrl = properties['imageUrl'] ?? properties['image_url'];
  if (directUrl is String && directUrl.trim().isNotEmpty) {
    return directUrl.trim();
  }

  return null;
}

String _previewText(EditableComponent c) {
  final p = c.properties;
  switch (c.componentType) {
    case 'text':
      final ar = p['text_ar'];
      if (ar is String && ar.isNotEmpty) return ar;
      final en = p['text_en'];
      if (en is String && en.isNotEmpty) return en;
      final legacy = p['text'];
      if (legacy is String && legacy.isNotEmpty) return legacy;
      return 'نص فارغ';

    case 'heading':
      final ar = p['title_ar'];
      if (ar is String && ar.isNotEmpty) return ar;
      final en = p['title_en'];
      if (en is String && en.isNotEmpty) return en;
      final legacy = p['title'];
      if (legacy is String && legacy.isNotEmpty) return legacy;
      return 'عنوان فارغ';

    case 'button':
      final ar = p['label_ar'];
      if (ar is String && ar.isNotEmpty) return ar;
      final en = p['label_en'];
      if (en is String && en.isNotEmpty) return en;
      return 'زر';

    case 'image':
      final url = p['imageUrl'] ?? p['url'];
      if (url is String && url.isNotEmpty) {
        final uri = Uri.tryParse(url);
        if (uri != null) {
          return uri.pathSegments.isNotEmpty ? uri.pathSegments.last : url;
        }
        return url;
      }
      return 'صورة';

    case 'spacer':
      final size = p['size'] ?? p['height'];
      if (size != null) return 'ارتفاع: ${size}px';
      return 'مسافة';

    case 'divider':
      return 'خط فاصل';

    case 'header':
      final title = p['title_ar'] ?? p['title'];
      if (title is String && title.isNotEmpty) return title;
      return 'شريط التطبيق';

    case 'searchBar':
      final hint = p['hint_ar'] ?? p['hint'];
      if (hint is String && hint.isNotEmpty) return hint;
      return 'شريط البحث';

    case 'bannerCarousel':
      return 'بانر متحرك';

    case 'categoryList':
      final title = p['title_ar'] ?? p['title'];
      if (title is String && title.isNotEmpty) return title;
      return 'قائمة الفئات';

    case 'productStrip':
      final src = p['dataSource'];
      if (src == 'featured') return 'المنتجات المميزة';
      if (src == 'recommendations') return 'المنتجات المقترحة';
      if (src is String && src.isNotEmpty) return src;
      return 'شريط المنتجات';

    case 'productGrid':
      return 'شبكة المنتجات';

    case 'promoBanner':
      final title = p['title_ar'] ?? p['title'];
      if (title is String && title.isNotEmpty) return title;
      return 'بانر عرض';

    case 'bundleList':
      return 'قائمة الحزم';

    case 'nativeLabel':
      return (p['text_ar'] ?? p['text_en'] ?? '').toString();

    case 'splashSettings':
      final value = p['durationMs'];
      final duration = value is num
          ? value.round()
          : int.tryParse(value.toString()) ?? 1000;
      return S.visualEditorSplashTransitionDuration(duration);

    case 'welcomeHero':
      return 'صورة الترحيب';

    case 'welcomeTitle':
      final ar = p['text_ar'] ?? p['text'];
      if (ar is String && ar.isNotEmpty) return ar;
      return 'عنوان الترحيب';

    case 'welcomeBody':
      final ar = p['text_ar'] ?? p['text'];
      if (ar is String && ar.isNotEmpty) return ar;
      return 'نص الترحيب';

    case 'welcomeSpacing':
      return 'مسافة الترحيب';

    case 'welcomeCta':
      final label = p['label_ar'] ?? p['label'];
      if (label is String && label.isNotEmpty) return label;
      return 'زر الترحيب';

    case 'onboardingSlide':
      final title = p['title_ar'] ?? p['title'];
      if (title is String && title.isNotEmpty) return title;
      return 'شريحة تعريفية';

    case 'onboardingTransition':
      return 'انتقال Onboarding';

    case 'authTitle':
      final ar = p['text_ar'] ?? p['text'];
      if (ar is String && ar.isNotEmpty) return ar;
      return 'عنوان الدخول';

    case 'authSubtitle':
      final ar = p['text_ar'] ?? p['text'];
      if (ar is String && ar.isNotEmpty) return ar;
      return 'وصف الدخول';

    case 'authSocial':
      return 'أزرار الدخول الاجتماعي';

    case 'authSwitchPrompt':
      return 'رابط التبديل (تسجيل/دخول)';

    default:
      return c.componentType;
  }
}

/// لون أيقونة حسب نوع المكوّن
Color _colorForType(String type, {bool selected = false, required bool dark}) {
  if (selected) return VisualEditorTokens.primaryOliveGreen;
  return VisualEditorTokens.widgetTypeColor(type, isDark: dark);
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
    this.onAddComponent,
    this.onSplashGroup,
    this.splashGroup,
    this.isEmbedded = false,
  });

  final String? splashGroup;
  final void Function(String id, String group)? onSplashGroup;
  final String pageId;
  final List<EditableComponent> components;
  final String? selectedComponentId;
  final void Function(String componentId) onSelect;
  final void Function(String componentId, int newIndex) onReorder;
  final void Function(String componentId) onDelete;
  final void Function(String componentId) onDuplicate;
  final void Function(String componentId) onToggleVisibility;
  final void Function(String componentType)? onAddComponent;
  final bool isEmbedded;

  @override
  State<ComponentTreePanel> createState() => _ComponentTreePanelState();
}

class _ComponentTreePanelState extends State<ComponentTreePanel> {
  String _searchQuery = '';
  bool _showQuickAdd = false;

  List<EditableComponent> get _filtered {
    if (_searchQuery.trim().isEmpty) return widget.components;
    final q = _searchQuery.trim().toLowerCase();
    return widget.components.where((c) {
      final entry = ComponentRegistry.get(c.componentType);
      final name = (entry?.displayName ?? c.componentType).toLowerCase();
      final preview = _previewText(c).toLowerCase();
      final id = c.componentId.toLowerCase();
      return name.contains(q) || preview.contains(q) || id.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final panelContent = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ترويسة اللوحة مع زر الإضافة وعدّاد العناصر
        _PanelHeader(
          icon: AppIcons.layers01,
          title: S.visualEditorLayers,
          count: _searchQuery.isEmpty
              ? widget.components.length
              : _filtered.length,
          onAddTap: widget.pageId == 'splash'
              ? null
              : () => setState(() => _showQuickAdd = !_showQuickAdd),
          isAddActive: _showQuickAdd,
        ),
        Divider(height: 1, color: VisualEditorTokens.border(context)),

        // شريط البحث
        _SearchBar(
          query: _searchQuery,
          onChanged: (v) => setState(() => _searchQuery = v),
          dark: dark,
        ),

        // شريط الإضافة السريعة
        if (_showQuickAdd) ...[
          Divider(height: 1, color: VisualEditorTokens.border(context)),
          _QuickAddBar(
            pageId: widget.pageId,
            onAdd: (type) {
              widget.onAddComponent?.call(type);
              setState(() => _showQuickAdd = false);
            },
            dark: dark,
          ),
        ],

        Divider(height: 1, color: VisualEditorTokens.border(context)),

        // عداد العناصر
        _CountBar(
          total: widget.components.length,
          filtered: _filtered.length,
          isFiltering: _searchQuery.isNotEmpty,
          dark: dark,
        ),

        if (widget.onSplashGroup != null && widget.pageId == 'splash')
          for (final node in _filtered.where(
            (c) => c.componentType == 'splashSettings',
          ))
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final group in [
                      S.visualEditorSplashImageSettings,
                      S.visualEditorSplashText,
                      S.visualEditorSplashBackground,
                      S.visualEditorSplashLayout,
                      S.visualEditorSplashNavigationSettings,
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 5),
                        child: InkWell(
                          onTap: () =>
                              widget.onSplashGroup!(node.componentId, group),
                          borderRadius: BorderRadius.circular(
                            VisualEditorTokens.radiusPill,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: widget.splashGroup == group
                                  ? VisualEditorTokens.primaryOliveGreen
                                        .withValues(alpha: 0.18)
                                  : VisualEditorTokens.surfaceSecondary(
                                      context,
                                    ),
                              borderRadius: BorderRadius.circular(
                                VisualEditorTokens.radiusPill,
                              ),
                              border: Border.all(
                                color: widget.splashGroup == group
                                    ? VisualEditorTokens.primaryOliveGreen
                                    : VisualEditorTokens.border(context),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              group,
                              style: TextStyle(
                                fontSize: AppFontSizes.size10_5,
                                fontWeight: widget.splashGroup == group
                                    ? AppFontWeights.bold
                                    : AppFontWeights.regular,
                                color: widget.splashGroup == group
                                    ? VisualEditorTokens.primaryOliveGreen
                                    : VisualEditorTokens.text(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        // قائمة العناصر: كل الصفحات بما فيها الترحيب شجرة هرمية
        // بترتيب المستند الحقيقي، مع الإضافة والحذف والنسخ في كل صف.
        Expanded(
          child: _filtered.isEmpty
              ? (_searchQuery.isEmpty
                    ? AdminEmptyState(
                        icon: AppIcons.layers01,
                        message: S.visualEditorNoComponents,
                      )
                    : _EmptySearch(query: _searchQuery, dark: dark))
              : _ComponentList(
                  components: _searchQuery.trim().isEmpty
                      ? _documentOrderedComponents()
                      : _filtered,
                  allComponents: widget.components,
                  selectedComponentId: widget.selectedComponentId,
                  onSelect: widget.onSelect,
                  onReorder: widget.onReorder,
                  onDelete: widget.onDelete,
                  onDuplicate: widget.onDuplicate,
                  onToggleVisibility: widget.onToggleVisibility,
                  allowReorder: _searchQuery.trim().isEmpty,
                  dark: dark,
                ),
        ),

        // إضافة دائمة أسفل اللوحة: كل صفحة زرّها تحت يده، العنصر
        // الجديد يُلحق بنهاية الصفحة ويُفتح محرّره فورًا.
        if (widget.pageId != 'splash' && widget.onAddComponent != null) ...[
          Divider(height: 1, color: VisualEditorTokens.border(context)),
          _BottomAddBar(onAdd: widget.onAddComponent!, dark: dark),
        ],
      ],
    );

    if (widget.isEmbedded) {
      return ColoredBox(
        color: VisualEditorTokens.surface(context),
        child: panelContent,
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: VisualEditorTokens.surface(context),
        borderRadius: BorderRadius.circular(VisualEditorTokens.radiusPanel),
        border: Border.all(color: VisualEditorTokens.border(context)),
        boxShadow: VisualEditorTokens.panelShadow(context),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VisualEditorTokens.radiusPanel),
        child: panelContent,
      ),
    );
  }

  /// ترتيب المستند الحقيقي بأسلوب فيجما: كل جذر بالترتيب وتحته
  /// أبناؤه مباشرة — الصورة طبقة وتحتها النص، والمسافات تظهر في
  /// موضعها الفعلي، بلا تجميع حسب النوع.
  List<EditableComponent> _documentOrderedComponents() {
    final all = widget.components;
    final byId = {for (final c in all) c.componentId: c};
    final roots =
        all
            .where((c) => c.parentId == null || !byId.containsKey(c.parentId))
            .toList()
          ..sort((a, b) => a.index.compareTo(b.index));
    final childrenOf = <String, List<EditableComponent>>{};
    for (final c in all) {
      final parent = c.parentId;
      if (parent == null || !byId.containsKey(parent)) continue;
      (childrenOf[parent] ??= []).add(c);
    }
    for (final list in childrenOf.values) {
      list.sort((a, b) => a.index.compareTo(b.index));
    }
    final ordered = <EditableComponent>[];
    void walk(EditableComponent node) {
      ordered.add(node);
      for (final child
          in childrenOf[node.componentId] ?? const <EditableComponent>[]) {
        walk(child);
      }
    }

    for (final root in roots) {
      walk(root);
    }
    final seen = ordered.map((c) => c.componentId).toSet();
    ordered.addAll(all.where((c) => !seen.contains(c.componentId)));
    return ordered;
  }
}

// --------------------------- ترويسة مجموعة ---------------------------

// --------------------------- شريط البحث ---------------------------

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.query,
    required this.onChanged,
    required this.dark,
  });

  final String query;
  final ValueChanged<String> onChanged;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: TextField(
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: 'ابحث في العناصر…',
          hintStyle: TextStyle(
            fontSize: AppFontSizes.size11_5,
            color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: AppSizes.px16,
            color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
          ),
          suffixIcon: query.isNotEmpty
              ? GestureDetector(
                  onTap: () => onChanged(''),
                  child: Icon(
                    Icons.close_rounded,
                    size: AppSizes.px14,
                    color: dark
                        ? AppColor.darkTextSecondary
                        : AppColor.adminMuted,
                  ),
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(VisualEditorTokens.radiusMd),
            borderSide: BorderSide(
              color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(VisualEditorTokens.radiusMd),
            borderSide: BorderSide(
              color: dark ? AppColor.darkBorder : AppColor.adminCardBorder,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(VisualEditorTokens.radiusMd),
            borderSide: const BorderSide(
              color: VisualEditorTokens.primaryOliveGreen,
              width: 1.2,
            ),
          ),
          filled: true,
          fillColor: dark
              ? AppColor.darkSurfaceContainer
              : VisualEditorTokens.bgWarmOffWhite,
        ),
        style: TextStyle(
          fontSize: AppFontSizes.size12,
          color: dark ? AppColor.darkText : AppColor.adminBody,
        ),
      ),
    );
  }
}

// --------------------------- عداد العناصر ---------------------------

class _CountBar extends StatelessWidget {
  const _CountBar({
    required this.total,
    required this.filtered,
    required this.isFiltering,
    required this.dark,
  });

  final int total;
  final int filtered;
  final bool isFiltering;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final label = isFiltering ? '$filtered من $total عنصر' : '$total عنصر';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xxs,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppFontSizes.size10,
          fontWeight: AppFontWeights.medium,
          color: muted,
        ),
      ),
    );
  }
}

// --------------------------- شريط الإضافة السريعة ---------------------------

class _QuickAddBar extends StatelessWidget {
  const _QuickAddBar({
    required this.pageId,
    required this.onAdd,
    required this.dark,
  });

  final String pageId;
  final void Function(String) onAdd;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: dark
          ? AppColor.darkSurfaceContainer
          : VisualEditorTokens.surfaceSoftCreamSecondary,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              'إضافة عنصر جديد',
              style: TextStyle(
                fontSize: AppFontSizes.size10_5,
                fontWeight: AppFontWeights.semiBold,
                color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
              ),
            ),
          ),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final (type, label, icon) in _quickAddTypes)
                _QuickAddChip(
                  label: label,
                  icon: icon,
                  onTap: () => onAdd(type),
                  dark: dark,
                  color: _colorForType(type, dark: dark),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomAddBar extends StatelessWidget {
  const _BottomAddBar({required this.onAdd, required this.dark});

  /// ينادي بإضافة عنصر جديد في نهاية الصفحة الحالية.
  final void Function(String) onAdd;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: dark
          ? AppColor.darkSurfaceContainer
          : VisualEditorTokens.surfaceSoftCreamSecondary,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Row(
              children: [
                Icon(
                  Icons.add_circle_outline_rounded,
                  size: AppSizes.px13,
                  color: dark
                      ? AppColor.darkTextSecondary
                      : AppColor.adminMuted,
                ),
                const SizedBox(width: AppSizes.px4),
                Expanded(
                  child: Text(
                    'إضافة عنصر إلى نهاية الصفحة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSizes.size10_5,
                      fontWeight: AppFontWeights.semiBold,
                      color: dark
                          ? AppColor.darkTextSecondary
                          : AppColor.adminMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (type, label, icon) in _quickAddTypes)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: _QuickAddChip(
                      label: label,
                      icon: icon,
                      onTap: () => onAdd(type),
                      dark: dark,
                      color: _colorForType(type, dark: dark),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAddChip extends StatelessWidget {
  const _QuickAddChip({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.dark,
    required this.color,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool dark;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSizes.px12, color: color),
            const SizedBox(width: AppSizes.px4),
            Text(
              label,
              style: TextStyle(
                fontSize: AppFontSizes.size11,
                fontWeight: AppFontWeights.medium,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------- حالة البحث الفارغ ---------------------------

class _EmptySearch extends StatelessWidget {
  const _EmptySearch({required this.query, required this.dark});

  final String query;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: AppSizes.px32,
            color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'لا نتائج لـ "$query"',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppFontSizes.size12,
              color: dark ? AppColor.darkTextSecondary : AppColor.adminMuted,
            ),
          ),
        ],
      ),
    );
  }
}

// --------------------------- قائمة العناصر ---------------------------

class _ComponentList extends StatelessWidget {
  const _ComponentList({
    required this.components,
    required this.allComponents,
    required this.selectedComponentId,
    required this.onSelect,
    required this.onReorder,
    required this.onDelete,
    required this.onDuplicate,
    required this.onToggleVisibility,
    required this.allowReorder,
    required this.dark,
  });

  final List<EditableComponent> components;
  final List<EditableComponent> allComponents;
  final String? selectedComponentId;
  final void Function(String) onSelect;
  final void Function(String, int) onReorder;
  final void Function(String) onDelete;
  final void Function(String) onDuplicate;
  final void Function(String) onToggleVisibility;
  final bool allowReorder;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      buildDefaultDragHandles: false,
      itemCount: components.length,
      onReorderItem: (oldIndex, newIndex) {
        if (!allowReorder) return;
        final component = components[oldIndex];
        final siblingIndex = siblingIndexForFlatReorder(
          components: allComponents,
          oldIndex: allComponents.indexWhere(
            (c) => c.componentId == component.componentId,
          ),
          newIndex: newIndex,
        );
        onReorder(component.componentId, siblingIndex);
      },
      itemBuilder: (context, index) {
        final component = components[index];
        return _ComponentRow(
          key: ValueKey(component.componentId),
          component: component,
          index: index,
          isSelected: component.componentId == selectedComponentId,
          onTap: () => onSelect(component.componentId),
          onDelete: component.canDelete
              ? () => onDelete(component.componentId)
              : null,
          onDuplicate: component.canDuplicate
              ? () => onDuplicate(component.componentId)
              : null,
          onToggleVisibility: () => onToggleVisibility(component.componentId),
          allowReorder: allowReorder,
          dark: dark,
        );
      },
    );
  }
}

// --------------------------- صف مكوّن ---------------------------

class _ComponentRow extends StatelessWidget {
  const _ComponentRow({
    super.key,
    required this.component,
    required this.index,
    required this.isSelected,
    required this.onTap,
    this.onDelete,
    this.onDuplicate,
    required this.onToggleVisibility,
    required this.allowReorder,
    required this.dark,
  });

  final EditableComponent component;
  final int index;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;
  final VoidCallback onToggleVisibility;
  final bool allowReorder;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final isSplash = component.componentType == 'splashSettings';
    final isVisible = isSplash
        ? component.properties['imageVisible'] as bool? ?? true
        : component.properties['visible'] as bool? ?? true;
    final entry = ComponentRegistry.get(component.componentType);
    final isChild = component.parentId != null;
    final typeColor = VisualEditorTokens.widgetTypeColor(
      component.componentType,
      isDark: dark,
    );

    final selectedBg = dark
        ? VisualEditorTokens.primaryOliveGreen.withValues(alpha: 0.22)
        : VisualEditorTokens.accentSurface(context);
    final rowBg = isSelected ? selectedBg : Colors.transparent;

    final muted = dark
        ? VisualEditorTokens.textMuted(context)
        : AppColor.adminMuted;
    final bodyColor = dark
        ? VisualEditorTokens.text(context)
        : AppColor.adminBody;

    final previewStr = _previewText(component);
    final imagePreviewUrl = _imagePreviewUrl(component);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xxs,
      ),
      child: Material(
        color: rowBg,
        borderRadius: BorderRadius.circular(VisualEditorTokens.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(VisualEditorTokens.radiusSm),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(VisualEditorTokens.radiusSm),
              border: isSelected
                  ? Border.all(
                      color: VisualEditorTokens.primaryOliveGreen.withValues(
                        alpha: 0.55,
                      ),
                      width: 1,
                    )
                  : Border.all(color: Colors.transparent, width: 1),
            ),
            child: Opacity(
              opacity: isVisible ? 1.0 : 0.45,
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  start: isChild
                      ? AppSpacing.md + AppSpacing.sm
                      : AppSpacing.xs,
                  end: AppSpacing.xs,
                  top: 5,
                  bottom: 5,
                ),
                child: Row(
                  children: [
                    // مؤشر التحديد الرأسي
                    if (isSelected)
                      Container(
                        width: AppSizes.px3_5,
                        height: AppSizes.px22,
                        margin: const EdgeInsetsDirectional.only(end: 5),
                        decoration: BoxDecoration(
                          color: VisualEditorTokens.primaryOliveGreen,
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                      ),

                    // ► مؤشر التداخل (أبناء)
                    if (isChild)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 5),
                        child: Icon(
                          Icons.subdirectory_arrow_right_rounded,
                          size: AppSizes.px13,
                          color: muted,
                        ),
                      ),

                    // ► أيقونة نوع المكوّن بأسلوب FlutterFlow
                    if (imagePreviewUrl != null)
                      AdminNetworkThumb(
                        imageUrl: imagePreviewUrl,
                        width: 28,
                        height: 28,
                        fit: BoxFit.cover,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        icon: _iconForType(component.componentType),
                      )
                    else if (isSplash && isVisible)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Image.asset(
                          AppImages.logo,
                          width: 28,
                          height: 28,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Container(
                        width: AppSizes.px28,
                        height: AppSizes.px28,
                        decoration: BoxDecoration(
                          color: typeColor.withValues(
                            alpha: dark ? 0.18 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(
                            color: typeColor.withValues(
                              alpha: dark ? 0.4 : 0.25,
                            ),
                            width: 0.8,
                          ),
                        ),
                        child: Icon(
                          _iconForType(component.componentType),
                          size: AppSizes.px14,
                          color: typeColor,
                        ),
                      ),
                    const SizedBox(width: AppSizes.px8),

                    // ► الاسم والمعاينة
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  isSplash
                                      ? S.visualEditorSplashImage
                                      : entry?.displayName ??
                                            component.componentType,
                                  style: TextStyle(
                                    fontSize: AppFontSizes.size11_5,
                                    fontWeight: isSelected
                                        ? AppFontWeights.bold
                                        : AppFontWeights.semiBold,
                                    color: isSelected
                                        ? (dark
                                              ? AppColor.whiteColor
                                              : VisualEditorTokens
                                                    .primaryOliveGreen)
                                        : bodyColor,
                                    height: 1.25,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: AppSizes.px4),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.xs,
                                    vertical: AppSpacing.xxs,
                                  ),
                                  decoration: BoxDecoration(
                                    color: VisualEditorTokens.surfaceSecondary(
                                      context,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                    border: Border.all(
                                      color: VisualEditorTokens.border(context),
                                      width: 0.6,
                                    ),
                                  ),
                                  child: Text(
                                    component.componentType,
                                    style: TextStyle(
                                      fontSize: AppFontSizes.size8_5,
                                      fontFamily: 'monospace',
                                      color: muted,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSizes.px1_5),
                          Text(
                            previewStr,
                            style: TextStyle(
                              fontSize: AppFontSizes.size9_5,
                              color: muted,
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // ► أزرار الإجراءات (تظهر عند التحويم أو التحديد)
                    if (component.allowedOperations.contains('hide'))
                      _ActionButton(
                        icon: isVisible ? AppIcons.eyeIcon : AppIcons.eyeOff,
                        tooltip: isVisible
                            ? S.visualEditorHide
                            : S.visualEditorShow,
                        color: isVisible
                            ? muted
                            : VisualEditorTokens.primaryOliveGreen,
                        onTap: onToggleVisibility,
                      ),
                    if (onDuplicate != null)
                      _ActionButton(
                        icon: AppIcons.copy01,
                        tooltip: S.visualEditorDuplicate,
                        color: muted,
                        onTap: onDuplicate!,
                      ),
                    if (onDelete != null)
                      Semantics(
                        container: true,
                        child: PopupMenuButton<String>(
                          tooltip: S.visualEditorMoreActions,
                          padding: EdgeInsets.zero,
                          iconSize: 16,
                          onSelected: (action) {
                            if (action == 'delete') onDelete!();
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem<String>(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    AppIcons.delete01,
                                    size: AppSizes.px16,
                                    color: AppColor.errorColor,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Text(
                                    S.visualEditorDelete,
                                    style: TextStyle(
                                      color: AppColor.errorColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    // ► مقبض السحب — في نهاية الصف كما في فيجما
                    if (component.canReorder && allowReorder)
                      ReorderableDragStartListener(
                        index: index,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 4),
                          child: Icon(
                            Icons.drag_indicator,
                            size: AppSizes.px15,
                            color: muted,
                          ),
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

  IconData _iconForType(String type) {
    return switch (type) {
      'header' => AppIcons.home01,
      'bannerCarousel' || 'promoBanner' => AppIcons.promotion,
      'categoryList' => AppIcons.folder01,
      'productStrip' || 'productGrid' => AppIcons.shoppingBag01,
      'bundleList' => AppIcons.cube,
      'searchBar' => AppIcons.search01,
      'text' => Icons.text_fields,
      'heading' => Icons.title,
      'button' => Icons.smart_button_outlined,
      'image' => AppIcons.image01,
      'divider' => Icons.horizontal_rule,
      'spacer' => Icons.space_bar,
      'column' => Icons.view_column,
      'row' => Icons.table_rows_outlined,
      'splashSettings' => Icons.tv_rounded,
      'welcomeHero' => Icons.photo_size_select_actual_outlined,
      'welcomeTitle' => Icons.title,
      'welcomeBody' => Icons.text_fields,
      'welcomeSpacing' => Icons.space_bar,
      'welcomeCta' => Icons.smart_button_outlined,
      'onboardingSlide' => Icons.slideshow_rounded,
      'onboardingTransition' => Icons.animation_rounded,
      'authTitle' => Icons.title,
      'authSubtitle' => Icons.text_fields,
      'authSocial' => Icons.login_rounded,
      'authSwitchPrompt' => Icons.swap_horiz_rounded,
      _ => AppIcons.layers01,
    };
  }
}

// --------------------------- زر إجراء ---------------------------

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Icon(icon, size: AppSizes.px14, color: color),
          ),
        ),
      ),
    );
  }
}

// --------------------------- ترويسة اللوحة ---------------------------

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({
    required this.icon,
    required this.title,
    this.count,
    this.onAddTap,
    this.isAddActive = false,
  });

  final IconData icon;
  final String title;
  final int? count;
  final VoidCallback? onAddTap;
  final bool isAddActive;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final heading = dark ? AppColor.darkText : AppColor.adminHeading;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        10,
        AppSpacing.sm,
        10,
      ),
      child: Row(
        children: [
          // شارة الأيقونة المتدرّجة
          Container(
            width: AppSizes.px28,
            height: AppSizes.px28,
            decoration: BoxDecoration(
              color: VisualEditorTokens.accentSurface(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: VisualEditorTokens.accentBorder(context),
              ),
            ),
            child: Icon(
              icon,
              size: AppSizes.px15,
              color: VisualEditorTokens.primaryOliveGreen,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: AppFontSizes.size12_5,
                fontWeight: AppFontWeights.semiBold,
                color: heading,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // عدّاد العناصر
          if (count != null)
            Container(
              margin: const EdgeInsetsDirectional.only(end: 6),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: VisualEditorTokens.surfaceSecondary(context),
                borderRadius: BorderRadius.circular(
                  VisualEditorTokens.radiusPill,
                ),
                border: Border.all(color: VisualEditorTokens.border(context)),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: AppFontSizes.size10_5,
                  fontWeight: AppFontWeights.bold,
                  color: muted,
                ),
              ),
            ),
          // زر الإضافة السريعة
          if (onAddTap != null)
            Semantics(
              container: true,
              child: Tooltip(
                message: 'إضافة عنصر',
                child: InkWell(
                  onTap: onAddTap,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: isAddActive
                          ? VisualEditorTokens.accentSurface(context)
                          : VisualEditorTokens.primaryOliveGreen,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: isAddActive
                          ? Border.all(
                              color: VisualEditorTokens.accentBorder(context),
                            )
                          : null,
                    ),
                    child: Icon(
                      isAddActive ? Icons.close_rounded : Icons.add_rounded,
                      size: AppSizes.px15,
                      color: isAddActive
                          ? VisualEditorTokens.primaryOliveGreen
                          : AppColor.whiteColor,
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
