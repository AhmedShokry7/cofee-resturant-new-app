import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'design_token_ast_scanner.dart';
import 'design_token_ast_baseline.dart';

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

    test('detects literal layout gaps and component dimensions', () {
      final violations = scanSource('''
const padding = EdgeInsets.fromLTRB(12, 8, 12, 8);
const gap = SizedBox(height: 16);
const wrap = Wrap(spacing: 8, runSpacing: 12, children: []);
const icon = Icon(Icons.add, size: 20);
''');
      final rules = violations.map((v) => v.rule).toSet();
      expect(rules, contains('rawSpacing'));
      expect(rules, contains('rawComponentSize'));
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
    test('all Admin Dart paths stay within exact per-rule findings', () {
      const approvedTokenSources = <String>{
        'lib/core/constants/app_dimensions.dart',
        'lib/core/theme/admin_semantic_colors.dart',
        'lib/core/theme/app_color.dart',
        'lib/core/theme/app_icons.dart',
        'lib/core/theme/typography.dart',
        // PDF has a separate renderer and font metric contract.
        'lib/core/services/app_pdf_layout.dart',
      };
      final actualByPath = <String, Map<String, int>>{};
      final details = <String, List<TokenViolation>>{};
      for (final entry in Directory('lib').listSync(recursive: true)) {
        if (entry is! File || !entry.path.endsWith('.dart')) continue;
        final path = entry.path.replaceAll('\\', '/');
        if (approvedTokenSources.contains(path)) continue;
        final List<TokenViolation> violations;
        try {
          violations = scanSource(entry.readAsStringSync());
        } catch (error) {
          fail('scanner could not parse $path: $error');
        }
        for (final violation in violations) {
          actualByPath
              .putIfAbsent(path, () => {})
              .update(violation.rule, (count) => count + 1, ifAbsent: () => 1);
          details.putIfAbsent(path, () => []).add(violation);
        }
      }

      final paths = <String>{
        ...designTokenFindingsByPath.keys,
        ...actualByPath.keys,
      };
      for (final path in paths) {
        final expected = designTokenFindingsByPath[path] ?? const {};
        final actual = actualByPath[path] ?? const {};
        for (final rule in {...expected.keys, ...actual.keys}) {
          final count = actual[rule] ?? 0;
          final baseline = expected[rule] ?? 0;
          if (count > baseline) {
            final findings = details[path]!
                .where((finding) => finding.rule == rule)
                .map((finding) => '$path:${finding.line}: ${finding.snippet}')
                .join('\\n');
            fail(
              '$rule: $count finding(s) in $path exceed the exact existing '
              'count of $baseline:\\n$findings\\nReplace literals with '
              'shared tokens. Do not add exceptions or raise counts.',
            );
          }
          expect(count, lessThanOrEqualTo(baseline));
        }
      }
    });
  });
}
