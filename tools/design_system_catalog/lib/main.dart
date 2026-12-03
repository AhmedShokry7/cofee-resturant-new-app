import 'package:flutter/material.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:new_coffee/core/theme/app_color.dart';
import 'package:new_coffee/core/theme/theme_class.dart';
import 'package:new_coffee/core/theme/typography.dart';
import 'package:new_coffee/shared/widgets/custom_btn.dart';
import 'package:new_coffee/shared/widgets/custom_text_form_field.dart';
import 'package:widgetbook/widgetbook.dart';

void main() => runApp(const DesignCatalog());

class DesignCatalog extends StatelessWidget {
  const DesignCatalog({super.key});

  @override
  Widget build(BuildContext context) => Widgetbook.material(
    appBuilder: (context, child) => mui.MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeClass.light(),
      home: mui.Scaffold(body: child),
    ),
    directories: [
      WidgetbookFolder(
        name: 'Ghem & Sohob',
        children: [
          WidgetbookComponent(
            name: 'CustomBtn',
            useCases: [
              _button('Normal', 'متابعة', 'Continue'),
              _button('Pressed · interactive', 'متابعة', 'Continue'),
              _button('Disabled', 'متابعة', 'Continue', enabled: false),
              _button('Loading', 'جارٍ التحميل', 'Loading', loading: true),
              _button(
                'Error',
                'تعذّر الإكمال',
                'Could not continue',
                variant: BtnVariant.destructive,
              ),
              _button(
                'Success',
                'تم بنجاح',
                'Completed',
                variant: BtnVariant.secondary,
              ),
            ],
          ),
          WidgetbookComponent(
            name: 'CustomTextFormField',
            useCases: [
              _field('Normal', 'البريد الإلكتروني', 'Email address'),
              _field(
                'Focused',
                'البريد الإلكتروني',
                'Email address',
                focused: true,
              ),
              _field(
                'Read only',
                'البريد الإلكتروني',
                'Email address',
                readOnly: true,
              ),
              _field(
                'Error',
                'البريد الإلكتروني',
                'Email address',
                error: true,
              ),
              _field(
                'Success',
                'البريد الإلكتروني',
                'Email address',
                success: true,
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

WidgetbookUseCase _button(
  String name,
  String ar,
  String en, {
  bool enabled = true,
  bool loading = false,
  BtnVariant variant = BtnVariant.primary,
}) => WidgetbookUseCase(
  name: '$name · العربية / English',
  builder: (context) => _preview(
    context,
    ar,
    en,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomBtn(
          text: ar,
          enabled: enabled,
          isLoading: loading,
          variant: variant,
          onPressed: enabled && !loading ? () {} : null,
        ),
        const SizedBox(height: 16),
        CustomBtn(
          text: en,
          enabled: enabled,
          isLoading: loading,
          variant: variant,
          onPressed: enabled && !loading ? () {} : null,
        ),
      ],
    ),
  ),
);

WidgetbookUseCase _field(
  String name,
  String ar,
  String en, {
  bool focused = false,
  bool readOnly = false,
  bool error = false,
  bool success = false,
}) => WidgetbookUseCase(
  name: '$name · العربية / English',
  builder: (context) => _preview(
    context,
    ar,
    en,
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomTextFormField(
          hint: ar,
          label: ar,
          readOnly: readOnly,
          focusNode: focused ? (FocusNode()..requestFocus()) : null,
          helper: error
              ? 'يرجى التحقق من القيمة'
              : success
              ? 'تم التحقق'
              : null,
          autovalidateMode: error ? AutovalidateMode.always : null,
          controller: error ? TextEditingController(text: 'invalid') : null,
          validator: error ? (_) => 'قيمة غير صالحة' : null,
        ),
        CustomTextFormField(
          hint: en,
          label: en,
          readOnly: readOnly,
          helper: error
              ? 'Please check this value'
              : success
              ? 'Verified'
              : null,
          autovalidateMode: error ? AutovalidateMode.always : null,
          controller: error ? TextEditingController(text: 'invalid') : null,
          validator: error ? (_) => 'Invalid value' : null,
        ),
      ],
    ),
  ),
);

Widget _preview(BuildContext context, String ar, String en, Widget child) => Directionality(
  textDirection: TextDirection.rtl,
  child: ColoredBox(
    color: AppColor.background,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: ListView(
        children: [
          Text(
            'العربية  ·  $ar',
            style: AppFonts.semiBold16(context).copyWith(color: AppColor.textPrimary),
          ),
          const SizedBox(height: 8),
          child,
          const SizedBox(height: 28),
          const Divider(),
          const SizedBox(height: 12),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'English  ·  $en',
                  style: AppFonts.semiBold16(context).copyWith(color: AppColor.textPrimary),
                ),
                const SizedBox(height: 8),
                child,
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);
