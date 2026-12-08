import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// بوابة رقابة رموز التصميم: تفحص المصدر بجرد حرفي وتطبّق «مِزقة»
/// (ratchet) — يجب ألا يزيد عدد المخالفات في أي فئة عن خط أساسها
/// المثبّت أدناه. نقصان العدد لا يفشل؛ يفشل الإدخال الجديد فقط.
///
/// الاستثناءات موثّقة في [_exempt] ولا تُوسَّع إلا بمبرر:
///   • visual_editor وemail_design: محرّكا كانفس ببيئة تصميم مستقلة
///     (للأول ملف رموزه الخاص visual_editor_theme_tokens.dart).
///   • ملفات الطباعة والتصدير (print/exporter): تايبوغرافيا PDF
///     (`pw.TextStyle`) مستقلة عن واجهة التطبيق قصدًا.
///
/// لتقليل خط الأساس: أصلح المخالفات ثم أنزل الرقم — الخيط يُشدّد
/// ولا يُرخى أبدًا.
void main() {
  // النطاق يشمل شجرة Admin كلها، وتُستثنى ملفات تعريف الرموز نفسها فقط.
  final roots = [Directory('lib')];
  final sources = <File>[];
  for (final root in roots) {
    for (final entry in root.listSync(recursive: true)) {
      if (entry is! File || !entry.path.endsWith('.dart')) continue;
      sources.add(entry);
    }
  }

  /// هل الملف خارج نطاق الرقابة؟
  bool exempt(String path) {
    final p = path.replaceAll('\\', '/');
    const tokenSources = <String>{
      'lib/core/constants/app_dimensions.dart',
      'lib/core/theme/admin_semantic_colors.dart',
      'lib/core/theme/app_color.dart',
      'lib/core/theme/app_icons.dart',
      'lib/core/theme/theme_class.dart',
      'lib/core/theme/typography.dart',
      // PDF widgets use a separate font metric system from Flutter TextTheme.
      'lib/core/services/app_pdf_layout.dart',
    };
    if (tokenSources.contains(p)) return true;
    if (p.contains('visual_editor')) return true;
    if (p.contains('email_design')) return true;
    if (p.contains('print') || p.contains('exporter')) return true;
    return false;
  }

  final inScope = sources.where((f) => !exempt(f.path)).toList();

  /// ملفات حركة الواجهة فقط: صفحات ومكوّنات العرض. cubits وservices
  /// تملك مددًا مشروععة (debounce ومهام) لا علاقة لها برموز الحركة.
  final motionScope = inScope
      .where(
        (f) =>
            f.path.replaceAll('\\', '/').contains('shared/widgets') ||
            RegExp(r'presentation[\\/](pages|widgets)[\\/]')
                .hasMatch(f.path.replaceAll('\\', '/')),
      )
      .toList();

  int countIn(List<File> files, RegExp pattern) =>
      files.expand((f) => pattern.allMatches(f.readAsStringSync())).length;

  // خطوط الأساس بعد جولتي التوحيد. كل رقم يُشرح بمصدره الباقي.
  const baselines = <String, int>{
    // ظل الرسم في admin_ring_painter (غماس شفاف لا مقابل له في AppColor).
    'rawColorHex': 1,
    // Colors.white/black/red/... في الملفات داخل النطاق.
    'rawMaterialColor': 0,
    // أحجام خطوط حرفية في الواجهات.
    'rawFontSize': 0,
    // أوزان خطوط حرفية في الواجهات.
    'rawFontWeight': 0,
    // أنصاف أقطار حرفية: صفر — الكل على شبكة AppRadius.
    'rawBorderRadius': 0,
    // حركة UI حرفية: صفر — المدد والمنحنيات كلها رموز AppMotion.
    // (تُفحص وسائط duration:/curve: المسماة فقط؛ المدد الموضعية في
    // Timer وtimeout وFuture.delayed منطق أعمال لا رموز تصميم.)
    'uiMotionDurations': 0,
    'uiMotionCurves': 0,
    // عروض حوارات حرفية خارج عائلة AppDimensions الحوارية. الثلاثة
    // الباقية في ميزة التوصيل يملكها وكيل نشط التزم بترحيلها إلى
    // dialogFormWidth/dialogPanelWidth — تنازل الأساس معها.
    'dialogWidthLiterals': 3,
  };

  final counts = <String, int>{
    'rawColorHex': countIn(inScope, RegExp(r'Color\(0x')),
    'rawMaterialColor':
        countIn(inScope, RegExp(r'\bColors\.[a-z]')) -
        countIn(inScope, RegExp(r'Colors\.transparent\b')),
    'rawFontSize': countIn(inScope, RegExp(r'fontSize:\s*[0-9]')),
    'rawFontWeight': countIn(inScope, RegExp(r'\bFontWeight\.w')),
    'rawBorderRadius': countIn(
      inScope,
      RegExp(r'BorderRadius\.circular\(\s*[0-9]'),
    ),
    'uiMotionDurations': countIn(
      motionScope,
      RegExp(r'(duration|curve):\s*(const\s+)?Duration\('),
    ),
    'uiMotionCurves': countIn(
      motionScope,
      RegExp(r'(duration|curve):\s*(const\s+)?Curves\.'),
    ),
    'dialogWidthLiterals': countIn(
      inScope,
      RegExp(r'width:\s*(420|440|460|480|500|560|620|640|680|720|760|780)\b'),
    ),
  };

  for (final category in baselines.keys) {
    test('design tokens: $category does not exceed its ratchet baseline', () {
      final actual = counts[category]!;
      final allowed = baselines[category]!;
      if (actual > allowed) {
        // اطلع الفائقين بالاسم لتُصلحهم لا لتخفيهم.
        final offenders = <String>[];
        final pattern = switch (category) {
          'rawColorHex' => RegExp(r'Color\(0x'),
          'rawMaterialColor' => RegExp(r'\bColors\.[a-z]'),
          'rawFontSize' => RegExp(r'fontSize:\s*[0-9]'),
          'rawFontWeight' => RegExp(r'\bFontWeight\.w'),
          'rawBorderRadius' => RegExp(r'BorderRadius\.circular\(\s*[0-9]'),
          'uiMotionDurations' => RegExp(
            r'(duration|curve):\s*(const\s+)?Duration\(',
          ),
          'dialogWidthLiterals' => RegExp(
            r'width:\s*(420|440|460|480|500|560|620|640|680|720|760|780)\b',
          ),
          _ => RegExp(r'(duration|curve):\s*(const\s+)?Curves\.'),
        };
        for (final f
            in (category.startsWith('uiMotion') ? motionScope : inScope)) {
          if (pattern.hasMatch(f.readAsStringSync())) {
            offenders.add(f.path);
          }
        }
        fail(
          '$category: $actual violation(s) exceed the ratchet baseline of '
          '$allowed. Files containing violations: \n${offenders.join('\n')}\n'
          'Fix them with design tokens (AppColor, AppFontSizes, '
          'AppFontWeights, AppSpacing, AppRadius, AppMotion) — or, if you '
          'reduced the count, tighten the baseline. Never raise a baseline '
          'without a documented justification.',
        );
      }
      expect(actual, lessThanOrEqualTo(baselines[category]!));
    });
  }
}
