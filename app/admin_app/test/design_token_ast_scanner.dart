import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

/// ماسح رموز التصميم القائم على شجرة الإعراب (AST) — لا نصوص بلا سياق.
///
/// يزور عقد الشجرة فيكتشف القيمة الحقيقية في مكانها: وسيط مسمّى، مرجع
/// ثابت، تعبير ودجت متداخل، حتى مع الاستيرادات المستعارة (`as m`).
/// قواعده مصمّمة كي لا تولّد إنذارات كاذبة:
///   • `Colors.transparent` مسموح (أصل Flutter الأساسي).
///   • `Timer(...)` و`.timeout(...)` و`Future.delayed(...)` بمدد موضعية
///     منطق أعمال — لا يدخلها الراسح لأنه بلا وسيط `duration:` مسمّى.
///   • مراجع الثيم `theme.colorScheme...` ورموز النظام `AppColor`,
///     `AppMotion`, `AppFontSizes`, `AppRadius`, `AppIcons` كلها مسموحة.
///   • حسابات الرسم الرياضية (`width * 2`) ليست قيم تصميم حرفية.

/// اسم القاعدة لكل مخالفة مع سطرها ونصها.
class TokenViolation {
  const TokenViolation(this.rule, this.line, this.snippet);

  final String rule;
  final int line;
  final String snippet;

  @override
  String toString() => '$rule:$line: $snippet';
}

/// زائر يبلّغ عن مخالفات الرموز في وحدة إعرابية واحدة.
class _TokenVisitor extends RecursiveAstVisitor<void> {
  _TokenVisitor(this._report);

  final void Function(String rule, AstNode node) _report;

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    // `Color(0x…)` و`Color.fromARGB(...)` — تصنيع لون خارج AppColor.
    if (node.constructorName.type.toString() == 'Color' &&
        node.argumentList.arguments.any(_isNumeric)) {
      _report('rawColorHex', node);
    }
    if (node.constructorName.toString().startsWith('EdgeInsets.') &&
        node.argumentList.arguments.any(_isNumericArgument)) {
      _report('rawSpacing', node);
    }
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) => _checkRef(node);

  @override
  void visitPropertyAccess(PropertyAccess node) => _checkRef(node);

  /// يفحص مرجعًا مثل `Colors.white` أو `m.FontWeight.bold` حتى المستعار.
  void _checkRef(Expression node) {
    final text = node.toString();
    if (RegExp(r'(^|\.)Colors\.[a-zA-Z]+$').hasMatch(text) &&
        !text.endsWith('Colors.transparent')) {
      _report('rawMaterialColor', node);
    } else if (RegExp(r'(^|\.)FontWeight\.[a-zA-Z0-9]+$').hasMatch(text) &&
        !text.startsWith('pw.FontWeight.')) {
      _report('rawFontWeight', node);
    } else if (RegExp(r'(^|\.)Curves\.[a-zA-Z0-9_]+$').hasMatch(text)) {
      _report('uiMotionCurve', node);
    } else if (RegExp(r'(^|\.)HugeIcons\.[a-zA-Z0-9_]+$').hasMatch(text)) {
      _report('rawIconRef', node);
    }
  }

  @override
  void visitNamedArgument(NamedArgument node) {
    final name = node.name.lexeme;
    final value = node.argumentExpression;
    if (name == 'fontSize' && _isNumeric(value)) {
      _report('rawFontSize', node);
    } else if (name == 'duration' &&
        value is InstanceCreationExpression &&
        value.constructorName.type.toString() == 'Duration' &&
        _isMotionDurationArgument(node)) {
      // وسيط duration: مسمّى بمدة حرفية = حركة UI. المدد الموضعية في
      // Timer وtimeout وFuture.delayed لا تمرّ من هنا.
      _report('uiMotionDuration', node);
    } else if (name == 'curve' && value.toString().startsWith('Curves.')) {
      _report('uiMotionCurve', node);
    } else if (_isNumeric(value) &&
        const {
          'spacing',
          'runSpacing',
          'horizontal',
          'vertical',
        }.contains(name)) {
      _report('rawSpacing', node);
    } else if (_isNumeric(value) &&
        (name == 'size' || _isRawComponentSizeArgument(node, name))) {
      _report('rawComponentSize', node);
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // The parser exposes an unprefixed Color(...) factory as a method call.
    // Only a directly supplied integer literal is a hard-coded token.
    if (node.methodName.name == 'Color' &&
        node.target == null &&
        node.argumentList.arguments.any(_isNumeric)) {
      _report('rawColorHex', node);
    }
    if (node.target?.toString() == 'BorderRadius' &&
        node.methodName.name == 'circular') {
      final args = node.argumentList.arguments;
      if (args.isNotEmpty && _isNumeric(args.first)) {
        _report('rawBorderRadius', node);
      }
    }
    super.visitMethodInvocation(node);
  }

  /// في الشجرة الموحّدة يجيد [Argument] التعبيرات الحرفية نفسها.
  static bool _isNumeric(Object e) => e is IntegerLiteral || e is DoubleLiteral;

  static bool _isNumericArgument(Object argument) {
    return _isNumeric(argument);
  }

  static bool _isRawComponentSizeArgument(NamedArgument node, String name) {
    final parent = node.parent?.parent;
    final type = switch (parent) {
      InstanceCreationExpression() => parent.constructorName.type.toString(),
      MethodInvocation() => parent.methodName.name,
      _ => '',
    };
    if (name == 'size') {
      return type == 'Icon' || type == 'AppIcon' || type == 'AdminAvatarImage';
    }
    if (name == 'strokeWidth') {
      return type == 'CircularProgressIndicator' ||
          type == 'LinearProgressIndicator';
    }
    if (const {'width', 'height'}.contains(name)) {
      return type == 'SizedBox' || type == 'Container' || type == 'Image';
    }
    if (const {
      'minWidth',
      'maxWidth',
      'minHeight',
      'maxHeight',
    }.contains(name)) {
      return type == 'BoxConstraints';
    }
    return false;
  }

  static bool _isMotionDurationArgument(NamedArgument node) {
    final parent = node.parent?.parent;
    final type = switch (parent) {
      InstanceCreationExpression() => parent.constructorName.type.toString(),
      MethodInvocation() => parent.methodName.name,
      _ => '',
    };
    return type.startsWith('Animated') ||
        const {
          'AnimationController',
          'PageTransitionSwitcher',
          'TweenAnimationBuilder',
        }.contains(type);
  }
}

/// يمسح مصدر دارت ويعيد مخالفات رموز التصميم فيه.
List<TokenViolation> scanSource(String source) {
  final result = parseString(content: source, throwIfDiagnostics: false);
  final unit = result.unit;
  final violations = <TokenViolation>[];
  unit.accept(
    _TokenVisitor((rule, node) {
      violations.add(
        TokenViolation(
          rule,
          unit.lineInfo.getLocation(node.offset).lineNumber,
          node.toString(),
        ),
      );
    }),
  );
  return violations;
}
