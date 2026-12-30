import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/core/theme/typography.dart';
import 'package:admin_app/features/visual_editor/domain/component_registry.dart';

import 'visual_editor_theme_tokens.dart';

/// Order is intentional. The first group that applies to the selected layer
/// opens automatically, including for elements that only have layout fields.
enum InspectorSection {
  banners(AppIcons.promotion),
  media(AppIcons.image01),
  content(AppIcons.edit01),
  secondaryText(AppIcons.note01),
  link(AppIcons.link01),
  data(AppIcons.shoppingBag01),
  options(AppIcons.tune),
  image(AppIcons.image01),
  typography(AppIcons.translate),
  size(AppIcons.gridView),
  spacing(AppIcons.layers01),
  colors(AppIcons.paintBrush),
  border(AppIcons.dashboardSquare01),
  shadow(AppIcons.moon01),
  limits(AppIcons.filter),
  timing(AppIcons.clock01),
  extra(AppIcons.settings01);

  const InspectorSection(this.icon);
  final IconData icon;

  String get title => switch (this) {
    banners => S.banners,
    media => S.studioGroup('الصورة'),
    content => S.inspectorContent,
    secondaryText => S.studioGroup('الوصف'),
    link => S.studioGroup('الرابط'),
    data => S.inspectorData,
    options => S.inspectorOptions,
    image => S.visualEditorSplashImageSettings,
    typography => S.inspectorType,
    size => S.inspectorSize,
    spacing => S.inspectorSpacing,
    colors => S.inspectorColors,
    border => S.inspectorBorder,
    shadow => S.inspectorShadow,
    limits => S.inspectorLimits,
    timing => S.visualEditorSplashNavigationSettings,
    extra => S.inspectorMore,
  };

  static InspectorSection forProperty(
    String type,
    ComponentPropertyDefinition field,
  ) {
    final key = field.key;
    if (key.startsWith('shadow')) return shadow;
    if (key.startsWith('border') || key.startsWith('radius')) return border;
    if (key.startsWith('margin') ||
        key.startsWith('pad') ||
        key == 'gap' ||
        key == 'inset' ||
        key == 'top' ||
        key.contains('Padding') ||
        key.contains('Margin') ||
        key == 'imageGap') {
      return spacing;
    }
    return switch (key) {
      'imageUrl' => media,
      'subtitle_ar' ||
      'subtitle_en' ||
      'body_ar' ||
      'body_en' ||
      'greeting_ar' ||
      'greeting_en' ||
      'rest_ar' ||
      'rest_en' => secondaryText,
      'linkLabel_ar' || 'linkLabel_en' => link,
      'dataSource' || 'categoryId' || 'columns' || 'maxItems' => data,
      'durationMs' ||
      'animation' ||
      'animationDurationMs' ||
      'seconds' => timing,
      'imageShape' ||
      'imageFit' ||
      'imageWidth' ||
      'imageHeight' ||
      'imageAlignment' ||
      'imageCornerRadius' ||
      'fit' => image,
      'minWidth' || 'maxWidth' || 'minHeight' || 'maxHeight' => limits,
      'width' ||
      'height' ||
      'heightRatio' ||
      'aspectRatio' ||
      'crossAxisAlignment' ||
      'contentAlignment' ||
      'verticalAlignment' ||
      'curveDepth' ||
      'thickness' => size,
      'alignment' when type == 'image' || type == 'welcomeHero' => image,
      'size' when type == 'spacer' => size,
      'alignment' ||
      'size' ||
      'titleSize' ||
      'weight' ||
      'textWeight' ||
      'textAlignment' ||
      'textDirection' ||
      'textSize' ||
      'fontSize' ||
      'fontWeight' ||
      'lineHeight' ||
      'maxLines' ||
      'letterSpacing' ||
      'overflow' => typography,
      'opacity' || 'style' || 'icon' => colors,
      _ when field.type == PropertyType.color => colors,
      _
          when field.type == PropertyType.boolean ||
              field.type == PropertyType.enum_ =>
        options,
      _ => content,
    };
  }
}

/// An independent disclosure keeps other controls accessible while editing.
/// The key includes the component ID so a new layer starts in its own state.
class InspectorSectionCard extends StatefulWidget {
  const InspectorSectionCard({
    super.key,
    required this.section,
    required this.title,
    required this.initiallyOpen,
    required this.child,
  });

  final InspectorSection section;
  final String title;
  final bool initiallyOpen;
  final Widget child;

  @override
  State<InspectorSectionCard> createState() => _InspectorSectionCardState();
}

class _InspectorSectionCardState extends State<InspectorSectionCard> {
  late bool _open = widget.initiallyOpen;
  late bool _visited = widget.initiallyOpen;
  bool _reveal = false;

  void _toggle() {
    if (_open && FocusScope.of(context).hasFocus) {
      FocusScope.of(context).unfocus();
    }
    setState(() {
      _open = !_open;
      _visited = true;
      _reveal = _open;
    });
    if (_open && MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealFields());
    }
  }

  void _revealFields() {
    if (!mounted || !_reveal || !_open) return;
    _reveal = false;
    final scroll = Scrollable.maybeOf(context);
    if (scroll == null || !scroll.position.hasViewportDimension) return;
    final tall =
        (context.size?.height ?? 0) > scroll.position.viewportDimension;
    Scrollable.ensureVisible(
      context,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.fast,
      curve: AppMotion.standard,
      alignmentPolicy: tall
          ? ScrollPositionAlignmentPolicy.explicit
          : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = VisualEditorTokens.accent(context);
    final muted = VisualEditorTokens.textMuted(context);
    final radius = BorderRadius.circular(AppRadius.lg);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.fast;
    return Material(
      color: VisualEditorTokens.surface(context),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: _open
              ? accent.withValues(alpha: .36)
              : VisualEditorTokens.border(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              key: ValueKey('inspector-toggle-${widget.section.name}'),
              onTap: _toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSizes.px48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        widget.section.icon,
                        size: AppSizes.px18,
                        color: _open ? accent : muted,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: AppFonts.semiBold14(context).copyWith(
                            color: _open
                                ? accent
                                : VisualEditorTokens.text(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AnimatedRotation(
                        turns: _open ? .5 : 0,
                        curve: AppMotion.standard,
                        duration: duration,
                        child: Icon(
                          AppIcons.arrowDown01,
                          size: AppSizes.px18,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            onEnd: () {
              if (_reveal) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _revealFields(),
                );
              }
            },
            alignment: Alignment.topCenter,
            curve: AppMotion.standard,
            child: _visited
                ? Visibility(
                    visible: _open,
                    maintainState: true,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                      child: widget.child,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
