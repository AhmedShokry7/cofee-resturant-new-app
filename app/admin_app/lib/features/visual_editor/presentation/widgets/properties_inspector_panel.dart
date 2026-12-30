import 'package:admin_app/core/feedback/admin_toastification.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/constants/app_images.dart';
import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/banners/di/banners_dependencies.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/bundles/di/bundles_dependencies.dart';
import 'package:admin_app/features/visual_editor/data/design_image_upload.dart';
import 'package:admin_app/features/visual_editor/data/visual_editor_image_asset_repository.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_color_picker.dart';
import 'package:admin_app/features/visual_editor/presentation/widgets/visual_editor_theme_tokens.dart';
import 'package:admin_app/features/catalog/di/catalog_dependencies.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';
import 'package:admin_app/features/visual_editor/domain/visual_editor_models.dart';
import 'package:admin_app/shared/widgets/admin_empty_state.dart';

import 'inspector_sections.dart';
import 'studio_pickers.dart';

// نفس أبعاد العرض التلقائي في معاينة المحرر وشاشة الافتتاحية عند الزبون.
// تُستخدم لعرض القيمة الفعّالة في الحقل حين تكون الخاصية متروكة على «تلقائي».
const double _splashWidthRatio = 0.66;
const double _splashMinWidth = 160;
const double _splashMaxWidth = 320;
const double _splashAssetWidth = 1024;
const double _splashAssetHeight = 827;

/// لوحة خصائص المكوّن المحدد.
///
/// تعرض الخصائص القابلة للتحرير بحسب نوعها (نص، لون، رقم، اختيار...)
/// وترسل التغييرات فور حدوثها.
class PropertiesInspectorPanel extends StatelessWidget {
  const PropertiesInspectorPanel({
    super.key,
    required this.component,
    required this.onPropertyChanged,
    required this.onResetProperty,
    this.onPickImage,
    this.onBrowseImages,
    this.onPropertiesChanged,
    this.showHeader = true,
    this.splashGroup,
  });

  final EditableComponent component;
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
  final Future<String?> Function()? onPickImage;
  final Future<String?> Function()? onBrowseImages;
  final void Function({
    required String componentId,
    required Map<String, dynamic> values,
  })?
  onPropertiesChanged;
  final bool showHeader;
  final String? splashGroup;

  void _changeMany(Map<String, dynamic> values) {
    if (onPropertiesChanged != null) {
      onPropertiesChanged!(componentId: component.componentId, values: values);
      return;
    }
    for (final entry in values.entries) {
      onPropertyChanged(
        componentId: component.componentId,
        propertyKey: entry.key,
        value: entry.value,
      );
    }
  }

  void _resetMany(Iterable<String> keys) {
    if (onPropertiesChanged != null) {
      _changeMany({for (final key in keys) key: component.defaultValues[key]});
      return;
    }
    for (final key in keys) {
      onResetProperty(componentId: component.componentId, propertyKey: key);
    }
  }

  bool _changed(String key) =>
      component.properties[key] != null &&
      component.properties[key] != component.defaultValues[key];

  String _sectionTitle(
    InspectorSection group,
    List<MapEntry<String, ComponentPropertyDefinition>> entries,
  ) {
    if (entries.length != 2 || !entries.first.key.endsWith('_ar')) {
      return group.title;
    }
    final ar = entries.first.value;
    final base = ar.key.substring(0, ar.key.length - 3);
    if (base == 'hint') return S.inspectorSearchHint;
    final label = ar.label.replaceFirst(RegExp(r' بالعربية?$'), '').trim();
    return S.studioName(base, label);
  }

  bool _inSplashGroup(String key, InspectorSection section) {
    final selected = splashGroup;
    if (selected == null || component.componentType != 'splashSettings') {
      return true;
    }
    if (key == 'backgroundColor') {
      return selected == S.visualEditorSplashBackground;
    }
    if (key == 'textColor' ||
        section == InspectorSection.typography ||
        section == InspectorSection.content) {
      return selected == S.visualEditorSplashText;
    }
    if (section == InspectorSection.media ||
        section == InspectorSection.image) {
      return selected == S.visualEditorSplashImageSettings;
    }
    if (section == InspectorSection.timing) {
      return selected == S.visualEditorSplashNavigationSettings;
    }
    return selected == S.visualEditorSplashLayout;
  }

  @override
  Widget build(BuildContext context) {
    final type = component.componentType;
    final registry = ComponentRegistry.get(type)?.properties ?? const {};
    final grouped =
        <
          InspectorSection,
          List<MapEntry<String, ComponentPropertyDefinition>>
        >{};
    if (type == 'bannerCarousel') grouped[InspectorSection.banners] = [];
    for (final field in registry.entries) {
      final key = field.key;
      if (!component.supportsProperty(key) ||
          field.value.type == PropertyType.json ||
          key.startsWith('bannerDraft_') ||
          (type == 'splashSettings' && key == 'imageVisible')) {
        continue;
      }
      final group = InspectorSection.forProperty(type, field.value);
      if (!_inSplashGroup(key, group)) continue;
      grouped.putIfAbsent(group, () => []).add(field);
    }
    // Keep legacy values editable without exposing a second copy of a
    // translated field, or any of the banner editor's internal keys.
    final extras = component.properties.entries
        .where(
          (item) =>
              !registry.containsKey(item.key) &&
              item.key != 'visible' &&
              !item.key.startsWith('bannerDraft_') &&
              item.value is! Map &&
              item.value is! List &&
              !component.properties.containsKey('${item.key}_ar') &&
              !component.properties.containsKey('${item.key}_en'),
        )
        .toList();
    if (extras.isNotEmpty) grouped[InspectorSection.extra] = [];
    final sections = InspectorSection.values
        .where(grouped.containsKey)
        .toList();
    if (sections.isEmpty) {
      return AdminEmptyState(
        icon: AppIcons.settings01,
        message: S.visualEditorNoEditableProperties,
      );
    }
    final scroll = SingleChildScrollView(
      key: ValueKey('inspector-scroll-${component.componentId}'),
      primary: false,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final section in sections) ...[
            if (section != sections.first)
              const SizedBox(height: AppSpacing.sm),
            InspectorSectionCard(
              key: ValueKey('${component.componentId}-${section.name}'),
              section: section,
              initiallyOpen: section == sections.first,
              title: _sectionTitle(section, grouped[section]!),
              child: switch (section) {
                InspectorSection.banners => _BannerDraftControls(
                  component: component,
                  onChanged: onPropertyChanged,
                  onPropertiesChanged: onPropertiesChanged,
                  pickImage: onPickImage ?? DesignImageUpload.pickAndUpload,
                ),
                InspectorSection.extra => _ExtraPropsGroup(
                  props: extras,
                  componentId: component.componentId,
                  onChanged: onPropertyChanged,
                  dark: Theme.of(context).brightness == Brightness.dark,
                ),
                _ => _fields(grouped[section]!),
              },
            ),
          ],
        ],
      ),
    );
    return ColoredBox(
      color: VisualEditorTokens.surfaceSecondary(context),
      child: showHeader
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Text(
                    studioTypeTitle(type),
                    style: AppFonts.semiBold16(context),
                  ),
                ),
                Flexible(child: scroll),
              ],
            )
          : scroll,
    );
  }

  Widget _fields(List<MapEntry<String, ComponentPropertyDefinition>> entries) {
    final widgets = <Widget>[];
    final values = {for (final e in entries) e.key: e.value};
    final combined = <String>{};
    for (final field in _pairBilingualFields(entries)) {
      final definition = field.definition;
      if (definition == null) {
        final ar = field.arDefinition!;
        final en = field.enDefinition!;
        widgets.add(
          _BilingualPropertyField(
            key: ValueKey('inspector-pair-${ar.key}'),
            showLabel: entries.length != 2,
            canReset: _changed(ar.key) || _changed(en.key),
            arDefinition: ar,
            enDefinition: en,
            arValue: component.properties[ar.key],
            enValue: component.properties[en.key],
            onChanged: (arabic, english, value) =>
                _changeMany({arabic: value, english: value}),
            onSingleChanged: (key, value) => onPropertyChanged(
              componentId: component.componentId,
              propertyKey: key,
              value: value,
            ),
            onReset: (arabic, english) => _resetMany([arabic, english]),
          ),
        );
        continue;
      }
      final key = definition.key;
      if (combined.contains(key)) continue;
      final edges = _EdgeGroup.forKey(key);
      if (edges != null && edges.keys.every(values.containsKey)) {
        combined.addAll(edges.keys);
        widgets.add(
          _EdgeEditor(
            key: ValueKey('inspector-edges-${edges.name}'),
            group: edges,
            definitions: values,
            values: component.properties,
            onApply: _changeMany,
            onReset: edges.keys.any(_changed)
                ? () => _resetMany(edges.keys)
                : null,
          ),
        );
        continue;
      }
      widgets.add(
        _PropertyField(
          key: ValueKey('inspector-field-$key'),
          componentType: component.componentType,
          definition: definition,
          currentValue: component.properties[key],
          onChanged: (value) => onPropertyChanged(
            componentId: component.componentId,
            propertyKey: key,
            value: value,
          ),
          onReset: _changed(key)
              ? () => onResetProperty(
                  componentId: component.componentId,
                  propertyKey: key,
                )
              : null,
          onPickImage: onPickImage,
          onBrowseImages: onBrowseImages,
          splashImageVisible:
              component.properties['imageVisible'] as bool? ?? true,
          onSplashImageVisibilityChanged: (visible) => onPropertyChanged(
            componentId: component.componentId,
            propertyKey: 'imageVisible',
            value: visible,
          ),
          clearLabel:
              const {
                'welcomeHero',
                'onboardingSlide',
                'splashSettings',
              }.contains(component.componentType)
              ? S.visualEditorRestoreOriginalImage
              : S.visualEditorRemoveImage,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, field) in widgets.indexed) ...[
          if (index != 0) const SizedBox(height: AppSpacing.md),
          field,
        ],
      ],
    );
  }
}

