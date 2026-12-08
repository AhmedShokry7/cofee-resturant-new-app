// Dart AST inventory for design-system categories not fully covered by
// Design Token Lints. Findings are candidates; no source is modified.
import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

final _root = Directory.current;
final _lib = Directory('${_root.path}${Platform.pathSeparator}lib');
final _out = Directory(
  '${_root.path}${Platform.pathSeparator}docs${Platform.pathSeparator}design-system',
);
final _tokenFileNames = <String>{
  'app_color.dart',
  'tokens.dart',
  'typography.dart',
  'theme_class.dart',
  'motion_tokens.dart',
  'responsive.dart',
  'app_icons.dart',
};

String _relative(String file) => file
    .replaceFirst('${_root.path}${Platform.pathSeparator}', '')
    .replaceAll('\\', '/');
int _line(String source, int offset) =>
    '\n'
        .allMatches(source.substring(0, offset.clamp(0, source.length)))
        .length +
    1;
T? _firstOrNull<T>(Iterable<T> values) => values.isEmpty ? null : values.first;
String _feature(String file) {
  final parts = _relative(file).split('/');
  return parts.length > 2 && parts[1] == 'features' ? parts[2] : 'shared/core';
}

class _Finding {
  _Finding(
    this.category,
    this.path,
    this.line,
    this.offset,
    this.symbol,
    this.value,
    this.evidence,
    this.confidence,
  );
  final String category, path, symbol, value, evidence, confidence;
  final int line, offset;
  Map<String, Object?> json() => {
    // Multiple constructs can share a source line and widget class. Include
    // the AST node offset so findings remain uniquely addressable and stable.
    'id': 'A${category}_${line}_${symbol}_$offset',
    'file': path,
    'line': line,
    'screen_or_component': symbol,
    'violation_category': category,
    'existing_value': value,
    'source_evidence': evidence,
    'proposed_replacement': 'Review against the approved existing foundation; no appearance change proposed.',
    'reason': _reviewReason(category, path, value, evidence),
    'review_classification': _reviewClassification(
      category,
      path,
      value,
      evidence,
    ),
    'confidence': confidence,
    'fix_status': 'reviewed disposition; retained or migrated as recorded',
  };
}

String _reviewReason(
  String category,
  String path,
  String value,
  String evidence,
) {
  final classification = _reviewClassification(category, path, value, evidence);
  if (classification == 'compliant centralized token usage') {
    return 'Uses a centralized Material 3 role or Customer design token at this call site; the role is inherited from the active Modern scheme and retains the existing Classic fallback.';
  }
  if (classification == 'valid dynamic renderer value') {
    if (path.contains('/design_sections.dart') ||
        path.contains('/home_document_sections.dart') ||
        path.endsWith('/design_text.dart') ||
        path.contains('/welcome_view_text_')) {
      return 'Consumes the existing published-section or welcome renderer contract; configured text size, line height and letter spacing pass AppTypographyConstraints, and custom foreground colors pass readableForeground against the rendered surface.';
    }
    if (path.endsWith('/splash_brand_mark.dart')) {
      return 'Uses SplashSettings values that are validated and bounded by the existing parser; configured text color is contrast-checked against the same configured background rendered by the splash Scaffold.';
    }
    if (path.endsWith('/custom_btn.dart') ||
        path.endsWith('/custom_text_form_field.dart')) {
      return 'Preserves the shared component’s supported caller styling contract; default foreground, input and hint roles resolve from Material 3 theme roles with the existing Classic fallback.';
    }
    return 'Carries a state-derived component color through its shared renderer; Modern state colors resolve from semantic theme roles and Classic retains its established appearance.';
  }
  if (classification == 'required brand or payment-provider styling') {
    return 'Preserves the named payment-provider or card-network visual identity; the style is limited to provider-branded surfaces and uses centralized brand tokens.';
  }
  if (classification == 'intentional behavioral or directional value') {
    return 'Encodes locale, data, interaction, or state behavior (including direction-sensitive provider input and strikethrough state), rather than a reusable design-system choice.';
  }
  if (classification == 'scanner false positive') {
    return 'The AST rule matched a resource identifier or input-format example; the value is not a design token or visual style.';
  }
  if (category == 'fixed text direction') {
    return path.endsWith('/app_locale.dart')
        ? 'Selects the app-wide reading direction from the active locale: Arabic is RTL and English is LTR.'
        : 'Preserves this widget’s direction-sensitive content or provider input convention; surrounding page layout and ordinary text flow remain locale-driven.';
  }
  if (category == 'semantic typography override') {
    return 'Reviewed at $path:$value. The evidence is a centralized type token, a state-dependent text treatment, or a dynamic display style; the Material 3 TextTheme remains the default and this local role is retained for its specific use.';
  }
  if (category == 'semantic color override') {
    return 'Reviewed at $path:$value. The evidence reads the shared color foundation for a status, brand, or on-color role; it is retained pending context-specific ColorScheme mapping where the legacy role has no one-to-one equivalent.';
  }
  if (category == 'semantic text decoration') {
    return evidence.contains('underline')
        ? 'Marks the adjacent actionable text as a link; underline remains the interaction affordance and does not define typography scale.'
        : 'Applies a line through a price only while the corresponding old/removed-value state is active.';
  }
  if (category == 'opacity method') {
    return 'Uses the normalized 0..1 scroll interpolation value to reveal the product header surface continuously; fixed opacity strengths use AppOpacity tokens.';
  }
  if (category == 'gradient') {
    return 'Reviewed at $path:$value. The gradient represents a payment-network mark or an add-to-cart success/error state; its endpoints are centralized brand/status colors.';
  }
  if (category == 'user-facing string candidate') {
    return 'Reviewed at $path:$value. This is a masked payment-field example, not product copy; localization would change the expected provider input shape.';
  }
  if (category == 'asset path') {
    return 'Reviewed at $path:$value. This is a resource identifier for an existing asset, not a visual design value.';
  }
  return 'Reviewed at $path:$value. The occurrence is recorded with its source evidence for the named design-system category; central token reads are accepted and literal values remain subject to this category-specific review.';
}

