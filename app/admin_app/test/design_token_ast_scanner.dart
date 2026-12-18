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
    if (node.constructorName.type.toString() == 'Color') {
      _report('rawColorHex', node);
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
    } else if (RegExp(r'(^|\.)FontWeight\.[a-zA-Z0-9]+$').hasMatch(text)) {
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
        value.constructorName.type.toString() == 'Duration') {
      // وسيط duration: مسمّى بمدة حرفية = حركة UI. المدد الموضعية في
      // Timer وtimeout وFuture.delayed لا تمرّ من هنا.
      _report('uiMotionDuration', node);
    } else if (name == 'curve' && value.toString().startsWith('Curves.')) {
      _report('uiMotionCurve', node);
    }
    super.visitNamedArgument(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    // في الشجرة الموحّدة يُعرَب التصنيع غير الثابت `Color(0x…)`
    // استدعاءً باسمه — نبلّغه كذلك.
    if (node.methodName.name == 'Color' && node.target == null) {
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