class _ExtraPropsGroup extends StatelessWidget {
  const _ExtraPropsGroup({
    required this.props,
    required this.componentId,
    required this.onChanged,
    required this.dark,
  });

  final List<MapEntry<String, dynamic>> props;
  final String componentId;
  final void Function({
    required String componentId,
    required String propertyKey,
    required dynamic value,
  })
  onChanged;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in props)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: TextStyle(
                    fontSize: AppFontSizes.size11,
                    fontWeight: AppFontWeights.medium,
                    color: body,
                  ),
                ),
                const SizedBox(height: 4),
                _ExtraPropField(
                  propKey: entry.key,
                  value: entry.value,
                  componentId: componentId,
                  onChanged: onChanged,
                  dark: dark,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ExtraPropField extends StatefulWidget {
  const _ExtraPropField({
    required this.propKey,
    required this.value,
    required this.componentId,
    required this.onChanged,
    required this.dark,
  });

  final String propKey;
  final dynamic value;
  final String componentId;
  final void Function({
    required String componentId,
    required String propertyKey,
    required dynamic value,
  })
  onChanged;
  final bool dark;

  @override
  State<_ExtraPropField> createState() => _ExtraPropFieldState();
}

class _ExtraPropFieldState extends State<_ExtraPropField> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value?.toString() ?? '');
  }

  @override
  void didUpdateWidget(_ExtraPropField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      final newText = widget.value?.toString() ?? '';
      if (_ctrl.text != newText) {
        _ctrl.text = newText;
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // بولياني
    if (widget.value is bool) {
      return Switch.adaptive(
        value: widget.value as bool,
        onChanged: (v) => widget.onChanged(
          componentId: widget.componentId,
          propertyKey: widget.propKey,
          value: v,
        ),
      );
    }
    // رقمي
    if (widget.value is num) {
      return TextField(
        controller: _ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (v) {
          final n = num.tryParse(v);
          if (n != null) {
            widget.onChanged(
              componentId: widget.componentId,
              propertyKey: widget.propKey,
              value: n,
            );
          }
        },
        decoration: _inputDecoration(widget.dark),
        style: TextStyle(
          fontSize: 12,
          color: widget.dark ? AppColor.darkText : AppColor.adminBody,
        ),
      );
    }
    // نصي
    return TextField(
      controller: _ctrl,
      onChanged: (v) => widget.onChanged(
        componentId: widget.componentId,
        propertyKey: widget.propKey,
        value: v,
      ),
      decoration: _inputDecoration(widget.dark),
      style: TextStyle(
        fontSize: 12,
        color: widget.dark ? AppColor.darkText : AppColor.adminBody,
      ),
    );
  }
}

class _FieldItem {
  const _FieldItem.single(this.definition)
    : arDefinition = null,
      enDefinition = null;

  const _FieldItem.bilingual(this.arDefinition, this.enDefinition)
    : definition = null;

  final ComponentPropertyDefinition? definition;
  final ComponentPropertyDefinition? arDefinition;
  final ComponentPropertyDefinition? enDefinition;
}

/// Treat the two translations as one field without changing their stored keys.
List<_FieldItem> _pairBilingualFields(
  List<MapEntry<String, ComponentPropertyDefinition>> entries,
) {
  final byKey = {for (final e in entries) e.key: e.value};
  final consumed = <String>{};
  final items = <_FieldItem>[];
  for (final e in entries) {
    if (consumed.contains(e.key)) continue;
    final key = e.key;
    if (key.endsWith('_ar')) {
      final enKey = '${key.substring(0, key.length - 3)}_en';
      final en = byKey[enKey];
      if (en != null) {
        consumed.add(enKey);
        items.add(_FieldItem.bilingual(e.value, en));
        continue;
      }
    }
    items.add(_FieldItem.single(e.value));
  }
  return items;
}

class _BannerDraftControls extends StatefulWidget {
  const _BannerDraftControls({
    required this.component,
    required this.onChanged,
    this.onPropertiesChanged,
    required this.pickImage,
  });

  final EditableComponent component;
  final void Function({
    required String componentId,
    required String propertyKey,
    required dynamic value,
  })
  onChanged;
  final void Function({
    required String componentId,
    required Map<String, dynamic> values,
  })?
  onPropertiesChanged;
  final Future<String?> Function() pickImage;

  @override
  State<_BannerDraftControls> createState() => _BannerDraftControlsState();
}

class _BannerDraftControlsState extends State<_BannerDraftControls> {
  late Future<List<VisualEditorImageAsset>> _targets;
  List<AdminBanner> _publishedBanners = const [];
  bool _loadingBanners = true;
  bool _draftStarted = false;
  String? _draftComponentId;
  int? _uploadingIndex;

  bool get _hasDraft =>
      _draftStarted || widget.component.properties['bannerDraftCount'] != null;

  int get _count =>
      (widget.component.properties['bannerDraftCount'] as num?)?.toInt().clamp(
        0,
        10,
      ) ??
      _publishedBanners.length.clamp(0, 10);

  @override
  void initState() {
    super.initState();
    _draftComponentId = widget.component.componentId;
    _targets = _loadTargets();
    _loadPublishedBanners();
  }