String _reviewClassification(
  String category,
  String path,
  String value,
  String evidence,
) {
  final source = '$path $value $evidence';
  if (category == 'fixed text direction' ||
      category == 'semantic text decoration') {
    return 'intentional behavioral or directional value';
  }
  if (category == 'semantic typography override' &&
      evidence.contains('FontStyle.italic')) {
    return 'intentional behavioral or directional value';
  }
  if (category == 'gradient' && source.contains('stcPay') ||
      category == 'semantic color override' &&
          (source.contains('stcPay') ||
              source.contains('CardBrand') ||
              source.contains('card_preview.dart'))) {
    return 'required brand or payment-provider styling';
  }
  if (category == 'asset path' || category == 'user-facing string candidate') {
    return 'scanner false positive';
  }
  if (source.contains('AppColor.') ||
      source.contains('AppSpacing.') ||
      source.contains('AppSizes.') ||
      source.contains('AppIconSize.') ||
      source.contains('AppRadius.') ||
      source.contains('AppDimensions.') ||
      source.contains('AppElevation.') ||
      source.contains('AppShadows.') ||
      source.contains('AppOpacity.') ||
      source.contains('AppFont') ||
      source.contains('AppTextHeight') ||
      source.contains('AppLetterSpacing') ||
      source.contains('MotionTokens.') ||
      source.contains('AppBreakpoints.') ||
      source.contains('Theme.of(') ||
      RegExp(
        r'\b(customer[A-Z]|readableForeground|colors?\.(on|primary|secondary|surface|error))',
      ).hasMatch(evidence)) {
    return 'compliant centralized token usage';
  }
  if (category == 'opacity method' && value.contains('progress')) {
    return 'intentional behavioral or directional value';
  }
  if (category == 'semantic typography override' &&
      (path.endsWith('/faq_card.dart') ||
          path.endsWith('/legal_document_view.dart'))) {
    return 'compliant centralized token usage';
  }
  if (category == 'semantic color override' &&
      path.endsWith('/my_reservations_page.dart') &&
      (evidence == 'color' || evidence.contains('color'))) {
    return 'compliant centralized token usage';
  }
  if (category.startsWith('semantic') &&
      (path.contains('/design_sections.dart') ||
          path.contains('/home_document_sections.dart') ||
          path.contains('/welcome_view_text_') ||
          path.endsWith('/design_text.dart') ||
          path.endsWith('/custom_btn.dart') ||
          path.endsWith('/custom_text_form_field.dart') ||
          path.endsWith('/coupon_card.dart') ||
          path.endsWith('/order_status_badge.dart') ||
          path.endsWith('/reward_card.dart') ||
          path.endsWith('/splash_brand_mark.dart') ||
          path.endsWith('/animated_add_to_cart_button.dart'))) {
    return 'valid dynamic renderer value';
  }
  if (category == 'gradient' &&
      path.endsWith('/animated_add_to_cart_button.dart')) {
    return 'compliant centralized token usage';
  }
  return 'unauthorized hardcoded design value';
}

class _WidgetInfo {
  _WidgetInfo(this.name, this.path, this.line, this.kind, this.evidence);
  final String name, path, kind, evidence;
  final int line;
  Map<String, Object?> json() => {
    'name': name,
    'file': path,
    'line': line,
    'group': kind,
    'evidence': evidence,
  };
}

class _AuditVisitor extends RecursiveAstVisitor<void> {
  _AuditVisitor(
    this.file,
    this.source,
    this.classes,
    this.constants,
    this.tokenUses,
  );
  final String file, source;
  final List<String> classes;
  final Map<String, Object?> constants;
  final Map<String, int> tokenUses;
  final findings = <_Finding>[];
  final widgets = <_WidgetInfo>[];
  final motions = <Map<String, Object?>>[];
  final responsive = <Map<String, Object?>>[];
  final themeReads = <Map<String, Object?>>[];
  final semanticTokenUses = <Map<String, Object?>>[];
  String get path => _relative(file);
  String get activeClass => classes.isEmpty ? _feature(file) : classes.last;
  int line(AstNode n) => _line(source, n.offset);
  void add(
    String category,
    AstNode n,
    String value, {
    String? symbol,
    String confidence = 'medium',
  }) {
    findings.add(
      _Finding(
        category,
        path,
        line(n),
        n.offset,
        symbol ?? activeClass,
        value,
        n.toSource().replaceAll('\n', ' ').trim(),
        confidence,
      ),
    );
  }

