import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';

void main() {
  testWidgets('captures shared button states in Arabic and English', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(480, 900));
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        home: Scaffold(
          body: _preview([
            const _Label('الأزرار · العربية', rtl: true),
            const CustomBtn(text: 'متابعة'),
            const CustomBtn(text: 'متابعة', enabled: false),
            const CustomBtn(text: 'جارٍ التحميل', isLoading: true),
            const CustomBtn(
              text: 'تعذّر الإكمال',
              variant: BtnVariant.destructive,
            ),
            const _Label('Buttons · English'),
            const CustomBtn(text: 'Continue'),
            const CustomBtn(text: 'Continue', enabled: false),
            const CustomBtn(text: 'Loading', isLoading: true),
            const CustomBtn(
              text: 'Could not continue',
              variant: BtnVariant.destructive,
            ),
          ]),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CustomBtn), findsNWidgets(8));
    expect(find.byType(ElevatedButton), findsNWidgets(2));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(const Key('catalog-golden')),
      matchesGoldenFile('screenshots/catalog-buttons.png'),
    );
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('captures shared text field states in Arabic and English', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(480, 900));
    final arabicFocus = FocusNode()..requestFocus();
    final englishFocus = FocusNode()..requestFocus();
    addTearDown(arabicFocus.dispose);
    addTearDown(englishFocus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeClass.light(),
        home: Scaffold(
          body: _preview([
            const _Label('الحقول · العربية', rtl: true),
            const CustomTextFormField(hint: 'البريد الإلكتروني'),
            CustomTextFormField(
              hint: 'كلمة المرور',
              focusNode: arabicFocus,
              showFocusTint: true,
            ),
            const CustomTextFormField(hint: 'قيمة للقراءة فقط', readOnly: true),
            CustomTextFormField(
              hint: 'البريد الإلكتروني',
              controller: TextEditingController(text: 'invalid'),
              autovalidateMode: AutovalidateMode.always,
              validator: (_) => 'قيمة غير صالحة',
            ),
            const _Label('Fields · English'),
            const CustomTextFormField(hint: 'Email address'),
            CustomTextFormField(
              hint: 'Password',
              focusNode: englishFocus,
              showFocusTint: true,
            ),
            const CustomTextFormField(hint: 'Read only value', readOnly: true),
            CustomTextFormField(
              hint: 'Email address',
              controller: TextEditingController(text: 'invalid'),
              autovalidateMode: AutovalidateMode.always,
              validator: (_) => 'Invalid value',
            ),
          ]),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byKey(const Key('catalog-golden')),
      matchesGoldenFile('screenshots/catalog-fields.png'),
    );
    await tester.binding.setSurfaceSize(null);
  });
}

Widget _preview(List<Widget> children) => ColoredBox(
  key: const Key('catalog-golden'),
  color: AppColor.background,
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final child in children) ...[child, const SizedBox(height: 12)],
        ],
      ),
    ),
  ),
);

class _Label extends StatelessWidget {
  const _Label(this.value, {this.rtl = false});

  final String value;
  final bool rtl;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Text(
      value,
      style: AppFonts.semiBold16(context).copyWith(color: AppColor.textPrimary),
    ),
  );
}