  @override
  void didUpdateWidget(covariant _BannerDraftControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.component.componentId != widget.component.componentId ||
        (oldWidget.component.properties['bannerDraftCount'] != null &&
            widget.component.properties['bannerDraftCount'] == null)) {
      _draftStarted = false;
      _draftComponentId = widget.component.componentId;
    }
  }

  Future<void> _loadPublishedBanners() async {
    try {
      final now = DateTime.now().toUtc();
      final banners = await BannersDependencies.repository.loadBanners();
      if (mounted) {
        setState(
          () => _publishedBanners = banners
              .where((banner) {
                final startsAt = banner.startsAt?.toUtc();
                final endsAt = banner.endsAt?.toUtc();
                return banner.isPublished &&
                    (startsAt == null || !now.isBefore(startsAt)) &&
                    (endsAt == null || !now.isAfter(endsAt));
              })
              .toList(growable: false),
        );
      }
    } catch (_) {
      // The editor remains usable when the customer banner list is unavailable.
    } finally {
      if (mounted) setState(() => _loadingBanners = false);
    }
  }

  Future<List<VisualEditorImageAsset>> _loadTargets() async {
    try {
      final snapshot = await CatalogDependencies.catalog.loadCatalog(
        limit: 100,
      );
      final bundles = await BundlesDependencies.repository.loadBundles();
      return [
        for (final category in snapshot.categories)
          VisualEditorImageAsset(
            kind: VisualEditorImageAssetKind.category,
            id: category.id,
            imageUrl: category.imageUrl ?? '',
            label: AppLocale.instance.isArabic
                ? category.nameAr
                : category.nameEn,
          ),
        for (final product in snapshot.products)
          VisualEditorImageAsset(
            kind: VisualEditorImageAssetKind.product,
            id: product.id,
            imageUrl: product.imageUrl ?? '',
            label: AppLocale.instance.isArabic
                ? product.nameAr
                : product.nameEn,
          ),
        for (final bundle in bundles)
          VisualEditorImageAsset(
            kind: VisualEditorImageAssetKind.bundle,
            id: bundle.id,
            imageUrl: bundle.imageUrl ?? '',
            label: AppLocale.instance.isArabic ? bundle.nameAr : bundle.nameEn,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  void _setMany(Map<String, dynamic> values) {
    final batch = widget.onPropertiesChanged;
    if (batch != null) {
      batch(componentId: widget.component.componentId, values: values);
      return;
    }
    for (final entry in values.entries) {
      widget.onChanged(
        componentId: widget.component.componentId,
        propertyKey: entry.key,
        value: entry.value,
      );
    }
  }

  String _key(int index, String field) => 'bannerDraft_${index}_$field';

  String _bannerValue(int index, String field) {
    if (_hasDraft) {
      return widget.component.properties[_key(index, field)]?.toString() ??
          (field == 'targetType' ? 'none' : '');
    }
    if (index >= _publishedBanners.length) {
      return field == 'targetType' ? 'none' : '';
    }
    final banner = _publishedBanners[index];
    return switch (field) {
      'image' => banner.imageUrl,
      'targetType' => banner.targetType,
      'targetId' => banner.targetId ?? '',
      'targetUrl' => banner.targetUrl ?? '',
      _ => '',
    };
  }

  Map<String, dynamic> _draftSeed() {
    final values = <String, dynamic>{};
    final count = _publishedBanners.length.clamp(0, 10);
    for (var index = 0; index < count; index++) {
      final banner = _publishedBanners[index];
      values[_key(index, 'image')] = banner.imageUrl;
      values[_key(index, 'targetType')] = banner.targetType;
      values[_key(index, 'targetId')] = banner.targetId ?? '';
      values[_key(index, 'targetUrl')] = banner.targetUrl ?? '';
    }
    values['bannerDraftCount'] = count;
    return values;
  }

  void _startDraft({Map<String, dynamic> additional = const {}}) {
    if (_draftComponentId != widget.component.componentId) {
      _draftStarted = false;
      _draftComponentId = widget.component.componentId;
    }
    if (_hasDraft) {
      if (additional.isNotEmpty) _setMany(additional);
      return;
    }
    _draftStarted = true;
    _setMany({..._draftSeed(), ...additional});
  }

  void _updateBanner(int index, String field, dynamic value) {
    _startDraft(additional: {_key(index, field): value});
  }

  Future<void> _uploadImage(int index) async {
    setState(() => _uploadingIndex = index);
    try {
      final url = await widget.pickImage();
      if (url != null && mounted) _updateBanner(index, 'image', url);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showAppToast(SnackBar(content: Text(adminErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _uploadingIndex = null);
    }
  }

  void _deleteBanner(int index) {
    final count = _count;
    const fields = ['image', 'targetType', 'targetId', 'targetUrl'];
    final remaining = [
      for (var current = 0; current < count; current++)
        if (current != index)
          {for (final field in fields) field: _bannerValue(current, field)},
    ];
    final updates = <String, dynamic>{};
    for (var current = 0; current < remaining.length; current++) {
      for (final field in fields) {
        updates[_key(current, field)] = remaining[current][field] ?? '';
      }
    }
    for (final field in fields) {
      updates[_key(remaining.length, field)] = field == 'targetType'
          ? 'none'
          : '';
    }
    updates['bannerDraftCount'] = remaining.length;
    _startDraft(additional: updates);
  }

  @override
  Widget build(BuildContext context) {
    final count = _count;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (count > 0)
            Text(
              '$count / 10',
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: AppFonts.medium12(context).copyWith(color: muted),
            ),
          if (_loadingBanners && count == 0)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: Center(
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          for (var index = 0; index < count; index++)
            _BannerDraftItem(
              key: ValueKey(
                'banner-draft-${widget.component.componentId}-$index',
              ),
              index: index,
              imageUrl: _bannerValue(index, 'image'),
              targetType: _bannerValue(index, 'targetType'),
              targetId: _bannerValue(index, 'targetId'),
              targetUrl: _bannerValue(index, 'targetUrl'),
              targets: _targets,
              uploading: _uploadingIndex == index,
              onUpload: () => _uploadImage(index),
              onDelete: () => _deleteBanner(index),
              onTargetTypeChanged: (value) =>
                  _updateBanner(index, 'targetType', value),
              onTargetIdChanged: (value) =>
                  _updateBanner(index, 'targetId', value),
              onTargetUrlChanged: (value) =>
                  _updateBanner(index, 'targetUrl', value),
            ),
          // إضافة بانر: زر عرض كامل بحد ناعم مائل للون الأساسي.
          Material(
            color: VisualEditorTokens.accentSurface(context),
            borderRadius: BorderRadius.circular(VisualEditorTokens.radiusMd),
            child: InkWell(
              onTap: count >= 10 || _loadingBanners
                  ? null
                  : () {
                      final next = count;
                      final values = <String, dynamic>{};
                      for (final field in const [
                        'image',
                        'targetType',
                        'targetId',
                        'targetUrl',
                      ]) {
                        values[_key(next, field)] = field == 'targetType'
                            ? 'none'
                            : '';
                      }
                      values['bannerDraftCount'] = count + 1;
                      _startDraft(additional: values);
                    },
              borderRadius: BorderRadius.circular(VisualEditorTokens.radiusMd),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    VisualEditorTokens.radiusMd,
                  ),
                  border: Border.all(
                    color: VisualEditorTokens.accentBorder(context),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      AppIcons.add01,
                      size: 15,
                      color: count >= 10 ? muted : AppColor.primaryColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      count >= 10
                          ? (AppLocale.instance.isArabic
                                ? 'الحد الأقصى 10 بانرات'
                                : 'Maximum 10 banners')
                          : S.addBanner,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: AppFontWeights.semiBold,
                        color: count >= 10 ? muted : AppColor.primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            AppLocale.instance.isArabic
                ? 'التعديلات تظهر فورًا في المعاينة، ويظهر للزبون بعد النشر.'
                : 'Changes show in the preview immediately; customers see them when published.',
            style: TextStyle(fontSize: AppFontSizes.size10, color: muted),
          ),
        ],
      ),
    );
  }
}

class _BannerDraftItem extends StatelessWidget {
  const _BannerDraftItem({
    super.key,
    required this.index,
    required this.imageUrl,
    required this.targetType,
    required this.targetId,
    required this.targetUrl,
    required this.targets,
    required this.uploading,
    required this.onUpload,
    required this.onDelete,
    required this.onTargetTypeChanged,
    required this.onTargetIdChanged,
    required this.onTargetUrlChanged,
  });

  final int index;
  final String imageUrl;
  final String targetType;
  final String targetId;
  final String targetUrl;
  final Future<List<VisualEditorImageAsset>> targets;
  final bool uploading;
  final VoidCallback onUpload;
  final VoidCallback onDelete;
  final ValueChanged<String> onTargetTypeChanged;
  final ValueChanged<String> onTargetIdChanged;
  final ValueChanged<String> onTargetUrlChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final muted = dark ? AppColor.darkTextSecondary : AppColor.adminMuted;
    final body = dark ? AppColor.darkText : AppColor.adminBody;
    final hasImage = imageUrl.trim().isNotEmpty;
    const needsTargetId = ['category', 'product', 'bundle'];

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: VisualEditorTokens.surface(context),
        borderRadius: BorderRadius.circular(VisualEditorTokens.radiusMd),
        border: Border.all(color: VisualEditorTokens.border(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // الصورة المصغّرة: النقر عليها يرفع صورة جديدة — بلا زر
              // رفع منفصل يشغل مساحة. عند الرفع طبقة تحميل فوقها.
              GestureDetector(
                onTap: uploading ? null : onUpload,
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        VisualEditorTokens.radiusSm,
                      ),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: hasImage
                            ? CachedNetworkImage(
                                imageUrl: imageUrl,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) =>
                                    _uploadPlaceholder(context, dark, muted),
                              )
                            : _uploadPlaceholder(context, dark, muted),
                      ),
                    ),
                    if (uploading)
                      Positioned.fill(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.4),
                          child: const Center(
                            child: SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${S.banners} ${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: AppFontWeights.semiBold,
                              color: body,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: onDelete,
                          borderRadius: BorderRadius.circular(
                            VisualEditorTokens.radiusSm,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              AppIcons.delete01,
                              size: 15,
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hasImage
                          ? (AppLocale.instance.isArabic
                                ? 'انقر الصورة لتبديلها'
                                : 'Tap the image to replace it')
                          : (AppLocale.instance.isArabic
                                ? 'لا صورة بعد — انقر المربع لرفعها'
                                : 'No image yet — tap to upload'),
                      style: TextStyle(fontSize: 10, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // الوجهة: قائمة نوع مضغوطة ثم حقلها الخاص إن وجد.
          DropdownButtonFormField<String>(
            key: ValueKey('banner-target-type-$targetType'),
            initialValue:
                const [
                  'none',
                  'category',
                  'product',
                  'bundle',
                  'url',
                ].contains(targetType)
                ? targetType
                : 'none',
            isDense: true,
            style: TextStyle(fontSize: 12, color: body),
            decoration: _targetDecoration(context, S.targetType),
            items: [
              DropdownMenuItem(value: 'none', child: Text(S.none)),
              DropdownMenuItem(
                value: 'category',
                child: Text(S.targetCategory),
              ),
              DropdownMenuItem(value: 'product', child: Text(S.targetProduct)),
              DropdownMenuItem(value: 'bundle', child: Text(S.bundles)),
              DropdownMenuItem(value: 'url', child: Text(S.url)),
            ],
            onChanged: (value) {
              if (value != null) onTargetTypeChanged(value);
            },
          ),
          if (needsTargetId.contains(targetType)) ...[
            const SizedBox(height: AppSpacing.xs),
            FutureBuilder<List<VisualEditorImageAsset>>(
              future: targets,
              builder: (context, snapshot) {
                final kind = switch (targetType) {
                  'category' => VisualEditorImageAssetKind.category,
                  'product' => VisualEditorImageAssetKind.product,
                  _ => VisualEditorImageAssetKind.bundle,
                };
                final assets =
                    (snapshot.data ?? const <VisualEditorImageAsset>[])
                        .where((asset) => asset.kind == kind)
                        .toList(growable: false);
                final ids = assets.map((asset) => asset.id).toSet();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'banner-target-choice-$targetType-$targetId',
                      ),
                      initialValue: ids.contains(targetId) ? targetId : null,
                      isDense: true,
                      style: TextStyle(fontSize: 12, color: body),
                      decoration: _targetDecoration(
                        context,
                        targetType == 'category'
                            ? S.targetCategory
                            : targetType == 'product'
                            ? S.targetProduct
                            : S.bundles,
                      ),
                      items: [
                        for (final asset in assets)
                          DropdownMenuItem(
                            value: asset.id,
                            child: Text(
                              asset.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) onTargetIdChanged(value);
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    TextFormField(
                      key: ValueKey('banner-target-id-$targetId'),
                      initialValue: targetId,
                      style: const TextStyle(fontSize: 12),
                      decoration: _targetDecoration(
                        context,
                        AppLocale.instance.isArabic
                            ? 'أو أدخل المعرّف يدويًا'
                            : 'Or enter the ID manually',
                      ),
                      onChanged: onTargetIdChanged,
                    ),
                  ],
                );
              },
            ),
          ],
          if (targetType == 'url') ...[
            const SizedBox(height: AppSpacing.xs),
            TextFormField(
              key: ValueKey('banner-target-url-$targetUrl'),
              initialValue: targetUrl,
              style: const TextStyle(fontSize: 12),
              decoration: _targetDecoration(context, S.targetUrl),
              onChanged: onTargetUrlChanged,
            ),
          ],
        ],
      ),
    );
  }

  Widget _uploadPlaceholder(BuildContext context, bool dark, Color muted) =>
      ColoredBox(
        color: VisualEditorTokens.surfaceSecondary(context),
        child: Center(child: Icon(AppIcons.upload01, size: 18, color: muted)),
      );

  InputDecoration _targetDecoration(BuildContext context, String label) =>
      InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontSize: 11,
          color: VisualEditorTokens.textMuted(context),
        ),
        isDense: true,
        filled: true,
        fillColor: VisualEditorTokens.surfaceSecondary(context),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VisualEditorTokens.radiusSm),
          borderSide: BorderSide(color: VisualEditorTokens.border(context)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(VisualEditorTokens.radiusSm),
          borderSide: BorderSide(color: VisualEditorTokens.border(context)),
        ),
      );
}