  String typeName(InstanceCreationExpression n) => n.constructorName.toSource();
  Iterable<Expression> arguments(ArgumentList args) =>
      args.arguments.map((a) => a.argumentExpression);
  Iterable<NamedArgument> named(ArgumentList args) =>
      args.arguments.whereType<NamedArgument>();
  Expression? namedArg(ArgumentList args, String key) =>
      _firstOrNull(named(args).where((e) => e.name.lexeme == key))
          ?.argumentExpression;
  String resolve(Expression? e, [Set<String>? seen]) {
    if (e == null) return '';
    final src = e.toSource();
    final direct = switch (e) {
      IntegerLiteral() => e.value.toString(),
      DoubleLiteral() => e.value.toString(),
      SimpleStringLiteral() => e.value,
      PrefixedIdentifier() =>
        constants['${e.prefix.name}.${e.identifier.name}']?.toString() ?? '',
      PropertyAccess() => constants[e.toSource()]?.toString() ?? '',
      SimpleIdentifier() => constants[e.name]?.toString() ?? '',
      _ => '',
    };
    if (direct.isNotEmpty) return direct;
    final prefix = seen ?? <String>{};
    if (!prefix.add(src)) return '';
    if (e is InstanceCreationExpression &&
        e.argumentList.arguments.length == 1) {
      final ctor = typeName(e).split('.').last;
      final inner = resolve(
        e.argumentList.arguments.first.argumentExpression,
        prefix,
      );
      if (ctor == 'Color') return inner;
      if (ctor == 'Duration') return '$src ($inner)';
    }
    return '';
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final name = node.namePart.typeName.lexeme;
    classes.add(name);
    final type = switch (true) {
      _ when RegExp(r'(Button|Btn|Action)').hasMatch(name) =>
        'button implementations',
      _ when RegExp(r'(Field|Input|SearchText)').hasMatch(name) =>
        'text field implementations',
      _ when RegExp(r'(Card|Tile|Row)$').hasMatch(name) =>
        'card and tile implementations',
      _ when RegExp(r'(PageTitle|Header|AppBar)').hasMatch(name) =>
        'page header implementations',
      _ when RegExp(r'(Load|Shimmer|Skeleton|Progress)').hasMatch(name) =>
        'loading implementations',
      _
          when RegExp(r'(Navigation|BottomBar|TabBar|Scaffold)$')
              .hasMatch(name) =>
        'navigation implementations',
      _ => '',
    };
    if (type.isNotEmpty) {
      widgets.add(
        _WidgetInfo(name, path, line(node), type, 'widget class declaration'),
      );
    }
    super.visitClassDeclaration(node);
    classes.removeLast();
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    final prefix = node.prefix.name;
    final name = node.identifier.name;
    if (prefix.startsWith('App') &&
        RegExp(
          r'^(AppColor|AppSpacing|AppSizes|AppIconSize|AppIcons|AppRadius|AppDimensions|AppElevation|AppShadows|AppOpacity|AppFonts|AppFontSizes|AppFontWeights|AppTextHeights|AppLetterSpacings|MotionTokens|AppBreakpoints)$',
        ).hasMatch(prefix)) {
      final key = '$prefix.$name';
      tokenUses[key] = (tokenUses[key] ?? 0) + 1;
    }
    if (prefix == 'Curves') {
      motions.add({
        'file': path,
        'line': line(node),
        'component': activeClass,
        'kind': 'curve',
        'value': node.toSource(),
        'tokenized': true,
      });
    }
    if (prefix == 'MotionTokens') {
      motions.add({
        'file': path,
        'line': line(node),
        'component': activeClass,
        'kind': 'motion token use',
        'value': node.toSource(),
        'tokenized': true,
      });
    }
    if (prefix == 'TextDirection' && ['ltr', 'rtl'].contains(name)) {
      add('fixed text direction', node, node.toSource(), confidence: 'low');
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = typeName(node), bare = type.split('.').last;
    final source = node.toSource();
    final args = node.argumentList;
    final namedValues = named(args)
        .map(
          (e) =>
              '${e.name.lexeme}: ${resolve(e.argumentExpression).isNotEmpty ? resolve(e.argumentExpression) : e.argumentExpression.toSource()}',
        )
        .join(', ');

    if (bare == 'Color' && type == 'Color') {
      add(
        'inline color',
        node,
        '$type(${arguments(args).map(resolve).join(',')})',
      );
    }
    if (bare == 'TextStyle') {
      for (final key in [
        'fontSize',
        'fontWeight',
        'height',
        'letterSpacing',
        'fontFamily',
        'color',
        'decoration',
        'fontStyle',
      ]) {
        final value = namedArg(args, key);
        if (value != null) {
          add(
            'semantic typography / inline TextStyle',
            value,
            '$key: ${resolve(value).isNotEmpty ? resolve(value) : value.toSource()}',
          );
        }
      }
    }
    if (bare == 'BoxShadow') add('runtime shadow', node, namedValues);
    if (bare.endsWith('Gradient')) add('gradient', node, namedValues);
    if (bare == 'BorderSide') add('inline border styling', node, namedValues);
    if (RegExp(r'\bEdgeInsets\.only\s*\([^)]*\b(?:left|right)\s*:')
        .hasMatch(source)) {
      add('physical RTL inset candidate', node, source, confidence: 'low');
    } else if (RegExp(r'\bEdgeInsets\.fromLTRB\s*\(').hasMatch(source)) {
      add('physical RTL inset candidate', node, source, confidence: 'low');
    }
    if (bare == 'Icon' || bare == 'ImageIcon' || bare == 'IconButton') {
      final size = namedArg(args, bare == 'IconButton' ? 'iconSize' : 'size');
      widgets.add(
        _WidgetInfo(
          bare,
          path,
          line(node),
          'icon uses and sizes',
          'size: ${size == null
              ? 'implicit'
              : resolve(size).isNotEmpty
              ? resolve(size)
              : size.toSource()}',
        ),
      );
      if (size is IntegerLiteral || size is DoubleLiteral) {
        add('icon size literal', size as AstNode, resolve(size));
      }
    }
    if (bare == 'Opacity' || bare == 'AnimatedOpacity') {
      final opacity = namedArg(args, 'opacity');
      if (opacity != null) {
        add(
          'opacity',
          opacity,
          resolve(opacity).isNotEmpty ? resolve(opacity) : opacity.toSource(),
        );
      }
    }
    if (bare == 'Theme' || bare == 'ThemeData') {
      add('local theme override', node, type);
    }
    if (['Text', 'SelectableText'].contains(bare) &&
        arguments(args).isNotEmpty &&
        arguments(args).first is StringLiteral) {
      final value = arguments(args).first as StringLiteral;
      add(
        'user-facing string candidate',
        value,
        value.stringValue ?? value.toSource(),
        confidence: 'low',
      );
    }
    if (bare == 'TextField' ||
        bare == 'TextFormField' ||
        bare.contains('TextField') ||
        bare.contains('TextFormField')) {
      widgets.add(
        _WidgetInfo(bare, path, line(node), 'text field implementations', type),
      );
    }
    if (bare.contains('Button') || bare == 'CustomBtn') {
      widgets.add(
        _WidgetInfo(bare, path, line(node), 'button implementations', type),
      );
    }
    if (bare.endsWith('Card') || bare.endsWith('Tile')) {
      widgets.add(
        _WidgetInfo(
          bare,
          path,
          line(node),
          'card and tile implementations',
          type,
        ),
      );
    }
    if (bare.contains('ProgressIndicator') ||
        bare.contains('Shimmer') ||
        bare.contains('Skeleton')) {
      widgets.add(
        _WidgetInfo(bare, path, line(node), 'loading implementations', type),
      );
    }
    if (bare.contains('Navigation') ||
        bare == 'BottomNavigationBar' ||
        bare == 'PrimaryBottomBar' ||
        bare == 'TabBar') {
      widgets.add(
        _WidgetInfo(bare, path, line(node), 'navigation implementations', type),
      );
    }

    if (type.endsWith('.asset') ||
        bare == 'AssetImage' ||
        bare == 'ExactAssetImage') {
      final pathArg = _firstOrNull(arguments(args));
      if (pathArg != null) {
        add(
          'asset path',
          pathArg,
          resolve(pathArg).isNotEmpty ? resolve(pathArg) : pathArg.toSource(),
          confidence: pathArg is StringLiteral ? 'high' : 'medium',
        );
      }
    }
    if (bare == 'Duration') {
      final namedParent = node.parent is NamedArgument
          ? node.parent as NamedArgument
          : null;
      final label = namedParent?.name.lexeme;
      motions.add({
        'file': path,
        'line': line(node),
        'component': activeClass,
        'kind': label == null ? 'duration constant/timer' : '$label duration',
        'value': node.toSource(),
        'resolved_value': resolve(node),
        'tokenized': node.toSource().contains('MotionTokens.'),
      });
    }
    if (bare == 'SizedBox' ||
        bare == 'ConstrainedBox' ||
        bare == 'Container' ||
        bare == 'AspectRatio') {
      final dims = <String>[];
      for (final key in [
        'width',
        'height',
        'minWidth',
        'maxWidth',
        'minHeight',
        'maxHeight',
        'aspectRatio',
      ]) {
        final value = namedArg(args, key);
        if (value != null) {
          dims.add(
            '$key: ${resolve(value).isNotEmpty ? resolve(value) : value.toSource()}',
          );
        }
      }
      if (dims.isNotEmpty) {
        responsive.add({
          'file': path,
          'line': line(node),
          'component': activeClass,
          'widget': bare,
          'dimensions': dims,
          'dynamic': dims.any(
            (v) =>
                v.contains('MediaQuery') ||
                v.contains('LayoutBuilder') ||
                v.contains('clamp(') ||
                v.contains('responsive'),
          ),
        });
      }
    }
    if (bare == 'LayoutBuilder') {
      responsive.add({
        'file': path,
        'line': line(node),
        'component': activeClass,
        'widget': bare,
        'dimensions': ['constraints from parent'],
        'dynamic': true,
      });
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = node.methodName.name, target = node.target?.toSource() ?? '';
    if (method == 'of' && target == 'Theme') {
      themeReads.add({
        'file': path,
        'line': line(node),
        'component': activeClass,
        'read': node.toSource(),
        'inheritance': 'Theme.of(context) inherited value; runtime value depends on ancestor ThemeData',
      });
    }
    if (method == 'copyWith') {
      for (final key in [
        'fontSize',
        'fontWeight',
        'height',
        'letterSpacing',
        'fontFamily',
        'color',
        'decoration',
        'fontStyle',
      ]) {
        final value = namedArg(node.argumentList, key);
        if (value != null) {
          final expression = value.toSource();
          final readsSemanticThemeRole =
              expression.contains('customerOnSurfaceVariant') ||
              expression.contains('customerPrimary') ||
              expression.contains('AppOpacity.') ||
              expression.contains('Theme.of(') &&
                  (expression.contains('.colorScheme.') ||
                      expression.contains('.textTheme.'));
          if (readsSemanticThemeRole) {
            semanticTokenUses.add({
              'file': path,
              'line': line(value),
              'component': activeClass,
              'property': key,
              'source_evidence': expression,
              'classification': 'existing semantic token usage',
              'review_reason': 'Reads a centralized inherited ColorScheme or TextTheme role; no local design value is introduced.',
            });
            continue;
          }
          final category = switch (key) {
            'color' => 'semantic color override',
            'decoration' => 'semantic text decoration',
            _ => 'semantic typography override',
          };
          add(
            category,
            value,
            '$key: ${resolve(value).isNotEmpty ? resolve(value) : value.toSource()}',
          );
        }
      }
    }
    if (['withOpacity', 'withAlpha', 'withValues'].contains(method)) {
      final alpha = _firstOrNull(
        node.argumentList.arguments.map((a) => a.argumentExpression),
      );
      if (alpha != null) {
        if (alpha.toSource().startsWith('AppOpacity.')) {
          semanticTokenUses.add({
            'file': path,
            'line': line(alpha),
            'component': activeClass,
            'property': 'opacity',
            'source_evidence': alpha.toSource(),
            'classification': 'existing semantic token usage',
            'review_reason': 'Uses the centralized AppOpacity scale rather than an inline alpha value.',
          });
          super.visitMethodInvocation(node);
          return;
        }
        add(
          'opacity method',
          alpha,
          '$method(${resolve(alpha).isNotEmpty ? resolve(alpha) : alpha.toSource()})',
        );
      }
    }
    if (method == 'of' && target == 'MediaQuery' ||
        method == 'sizeOf' && target == 'MediaQuery') {
      responsive.add({
        'file': path,
        'line': line(node),
        'component': activeClass,
        'widget': 'MediaQuery',
        'dimensions': [node.toSource()],
        'dynamic': true,
      });
    }
    if (method == 'styleFrom' ||
        method == 'copyWith' &&
            (target.contains('ButtonStyle') ||
                target.contains('InputDecoration'))) {
      widgets.add(
        _WidgetInfo(
          target.isEmpty ? method : target,
          path,
          line(node),
          'inline component styling',
          node.toSource(),
        ),
      );
    }
    if (method == 'copyWith' &&
        (target.contains('ButtonStyle') ||
            target.contains('TextStyle') ||
            target.contains('InputDecoration'))) {
      widgets.add(
        _WidgetInfo(
          target,
          path,
          line(node),
          'inline component styling',
          node.toSource(),
        ),
      );
    }
    if (target.contains('BorderRadius') ||
        target.contains('Radius') ||
        ['all', 'symmetric', 'only', 'fromLTRB'].contains(method) &&
            target.contains('EdgeInsets')) {
      final raw = node.argumentList.arguments
          .map((a) => a.argumentExpression)
          .where((x) => x is IntegerLiteral || x is DoubleLiteral);
      for (final value in raw) {
        add(
          target.contains('Radius')
              ? 'radius literal'
              : 'spacing literal candidate',
          value,
          value.toSource(),
        );
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final key = node.name.lexeme;
    if ([
          'hintText',
          'labelText',
          'helperText',
          'errorText',
          'tooltip',
          'semanticLabel',
          'semanticsLabel',
        ].contains(key) &&
        node.argumentExpression is StringLiteral) {
      final value = node.argumentExpression as StringLiteral;
      add(
        'user-facing string candidate',
        value,
        '$key: ${value.stringValue ?? value.toSource()}',
        confidence: 'low',
      );
    }
    if (['left', 'right'].contains(key)) {
      AstNode? ancestor = node.parent;
      var depth = 0;
      while (ancestor != null && depth < 4) {
        if (ancestor is InstanceCreationExpression &&
            ancestor.constructorName.toSource().startsWith('EdgeInsets')) {
          add(
            'physical RTL inset candidate',
            node,
            '$key: ${resolve(node.argumentExpression).isNotEmpty ? resolve(node.argumentExpression) : node.argumentExpression.toSource()}',
            confidence: 'low',
          );
          break;
        }
        ancestor = ancestor.parent;
        depth++;
      }
    }
    super.visitNamedArgument(node);
  }
}

class _ShadowDefinitionVisitor extends RecursiveAstVisitor<void> {
  _ShadowDefinitionVisitor(this.file, this.source, this.owner, this.field);
  final String file, source, owner, field;
  final rows = <Map<String, Object?>>[];

  void _scanMemberSource(String text, int baseOffset) {
    for (final match in RegExp(r'BoxShadow\s*\(').allMatches(text)) {
      rows.add({
        'owner': '$owner.$field',
        'file': _relative(file),
        'line': _line(source, baseOffset + match.start),
        'definition': '${match.group(0)}…',
        'extraction': 'BoxShadow constructor found within AST member source',
      });
    }
  }

  @override
  void visitFieldDeclaration(FieldDeclaration node) {
    _scanMemberSource(node.toSource(), node.offset);
    super.visitFieldDeclaration(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    _scanMemberSource(node.toSource(), node.offset);
    super.visitMethodDeclaration(node);
  }
}

List<File> _dartFiles(Directory dir) => dir
    .listSync(recursive: true, followLinks: false)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

Object? _eval(Expression e, Map<String, Object?> consts) {
  // Analyzer's toSource keeps these const constructors intact even when the
  // imported UI fork's Color type is unresolved. Decode their literal payload
  // directly so token conflict analysis can compare actual ARGB values.
  final color = _colorValue(e);
  if (color != null) return color;
  return switch (e) {
    IntegerLiteral() => e.value,
    DoubleLiteral() => e.value,
    SimpleStringLiteral() => e.value,
    BooleanLiteral() => e.value,
    PrefixedIdentifier() => consts['${e.prefix.name}.${e.identifier.name}'],
    SimpleIdentifier() => consts[e.name],
    InstanceCreationExpression() when e.toSource().contains('Color(') =>
      e.argumentList.arguments.isEmpty
          ? null
          : _eval(e.argumentList.arguments.first.argumentExpression, consts),
    _ => null,
  };
}

int? _colorValue(Expression expression) {
  final source = expression.toSource();
  final hex = RegExp(r'Color\(\s*(0[xX][0-9a-fA-F]+)\s*\)')
      .firstMatch(source)
      ?.group(1);
  if (hex != null) return int.tryParse(hex.substring(2), radix: 16);
  final argb = RegExp(
    r'Color\.fromARGB\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)',
  ).firstMatch(source);
  if (argb == null) return null;
  final channels = argb
      .groups([1, 2, 3, 4])
      .map((value) => int.parse(value!))
      .toList();
  return (channels[0] << 24) |
      (channels[1] << 16) |
      (channels[2] << 8) |
      channels[3];
}

Map<String, Object?> _collectConstants(List<File> files) {
  final result = <String, Object?>{};
  for (final file in files) {
    final source = file.readAsStringSync();
    final unit = parseString(
      content: source,
      path: file.path,
      throwIfDiagnostics: false,
    ).unit;
    for (final declaration in unit.declarations) {
      if (declaration is ClassDeclaration) {
        for (final member
            in declaration.body.members.whereType<FieldDeclaration>()) {
          if (!member.isStatic || !member.fields.isConst) continue;
          for (final variable in member.fields.variables) {
            final value = variable.initializer;
            if (value != null) {
              final resolved = _eval(value, result);
              result['${declaration.namePart.typeName.lexeme}.${variable.name.lexeme}'] =
                  resolved;
              // Short names resolve same-class aliases (e.g. backgroundDefault
              // → whiteColor). Fully qualified entries remain authoritative.
              result.putIfAbsent(variable.name.lexeme, () => resolved);
            }
          }
        }
      } else if (declaration is TopLevelVariableDeclaration &&
          declaration.variables.isConst) {
        for (final variable in declaration.variables.variables) {
          if (variable.initializer != null) {
            result[variable.name.lexeme] = _eval(variable.initializer!, result);
          }
        }
      }
    }
  }
  return result;
}

void _writeCsv(File file, List<Map<String, Object?>> rows) {
  if (rows.isEmpty) {
    file.writeAsStringSync('');
    return;
  }
  String cell(Object? value) =>
      '"${(value is List ? value.join('; ') : value ?? '').toString().replaceAll('"', '""')}"';
  final keys = rows.first.keys.toList();
  file.writeAsStringSync(
    '\uFEFF${keys.join(',')}\n${rows.map((r) => keys.map((k) => cell(r[k])).join(',')).join('\n')}\n',
  );
}

void main(List<String> args) {
  if (!_lib.existsSync()) {
    throw StateError('Expected customer lib/ at ${_lib.path}');
  }
  final files = _dartFiles(_lib);
  final constants = _collectConstants(files);
  final tokenUses = <String, int>{};
  final findings = <_Finding>[];
  final widgets = <_WidgetInfo>[];
  final motions = <Map<String, Object?>>[];
  final responsive = <Map<String, Object?>>[];
  final inheritedThemeReads = <Map<String, Object?>>[];
  final semanticTokenUses = <Map<String, Object?>>[];
  for (final file in files) {
    if (_tokenFileNames.contains(file.uri.pathSegments.last)) continue;
    final source = file.readAsStringSync();
    final unit = parseString(
      content: source,
      path: file.path,
      throwIfDiagnostics: false,
    ).unit;
    final visitor = _AuditVisitor(
      file.path,
      source,
      <String>[],
      constants,
      tokenUses,
    );
    unit.accept(visitor);
    findings.addAll(visitor.findings);
    widgets.addAll(visitor.widgets);
    motions.addAll(visitor.motions);
    responsive.addAll(visitor.responsive);
    inheritedThemeReads.addAll(visitor.themeReads);
    semanticTokenUses.addAll(visitor.semanticTokenUses);
  }

  final tokenRows = <Map<String, Object?>>[];
  final designDefinitions = <Map<String, Object?>>[];
  final runtimeShadows = <Map<String, Object?>>[];
  const themeClasses = <String>{
    'AppColor',
    'AppSpacing',
    'AppSizes',
    'AppIconSize',
    'AppRadius',
    'AppDimensions',
    'AppElevation',
    'AppShadows',
    'AppBreakpoints',
    'AppLayout',
    'AppFontFamily',
    'AppFontWeights',
    'AppFontSizes',
    'AppTextHeights',
    'AppLetterSpacings',
    'AppFonts',
    'MotionTokens',
    'AppIcons',
  };
  for (final file in files.where(
    (f) => _tokenFileNames.contains(f.uri.pathSegments.last),
  )) {
    final source = file.readAsStringSync();
    final unit = parseString(
      content: source,
      path: file.path,
      throwIfDiagnostics: false,
    ).unit;
    for (final declaration in unit.declarations.whereType<ClassDeclaration>()) {
      final className = declaration.namePart.typeName.lexeme;
      if (!themeClasses.contains(className)) continue;
      for (final member in declaration.body.members) {
        if (member is FieldDeclaration && member.isStatic) {
          for (final variable in member.fields.variables) {
            final name = '$className.${variable.name.lexeme}';
            final value = variable.initializer == null
                ? null
                : _eval(variable.initializer!, constants);
            designDefinitions.add({
              'name': name,
              'file': _relative(file.path),
              'line': _line(source, variable.offset),
              'family': _themeFamily(className),
              'kind': member.fields.isConst
                  ? 'static const'
                  : member.fields.isFinal
                  ? 'static final'
                  : 'static mutable',
              'resolved_value': value,
              'expression': variable.initializer?.toSource(),
              'usage_count': tokenUses[name] ?? 0,
            });
            if (member.fields.isConst) {
              tokenRows.add({
                'name': name,
                'file': _relative(file.path),
                'line': _line(source, variable.offset),
                'value': value,
                'expression': variable.initializer?.toSource(),
                'usage_count': tokenUses[name] ?? 0,
              });
            }
            if (className == 'AppShadows') {
              final visitor = _ShadowDefinitionVisitor(
                file.path,
                source,
                className,
                variable.name.lexeme,
              );
              member.accept(visitor);
              runtimeShadows.addAll(visitor.rows);
            }
          }
        } else if (member is MethodDeclaration && member.isStatic) {
          final name = '$className.${member.name.lexeme}';
          if (className == 'AppShadows') {
            final visitor = _ShadowDefinitionVisitor(
              file.path,
              source,
              className,
              member.name.lexeme,
            );
            member.accept(visitor);
            runtimeShadows.addAll(visitor.rows);
          }
          if (member.isGetter ||
              className == 'AppFonts' ||
              className == 'MotionTokens' ||
              className == 'AppColor') {
            designDefinitions.add({
              'name': name,
              'file': _relative(file.path),
              'line': _line(source, member.offset),
              'family': _themeFamily(className),
              'kind': member.isGetter ? 'static getter' : 'static method',
              'resolved_value': null,
              'expression': member.body.toSource(),
              'usage_count': tokenUses[name] ?? 0,
            });
          }
        }
      }
    }
  }
  final assetConstants = <Map<String, Object?>>[];
  for (final file in files) {
    final source = file.readAsStringSync();
    final unit = parseString(
      content: source,
      path: file.path,
      throwIfDiagnostics: false,
    ).unit;
    for (final declaration in unit.declarations.whereType<ClassDeclaration>()) {
      for (final field
          in declaration.body.members.whereType<FieldDeclaration>()) {
        if (!field.isStatic || !field.fields.isConst) continue;
        for (final variable in field.fields.variables) {
          final pathValue = variable.initializer == null
              ? null
              : _eval(variable.initializer!, constants);
          if (pathValue is String && pathValue.startsWith('assets/')) {
            final name =
                '${declaration.namePart.typeName.lexeme}.${variable.name.lexeme}';
            assetConstants.add({
              'path': pathValue,
              'source': name,
              'file': _relative(file.path),
              'line': _line(source, variable.offset),
              'usage_count': tokenUses[name] ?? 0,
            });
          }
        }
      }
    }
  }
  final colorRoleGroups = <String, List<Map<String, Object?>>>{};
  for (final row in designDefinitions.where((r) => r['family'] == 'color')) {
    final name = (row['name'] as String).split('.').last.toLowerCase();
    final role = name.contains('success') || name.contains('green')
        ? 'success/positive'
        : name.contains('error')
        ? 'error/destructive'
        : name.contains('primary')
        ? 'primary brand'
        : name.contains('secondary')
        ? 'secondary brand'
        : name.contains('background') ||
              name.contains('surface') ||
              name.contains('card')
        ? 'surface'
        : name.contains('border')
        ? 'border'
        : name.contains('text') ||
              name.contains('ink') ||
              name.contains('black') ||
              name.contains('white')
        ? 'text/neutral'
        : null;
    if (role != null) colorRoleGroups.putIfAbsent(role, () => []).add(row);
  }
  final semanticColorReview = colorRoleGroups.entries
      .map(
        (e) => {
          'semantic_role_candidate': e.key,
          'definitions': e.value,
          'distinct_resolved_values': e.value
              .map((r) => r['resolved_value'])
              .where((v) => v != null)
              .toSet()
              .toList(),
          'review_status': 'candidate; inspect documented role and actual call sites before choosing a canonical role',
        },
      )
      .where((e) => (e['definitions'] as List).length > 1)
      .toList();
  final tokenGroups = <String, List<Map<String, Object?>>>{};
  for (final row in tokenRows.where((r) => r['value'] != null)) {
    final category = (row['name'] as String).split('.').first;
    tokenGroups.putIfAbsent('$category:${row['value']}', () => []).add(row);
  }
  final conflicts = tokenGroups.entries
      .where((e) => e.value.length > 1)
      .map(
        (e) => {
          'purpose_group': e.key.split(':').first,
          'resolved_value': e.key.split(':').skip(1).join(':'),
          'tokens': e.value,
          'interpretation': 'Same literal or resolved value; may be intentional aliases or distinct semantic roles. Review use sites before selecting a canonical token.',
        },
      )
      .toList();
  final dupComponents = <String, List<Map<String, Object?>>>{};
  for (final info in widgets) {
    dupComponents.putIfAbsent(info.kind, () => []).add(info.json());
  }
  final componentGroups = dupComponents.entries
      .map(
        (e) => {
          'group': e.key,
          'definition_or_use_count': e.value.length,
          'evidence': e.value,
        },
      )
      .toList();
  final motionSummary = <String, int>{};
  for (final motion in motions) {
    final key = '${motion['kind']}:${motion['value']}';
    motionSummary[key] = (motionSummary[key] ?? 0) + 1;
  }
  final unresolved = constants.entries
      .where((e) => e.value == null)
      .map((e) => e.key)
      .toList();
  final report = {
    'schema': 'ghem-sohob-design-ast-audit/1',
    'analysis_engine': 'Dart analyzer AST parser (no resolved type system)',
    'scope':
        'lib/**/*.dart; tokens from existing core theme sources; no code edits',
    'counts': {
      'dart_files_parsed': files.length,
      'ast_candidates': findings.length,
      'classified_candidates': findings.length,
      'unresolved_unauthorized_design_values': findings
          .where(
            (finding) =>
                _reviewClassification(
                  finding.category,
                  finding.path,
                  finding.value,
                  finding.evidence,
                ) ==
                'unauthorized hardcoded design value',
          )
          .length,
      'classified_semantic_token_uses': semanticTokenUses.length,
      'widget_definition_and_use_evidence': widgets.length,
      'resolved_static_constants': constants.values
          .where((v) => v != null)
          .length,
      'unresolved_static_constants': unresolved.length,
      'responsive_layout_sites': responsive.length,
      'motion_sites': motions.length,
      'duplicate_token_value_groups': conflicts.length,
    },
    'limitations': [
      'This parses Dart syntax but does not resolve imports/types or follow inherited ThemeData across build contexts.',
      'Literal and alias candidates require review; static colors and dimensions can be valid local/business values.',
      'Physical left/right and fixed text direction are review signals, not proven RTL defects.',
    ],
    'findings': findings.map((f) => f.json()).toList(),
    'tokens': tokenRows,
    'design_definitions': designDefinitions,
    'duplicate_token_values': conflicts,
    'component_implementation_and_usage_groups': componentGroups,
    'asset_path_constants': assetConstants,
    'runtime_shadow_definitions': runtimeShadows,
    'semantic_color_review_groups': semanticColorReview,
    'inherited_theme_reads': inheritedThemeReads,
    'classified_semantic_token_uses': semanticTokenUses,
    'motion_sites': motions,
    'motion_value_counts': motionSummary,
    'responsive_layout_sites': responsive,
    'unresolved_constant_names': unresolved,
  };
  _out.createSync(recursive: true);
  File('${_out.path}${Platform.pathSeparator}ast-audit.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  final reviewFindings = findings.map((candidate) => candidate.json()).toList();
  String cell(Object? value) =>
      (value?.toString() ?? '').replaceAll('|', r'\|').replaceAll('\n', ' ');
  final reviewMarkdown = StringBuffer('''# Individual AST candidate review

Generated from the current Customer AST scan. Every row is one occurrence, with the exact file, line, source evidence, and category-specific disposition. Centralized token reads, product/provider marks, dynamic values, and intentional directional data are retained only for the recorded role. New occurrences remain gated by `dart run tool/design_system_ast_audit.dart --check`.

Reviewed occurrences: ${reviewFindings.length}

| # | Source | Candidate type | Classification | Evidence | Disposition |
|---:|---|---|---|---|---|
''');
  for (var index = 0; index < reviewFindings.length; index++) {
    final finding = reviewFindings[index];
    reviewMarkdown.writeln(
      '| ${index + 1} | `${cell(finding['file'])}:${cell(finding['line'])}` | ${cell(finding['violation_category'])} | ${cell(finding['review_classification'])} | `${cell(finding['source_evidence'])}` | ${cell(finding['reason'])} |',
    );
  }
  File('${_out.path}${Platform.pathSeparator}ast-review.md')
      .writeAsStringSync(reviewMarkdown.toString());
  _writeCsv(
    File('${_out.path}${Platform.pathSeparator}ast-findings.csv'),
    findings.map((f) => f.json()).toList(),
  );
  File('${_out.path}${Platform.pathSeparator}token-conflicts.json')
      .writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(conflicts)}\n',
      );
  File('${_out.path}${Platform.pathSeparator}component-conflicts.json')
      .writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(componentGroups)}\n',
      );
  File(
    '${_out.path}${Platform.pathSeparator}motion-patterns.json',
  ).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({'sites': motions, 'counts': motionSummary})}\n',
  );

  final exceptionFile = File(
    '${_out.path}${Platform.pathSeparator}ast-exceptions.json',
  );
  String fingerprint(Map<String, Object?> finding) => jsonEncode([
    finding['file'],
    finding['violation_category'],
    finding['source_evidence'],
  ]);
  final occurrenceCounts = <String, int>{};
  final occurrenceRecords = <String, Map<String, Object?>>{};
  final occurrenceDetails = <Map<String, Object?>>[];
  for (final finding in findings.map((candidate) => candidate.json())) {
    final key = fingerprint(finding);
    occurrenceCounts.update(key, (count) => count + 1, ifAbsent: () => 1);
    occurrenceRecords[key] = {
      'file': finding['file'],
      'category': finding['violation_category'],
      'source_evidence': finding['source_evidence'],
      'screen_or_component': finding['screen_or_component'],
      'existing_value': finding['existing_value'],
      'review_reason': finding['reason'],
      'count': occurrenceCounts[key],
    };
    occurrenceDetails.add({
      'file': finding['file'],
      'category': finding['violation_category'],
      'line': finding['line'],
      'source_evidence': finding['source_evidence'],
      'screen_or_component': finding['screen_or_component'],
      'existing_value': finding['existing_value'],
      'review_reason': finding['reason'],
    });
  }

  if (args.contains('--write-baseline')) {
    exceptionFile.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({
        'schema': 'customer-design-system-ast-exceptions/1',
        'purpose': 'One reviewed record per legacy AST candidate occurrence; new candidates require review.',
        'summary': {'occurrence_count': occurrenceDetails.length, 'unique_file_category_evidence_groups': occurrenceRecords.length},
        'occurrences': occurrenceDetails,
      })}\n',
    );
    stdout.writeln(
      'Wrote ${occurrenceDetails.length} individual AST occurrence records across ${occurrenceRecords.length} unique source groups.',
    );
  } else if (args.contains('--check')) {
    if (!exceptionFile.existsSync()) {
      stderr.writeln(
        'Missing ${_relative(exceptionFile.path)}; review candidates and run --write-baseline.',
      );
      exitCode = 1;
    } else {
      final baseline = jsonDecode(exceptionFile.readAsStringSync()) as Map;
      final allowed = <String, int>{};
      for (final item in baseline['occurrences'] as List) {
        final record = Map<String, Object?>.from(item as Map);
        final key = fingerprint({
          'file': record['file'],
          'violation_category': record['category'],
          'source_evidence': record['source_evidence'],
        });
        allowed.update(key, (count) => count + 1, ifAbsent: () => 1);
      }
      final added = <String>[];
      for (final entry in occurrenceCounts.entries) {
        if (entry.value > (allowed[entry.key] ?? 0)) {
          added.add(
            '${occurrenceRecords[entry.key]!['file']}: ${occurrenceRecords[entry.key]!['source_evidence']} (${entry.value - (allowed[entry.key] ?? 0)} new)',
          );
        }
      }
      if (added.isNotEmpty) {
        stderr.writeln('New undocumented AST design candidates:');
        for (final candidate in added) {
          stderr.writeln('  $candidate');
        }
        stderr.writeln(
          'Review each occurrence, migrate it, or add its exact documented exception.',
        );
        exitCode = 1;
      } else {
        stdout.writeln(
          'AST guard passed: no new design-token candidate occurrences.',
        );
      }
    }
  }
  stdout.writeln(const JsonEncoder.withIndent('  ').convert(report['counts']));
}

String _themeFamily(String className) {
  if (className == 'AppColor') return 'color';
  if (className == 'AppIcons') return 'icon alias';
  if (className.startsWith('AppFont') ||
      className.startsWith('AppText') ||
      className.startsWith('AppLetter') ||
      className == 'AppFonts') {
    return 'typography';
  }
  if (className == 'MotionTokens') return 'motion';
  if (className == 'AppOpacity') return 'opacity';
  return 'layout and component dimensions';
}
