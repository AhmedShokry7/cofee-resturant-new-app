import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'design_token_ast_scanner.dart';

/// اختبار الماسح الضوئي لرموز التصميم: عيّنات موجبة وسالبة تُثبت أن
/// الراسح يلتقط المخالفة الحقيقية ولا يزجر الاستخدام المشروع، ثم
/// مرور فعلي على شجرة `lib/` يطبّق المِزقة نفسها بنفس خطوط الأساس.
void main() {
  group('scanner fixtures (positive)', () {
    test('detects a hex color literal', () {
      expect(
        scanSource('final c = Color(0xFF123456);').map((v) => v.rule),
        contains('rawColorHex'),
      );
    });

    test('detects Colors.white and even through an aliased import', () {
      expect(
        scanSource('final a = Colors.white; final b = m.Colors.black;')
            .where((v) => v.rule == 'rawMaterialColor'),
        hasLength(2),
      );
    });

    test('detects raw font weight, size, radius, curve and duration', () {
      final violations = scanSource('''
final w = FontWeight.w700;
final s = TextStyle(fontSize: 13);
final r = BorderRadius.circular(13);
final d = AnimatedOpacity(duration: const Duration(milliseconds: 220), opacity: 1, child: w);
final c = AnimatedOpacity(curve: Curves.easeOut, duration: d, opacity: 1, child: w);
''');
      final rules = violations.map((v) => v.rule).toSet();
      expect(
        rules,
        containsAll(<String>[
          'rawFontWeight',
          'rawFontSize',
          'rawBorderRadius',
          'uiMotionDuration',
          'uiMotionCurve',
        ]),
      );
    });

    test('detects a direct HugeIcons reference', () {
      expect(
        scanSource('final i = HugeIcons.strokeRoundedHome01;')
            .map((v) => v.rule),
        contains('rawIconRef'),
      );
    });
  });

  group('scanner fixtures (negative — legitimate usage stays clean)', () {
    test('Colors.transparent is allowed', () {
      expect(
        scanSource('final a = Colors.transparent;')
            .where((v) => v.rule == 'rawMaterialColor'),
        isEmpty,
      );
    });

    test('system tokens, theme access and motion tokens are allowed', () {
      final violations = scanSource('''
final a = AppColor.whiteColor;
final b = AppMotion.fast;
final c = AppFontSizes.size13;
final d = AppRadius.lg;
final e = theme.colorScheme.surface;
final f = colors.primary;
final g = AppIcons.filter;
final h = TextStyle(fontSize: AppFontSizes.size13);
final i = BorderRadius.circular(AppRadius.lg);
final j = AnimatedOpacity(duration: AppMotion.fast, curve: AppMotion.standard, opacity: 1, child: i);
''');
      expect(violations, isEmpty, reason: violations.toString());
    });

    test('positional durations in Timer, timeout and delay are logic, '
        'not motion', () {
      final violations = scanSource('''
Timer(const Duration(milliseconds: 300), () {});
Future.delayed(const Duration(seconds: 8));
http.timeout(const Duration(seconds: 12));
''');
      expect(violations, isEmpty, reason: violations.toString());
    });

    test('math on layout values is not a design literal', () {
      final violations = scanSource('''
void fixture(int width) {
  final x = width * 2 + 1;
}
''');
      expect(violations, isEmpty, reason: violations.toString());
    });
  });

  group('the real tree passes the ratchet', () {
    // نفس خطوط أساس design_token_audit_test.dart — الرقابة المزدوجة:
    // نصية (regex) وإعرابية (AST) معًا، فلا مرور بأي منهما.
    const baselines = <String, int>{
      'rawColorHex': 1, // غماس ظل admin_ring_painter
      'rawMaterialColor': 0,
      'rawFontSize': 0,
      'rawFontWeight': 0,
      'rawBorderRadius': 0,
      'uiMotionDuration': 0,
      'uiMotionCurve': 0,
      'rawIconRef': 0,
    };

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
      return tokenSources.contains(p) ||
          p.contains('visual_editor') ||
          p.contains('email_design') ||
          p.contains('print') ||
          p.contains('exporter');
    }

    final sources = <File>[];
    for (final root in [Directory('lib')]) {
      for (final entry in root.listSync(recursive: true)) {
        if (entry is File && entry.path.endsWith('.dart')) {
          sources.add(entry);
        }
      }
    }

    test('every in-scope file is within its ratchet baseline', () {
      final counts = <String, int>{};
      final offenders = <String, List<String>>{};
      for (final file in sources.where((f) => !exempt(f.path))) {
        final List<TokenViolation> violations;
        try {
          violations = scanSource(file.readAsStringSync());
        } catch (error) {
          fail('scanner could not parse ${file.path}: $error');
        }
        for (final violation in violations) {
          counts.update(violation.rule, (n) => n + 1, ifAbsent: () => 1);
          offenders
              .putIfAbsent(violation.rule, () => [])
              .add('${file.path}:${violation.line}: ${violation.snippet}');
        }
      }
      for (final entry in baselines.entries) {
        final actual = counts[entry.key] ?? 0;
        if (actual > entry.value) {
          fail(
            '${entry.key}: $actual violation(s) exceed the ratchet baseline '
            'of ${entry.value}:\n${(offenders[entry.key] ?? []).join('\n')}\n'
            'Fix them with design tokens; never raise a baseline without a '
            'documented justification.',
          );
        }
        expect(actual, lessThanOrEqualTo(entry.value));
      }
    });
  });
}