/// Physical sides match EdgeInsets and BorderRadius in the Customer renderer.
/// Choose display order separately so left stays left in either UI language.
enum _EdgeGroup {
  pad,
  margin,
  radius;

  static _EdgeGroup? forKey(String key) {
    for (final group in values) {
      if (group.keys.contains(key)) return group;
    }
    return null;
  }

  List<String> get keys => switch (this) {
    pad => const ['padTop', 'padBottom', 'padLeft', 'padRight'],
    margin => const ['marginTop', 'marginBottom', 'marginLeft', 'marginRight'],
    radius => const ['radiusTL', 'radiusTR', 'radiusBL', 'radiusBR'],
  };

  String get title => switch (this) {
    pad => S.inspectorPadding,
    margin => S.inspectorMargin,
    radius => S.inspectorRadius,
  };
}

class _EdgeEditor extends StatefulWidget {
  const _EdgeEditor({
    super.key,
    required this.group,
    required this.definitions,
    required this.values,
    required this.onApply,
    required this.onReset,
  });
  final _EdgeGroup group;
  final Map<String, ComponentPropertyDefinition> definitions;
  final Map<String, dynamic> values;
  final ValueChanged<Map<String, dynamic>> onApply;
  final VoidCallback? onReset;
  @override
  State<_EdgeEditor> createState() => _EdgeEditorState();
}

class _EdgeEditorState extends State<_EdgeEditor> {
  bool? _individual;

  bool get _mixed =>
      widget.group.keys.map((key) => widget.values[key]).toSet().length > 1;

  @override
  void didUpdateWidget(_EdgeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A restored design or undo can bring back asymmetric values.
    if (_mixed &&
        widget.group.keys.any((k) => oldWidget.values[k] != widget.values[k])) {
      _individual = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final individual = _individual ?? _mixed;
    final keys = group.keys;
    final corners = group == _EdgeGroup.radius;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final ordered = !rtl
        ? keys
        : corners
        ? [keys[1], keys[0], keys[3], keys[2]]
        : [keys[0], keys[1], keys[3], keys[2]];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldLabel(title: group.title, onReset: widget.onReset),
        const SizedBox(height: AppSpacing.xs),
        if (!individual)
          _NumberInput(
            key: ValueKey('inspector-all-${group.name}'),
            withSteps: true,
            value: _mixed ? null : widget.values[keys.first],
            defaultValue: null,
            hint: _mixed ? S.inspectorMixed : null,
            validation: widget.definitions[keys.first]!.effectiveValidation,
            isInteger: false,
            onChanged: (value) =>
                widget.onApply({for (final key in keys) key: value}),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final split =
                  constraints.maxWidth >= AppSizes.px96 * 2 + AppSpacing.sm &&
                  MediaQuery.textScalerOf(context).scale(14) <= 18;
              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final key in ordered)
                    SizedBox(
                      key: ValueKey('inspector-side-$key'),
                      width: split
                          ? (constraints.maxWidth - AppSpacing.sm) / 2
                          : constraints.maxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            S.inspectorSide(key.substring(group.name.length)),
                            style: AppFonts.medium12(context),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _NumberInput(
                            value: widget.values[key],
                            defaultValue: null,
                            isInteger: false,
                            validation:
                                widget.definitions[key]!.effectiveValidation,
                            onChanged: (value) => widget.onApply({key: value}),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: ValueKey('inspector-split-${group.name}'),
            onPressed: () => setState(() => _individual = !individual),
            icon: Icon(
              individual ? AppIcons.link01 : AppIcons.gridView,
              size: AppSizes.px16,
            ),
            label: Text(
              individual
                  ? S.inspectorSameValue
                  : corners
                  ? S.inspectorPerCorner
                  : S.inspectorPerSide,
              style: AppFonts.medium12(context)
                  .copyWith(color: VisualEditorTokens.accent(context)),
            ),
          ),
        ),
      ],
    );
  }
}

class _ResetButton extends StatelessWidget {
  const _ResetButton(this.reset);
  final VoidCallback reset;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: reset,
    tooltip: S.visualEditorResetProperty,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(
      width: AppSizes.px36,
      height: AppSizes.px36,
    ),
    icon: Icon(
      AppIcons.undo,
      size: AppSizes.px16,
      color: VisualEditorTokens.textMuted(context),
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.title, this.onReset});
  final String title;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: AppSizes.px32),
    child: Row(
      children: [
        Expanded(child: Text(title, style: AppFonts.medium14(context))),
        if (onReset != null) _ResetButton(onReset!),
      ],
    ),
  );
}

class _PropertyField extends StatelessWidget {
  const _PropertyField({
    super.key,
    required this.componentType,
    required this.definition,
    required this.currentValue,
    required this.onChanged,
    required this.onReset,
    this.onPickImage,
    this.onBrowseImages,
    this.splashImageVisible = true,
    this.onSplashImageVisibilityChanged,
    this.clearLabel,
  });

  final String componentType;
  final ComponentPropertyDefinition definition;
  final dynamic currentValue;
  final void Function(dynamic value) onChanged;
  final VoidCallback? onReset;
  final Future<String?> Function()? onPickImage;
  final Future<String?> Function()? onBrowseImages;
  final bool splashImageVisible;
  final ValueChanged<bool>? onSplashImageVisibilityChanged;
  final String? clearLabel;

  @override
  Widget build(BuildContext context) {
    final label = definition.key == 'opacity'
        ? S.inspectorOpacity
        : S.studioName(definition.key, definition.label);
    if (definition.type == PropertyType.imageUrl ||
        definition.key == 'imageUrl') {
      return _buildInput(context);
    }
    if (definition.type == PropertyType.boolean) {
      final value =
          currentValue as bool? ?? definition.defaultValue as bool? ?? false;
      return Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: InkWell(
                onTap: () => onChanged(!value),
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(label, style: AppFonts.medium14(context)),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Switch(value: value, onChanged: onChanged),
                  ],
                ),
              ),
            ),
          ),
          if (onReset != null) _ResetButton(onReset!),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FieldLabel(title: label, onReset: onReset),
        const SizedBox(height: AppSpacing.xs),
        _buildInput(context),
      ],
    );
  }

  /// القيمة المعروضة في حقل رقمي: المخزّنة إن وُجدت، وإلا القيمة التي يستخدمها
  /// الرسم فعليًا. بهذا تظهر أبعاد الافتتاحية التلقائية بدل حقل فارغ، ويبقى
  /// الحفظ صريحًا عند أول تعديل للموظف.
  dynamic _effectiveNumberValue(BuildContext context) {
    if (currentValue != null || componentType != 'splashSettings') {
      return currentValue;
    }
    final size = MediaQuery.maybeSizeOf(context);
    if (size == null) return null;
    final defaultWidth = (size.shortestSide * _splashWidthRatio).clamp(
      _splashMinWidth,
      _splashMaxWidth,
    );
    final width = defaultWidth.clamp(40.0, size.shortestSide);
    final displayWidth = width == width.roundToDouble() ? width.round() : width;
    return switch (definition.key) {
      'imageWidth' => displayWidth,
      'imageHeight' => (width * _splashAssetHeight / _splashAssetWidth).round(),
      _ => null,
    };
  }

  Widget _buildInput(BuildContext context) {
    if (definition.key == 'opacity') {
      return _OpacityInput(
        value: (double.tryParse(currentValue?.toString() ?? '') ?? 1)
            .clamp(0, 1)
            .toDouble(),
        onChanged: onChanged,
      );
    }
    if (definition.key == 'imageUrl' && componentType == 'splashSettings') {
      return _ImageUrlInput(
        fallbackAsset: AppImages.logo,
        value: currentValue?.toString() ?? '',
        imageVisible: splashImageVisible,
        onChanged: (value) {
          onChanged(value);
          if (value.trim().isNotEmpty) {
            onSplashImageVisibilityChanged?.call(true);
          }
        },
        onVisibilityChanged: onSplashImageVisibilityChanged ?? (_) {},
        pickAndUpload: onPickImage ?? DesignImageUpload.pickAndUpload,
        clearLabel: clearLabel ?? S.visualEditorRestoreOriginalImage,
        browseImages: onBrowseImages,
      );
    }
    return switch (definition.type) {
      PropertyType.string || PropertyType.text => _TextInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            '',
        multiline: definition.type == PropertyType.text,
        onChanged: onChanged,
      ),
      PropertyType.number || PropertyType.integer => _NumberInput(
        value: _effectiveNumberValue(context),
        defaultValue: definition.defaultValue,
        isInteger: definition.type == PropertyType.integer,
        validation: definition.effectiveValidation,
        onChanged: onChanged,
      ),
      PropertyType.color => _ColorInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            '',
        pickerKey:
            componentType == 'splashSettings' &&
                definition.key == 'backgroundColor'
            ? const ValueKey('splash-color-picker')
            : ValueKey('color-picker-$componentType-${definition.key}'),
        onChanged: onChanged,
      ),
      PropertyType.enum_ => _EnumInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            '',
        options: definition.options?.map((e) => e.toString()).toList() ?? [],
        onChanged: onChanged,
      ),
      PropertyType.fontSize => _EnumInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            '14',
        options:
            definition.options?.map((e) => e.toString()).toList() ??
            ['10', '12', '14', '16', '18', '20', '24', '28', '32'],
        onChanged: onChanged,
      ),
      PropertyType.fontWeight => _EnumInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            'regular',
        options:
            definition.options?.map((e) => e.toString()).toList() ??
            ['light', 'regular', 'medium', 'semibold', 'bold'],
        onChanged: onChanged,
      ),
      PropertyType.alignment => _EnumInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            'start',
        options:
            definition.options?.map((e) => e.toString()).toList() ??
            ['start', 'center', 'end'],
        onChanged: onChanged,
      ),
      PropertyType.borderRadius => _EnumInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            'none',
        options:
            definition.options?.map((e) => e.toString()).toList() ??
            ['none', 'sm', 'md', 'lg', 'full'],
        onChanged: onChanged,
      ),
      PropertyType.spacing => _EnumInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            'md',
        options:
            definition.options?.map((e) => e.toString()).toList() ??
            ['none', 'xs', 'sm', 'md', 'lg', 'xl'],
        optionLabel: _spacingLabel,
        onChanged: onChanged,
      ),
      PropertyType.imageUrl => _ImageUrlInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            '',
        onChanged: onChanged,
        pickAndUpload: onPickImage ?? DesignImageUpload.pickAndUpload,
        browseImages: onBrowseImages,
        clearLabel: clearLabel ?? S.visualEditorRemoveImage,
        fallbackAsset: componentType == 'welcomeHero'
            ? AppImages.welcomeImage
            : null,
        imageFit: componentType == 'welcomeHero'
            ? BoxFit.cover
            : BoxFit.contain,
      ),
      PropertyType.fontFamily => _TextInput(
        value:
            currentValue?.toString() ??
            definition.defaultValue?.toString() ??
            '',
        multiline: false,
        onChanged: onChanged,
      ),
      _ => _TextInput(
        value: currentValue?.toString() ?? '',
        multiline: false,
        onChanged: onChanged,
      ),
    };
  }
}

/// Two independent translations by default. Linked edits use one undo step.
class _BilingualPropertyField extends StatefulWidget {
  const _BilingualPropertyField({
    super.key,
    required this.showLabel,
    required this.canReset,
    required this.arDefinition,
    required this.enDefinition,
    required this.arValue,
    required this.enValue,
    required this.onChanged,
    required this.onReset,
    required this.onSingleChanged,
  });

  final bool showLabel;
  final bool canReset;
  final ComponentPropertyDefinition arDefinition;
  final ComponentPropertyDefinition enDefinition;
  final dynamic arValue;
  final dynamic enValue;

  /// وضع الدمج: قيمة واحدة تُكتب في اللغتين.
  final void Function(String arKey, String enKey, String value) onChanged;

  /// وضع الفصل: كل حقل يكتب لغته وحده.
  final void Function(String key, String value) onSingleChanged;
  final void Function(String arKey, String enKey) onReset;

  @override
  State<_BilingualPropertyField> createState() =>
      _BilingualPropertyFieldState();
}

class _BilingualPropertyFieldState extends State<_BilingualPropertyField> {
  /// تظهر الترجمتان الحالية معًا حتى لا تُخفى ترجمة عند تحرير النص.
  bool _separate = true;

  String get _arText => widget.arValue?.toString() ?? '';

  String get _enText => widget.enValue?.toString() ?? '';

  /// ما يظهر في الحقل الموحّد: لغة واجهة الأدمن أولًا، ثم الأخرى؛
  /// والفارغ يعني «كما هو» لا نصًا مختلقًا.
  String get _mergedText {
    final preferred = AppLocale.instance.isArabic ? _arText : _enText;
    if (preferred.trim().isNotEmpty) return preferred;
    final other = AppLocale.instance.isArabic ? _enText : _arText;
    if (other.trim().isNotEmpty) return other;
    return '';
  }

  /// عنوان الحقل: تسمية العربية بلا لاحقة اللغة — «الوصف بالعربي»
  /// تصبح «الوصف»، فالحقل الواحد لا يحتاج أن يقول أي لغة هو.
  String get _label {
    final label = widget.arDefinition.label;
    final trimmed = label.replaceFirst(RegExp(r' بالعربية?$'), '').trim();
    return S.studioName(
      widget.arDefinition.key.replaceFirst(RegExp(r'_ar$'), ''),
      trimmed.isEmpty ? label : trimmed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = VisualEditorTokens.textMuted(context);
    final accent = VisualEditorTokens.accent(context);
    void reset() =>
        widget.onReset(widget.arDefinition.key, widget.enDefinition.key);
    final labelStyle = AppFonts.medium12(context).copyWith(color: muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showLabel) ...[
          _FieldLabel(title: _label, onReset: widget.canReset ? reset : null),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (!_separate)
          _BilingualTextInput(
            value: _mergedText,
            hint: S.visualEditorBilingualHint,
            onChanged: (v) => widget.onChanged(
              widget.arDefinition.key,
              widget.enDefinition.key,
              v,
            ),
          )
        else ...[
          Text(S.visualEditorBilingualArabicLabel, style: labelStyle),
          const SizedBox(height: AppSpacing.xs),
          _BilingualTextInput(
            direction: TextDirection.rtl,
            value: _arText,
            onChanged: (v) =>
                widget.onSingleChanged(widget.arDefinition.key, v),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(S.visualEditorBilingualEnglishLabel, style: labelStyle),
          const SizedBox(height: AppSpacing.xs),
          _BilingualTextInput(
            direction: TextDirection.ltr,
            value: _enText,
            onChanged: (v) =>
                widget.onSingleChanged(widget.enDefinition.key, v),
          ),
        ],
        const SizedBox(height: AppSpacing.xs),
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.sm,
                    ),
                  ),
                  onPressed: () => setState(() => _separate = !_separate),
                  icon: Icon(
                    _separate ? AppIcons.link01 : AppIcons.translate,
                    size: AppSizes.px16,
                  ),
                  label: Text(
                    _separate
                        ? S.visualEditorBilingualBoth
                        : S.visualEditorBilingualSeparate,
                    style: AppFonts.medium12(context).copyWith(color: accent),
                  ),
                ),
              ),
            ),
            if (!widget.showLabel && widget.canReset) _ResetButton(reset),
          ],
        ),
      ],
    );
  }
}

/// حقل نص: في وضع الدمج يكتب اللغتين معًا، وفي وضع الفصل يستقبل كاتب
/// لغة واحدة. التزامن مع القيم الخارجية (تراجع/إعادة) كما في حقول النص
/// الأخرى: تغيّرت من الخارج فالحقل يتبعها ما لم يكتب فيها الموظف الآن.
class _BilingualTextInput extends StatefulWidget {
  const _BilingualTextInput({
    this.direction,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String? hint;
  final TextDirection? direction;

  @override
  State<_BilingualTextInput> createState() => _BilingualTextInputState();
}

class _BilingualTextInputState extends State<_BilingualTextInput> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_BilingualTextInput old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && _ctrl.text != widget.value) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: _ctrl,
      textDirection: widget.direction,
      maxLines: 2,
      minLines: 1,
      onChanged: widget.onChanged,
      style: TextStyle(
        fontSize: AppFontSizes.size14,
        color: dark ? AppColor.darkText : AppColor.adminBody,
      ),
      decoration: _inputDecoration(dark).copyWith(
        hintText: widget.hint ?? S.inspectorTextFallback,
        hintMaxLines: 2,
      ),
    );
  }
}

// ---------- حقول الإدخال ----------

class _TextInput extends StatefulWidget {
  const _TextInput({
    required this.value,
    required this.multiline,
    required this.onChanged,
  });

  final String value;
  final bool multiline;
  final void Function(String) onChanged;

  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_TextInput old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && _ctrl.text != widget.value) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: _ctrl,
      maxLines: widget.multiline ? 3 : 1,
      onChanged: widget.onChanged,
      style: AppFonts.regular14(context),
      decoration: _inputDecoration(dark),
    );
  }
}

/// Preview the percentage locally while dragging. A release counts as one
/// edit, so Undo restores the previous opacity in a single step.
class _OpacityInput extends StatefulWidget {
  const _OpacityInput({required this.value, required this.onChanged});
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_OpacityInput> createState() => _OpacityInputState();
}

class _OpacityInputState extends State<_OpacityInput> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final value = _drag ?? widget.value;
    return Row(
      children: [
        Expanded(
          child: Slider(
            value: value,
            divisions: 100,
            semanticFormatterCallback: (v) => '${(v * 100).round()}%',
            onChanged: (v) => setState(() => _drag = v),
            onChangeEnd: (v) {
              setState(() => _drag = null);
              widget.onChanged((v * 100).round() / 100);
            },
          ),
        ),
        Text(
          '${(value * 100).round()}%',
          textDirection: TextDirection.ltr,
          style: AppFonts.semiBold14(context),
        ),
      ],
    );
  }
}

class _NumberInput extends StatefulWidget {
  const _NumberInput({
    super.key,
    this.hint,
    this.withSteps = false,
    required this.value,
    required this.defaultValue,
    required this.isInteger,
    required this.validation,
    required this.onChanged,
  });

  final dynamic value;
  final dynamic defaultValue;
  final String? hint;
  final bool withSteps;
  final bool isInteger;
  final Map<String, dynamic>? validation;
  final void Function(dynamic) onChanged;

  @override
  State<_NumberInput> createState() => _NumberInputState();
}

class _NumberInputState extends State<_NumberInput> {
  late final TextEditingController _ctrl;
  bool _invalid = false;

  static String _format(dynamic value) {
    if (value is num && value.isFinite && value == value.truncate()) {
      return value.truncate().toString();
    }
    return value?.toString() ?? '';
  }

  String _normalize(String input) => input
      .trim()
      .replaceAllMapped(
        RegExp('[٠-٩]'),
        (m) => (m[0]!.codeUnitAt(0) - '٠'.codeUnitAt(0)).toString(),
      )
      .replaceAll('٫', '.');

  void _step(int delta) {
    final value = num.tryParse(_normalize(_ctrl.text)) ?? 0;
    final min = widget.validation?['min'] as num? ?? 0;
    final max = widget.validation?['max'] as num? ?? double.infinity;
    final next = (value + delta).clamp(min, max);
    if (!next.isFinite) return;
    setState(() {
      _invalid = false;
      _ctrl.text = _format(next);
    });
    widget.onChanged(next);
  }

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: _format(widget.value ?? widget.defaultValue),
    );
  }

  @override
  void didUpdateWidget(_NumberInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldValue = oldWidget.value ?? oldWidget.defaultValue;
    final newValue = widget.value ?? widget.defaultValue;
    if (oldValue == newValue) return;

    final currentValue = num.tryParse(_normalize(_ctrl.text));
    if (currentValue == newValue && !_invalid) return;
    _invalid = false;
    _ctrl.text = _format(newValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TextField(
      controller: _ctrl,
      textAlign: widget.withSteps ? TextAlign.center : TextAlign.start,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (v) {
        final input = _normalize(v);
        final number = widget.isInteger
            ? int.tryParse(input)
            : double.tryParse(input);
        final min = widget.validation?['min'];
        final max = widget.validation?['max'];
        final invalid =
            input.isNotEmpty &&
            (number == null ||
                !number.isFinite ||
                (min is num && number < min) ||
                (max is num && number > max));
        if (_invalid != invalid) setState(() => _invalid = invalid);
        if (!invalid) widget.onChanged(number);
      },
      style: AppFonts.regular14(context),
      decoration: _inputDecoration(dark).copyWith(
        prefixIcon: widget.withSteps
            ? IconButton(
                tooltip: S.inspectorDecrease,
                icon: const Icon(AppIcons.remove01, size: AppSizes.px16),
                onPressed: () => _step(-1),
              )
            : null,
        suffixIcon: widget.withSteps
            ? IconButton(
                tooltip: S.inspectorIncrease,
                icon: const Icon(AppIcons.add01, size: AppSizes.px16),
                onPressed: () => _step(1),
              )
            : null,
        hintText:
            widget.hint ??
            (widget.defaultValue == null ? S.visualEditorAutoValue : null),
        errorText: _invalid
            ? S.studioInvalidNumber(
                widget.validation?['min'],
                widget.validation?['max'],
              )
            : null,
        errorMaxLines: 3,
      ),
    );
  }
}

String _spacingLabel(String token) {
  final size = switch (token) {
    'none' => AppSpacing.none,
    'xxs' => AppSpacing.xxs,
    'xs' => AppSpacing.xs,
    'sm' => AppSpacing.sm,
    'md' => AppSpacing.md,
    'lg' => AppSpacing.lg,
    'xl' => 24.0,
    'xxl' => 32.0,
    'xxxl' => 48.0,
    _ => null,
  };
  final label = S.inspectorOption(token);
  return size == null ? label : '$label (${size.toStringAsFixed(0)})';
}

class _EnumInput extends StatelessWidget {
  const _EnumInput({
    required this.value,
    required this.options,
    required this.onChanged,
    this.optionLabel,
  });

  final String value;
  final List<String> options;
  final String Function(String)? optionLabel;
  final void Function(String) onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final safeValue = options.contains(value)
        ? value
        : (options.isNotEmpty ? options.first : '');
    return DropdownButtonFormField<String>(
      key: ValueKey(safeValue),
      isExpanded: true,
      initialValue: safeValue.isEmpty ? null : safeValue,
      items: options
          .map(
            (o) => DropdownMenuItem(
              value: o,
              child: Text(
                optionLabel?.call(o) ?? S.inspectorOption(o),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
      style: AppFonts.regular14(context),
      decoration: _inputDecoration(dark),
    );
  }
}

InputDecoration _inputDecoration(bool dark) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.md),
    borderSide: BorderSide(
      color: dark ? AppColor.darkBorder : AppColor.adminControlBorder,
    ),
  );
  return InputDecoration(
    isDense: true,
    constraints: const BoxConstraints(minHeight: AppSizes.px44),
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(
        color: dark ? VisualEditorTokens.ffPrimaryLight : AppColor.adminAccent,
      ),
    ),
    filled: true,
    fillColor: dark ? AppColor.darkSurfaceContainer : AppColor.adminTableHeader,
  );
}

class _ColorInput extends StatefulWidget {
  const _ColorInput({
    required this.value,
    required this.onChanged,
    this.pickerKey = const ValueKey('splash-color-picker'),
  });

  final String value;
  final ValueChanged<String> onChanged;
  final Key pickerKey;

  @override
  State<_ColorInput> createState() => _ColorInputState();
}

class _ColorInputState extends State<_ColorInput> {
  bool _invalid = false;
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_ColorInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && _controller.text != widget.value) {
      _invalid = false;
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = _parseColor(widget.value);
    return TextField(
      key: ValueKey('${widget.pickerKey}-hex'),
      controller: _controller,
      textDirection: TextDirection.ltr,
      onChanged: (raw) {
        final normalized = _normalizeColor(raw);
        if (_invalid != (normalized == null)) {
          setState(() => _invalid = normalized == null);
        }
        if (normalized != null) widget.onChanged(normalized);
      },
      style: AppFonts.medium14(context),
      decoration: _inputDecoration(dark).copyWith(
        hintText: S.visualEditorAutoValue,
        errorText: _invalid ? S.visualEditorColorInvalid : null,
        errorMaxLines: 3,
        prefixIcon: IconButton(
          key: widget.pickerKey,
          tooltip: S.visualEditorPickColor,
          onPressed: () => _showPicker(context, color ?? AppColor.whiteColor),
          icon: Container(
            width: AppSizes.px24,
            height: AppSizes.px24,
            decoration: BoxDecoration(
              color: color ?? VisualEditorTokens.surface(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: VisualEditorTokens.border(context)),
            ),
            child: Icon(
              AppIcons.paintBrush,
              size: AppSizes.px16,
              color: color == null
                  ? VisualEditorTokens.textMuted(context)
                  : color.computeLuminance() > .5
                  ? AppColor.adminBody
                  : AppColor.whiteColor,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPicker(BuildContext context, Color initial) async {
    final hex = await showVisualEditorColorPicker(
      context: context,
      initialColor: initial,
    );
    if (!mounted || hex == null) return;
    setState(() {
      _controller.text = hex;
      _invalid = false;
    });
    widget.onChanged(hex);
  }
}

Color? _parseColor(String raw) {
  final value = _normalizeColor(raw);
  if (value == null) return null;
  final clean = value.substring(1);
  final parsed = int.tryParse(clean, radix: 16);
  if (parsed == null) return null;
  return clean.length == 8 ? Color(parsed) : Color(0xFF000000 | parsed);
}

String? _normalizeColor(String raw) {
  final clean = raw.trim().replaceFirst('#', '');
  if (!RegExp(r'^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(clean)) {
    return null;
  }
  return '#${clean.toUpperCase()}';
}

/// Shared media editor for ordinary images, onboarding and the splash logo.
class _ImageUrlInput extends StatefulWidget {
  const _ImageUrlInput({
    required this.value,
    required this.onChanged,
    required this.pickAndUpload,
    required this.clearLabel,
    this.browseImages,
    this.fallbackAsset,
    this.imageFit = BoxFit.contain,
    this.imageVisible = true,
    this.onVisibilityChanged,
  });
  final String value;
  final ValueChanged<String> onChanged;
  final Future<String?> Function() pickAndUpload;
  final Future<String?> Function()? browseImages;
  final String clearLabel;
  final String? fallbackAsset;
  final BoxFit imageFit;
  final bool imageVisible;
  final ValueChanged<bool>? onVisibilityChanged;

  @override
  State<_ImageUrlInput> createState() => _ImageUrlInputState();
}

class _ImageUrlInputState extends State<_ImageUrlInput> {
  late final _controller = TextEditingController(text: widget.value);
  bool _busy = false;
  String? _error;

  @override
  void didUpdateWidget(_ImageUrlInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && widget.value != _controller.text) {
      _controller.text = widget.value;
      _error = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _choose(Future<String?> Function() pick) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = await pick();
      if (!mounted || url == null || url.isEmpty) return;
      _controller.text = url;
      widget.onChanged(url);
    } catch (error) {
      if (mounted) _error = adminErrorMessage(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _preview(BuildContext context, String url) {
    Widget fallback(BuildContext context, Object error, StackTrace? stack) =>
        Center(
          child: Icon(
            AppIcons.image01,
            color: VisualEditorTokens.textMuted(context),
          ),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: AppDimensions.editorImagePreviewHeight,
        child: ColoredBox(
          color: VisualEditorTokens.surfaceSecondary(context),
          child: !widget.imageVisible
              ? Center(
                  child: Text(
                    S.visualEditorSplashImageHidden,
                    style: AppFonts.medium12(context),
                  ),
                )
              : url.isEmpty
              ? Image.asset(
                  widget.fallbackAsset!,
                  fit: widget.imageFit,
                  errorBuilder: fallback,
                )
              : Image.network(
                  url,
                  fit: widget.imageFit,
                  errorBuilder: fallback,
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final url = _controller.text.trim();
    final muted = VisualEditorTokens.textMuted(context);
    final accent = VisualEditorTokens.accent(context);
    final actionStyle = AppFonts.medium14(context).copyWith(color: accent);
    final library = widget.browseImages;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (url.isNotEmpty || widget.fallbackAsset != null) ...[
          _preview(context, url),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (widget.onVisibilityChanged != null) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.xs,
            children: [
              Text(
                url.isEmpty
                    ? S.visualEditorSplashDefaultImage
                    : S.visualEditorSplashCustomImage,
                style: AppFonts.medium12(context).copyWith(color: muted),
              ),
              TextButton.icon(
                onPressed: () =>
                    widget.onVisibilityChanged!(!widget.imageVisible),
                icon: Icon(
                  widget.imageVisible ? AppIcons.eyeOff : AppIcons.eye,
                  size: AppSizes.px16,
                ),
                label: Text(
                  widget.imageVisible
                      ? S.visualEditorHideImage
                      : S.visualEditorShowImage,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        if (library != null) ...[
          TextButton.icon(
            style: TextButton.styleFrom(
              backgroundColor: VisualEditorTokens.accentSurface(context),
              foregroundColor: accent,
              padding: const EdgeInsets.all(AppSpacing.md),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
            onPressed: _busy ? null : () => _choose(library),
            icon: const Icon(AppIcons.image01, size: AppSizes.px18),
            label: Text(
              S.visualEditorImageLibrary,
              style: actionStyle,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _choose(widget.pickAndUpload),
          icon: _busy
              ? const SizedBox.square(
                  dimension: AppSizes.px16,
                  child: CircularProgressIndicator(strokeWidth: AppSpacing.xxs),
                )
              : const Icon(AppIcons.upload01, size: AppSizes.px18),
          label: Text(S.visualEditorPickImage, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _controller,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          onChanged: (value) {
            setState(() => _error = null);
            widget.onChanged(value);
          },
          style: AppFonts.regular14(context),
          decoration: _inputDecoration(dark).copyWith(
            hintText: 'https://…',
            hintTextDirection: TextDirection.ltr,
            prefixIcon: const Icon(AppIcons.link01, size: AppSizes.px16),
          ),
        ),
        if (url.isNotEmpty)
          TextButton.icon(
            onPressed: _busy
                ? null
                : () {
                    setState(() {
                      _controller.clear();
                      _error = null;
                    });
                    widget.onChanged('');
                  },
            icon: const Icon(AppIcons.remove01, size: AppSizes.px16),
            label: Text(widget.clearLabel),
          ),
        if (_error != null)
          Text(
            _error!,
            style: AppFonts.regular12(context)
                .copyWith(color: AppColor.errorColor),
          ),
      ],
    );
  }
}
